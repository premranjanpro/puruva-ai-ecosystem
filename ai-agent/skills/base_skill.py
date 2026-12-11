"""
base_skill.py — Abstract base for all Puruva skills.

Every skill (Math, Hindi, Jungle, Zoo, etc.) extends BaseSkill.
Skills WRAP existing kids_games_tools.py tool methods — they never
duplicate game logic.
"""

from __future__ import annotations

import logging
from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional, TYPE_CHECKING

if TYPE_CHECKING:
    from agent.context_manager import PuruvaContext

logger = logging.getLogger("skills.base")


@dataclass
class SkillDefinition:
    """Static metadata about a skill — set once per class."""
    id: str
    name: str
    description: str
    intent_keywords: List[str]
    supported_actions: List[str]
    required_tools: List[str]
    age_range: tuple = (4, 12)
    requires_godot: bool = False
    world_id: Optional[str] = None     # Godot world to launch (if requires_godot)
    language: str = "hi-en"           # Default language


@dataclass
class SkillResponse:
    """
    Returned by every skill method.

    speech:     What Puruva says (TTS)
    action:     Optional Godot action dict or Flutter action dict
    emotion:    Puruva's face expression
    reward:     Stars/badge to award
    next_hint:  Pre-loaded hint string for watchdog
    sheet:      Optional custom interactive sheet payload (overrides tool default)
    end_skill:  If True, deactivate this skill after this response
    """
    speech: str
    action: Optional[Dict[str, Any]] = None
    emotion: str = "happy"
    reward: Optional[Dict[str, Any]] = None
    next_hint: Optional[str] = None
    sheet: Optional[Dict[str, Any]] = None
    end_skill: bool = False

    # Action shorthand helpers
    @staticmethod
    def godot_action(action_type: str, **kwargs) -> Dict[str, Any]:
        return {"type": action_type, **kwargs}

    @staticmethod
    def launch_world(world_id: str, adventure_id: str) -> Dict[str, Any]:
        return {"type": "launch_godot_world", "world": world_id, "adventure_id": adventure_id}

    @staticmethod
    def highlight(object_id: str) -> Dict[str, Any]:
        return {"type": "highlight_object", "object_id": object_id}

    @staticmethod
    def show_hint_action(text: str, level: int = 1) -> Dict[str, Any]:
        return {"type": "show_hint", "text": text, "level": level}

    @staticmethod
    def unlock_area(area: str) -> Dict[str, Any]:
        return {"type": "unlock_area", "area": area}

    @staticmethod
    def puruva_action(anim: str, target: str = "", text: str = "") -> Dict[str, Any]:
        """Controls Puruva's 3D character in Godot."""
        return {"type": "puruva_action", "animation": anim, "target": target, "speech": text}

    @staticmethod
    def return_to_flutter() -> Dict[str, Any]:
        return {"type": "return_to_flutter"}


class BaseSkill(ABC):
    async def get_catalog_items(self, subject=None, tag=None, age=None, class_level=None):
        from learning.catalog_client import fetch_learning_items
        return await fetch_learning_items(subject=subject, tag=tag, age=age, class_level=class_level)
    """
    Abstract base class for all Puruva skills.

    Subclasses must define `definition` as a class attribute and
    implement `can_handle`, `start`, and `handle_input`.
    Optionally override `handle_godot_event` and `get_hint`.
    """

    definition: SkillDefinition  # Set by each concrete subclass

    # ─────────────────────────────────────────────────────────────────────────
    # Core interface — must implement
    # ─────────────────────────────────────────────────────────────────────────

    @abstractmethod
    def can_handle(self, intent: str, context: dict) -> bool:
        """Returns True if this skill should handle the given intent."""
        ...

    @abstractmethod
    async def start(self, context: dict, tool_context) -> SkillResponse:
        """
        Called when this skill first becomes active (new intent or explicit switch).
        Should emit the first interactive content to the child.
        """
        ...

    @abstractmethod
    async def handle_input(self, user_input: str, context: dict, tool_context) -> SkillResponse:
        """
        Called for every child utterance while this skill is active.
        Receives the raw text and current context.
        """
        ...

    # ─────────────────────────────────────────────────────────────────────────
    # Optional overrides
    # ─────────────────────────────────────────────────────────────────────────

    async def handle_godot_event(
        self, event: Dict[str, Any], context: dict, tool_context=None
    ) -> Optional[SkillResponse]:
        """
        Called when Godot sends an event while this skill is active.
        Override in all Godot-world skills.
        Default: ignores event.
        """
        return None

    async def get_hint(self, context: dict, hint_level: int = 1) -> str:
        """
        Returns a contextual hint string for the current puzzle/objective.
        Override in puzzle/adventure skills with JSON-driven hint banks.
        """
        generic_hints = [
            "Dhyan se dekho!",
            "Aas-paas explore karo, shayad koi clue mile!",
            "Puruva tip: patterns dhundho!",
        ]
        idx = min(hint_level - 1, len(generic_hints) - 1)
        return generic_hints[idx]

    async def on_deactivate(self, context: dict, tool_context) -> None:
        """Called when this skill is being replaced by another skill."""
        pass

    async def save_progress(self, child_id: str, context: dict) -> None:
        """Saves skill-specific progress. Default is no-op."""
        pass

    # ─────────────────────────────────────────────────────────────────────────
    # Shared Utilities
    # ─────────────────────────────────────────────────────────────────────────

    def _age_adjusted_speech(self, speech_map: Dict[str, str], context: dict) -> str:
        """Returns tier-appropriate speech from a {nursery, primary, advanced} map."""
        tier = context.get("curriculum_tier", "primary")
        return speech_map.get(tier, speech_map.get("primary", list(speech_map.values())[0]))

    def _extract_number(self, text: str, default: int = 2) -> int:
        """Extracts first number from text, returns default if none found."""
        import re
        nums = re.findall(r"\b(\d{1,3})\b", text)
        return int(nums[0]) if nums else default

    def __repr__(self) -> str:
        return f"<{self.__class__.__name__} id='{self.definition.id}'>"
