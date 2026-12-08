"""
context_manager.py — PuruvaContext: live session state for the Skill system.

Stores active world, current object focus, puzzle state, inventory,
recent exchanges, and the Godot world snapshot. Updated by both
incoming child speech and incoming Godot events.
"""

from __future__ import annotations

import logging
import time
from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional

logger = logging.getLogger("agent.context_manager")

# Maximum recent exchanges to keep in context (each = {role, text})
MAX_RECENT_EXCHANGES = 6


@dataclass
class PuruvaContext:
    """
    Single source of truth for what Puruva currently knows about
    the child's session. Passed to every Skill and Tool call.
    """

    # ── Active Skill / World ──────────────────────────────────────────────────
    active_skill: str = ""              # e.g. "jungle", "math", "quiz"
    previous_skill: str = ""
    skill_start_time: float = field(default_factory=time.time)

    # ── Godot World State ────────────────────────────────────────────────────
    current_world: str = ""             # e.g. "jungle_mystery"
    current_scene: str = ""            # e.g. "river_area"
    is_godot_active: bool = False

    # ── Focus / Interaction ───────────────────────────────────────────────────
    current_object: str = ""           # Last interacted object id
    current_character: str = ""        # NPC the child is near
    current_puzzle: str = ""           # Active puzzle id
    current_objective: str = ""        # Current objective text
    hint_level: int = 0               # How many hints given for current puzzle
    hint_last_given: float = 0.0

    # ── Inventory ────────────────────────────────────────────────────────────
    inventory: List[str] = field(default_factory=list)
    completed_objectives: List[str] = field(default_factory=list)

    # ── Child Profile (loaded from session_data) ──────────────────────────────
    child_name: str = ""
    child_age: int = 7
    language: str = "hi-en"           # Hinglish default
    curriculum_tier: str = "primary"  # nursery | primary | advanced

    # ── Conversation ─────────────────────────────────────────────────────────
    recent_exchanges: List[Dict[str, str]] = field(default_factory=list)

    # ── Adventure Progress ────────────────────────────────────────────────────
    adventure_progress: Dict[str, Any] = field(default_factory=dict)
    # e.g. { "jungle_mystery_01": { "started": True, "completed": False, ... } }

    # ── Raw Godot World Snapshot ──────────────────────────────────────────────
    godot_world_state: Dict[str, Any] = field(default_factory=dict)
    # Updated every time Godot sends a world_state_update event

    # ── Streak / Rotation ─────────────────────────────────────────────────────
    streak_count: int = 0             # Correct answers / completions in a row
    topic_switch_pending: bool = False


