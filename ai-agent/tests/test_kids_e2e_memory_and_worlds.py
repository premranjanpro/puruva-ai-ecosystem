"""
tests/test_kids_e2e_memory_and_worlds.py - Verification for:
  - Dual-Tier Kids Memory (Short-Term + Long-Term)
  - Park / City / Hill Station Godot worlds & Mystery/Puzzle Box progression
"""

import asyncio
import os
import sys
import unittest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))


class TestKidsE2EMemoryAndWorlds(unittest.TestCase):
    def test_01_kids_short_and_long_term_memory(self):
        from orchestrator.kids_memory_service import KidsMemoryService

        KidsMemoryService.update_short_term(
            user_id="kid_test_01",
            world="park",
            last_object="duck_pond",
            last_topic="nature",
        )
        ctx = asyncio.run(
            KidsMemoryService.build_memory_context(
                user_id="kid_test_01",
                base_memory_summary="Loves animals and parks",
            )
        )
        self.assertIn("Short-Term Session", ctx)
        self.assertIn("world=park", ctx)
        self.assertIn("duck_pond", ctx)
        self.assertIn("Loves animals and parks", ctx)

    def test_02_workflow_routes_park_city_hill_station(self):
        from workflows.companion_workflow import run_companion_workflow

        for prompt, expected_world in [
            ("Puruva mujhe park jana hai", "park"),
            ("Puruva city tour dikhao", "city"),
            ("Puruva hill station chalte hain", "hill_station"),
        ]:
            res = asyncio.run(
                run_companion_workflow(
                    message=prompt,
                    persona_id="persona_role_kids_learning",
                    user_id="kid_test_02",
                    app_type="puruva_kids",
                )
            )
            self.assertEqual(res["mode"], "explorer")
            self.assertEqual(res["mcp_action"]["world"], expected_world)

    def test_03_godot_new_worlds_and_progression(self):
        root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
        for rel in [
            "godot/engine/puzzle/level_progression_manager.gd",
            "godot/engine/adventure/park_adventure.gd",
            "godot/engine/adventure/city_adventure.gd",
            "godot/engine/adventure/hill_station_adventure.gd",
        ]:
            self.assertTrue(os.path.exists(os.path.join(root, rel)), f"Missing {rel}")

        with open(os.path.join(root, "godot/engine/core/adventure_registry.gd"), "r", encoding="utf-8") as f:
            reg = f.read()
        for key in ["park_adventure", "city_adventure", "hill_station_adventure"]:
            self.assertIn(f'"{key}"', reg)
