import asyncio
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from mcp_server.tool_client import InProcessMcpToolClient, ALLOWED_GODOT_WORLDS, validate_godot_payload
from workflows.companion_workflow import run_companion_workflow


def test_inprocess_mcp_discovers_and_calls_tools():
    client = InProcessMcpToolClient()
    tools = asyncio.run(client.list_tools())
    assert "emit_godot_world_command" in tools
    assert "search_knowledge" in tools
    assert "suggest_companion_activity" in tools

    payload = asyncio.run(
        client.call_tool(
            "emit_godot_world_command",
            {"world": "park", "action": "enter_world", "target": "duck_pond", "emotion": "happy"},
            correlation_id="corr-test-1",
        )
    )
    assert payload["schema_version"] == "1.0"
    assert payload["correlation_id"] == "corr-test-1"
    assert payload["world"] == "park"
    assert payload["destination"] == "duck_pond"


def test_validate_godot_payload_rejects_unknown_world():
    with pytest.raises(ValueError):
        validate_godot_payload({"world": "adult_casino", "type": "enter_world"}, "cid-bad")


def test_workflow_hindi_hinglish_world_routing_and_clarification():
    res_lion = asyncio.run(
        run_companion_workflow(
            message="Puruva, mujhe sher dekhna hai",
            persona_id="persona_role_kids_learning",
            app_type="puruva_kids",
        )
    )
    assert res_lion["mode"] == "explorer"
    assert res_lion["mcp_action"]["world"] == "zoo"
    assert res_lion["mcp_action"]["destination"] == "lion_area"
    assert res_lion["correlation_id"]

    res_space = asyncio.run(
        run_companion_workflow(
            message="Mujhe space adventure chahiye rocket mein",
            persona_id="persona_role_kids_learning",
            app_type="puruva_kids",
        )
    )
    assert res_space["mode"] == "explorer"
    assert res_space["mcp_action"]["world"] == "space"

    # Ambiguous request must ask clarification instead of silently opening zoo
    res_ambig = asyncio.run(
        run_companion_workflow(
            message="chalo wahan ghumne",
            persona_id="persona_role_kids_learning",
            app_type="puruva_kids",
        )
    )
    assert res_ambig["mode"] == "explorer"
    assert res_ambig["mcp_action"] is None


def test_workflow_mystery_box_intent():
    res = asyncio.run(
        run_companion_workflow(
            message="Aaj mystery box kholo aur hint do",
            persona_id="persona_role_kids_learning",
            app_type="puruva_kids",
        )
    )
    assert res["mode"] == "game"
    assert res["mcp_action"]["type"] == "open_mystery_box"
    assert res["mcp_action"]["hint_only"] is True


def test_workflow_detects_language_and_phonetic_asr():
    from workflows.companion_workflow import _detect_child_language

    assert _detect_child_language("मुझे शेर देखना है") == "hindi"
    assert _detect_child_language("Show me the lions in the zoo") == "english"
    assert _detect_child_language("Mujhe sher dekhna hai") == "hinglish"

    res = asyncio.run(
        run_companion_workflow(
            message="puyuva joo dekhna hai",
            persona_id="persona_role_kids_learning",
            app_type="puruva_kids",
        )
    )
    assert res["mode"] == "explorer"
    assert res["mcp_action"]["world"] == "zoo"
