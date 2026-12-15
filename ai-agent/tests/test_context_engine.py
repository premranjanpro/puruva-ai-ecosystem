"""Unit tests for Dynamic Context + Tool Selection, Discovery Cache, Memory & Answer Cache."""

from agent.intent_classifier import IntentClassifier
from context_engine.answer_cache import is_eligible_for_cache
from context_engine.context_builder import assemble_context_blocks
from context_engine.memory_store import extract_memory_candidates
from context_engine.tool_catalog import get_tool_catalog
from context_engine.tool_selector import build_subset_fnc_ctx, select_tools_for_turn
from toolchain.registry import ToolRegistry


def test_tool_selection_is_non_destructive():
    ctx = ToolRegistry.create_context(persona_id="persona_role_kids_learning", call_session_id="c1", user_id="u1")
    original_count = len(ctx._fncs)
    assert original_count > 12

    math_tools = select_tools_for_turn(ctx, user_text="5 ka pahada sikhao", active_skill="math", max_tools=8)
    subset1 = build_subset_fnc_ctx(ctx, math_tools)
    assert len(subset1._fncs) <= 8
    assert "teach_maths_tables" in subset1._fncs

    # Original context must remain untouched on turn 2
    assert len(ctx._fncs) == original_count

    story_tools = select_tools_for_turn(ctx, user_text="ek kahani sunao", active_skill="story", max_tools=8)
    subset2 = build_subset_fnc_ctx(ctx, story_tools)
    assert "narrate_story" in subset2._fncs


def test_tool_catalog_caches_deterministic_hash():
    ctx = ToolRegistry.create_context(persona_id="persona_role_kids_learning", call_session_id="c2", user_id="u2")
    cat1 = get_tool_catalog(ctx, cache_key="kids_test")
    cat2 = get_tool_catalog(ctx, cache_key="kids_test")
    assert cat1 is cat2
    assert len(cat1.tools) == len(ctx._fncs)
    assert len(cat1.catalog_hash) == 16


def test_intent_classifier_works_without_context_arg():
    res = IntentClassifier().classify("5 ka pahada sikhao")
    assert res.intent == "math"


def test_answer_cache_eligibility_rules():
    assert is_eligible_for_cache(
        app_type="puruva_kids",
        mode="teacher",
        mcp_action=None,
        question="Why is the sky blue?",
        reply="The sky looks blue because sunlight scatters in Earth's atmosphere!",
    )
    # Reject personal name, game action, time-sensitive query
    assert not is_eligible_for_cache(
        app_type="puruva_kids",
        mode="teacher",
        mcp_action=None,
        question="Why is the sky blue?",
        reply="Hey Kairvy, the sky looks blue because of scattering!",
        child_name="Kairvy",
    )
    assert not is_eligible_for_cache(
        app_type="puruva_kids",
        mode="explorer",
        mcp_action={"world": "zoo"},
        question="zoo chalo",
        reply="Yay chalo zoo chalte hain! Bahut maza aayega!",
    )
    assert not is_eligible_for_cache(
        app_type="puruva_kids",
        mode="teacher",
        mcp_action=None,
        question="What is the weather today?",
        reply="Today the weather is sunny and warm outside!",
    )


def test_memory_extraction_ignores_redacted_pii():
    cands = extract_memory_candidates("Mera naam Kairvy hai aur mujhe dinosaurs pasand hain")
    assert len(cands) == 1

    pii_cands = extract_memory_candidates("My phone is 9876543210")
    assert pii_cands == []


def test_context_builder_preserves_persona_and_caps_memory():
    prompt = assemble_context_blocks(
        persona_prompt="STATIC_PERSONA_RULES_NEVER_TRUNCATE",
        mode="teacher",
        vector_memories=[{"text": "A" * 600}],
        rag_context="B" * 900,
    )
    assert "STATIC_PERSONA_RULES_NEVER_TRUNCATE" in prompt
    assert len(prompt) < 1500


def test_world_rules_do_not_misroute_pahada_or_start():
    import asyncio
    from workflows.companion_workflow import route_mode_and_intent

    res = asyncio.run(route_mode_and_intent({
        "app_type": "puruva_kids",
        "message": "5 ka pahada sikhao",
        "user_id": "",
    }))
    assert res["mode"] == "teacher"
    assert res.get("world_slot") is None
