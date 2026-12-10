"""
quiz_tools.py - Dedicated interactive Quiz tool for kids.
"""

import logging
from typing import Annotated
from livekit.agents import llm

logger = logging.getLogger("toolchain.interactive.quiz")


class QuizToolsMixin:
    """Dedicated Quiz tool mixin."""

    @llm.ai_callable(
        description="Start an interactive visual Quiz with 4 options for the child. Use ONLY when the child asks for a quiz or question-answer."
    )
    async def start_quiz_activity(
        self,
        topic: Annotated[str, "Quiz topic such as animals, fruits, colors, space, or general"] = "general",
    ) -> str:
        clean_topic = (topic or "general").strip().lower()
        logger.info(f"[QuizTool] Starting quiz for topic='{clean_topic}'")
        if hasattr(self, "record_tool_invocation"):
            self.record_tool_invocation("start_quiz_activity", {"topic": clean_topic})
        if hasattr(self, "emit_ui_action"):
            self.emit_ui_action("show_quiz", {"topic": clean_topic, "mode": "quiz"})
        return f"Maine {clean_topic} ka quiz screen par khol diya hai! Chalo pehla sawal dekhte hain."
