"""
orchestrator/activity_handlers.py - Decoupled ActivityHandler strategy for all 11 study material types:
  Interactive: quiz, puzzle, swap, yes_no, good_bad_habit, simple_question
  Creative/Media: story, video, drawing, music, rhymes
"""

from typing import Dict, List, Optional, Tuple
from learning.answer_evaluator import evaluate_answer


INTERACTIVE_TYPES = {"quiz", "puzzle", "swap", "yes_no", "good_bad_habit", "simple_question"}
MEDIA_TYPES = {"story", "video", "drawing", "music", "rhymes"}

_MEDIA_UI_ACTIONS: Dict[str, str] = {
    "story": "story_card",
    "video": "play_video",
    "drawing": "open_drawing_canvas",
    "music": "play_music",
    "rhymes": "play_rhyme",
}


class ActivityHandlerRegistry:
    """Stateless, extensible handler for presenting and evaluating any activity_type."""

    @staticmethod
    def is_media_activity(activity_type: str) -> bool:
        return activity_type in MEDIA_TYPES

    @staticmethod
    def ui_action_for(activity_type: str, default: Optional[str] = None) -> Optional[str]:
        return _MEDIA_UI_ACTIONS.get(activity_type, default)

    @staticmethod
    def evaluate(activity_type: str, user_input: str, expected_keywords: List[str]) -> Tuple[bool, str]:
        """Returns (is_correct, feedback_mode) using whole-word deterministic grading."""
        low = (user_input or "").lower().strip()
        if not low:
            return False, "empty"

        if activity_type in MEDIA_TYPES:
            # Media/creative activities advance on any positive acknowledgment or completion
            return True, "media_complete"

        if activity_type == "yes_no":
            yes_words = {"yes", "haan", "ha", "ji", "true", "sahi"}
            no_words = {"no", "nahi", "na", "false", "galat"}
            expected_low = {k.lower() for k in expected_keywords}
            tokens = set(low.replace("!", " ").replace(".", " ").split())
            if expected_low & yes_words and (tokens & yes_words):
                return True, "yes_no_match"
            if expected_low & no_words and (tokens & no_words):
                return True, "yes_no_match"

        if expected_keywords:
            ev = evaluate_answer(low, expected_keywords[0], accepted_answers=expected_keywords[1:])
            if ev.is_correct:
                return True, f"evaluator_{ev.matched_via}"
            # Also support multi-word expected phrases (e.g. 'a for apple')
            if any(len(kw.split()) > 1 and kw.lower() in low for kw in expected_keywords):
                return True, "phrase_match"

        return False, "mismatch"
