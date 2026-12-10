"""
puzzle_tools.py - Dedicated interactive Picture Jigsaw Puzzle tool for kids.
"""

import logging
import random
from typing import Annotated, Dict, Any
from livekit.agents import llm

logger = logging.getLogger("toolchain.interactive.puzzle")

DEFAULT_PUZZLES: Dict[str, Dict[str, Any]] = {
    "elephant": {
        "id": "elephant",
        "title": "Elephant Jigsaw Puzzle",
        "name_hindi": "Haathi",
        "spelling": "E-L-E-P-H-A-N-T",
        "image_url": "https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600",
        "fact": "Haathi apni soond se paani peeta hai!",
    },
    "lion": {
        "id": "lion",
        "title": "Lion Jigsaw Puzzle",
        "name_hindi": "Sher",
        "spelling": "L-I-O-N",
        "image_url": "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600",
        "fact": "Sher jungle ka raja hota hai!",
    },
}


class PuzzleToolsMixin:
    """Dedicated Picture Jigsaw Puzzle tool mixin."""

    @llm.ai_callable(
        description="Open an interactive Picture Jigsaw Puzzle for the child. Use ONLY when the child asks for a puzzle."
    )
    async def start_puzzle_activity(
        self,
        puzzle_id: Annotated[str, "Puzzle subject like elephant, lion, or random"] = "random",
    ) -> str:
        key = (puzzle_id or "random").strip().lower()
        if key not in DEFAULT_PUZZLES:
            key = random.choice(list(DEFAULT_PUZZLES.keys()))
        puzzle = DEFAULT_PUZZLES[key]
        logger.info(f"[PuzzleTool] Starting puzzle='{key}'")
        if hasattr(self, "record_tool_invocation"):
            self.record_tool_invocation("start_puzzle_activity", {"puzzle_id": key})
        if hasattr(self, "emit_ui_action"):
            self.emit_ui_action("show_puzzle", puzzle)
        return f"Ye raha {puzzle['title']}! Tukde jod kar {puzzle['name_hindi']} banao."
