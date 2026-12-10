"""
drawing_tools.py - Dedicated interactive Drawing & Coloring Canvas tool for kids.
"""

import logging
from typing import Annotated
from livekit.agents import llm

logger = logging.getLogger("toolchain.interactive.drawing")


class DrawingToolsMixin:
    """Dedicated Drawing & Coloring tool mixin."""

    @llm.ai_callable(
        description="Open the interactive Drawing & Coloring Canvas for the child. Use ONLY when the child asks to draw, paint, or color."
    )
    async def start_drawing_activity(
        self,
        subject: Annotated[str, "What to draw or color, e.g. house, sun, flower, apple, or freehand"] = "freehand",
    ) -> str:
        clean_subject = (subject or "freehand").strip().lower()
        logger.info(f"[DrawingTool] Opening drawing canvas for subject='{clean_subject}'")
        if hasattr(self, "record_tool_invocation"):
            self.record_tool_invocation("start_drawing_activity", {"subject": clean_subject})
        if hasattr(self, "emit_ui_action"):
            self.emit_ui_action("show_drawing_canvas", {"subject": clean_subject, "mode": "drawing"})
        return f"Drawing canvas khul gaya hai! Chalo {clean_subject} banate hain aur rang bharte hain."
