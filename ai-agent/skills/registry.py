"""
skills/registry.py — Central skill registry and router.

Maps intents → Skills, and Skills → the minimal tool set needed.
This lets us feed only relevant tools to the LLM, avoiding token bloat
and hallucination.
"""

from __future__ import annotations

import logging
from typing import Dict, List, Optional, TYPE_CHECKING

from skills.base_skill import BaseSkill

if TYPE_CHECKING:
    pass

logger = logging.getLogger("skills.registry")

# ── Lazy imports to avoid circular dependency at module load time ──────────────

def _build_registry() -> Dict[str, BaseSkill]:
    from skills.math.math_skill import MathSkill
    from skills.hindi.hindi_skill import HindiSkill
    from skills.english.english_skill import EnglishSkill
    from skills.quiz.quiz_skill import QuizSkill
    from skills.drawing.drawing_skill import DrawingSkill
    from skills.puzzle.puzzle_skill import PuzzleSkill
    from skills.memory.memory_skill import MemorySkill
    from skills.video.video_skill import VideoSkill
    from skills.song.song_skill import SongSkill
    from skills.story.story_skill import StorySkill
    from skills.science.science_skill import ScienceSkill
    from skills.geography.geography_skill import GeographySkill
    from skills.education.education_skill import EducationSkill
    from skills.habit.habit_skill import HabitSkill
    from skills.jungle.jungle_skill import JungleSkill

    return {
        # ── Godot World Skills ─────────────────────────────────────────────
        "jungle":           JungleSkill(),

        # ── Learning Skills ────────────────────────────────────────────────
        "math":             MathSkill(),
        "hindi":            HindiSkill(),
        "english":          EnglishSkill(),
        "science":          ScienceSkill(),
        "geography":        GeographySkill(),

        # ── Activity Skills ────────────────────────────────────────────────
        "quiz":             QuizSkill(),
        "puzzle":           PuzzleSkill(),
        "drawing":          DrawingSkill(),
        "memory":           MemorySkill(),
        "video":            VideoSkill(),
        "song":             SongSkill(),
        "story":            StorySkill(),
        "habit":            HabitSkill(),

        # ── Fallback ───────────────────────────────────────────────────────
        "education":        EducationSkill(),
    }


# ── Per-skill tool allowlist (feeds only needed tools to LLM) ─────────────────
# Keys match skill ids above. Values are method names on the tool_context mixin.
SKILL_TOOL_MAP: Dict[str, List[str]] = {
    "math": [
        "teach_maths_tables",
        "teach_counting_1_to_100",
        "teach_clock_time",
        "start_clock_puzzle",
        "start_game",
        "award_stars_and_celebrate",
        "set_character_emotion",
    ],
    "hindi": [
        "teach_hindi_varnamala",
        "teach_hindi_reading",
        "teach_weekdays",
        "teach_months",
        "award_stars_and_celebrate",
        "set_character_emotion",
    ],
    "english": [
        "show_alphabet_flashcard",
        "teach_english_phonics",
        "teach_syllables_and_phonics",
        "teach_weekdays",
        "teach_months",
        "award_stars_and_celebrate",
        "set_character_emotion",
    ],
    "science": [
        "answer_kids_curiosity",
        "award_stars_and_celebrate",
        "set_character_emotion",
    ],
    "geography": [
        "explore_india_place",
        "award_stars_and_celebrate",
        "set_character_emotion",
    ],
    "quiz": [
        "start_visual_image_quiz",
        "evaluate_visual_quiz_answer",
        "read_quiz_options_aloud",
        "award_stars_and_celebrate",
        "set_character_emotion",
        "ask_topic_preference",
    ],
    "puzzle": [
        "start_jigsaw_puzzle",
        "start_clock_puzzle",
        "ask_kids_riddle",
        "solve_kids_riddle",
        "play_tic_tac_toe",
        "award_stars_and_celebrate",
        "set_character_emotion",
    ],
    "drawing": [
        "open_painting_canvas",
        "analyze_child_drawing",
        "award_stars_and_celebrate",
        "set_character_emotion",
    ],
    "memory": [
        "play_memory_game",
        "start_photo_memory_game",
        "award_stars_and_celebrate",
        "set_character_emotion",
    ],
    "video": [
        "play_kids_video",
        "play_educational_video",
        "award_stars_and_celebrate",
        "set_character_emotion",
    ],
    "song": [
        "play_musical_instrument",
        "recite_rhyme",
        "award_stars_and_celebrate",
        "set_character_emotion",
    ],
    "story": [
        "narrate_story",
        "award_stars_and_celebrate",
        "set_character_emotion",
    ],
    "habit": [
        "teach_good_and_bad_habit",
        "teach_good_habit",
        "award_stars_and_celebrate",
        "set_character_emotion",
    ],
    "jungle": [
        # Godot world skill — minimal tools (Godot handles rendering)
        "award_stars_and_celebrate",
        "set_character_emotion",
        "start_visual_image_quiz",
        "evaluate_visual_quiz_answer",
        "ask_kids_riddle",
    ],
    "education": [
        # General fallback — expose a broader set
        "teach_maths_tables",
        "teach_weekdays",
        "teach_months",
        "teach_clock_time",
        "start_clock_puzzle",
        "start_visual_image_quiz",
        "show_alphabet_flashcard",
        "play_kids_video",
        "narrate_story",
        "ask_kids_riddle",
        "answer_kids_curiosity",
        "award_stars_and_celebrate",
        "set_character_emotion",
        "ask_topic_preference",
    ],
}


class SkillRouter:
    """Routes intent → BaseSkill and provides tool lists per skill."""

    def __init__(self) -> None:
        self._registry: Optional[Dict[str, BaseSkill]] = None

    @property
    def registry(self) -> Dict[str, BaseSkill]:
        if self._registry is None:
            self._registry = _build_registry()
            logger.info(f"[SkillRegistry] Loaded {len(self._registry)} skills.")
        return self._registry

    def route(self, intent: str, context: dict) -> BaseSkill:
        """
        Returns the best BaseSkill instance for the given intent.

        Priority:
          1. Exact id match
          2. can_handle() scan
          3. 'education' fallback
        """
        # Direct id lookup
        skill = self.registry.get(intent)
        if skill:
            return skill

        # can_handle() scan (allows aliases)
        for s in self.registry.values():
            if s.can_handle(intent, context):
                return s

        # Godot-active context: prefer jungle skill while in Godot
        if context.get("is_godot_active") and context.get("current_world"):
            world = context["current_world"]
            if "jungle" in world:
                return self.registry["jungle"]

        logger.debug(f"[SkillRouter] No match for intent='{intent}', using 'education'")
        return self.registry["education"]

    def get_tools_for_skill(self, skill_id: str) -> List[str]:
        """Returns the allowed tool list for a given skill id."""
        return SKILL_TOOL_MAP.get(skill_id, SKILL_TOOL_MAP["education"])

    def get_skill(self, skill_id: str) -> Optional[BaseSkill]:
        return self.registry.get(skill_id)

    async def handle_godot_event(
        self, event: Dict[str, Any], context: dict, tool_context=None
    ) -> Optional[SkillResponse]:
        """Routes a Godot game event to the active/appropriate adventure skill."""
        active_skill_id = (
            context.get("active_skill")
            or context.get("current_world")
            or ("jungle" if "jungle" in str(event.get("world", "")) else "jungle")
        )
        skill = self.get_skill(active_skill_id) or self.route(active_skill_id, context)
        return await skill.handle_godot_event(event, context, tool_context)

    def all_skills(self) -> List[BaseSkill]:
        return list(self.registry.values())
