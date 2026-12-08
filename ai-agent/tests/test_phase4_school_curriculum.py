"""
tests/test_phase4_school_curriculum.py - Verification for Phase 4:
  - Age-graded study material loader (3-5, 6-8, 9-12)
  - FastAPI /curriculum endpoint
  - Godot Puruva School script & registry entry
"""

import os
import sys
import unittest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))


class TestPhase4SchoolCurriculum(unittest.TestCase):
    def test_01_age_graded_curriculum_loader(self):
        from rag.curriculum_loader import CurriculumLoader

        loader = CurriculumLoader()
        all_lessons = loader.load_all_lessons()
        self.assertGreater(len(all_lessons), 50)

        early = loader.get_lessons(age_band="3-5", subject="english", limit=10)
        self.assertGreater(len(early), 0)
        self.assertTrue(all(x["age_band"] == "3-5" and x["subject"] == "english" for x in early))

        hindi = loader.get_lessons(age_band="6-8", subject="hindi", limit=10)
        self.assertGreater(len(hindi), 0)

    def test_02_curriculum_http_endpoint(self):
        from fastapi.testclient import TestClient
        from text_chat_server import app

        with TestClient(app) as client:
            res = client.get("/curriculum?age_band=3-5&subject=math&limit=5")
            self.assertEqual(res.status_code, 200)
            body = res.json()
            self.assertTrue(body["success"])
            self.assertGreater(body["count"], 0)

    def test_03_godot_school_registered(self):
        repo_root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
        school_gd = os.path.join(repo_root, "godot", "engine", "adventure", "school_adventure.gd")
        registry_gd = os.path.join(repo_root, "godot", "engine", "core", "adventure_registry.gd")

        self.assertTrue(os.path.exists(school_gd))
        with open(registry_gd, "r", encoding="utf-8") as f:
            reg_text = f.read()
        self.assertIn('"puruva_school"', reg_text)
        self.assertIn("SchoolAdventure.tscn", reg_text)
