"""
learning/pronunciation_scorer.py - Separates spoken pronunciation & fluency
scoring from visual recognition mastery.
"""

from difflib import SequenceMatcher


def score_pronunciation(expected_word: str, spoken_transcript: str) -> dict:
    exp = (expected_word or "").strip().lower()
    spk = (spoken_transcript or "").strip().lower()
    if not exp or not spk:
        return {"score": 0.0, "passed": False, "feedback": "Ek baar phir se bolo!"}

    ratio = round(SequenceMatcher(None, exp, spk).ratio(), 2)
    passed = ratio >= 0.75
    feedback = (
        f"Bahut badhiya pronunciation! ({int(ratio * 100)}%)"
        if passed
        else f"Achha try! Dheere se bolo: {expected_word}"
    )
    return {"score": ratio, "passed": passed, "feedback": feedback}
