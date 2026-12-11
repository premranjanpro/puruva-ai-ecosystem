"""
learning/answer_evaluator.py - Deterministic educational answer evaluator.
Priority:
1. Exact normalized match against correct_answer
2. Exact normalized match against Admin-defined accepted_answers (synonyms / Hindi-English)
3. Whole-word token match (prevents loose substring false positives like 'cat' in 'catch')
"""

import re
from dataclasses import dataclass
from typing import Iterable, Optional


def _normalize(text: str) -> str:
    cleaned = re.sub(r"[^\w\s\u0900-\u097F]", " ", (text or "").lower())
    return re.sub(r"\s+", " ", cleaned).strip()


@dataclass
class EvaluationResult:
    is_correct: bool
    confidence: float
    matched_via: str


def evaluate_answer(
    child_answer: str,
    correct_answer: str,
    accepted_answers: Optional[Iterable[str]] = None,
) -> EvaluationResult:
    norm_child = _normalize(child_answer)
    if not norm_child:
        return EvaluationResult(False, 0.0, "empty")

    norm_correct = _normalize(correct_answer)
    if norm_child == norm_correct:
        return EvaluationResult(True, 1.0, "exact")

    synonyms = [_normalize(a) for a in (accepted_answers or []) if _normalize(a)]
    if norm_child in synonyms:
        return EvaluationResult(True, 0.98, "synonym")

    child_tokens = set(norm_child.split())
    for candidate in [norm_correct, *synonyms]:
        if candidate and candidate in child_tokens:
            return EvaluationResult(True, 0.9, "whole_word")

    return EvaluationResult(False, 0.1, "mismatch")
