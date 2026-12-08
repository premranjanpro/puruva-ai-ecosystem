"""
workflows/adventure_director.py - Runtime Three-Brain Adventure Director.

Coordinates:
  1. Companion Brain -> warmth, Hindi/Hinglish/English tone, memory
  2. Adventure Brain -> active adventure manifest, chapter objectives, NPC hints
  3. Learning Brain  -> adaptive hint escalation & age-band guidance
"""

from __future__ import annotations

import uuid
from typing import Any, Dict, Optional

from workflows.adventure_creator import load_adventure_manifest


class AdventureDirector:
    """Builds story-aware runtime context & validated Godot directives."""

    @staticmethod
    def build_story_context(adventure_id: str, chapter_id: Optional[str] = None) -> str:
        manifest = load_adventure_manifest(adventure_id)
        if manifest is None:
            return ""
        chapters = manifest.story.get("chapters", [])
        if not chapters:
            return ""

        active = chapters[0]
        if chapter_id:
            for ch in chapters:
                if ch.id == chapter_id:
                    active = ch
                    break

        hints_str = "; ".join(active.hints) if active.hints else "Explore nearby clues!"
        return (
            f"ACTIVE ADVENTURE: {manifest.title} ({manifest.adventure_id}, age {manifest.age_group})\n"
            f"CURRENT CHAPTER: {active.id} - {active.title}\n"
            f"OBJECTIVES: {', '.join(active.objectives)}\n"
            f"PROGRESSIVE HINTS: {hints_str}"
        )

    @staticmethod
    def react_to_godot_event(event: Dict[str, Any], correlation_id: Optional[str] = None) -> Dict[str, Any]:
        """Turn a deterministic Godot event into a story-aware AI reaction & validated command."""
        cid = correlation_id or uuid.uuid4().hex[:12]
        evt_name = str(event.get("event", "")).strip()
        world = str(event.get("world") or event.get("adventure_id") or "jungle_mystery").strip()
        obj_id = str(event.get("object_id") or event.get("puzzle_id") or "").strip()

        if evt_name == "child_stuck" or evt_name == "puzzle_failed":
            manifest = load_adventure_manifest(world)
            hint_text = "Chalo dhyan se aas-paas ke clues dekho, tum kar sakte ho!"
            if manifest and manifest.story.get("chapters"):
                ch0 = manifest.story["chapters"][0]
                if ch0.hints:
                    hint_text = ch0.hints[0]
            return {
                "speech": f"Koi baat nahi champ! Chhota sa hint: {hint_text}",
                "emotion": "curious",
                "mcp_action": {
                    "schema_version": "1.0",
                    "correlation_id": cid,
                    "type": "show_hint",
                    "text": hint_text,
                    "level": 1,
                },
            }

        if evt_name == "object_interacted":
            return {
                "speech": f"Wah champ! Tumne {obj_id or 'clue'} dhoondh liya! Chalo aage badhein!",
                "emotion": "excited",
                "mcp_action": {
                    "schema_version": "1.0",
                    "correlation_id": cid,
                    "type": "play_sound",
                    "sound": "res://assets/audio/sfx_star.wav",
                },
            }

        if evt_name == "chapter_started":
            title = str(event.get("title") or "New Chapter")
            return {
                "speech": f"Naya chapter shuru ho gaya: {title}! Ready ho?",
                "emotion": "excited",
                "mcp_action": None,
            }

        return {"speech": "", "emotion": "neutral", "mcp_action": None}
