"""
toolchain/interactive/coop_room_manager.py - 2-Player LiveKit Co-Op Learning Room state.
Manages turn rotation and live scores for memory_match and trivia_rush.
"""

from typing import Dict, List


class CoopRoomState:
    def __init__(self, room_name: str, game_id: str, player_ids: List[str]):
        self.room_name = room_name
        self.game_id = game_id
        self.player_ids = list(player_ids)
        self.current_turn_idx = 0
        self.scores: Dict[str, int] = {pid: 0 for pid in self.player_ids}

    @property
    def current_player(self) -> str:
        if not self.player_ids:
            return ""
        return self.player_ids[self.current_turn_idx % len(self.player_ids)]

    def award_point(self, player_id: str, points: int = 1) -> int:
        self.scores[player_id] = self.scores.get(player_id, 0) + points
        return self.scores[player_id]

    def next_turn(self) -> str:
        if self.player_ids:
            self.current_turn_idx = (self.current_turn_idx + 1) % len(self.player_ids)
        return self.current_player