class ContextManager:
    """
    Updates and queries a PuruvaContext from both Godot events and
    child speech events.
    """

    # ─────────────────────────────────────────────────────────────────────────
    # Godot Event Handlers
    # ─────────────────────────────────────────────────────────────────────────

    def update_from_godot_event(self, event: Dict[str, Any], ctx: PuruvaContext) -> None:
        """Mutates ctx in-place based on incoming Godot event."""
        evt = event.get("event", "")
        world = event.get("world", ctx.current_world)

        if evt == "world_loaded":
            ctx.current_world = event.get("world_id", "")
            ctx.current_scene = event.get("scene", "")
            ctx.is_godot_active = True
            ctx.hint_level = 0
            logger.info(f"[Context] World loaded: {ctx.current_world}/{ctx.current_scene}")

        elif evt == "player_entered_area":
            ctx.current_scene = event.get("area_id", ctx.current_scene)
            logger.debug(f"[Context] Player entered area: {ctx.current_scene}")

        elif evt == "object_interacted":
            ctx.current_object = event.get("object_id", "")
            logger.debug(f"[Context] Object interacted: {ctx.current_object}")

        elif evt == "npc_approached":
            ctx.current_character = event.get("npc_id", "")
            logger.debug(f"[Context] NPC approached: {ctx.current_character}")

        elif evt == "puzzle_started":
            ctx.current_puzzle = event.get("puzzle_id", "")
            ctx.hint_level = 0
            logger.info(f"[Context] Puzzle started: {ctx.current_puzzle}")

        elif evt == "puzzle_completed":
            obj_id = event.get("puzzle_id", ctx.current_puzzle)
            if obj_id not in ctx.completed_objectives:
                ctx.completed_objectives.append(obj_id)
            ctx.streak_count += 1
            ctx.current_puzzle = ""
            ctx.hint_level = 0
            logger.info(f"[Context] Puzzle completed: {obj_id}")

        elif evt == "puzzle_failed":
            ctx.hint_level = min(ctx.hint_level + 1, 3)

        elif evt == "item_collected":
            item = event.get("item_id", "")
            if item and item not in ctx.inventory:
                ctx.inventory.append(item)
            logger.debug(f"[Context] Item collected: {item} | Inventory: {ctx.inventory}")

        elif evt == "child_stuck":
            ctx.hint_level = min(ctx.hint_level + 1, 3)
            ctx.hint_last_given = 0.0  # Force new hint
            logger.info(f"[Context] Child stuck. Hint level now: {ctx.hint_level}")

        elif evt == "world_state_update":
            ctx.godot_world_state = event.get("state", {})
            # Sync nearby objects to current_object if available
            nearby = ctx.godot_world_state.get("nearby_objects", [])
            if nearby:
                ctx.current_object = nearby[0]

        elif evt == "adventure_completed":
            adv_id = event.get("adventure_id", ctx.current_world)
            prog = ctx.adventure_progress.setdefault(adv_id, {})
            prog["completed"] = True
            prog["completed_time"] = time.time()
            ctx.is_godot_active = False
            logger.info(f"[Context] Adventure completed: {adv_id}")

        elif evt == "godot_closed":
            ctx.is_godot_active = False
            ctx.current_world = ""
            ctx.current_scene = ""

    # ─────────────────────────────────────────────────────────────────────────
    # Conversation Tracking
    # ─────────────────────────────────────────────────────────────────────────

    def add_exchange(self, ctx: PuruvaContext, role: str, text: str) -> None:
        """Records a conversation turn (child or puruva)."""
        ctx.recent_exchanges.append({"role": role, "text": text, "time": time.time()})
        if len(ctx.recent_exchanges) > MAX_RECENT_EXCHANGES:
            ctx.recent_exchanges = ctx.recent_exchanges[-MAX_RECENT_EXCHANGES:]

    def set_active_skill(self, ctx: PuruvaContext, skill_id: str) -> None:
        """Transitions the context to a new active skill."""
        if ctx.active_skill != skill_id:
            ctx.previous_skill = ctx.active_skill
            ctx.active_skill = skill_id
            ctx.skill_start_time = time.time()
            ctx.hint_level = 0
            logger.info(f"[Context] Skill transition: '{ctx.previous_skill}' → '{skill_id}'")

    # ─────────────────────────────────────────────────────────────────────────
    # LLM Context Builder (compact, token-efficient)
    # ─────────────────────────────────────────────────────────────────────────

    def build_llm_context(self, ctx: PuruvaContext) -> str:
        """
        Returns a compact, token-efficient context string for LLM system prompts.
        Never dumps the full state — only what the LLM needs to stay coherent.
        """
        parts = []
        if ctx.active_skill:
            parts.append(f"Skill:{ctx.active_skill}")
        if ctx.current_world:
            parts.append(f"World:{ctx.current_world}/{ctx.current_scene}")
        if ctx.current_object:
            parts.append(f"Focus:{ctx.current_object}")
        if ctx.current_puzzle:
            parts.append(f"Puzzle:{ctx.current_puzzle}(hint#{ctx.hint_level})")
        if ctx.inventory:
            parts.append(f"Inv:[{','.join(ctx.inventory)}]")
        if ctx.completed_objectives:
            parts.append(f"Done:[{','.join(ctx.completed_objectives[-3:])}]")
        if ctx.current_objective:
            parts.append(f"Obj:{ctx.current_objective}")
        if ctx.child_name:
            parts.append(f"Child:{ctx.child_name}(age{ctx.child_age})")

        return " | ".join(parts) if parts else "No active context."

    # ─────────────────────────────────────────────────────────────────────────
    # Adventure Progress
    # ─────────────────────────────────────────────────────────────────────────

    def start_adventure(self, ctx: PuruvaContext, adventure_id: str) -> None:
        prog = ctx.adventure_progress.setdefault(adventure_id, {})
        if not prog.get("started"):
            prog["started"] = True
            prog["started_time"] = time.time()
            prog["completed"] = False
            prog["objectives_done"] = []
            prog["stars_earned"] = 0
        ctx.current_world = adventure_id
        ctx.is_godot_active = True

    def save_to_session_data(self, ctx: PuruvaContext, session_data: dict) -> None:
        """Persists context-managed state into the existing session_data dict."""
        session_data["puruva_context"] = {
            "active_skill": ctx.active_skill,
            "current_world": ctx.current_world,
            "current_scene": ctx.current_scene,
            "current_object": ctx.current_object,
            "current_puzzle": ctx.current_puzzle,
            "inventory": ctx.inventory,
            "completed_objectives": ctx.completed_objectives,
            "hint_level": ctx.hint_level,
        }
        session_data["adventure_progress"] = ctx.adventure_progress

    def load_from_session_data(self, ctx: PuruvaContext, session_data: dict) -> None:
        """Restores context from an existing session_data dict (on reconnect)."""
        saved = session_data.get("puruva_context", {})
        ctx.active_skill = saved.get("active_skill", "")
        ctx.current_world = saved.get("current_world", "")
        ctx.current_scene = saved.get("current_scene", "")
        ctx.current_object = saved.get("current_object", "")
        ctx.current_puzzle = saved.get("current_puzzle", "")
        ctx.inventory = saved.get("inventory", [])
        ctx.completed_objectives = saved.get("completed_objectives", [])
        ctx.hint_level = saved.get("hint_level", 0)
        ctx.adventure_progress = session_data.get("adventure_progress", {})
