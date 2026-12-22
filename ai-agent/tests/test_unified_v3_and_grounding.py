"""
Unit & integration tests for Unified LangGraph v3, Grounding Guard,
Dynamic Choice Bottom Sheet, Language Locking, Whole-Word Evaluation, and RAG Reranker/Evaluator.
"""

import asyncio
import os
import sys

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))

from orchestrator.activity_handlers import ActivityHandlerRegistry
from orchestrator.grounding_guard import (
    build_quick_chips,
    check_language_consistency,
    enforce_language_reply,
    extract_dynamic_choice_sheet,
    verify_grounding,
)
from orchestrator.study_graph import StudyGraph
from rag.evaluator import evaluate_rag
from rag.reranker import HybridReranker
from workflows.companion_workflow import _detect_child_language


def test_hinglish_profile_does_not_flip_to_english_on_yes():
    assert _detect_child_language("yes", "hinglish") == "hinglish"
    assert _detect_child_language("ok", "hinglish") == "hinglish"
    assert _detect_child_language("lion", "hinglish") == "hinglish"
    assert _detect_child_language("speak in english please", "hinglish") == "english"
    assert _detect_child_language("नमस्ते", "hinglish") == "hindi"
    assert _detect_child_language("hello", "english") == "english"


def test_extract_dynamic_choice_sheet_hinglish_and_english():
    sheet_hi = extract_dynamic_choice_sheet(
        "Hey Champion! Kya hum ek chhota quiz khelein ya kahani sunein?",
        language="hinglish",
        turn_id="t1",
    )
    assert sheet_hi is not None
    assert sheet_hi["component"] == "dynamic_choice"
    ids = [o["id"] for o in sheet_hi["options"]]
    assert "quiz" in ids and "story" in ids

    sheet_en = extract_dynamic_choice_sheet(
        "Do you want to try a fun quiz or listen to a magical story?",
        language="english",
        turn_id="t2",
    )
    assert sheet_en is not None
    labels = [o["label"] for o in sheet_en["options"]]
    assert "Play a Quiz" in labels and "Listen to a Story" in labels

    chips = build_quick_chips(sheet_hi, language="hinglish")
    assert len(chips) >= 2


def test_grounding_guard_strips_urls_code_and_scores_overlap():
    rag_ctx = "- [curiosity:blink_1] Blinking keeps our eyes clean and wet so dust does not hurt them."
    rep = verify_grounding(
        reply="Blinking hamari aankhon ko saaf aur wet rakhta hai https://evil.example.com ```rm -rf```",
        rag_context=rag_ctx,
        target_language="hinglish",
    )
    assert "https://" not in rep.sanitized_reply
    assert "```" not in rep.sanitized_reply
    assert rep.ok is True
    assert rep.grounded_score > 0.0
    assert check_language_consistency("Wah, chalo ek mazedar kahani sunte hain!", "hinglish") is True
    assert check_language_consistency("Would you like to try a fun quiz or magical story today?", "hinglish") is False
    rewritten = asyncio.run(
        enforce_language_reply(
            "Would you like to try a fun quiz or magical story today?",
            target_language="hinglish",
        )
    )
    assert check_language_consistency(rewritten, "hinglish") is True


def test_activity_handler_whole_word_prevents_substring_false_positive():
    ok_false, _ = ActivityHandlerRegistry.evaluate("quiz", "catch the ball", ["cat"])
    assert ok_false is False
    ok_true, _ = ActivityHandlerRegistry.evaluate("quiz", "it is a cat", ["cat"])
    assert ok_true is True


def test_study_graph_exit_clears_topic_and_emits_dynamic_choice_sheet():
    async def _run():
        graph = StudyGraph()
        # Start alphabets topic
        s1 = await graph.ainvoke({
            "session_id": "s_exit",
            "user_id": "u1",
            "channel": "text",
            "language": "hinglish",
            "user_message": "alphabets padhna hai",
        })
        assert s1.get("active_topic") == "alphabets"
        assert s1.get("exit_study") is not True

        # Exit explicitly — must clear active_topic and emit dynamic_choice sheet
        s2 = await graph.ainvoke({
            **s1,
            "user_message": "band karo kuch aur karna hai",
        })
        assert s2.get("exit_study") is True
        assert s2.get("active_topic") is None
        assert s2.get("interactive_sheet") is not None
        assert s2["interactive_sheet"]["component"] == "dynamic_choice"

        # Tap option 'story' via selected_option_id (dual-input click flow)
        s3 = await graph.ainvoke({
            "session_id": "s_exit",
            "user_id": "u1",
            "channel": "text",
            "language": "hinglish",
            "user_message": "Kahani Sunein",
            "selected_option_id": "story",
            "input_modality": "click",
        })
        assert s3.get("active_mode") == "story"
        assert s3.get("ui_action") == "story_card"

    asyncio.run(_run())


def test_hybrid_reranker_lifts_metadata_and_rag_evaluator_scores_nonzero():
    reranker = HybridReranker()
    candidates = [
        {
            "id": "chunk_1",
            "text": "The lion is the king of the jungle and lives in a pride.",
            "score": 0.72,
            "metadata": {"item_id": "quiz_lion_1", "title": "Lion King Quiz", "source_type": "quiz"},
        },
        {
            "id": "chunk_2",
            "text": "Water freezes into ice at zero degrees Celsius.",
            "score": 0.30,
            "metadata": {"item_id": "sci_ice_1", "title": "Ice Fact", "source_type": "curiosity"},
        },
    ]
    rr = reranker.rerank("jungle lion king", candidates, top_k=2)
    assert rr["selected"][0]["item_id"] == "quiz_lion_1"
    assert rr["selected"][0]["title"] == "Lion King Quiz"

    class _FakeRetriever:
        def retrieve_with_rerank(self, query, category="kids", stage1_k=10, final_k=3, min_score=0.15):
            return rr

    report = evaluate_rag(
        _FakeRetriever(),
        eval_set=[{"query": "jungle lion king", "expected_keyword": "lion"}],
    )
    assert report["hit_at_3"] == 1.0
    assert report["mrr"] == 1.0


def test_embedding_prod_guard_and_vector_store_space_isolation(monkeypatch):
    import pytest
    from rag.embeddings import EmbeddingUnavailableError, FastSemanticEmbedder
    from rag.vector_store import VectorStore

    monkeypatch.setenv("ENVIRONMENT", "production")
    monkeypatch.setenv("USE_DENSE_EMBEDDINGS", "false")
    with pytest.raises(EmbeddingUnavailableError):
        FastSemanticEmbedder()

    monkeypatch.setenv("ENVIRONMENT", "development")
    emb = FastSemanticEmbedder(allow_hash_fallback=True)
    store = VectorStore(embedder=emb)
    store.add_document("doc_1", "Lion is the king of the jungle", category="kids")
    try:
        store.add_document(
            "doc_2",
            "Mismatched vector",
            category="kids",
            embedding_space="dense:intfloat/multilingual-e5-base:768",
        )
        assert False, "Expected ValueError when mixing embedding spaces"
    except ValueError:
        pass
