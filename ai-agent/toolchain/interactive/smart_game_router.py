"""
smart_game_router.py - Smart per-game routing, anti-repeat selection, and
instant deterministic voice reactions for child game turns.
"""

import random
from typing import Dict, List, Optional

ALL_GAMES = [
    "memory_match",
    "trivia_rush",
    "speak_shine",
    "math_balloon",
    "animal_sound",
    "word_builder",
    "tic_tac_toe",
]

GAME_KEYWORDS: Dict[str, List[str]] = {
    "memory_match": ["memory", "card", "match", "flip", "yaad"],
    "trivia_rush": ["trivia", "quiz", "question", "sawal", "gk"],
    "speak_shine": ["speak", "pronounce", "bol", "repeat", "shine"],
    "math_balloon": ["math", "balloon", "number", "ginti", "add", "plus", "minus"],
    "animal_sound": ["animal", "sound", "janwar", "awaz", "lion", "elephant"],
    "word_builder": ["word", "spelling", "letter", "shabd"],
    "tic_tac_toe": ["tic", "tac", "toe", "zero", "kaata", "x and o"],
}

TURN_REACTIONS: Dict[str, List[str]] = {
    "win": [
        "Waah! Shabash, tum jeet gaye!",
        "Superb! You won the game!",
        "Kamaal kar diya! Star earned!",
    ],
    "match": [
        "Bilkul sahi match! Bahut badhiya!",
        "Awesome match! Keep going!",
    ],
    "miss": [
        "Koi baat nahi, agla try karo!",
        "Almost there! Try another one!",
    ],
    "move": [
        "Achhi chaal! Ab meri baari!",
        "Nice move! My turn now!",
    ],
}


def resolve_game_id(user_utterance: str, recent_games: Optional[List[str]] = None) -> str:
    """
    Routes a child's game request to the right game_id without defaulting to tic_tac_toe.
    If no specific game is named, picks a fresh game not in recent_games.
    """
    text = (user_utterance or "").lower().strip()
    for game_id, keywords in GAME_KEYWORDS.items():
        if any(kw in text for kw in keywords):
            return game_id

    recent = set(recent_games or [])
    candidates = [g for g in ALL_GAMES if g not in recent and g != "tic_tac_toe"]
    if not candidates:
        candidates = [g for g in ALL_GAMES if g != "tic_tac_toe"]
    return random.choice(candidates)


def get_instant_turn_reaction(event_type: str) -> str:
    """Returns an immediate, low-latency voice reaction for a child's game move."""
    bucket = TURN_REACTIONS.get(event_type, TURN_REACTIONS["move"])
    return random.choice(bucket)
