import sys
from pathlib import Path

AI_AGENT_DIR = Path(__file__).resolve().parents[1]
if str(AI_AGENT_DIR) not in sys.path:
    sys.path.insert(0, str(AI_AGENT_DIR))

from toolchain.interactive.smart_game_router import (
    resolve_game_id,
    get_instant_turn_reaction,
)


def test_resolve_game_id_avoids_tic_tac_toe_by_default():
    for _ in range(10):
        g = resolve_game_id("koi game khelte hain", recent_games=[])
        assert g != "tic_tac_toe"


def test_resolve_game_id_explicit_requests():
    assert resolve_game_id("let's play memory match") == "memory_match"
    assert resolve_game_id("math balloon game") == "math_balloon"
    assert resolve_game_id("tic tac toe") == "tic_tac_toe"


def test_instant_turn_reactions_non_empty():
    for ev in ("win", "match", "miss", "move"):
        assert len(get_instant_turn_reaction(ev)) > 0
