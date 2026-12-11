import sys
from pathlib import Path

AI_AGENT_DIR = Path(__file__).resolve().parents[1]
if str(AI_AGENT_DIR) not in sys.path:
    sys.path.insert(0, str(AI_AGENT_DIR))

from learning.answer_evaluator import evaluate_answer
from learning.godot_lesson_bridge import get_lesson_filter_for_world


def test_deterministic_answer_evaluator_accepts_synonyms():
    res = evaluate_answer("Gulab", "Rose", accepted_answers=["gulab", "गुलाब"])
    assert res.is_correct is True
    assert res.matched_via == "synonym"


def test_deterministic_answer_evaluator_blocks_substring_false_positive():
    res = evaluate_answer("catch", "cat")
    assert res.is_correct is False


def test_godot_world_to_lesson_mapping():
    assert get_lesson_filter_for_world("zoo") == ("science", "animals")
    assert get_lesson_filter_for_world("school") == ("math", "counting")
