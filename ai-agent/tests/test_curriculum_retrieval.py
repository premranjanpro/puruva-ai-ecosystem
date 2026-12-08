import sys
from pathlib import Path

from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from rag.retriever import RagRetriever
from text_chat_server import app


def test_multilingual_curriculum_retrieval_hindi_english_hinglish():
    retriever = RagRetriever.get_instance()
    assert retriever.is_indexed
    assert retriever.store.count() > 100

    queries = [
        ("kids", "lion king of jungle"),
        ("kids", "कमल अ आ इ ई हिंदी वर्णमाला"),
        ("kids", "aasman neela kyun hota hai rainbow"),
    ]
    for category, q in queries:
        results = retriever.retrieve(query=q, category=category, top_k=3)
        assert len(results) >= 1, f"Expected RAG match for '{q}'"


def test_health_and_adaptive_recommendation_endpoint():
    with TestClient(app) as client:
        h = client.get("/health")
        assert h.status_code == 200
        data = h.json()
        assert data["status"] == "ok"
        assert data["rag_indexed"] is True
        assert "emit_godot_world_command" in data["mcp_tools"]

        rec = client.post(
            "/curriculum/recommend",
            json={
                "user_id": "kid_eval_1",
                "age_band": "6-8",
                "topic_mastery": {
                    "english_phonics": 0.9,
                    "hindi_varnamala": 0.85,
                    "maths": 0.75,
                    "science": 0.20,
                    "animals": 0.95,
                },
            },
        )
        assert rec.status_code == 200
        body = rec.json()
        assert body["recommended_subject"] == "science"
        assert body["recommended_world"] == "science"
