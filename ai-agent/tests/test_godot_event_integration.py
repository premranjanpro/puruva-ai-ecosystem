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

    async def test_07_godot_datachannel_ack_dedup_and_reconnect_flush(self):
        import json
        from events.data_channel import GodotDataChannelBridge

        class _FakeParticipant:
            def __init__(self):
                self.sent = []

            async def publish_data(self, data: bytes, reliable: bool = True):
                self.sent.append(json.loads(data.decode("utf-8")))

        class _FakeRoom:
            def __init__(self, connected=True):
                self.local_participant = _FakeParticipant() if connected else None

        bridge = GodotDataChannelBridge()
        # 1. Queue command while disconnected, then flush on reconnect
        cid = await bridge.send_godot_command(None, {"type": "highlight_object", "object_id": "footprints"})
        self.assertIn(cid, bridge._pending_commands)
        room = _FakeRoom(connected=True)
        flushed = await bridge.flush_pending(room)
        self.assertEqual(flushed, 1)
        self.assertEqual(room.local_participant.sent[0]["correlation_id"], cid)

        # 2. action_ack clears pending command
        await bridge.handle_incoming_packet(room, {"type": "action_ack", "correlation_id": cid, "status": "ok"})
        self.assertNotIn(cid, bridge._pending_commands)

        # 3. Inbound godot_event sends event_ack and deduplicates replay
        handled_events = []

        async def _on_evt(evt):
            handled_events.append(evt)

        pkt = {"type": "godot_event", "event_id": "evt-99", "event": "child_stuck", "world": "jungle_mystery"}
        await bridge.handle_incoming_packet(room, pkt, on_godot_event=_on_evt)
        await bridge.handle_incoming_packet(room, pkt, on_godot_event=_on_evt)
        self.assertEqual(len(handled_events), 1)
        acks = [m for m in room.local_participant.sent if m.get("type") == "event_ack"]
        self.assertEqual(len(acks), 2)
        self.assertEqual(acks[0]["status"], "ok")
        self.assertEqual(acks[1]["status"], "duplicate_ok")


if __name__ == "__main__":
    unittest.main()
