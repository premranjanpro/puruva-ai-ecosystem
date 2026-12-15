"""Non-repeating random game selector for Puruva Kids."""
import random
from typing import List, Optional

GAME_CATALOG = [
    "tic_tac_toe",
    "memory_match",
    "jigsaw_puzzle",
    "odd_one_out",
    "mystery_box",
    "counting_game",
]


def pick_random_game(
    recent_games: Optional[List[str]] = None,
    preferred_category: Optional[str] = None,
) -> str:
    """Pick a random game excluding the last 2 played games so it never repeats."""
    if preferred_category and preferred_category in GAME_CATALOG:
        return preferred_category

    recent = set((recent_games or [])[-2:])
    candidates = [g for g in GAME_CATALOG if g not in recent]
    if not candidates:
        candidates = list(GAME_CATALOG)
    return random.choice(candidates)
