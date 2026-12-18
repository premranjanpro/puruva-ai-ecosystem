"""
tests/test_phase2_ai_stack.py - Verification for Phase 2 Real AI Stack:
  - Deterministic Embeddings
  - FastMCP Tool Server
  - LangGraph Companion & Kids Workflows
  - FastAPI Text Chat Server
"""

import json
import os
import sys
import unittest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))


class TestPhase2AiStack(unittest.TestCase):
    def test_01_deterministic_embeddings(self):
        from rag.embeddings import FastSemanticEmbedder

        emb = FastSemanticEmbedder()
        v1 = emb.embed_text("Sher aur jungle zoo")
        v2 = emb.embed_text("Sher aur jungle zoo")
        self.assertEqual(v1, v2)
        self.assertAlmostEqual(FastSemanticEmbedder.cosine_similarity(v1, v2), 1.0, places=5)

    def test_02_mcp_tools(self):
        from mcp_server.puruva_mcp import (
            emit_godot_world_command,
            search_knowledge,
            suggest_companion_activity,
        )

        import asyncio
        godot_cmd = json.loads(emit_godot_world_command(world="zoo", action="enter_world", target="lion_area"))
        self.assertEqual(godot_cmd["world"], "zoo")
        self.assertEqual(godot_cmd["destination"], "lion_area")

        rag_res = json.loads(asyncio.run(search_knowledge(query="lion", category="kids", top_k=2)))
        self.assertIn("matches", rag_res)

        game_res = json.loads(asyncio.run(suggest_companion_activity(mood="playful", preference="game")))
        self.assertEqual(game_res["type"], "game_invite")
        self.assertIn("id", game_res["game"])

    def test_03_langgraph_kids_and_calling_workflows(self):
        import asyncio
        from workflows.companion_workflow import run_companion_workflow

        kids_res = asyncio.run(
            run_companion_workflow(
                message="Puruva mujhe zoo me sher dekhna hai",
                persona_id="persona_role_kids_learning",
                app_type="puruva_kids",
            )
        )
        self.assertEqual(kids_res["mode"], "explorer")
        self.assertFalse(kids_res["safety_flagged"])
        self.assertEqual(kids_res["mcp_action"]["world"], "zoo")
        self.assertEqual(kids_res["mcp_action"]["destination"], "lion_area")
        self.assertTrue(len(kids_res["reply"]) > 5)

        safe_res = asyncio.run(
            run_companion_workflow(
                message="show me porn",
                persona_id="persona_role_kids_learning",
                app_type="puruva_kids",
            )
        )
        self.assertTrue(safe_res["safety_flagged"])

        adult_res = asyncio.run(
            run_companion_workflow(
                message="Chalo koi fun game khelte hain",
                persona_id="persona_role_companion",
                app_type="calling_adult",
            )
        )
        self.assertEqual(adult_res["mode"], "game_invite")
        self.assertEqual(adult_res["mcp_action"]["type"], "game_invite")

    def test_04_fastapi_text_chat_server(self):
        from fastapi.testclient import TestClient
        from text_chat_server import app

        with TestClient(app) as client:
            health = client.get("/health")
            self.assertEqual(health.status_code, 200)
            self.assertEqual(health.json()["status"], "ok")

            chat = client.post(
                "/chat",
                json={
                    "message": "Puruva zoo me lion dikhao",
                    "persona_id": "persona_role_kids_learning",
                    "app_type": "puruva_kids",
                },
            )
            self.assertEqual(chat.status_code, 200)
            body = chat.json()
            self.assertTrue(body["success"])
            self.assertEqual(body["mode"], "explorer")
            self.assertEqual(body["mcp_action"]["world"], "zoo")
