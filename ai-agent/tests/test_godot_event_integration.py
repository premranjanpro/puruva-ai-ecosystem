"""
tests/test_godot_event_integration.py - Integration tests for Godot ↔ Agent event pipeline.

Tests:
1. JungleSkill instantiation and adventure definition loading.
2. Handling 'object_interacted' events (e.g. footprints, baby_elephant).
3. Handling 'child_stuck' with progressive hint levels.
4. Handling 'puzzle_completed' and stars reward action.
5. Handling 'npc_approached' with character dialogue.
6. SkillRouter integration for Godot events.
"""

import os
import sys
import unittest

# Add ai-agent to sys.path
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))

from skills.jungle.jungle_skill import JungleSkill, get_adventure_def
from skills.registry import SkillRouter


class TestGodotEventIntegration(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.jungle_skill = JungleSkill()
        self.context = {
            "child_name": "Aarav",
            "child_age": 7,
            "active_skill": "jungle",
            "current_world": "jungle",
            "current_puzzle": "footprint_match",
            "hint_level": 1,
            "completed_objectives": [],
            "inventory": [],
        }
        self.router = SkillRouter()

    def test_01_adventure_definition_loaded(self):
        adv = get_adventure_def()
        self.assertTrue(isinstance(adv, dict))
        if adv:
            self.assertEqual(adv.get("id"), "jungle_mystery_01")
            self.assertIn("puzzles", adv)
            self.assertIn("footprint_match", adv["puzzles"])

    async def test_02_object_interacted_footprints(self):
        event = {
            "event": "object_interacted",
            "object_id": "footprints",
            "world": "jungle",
            "scene": "jungle_entrance"
        }
        resp = await self.jungle_skill.handle_godot_event(event, self.context)
        self.assertIsNotNone(resp)
        self.assertTrue(len(resp.speech) > 0)
        self.assertIsNotNone(resp.action)
        self.assertEqual(resp.action.get("type"), "puruva_sequence")
        actions = resp.action.get("actions", [])
        point_actions = [a for a in actions if a.get("animation") == "puruva_point"]
        self.assertTrue(len(point_actions) > 0)
        self.assertEqual(point_actions[0].get("target"), "footprints")

    async def test_03_child_stuck_progressive_hints(self):
        event_stuck = {
            "event": "child_stuck",
            "puzzle_id": "footprint_match",
            "time_stuck_sec": 45.0
        }
        # First hint
        self.context["hint_level"] = 1
        resp1 = await self.jungle_skill.handle_godot_event(event_stuck, self.context)
        self.assertIsNotNone(resp1)
        self.assertTrue(len(resp1.speech) > 0)
        self.assertIn("hint", str(resp1.action))

        # Second hint (more specific)
        self.context["hint_level"] = 2
        resp2 = await self.jungle_skill.handle_godot_event(event_stuck, self.context)
        self.assertIsNotNone(resp2)
        self.assertTrue(len(resp2.speech) > 0)

    async def test_04_puzzle_completed_celebration(self):
        event = {
            "event": "puzzle_completed",
            "puzzle_id": "footprint_match",
            "reward_stars": 10
        }
        resp = await self.jungle_skill.handle_godot_event(event, self.context)
        self.assertIsNotNone(resp)
        self.assertEqual(resp.action.get("type"), "puruva_sequence")
        actions = resp.action.get("actions", [])
        celebrate_actions = [a for a in actions if a.get("animation") == "puruva_celebrate"]
        self.assertTrue(len(celebrate_actions) > 0)
        self.assertEqual(resp.reward.get("stars"), 10)

    async def test_05_npc_approached_interaction(self):
        event = {
            "event": "npc_approached",
            "npc_id": "monkey_npc",
            "scene": "river_area"
        }
        resp = await self.jungle_skill.handle_godot_event(event, self.context)
        self.assertIsNotNone(resp)
        self.assertTrue(len(resp.speech) > 0)
        self.assertEqual(resp.action.get("npc_id"), "monkey_npc")

    async def test_06_skill_router_dispatches_godot_event(self):
        event = {
            "event": "object_interacted",
            "object_id": "footprints",
            "world": "jungle"
        }
        resp = await self.router.handle_godot_event(event, self.context)
        self.assertIsNotNone(resp)
        self.assertTrue(len(resp.speech) > 0)


if __name__ == "__main__":
    unittest.main()
