"""
orchestrator/latency_tracker.py - Per-Call Pipeline Latency Instrumentation.

Tracks key milestones in the AI voice pipeline to identify bottlenecks
and measure end-to-end response latency.

Usage:
    tracker = LatencyTracker(session_id=call_id)
    tracker.mark("session_start")
    # ... do work ...
    tracker.mark("persona_load")
    tracker.mark("memory_load")
    # ... build prompt ...
    tracker.mark("prompt_build")
    # ... LLM call ...
    tracker.mark("llm_first_token")
    # ... TTS ...
    tracker.mark("tts_first_audio")
    tracker.mark("total_response")
    tracker.log_report()
    report_dict = tracker.report()
"""

import time
import logging
from typing import Dict, Optional

logger = logging.getLogger("orchestrator.latency")


class LatencyTracker:
    """
    Lightweight per-session pipeline latency tracker.

    All elapsed values are computed relative to the "session_start" mark.
    Values are in milliseconds with 1 decimal precision.
    """

    # Canonical milestone names in pipeline order
    MILESTONES = [
        "session_start",
        "persona_load",
        "memory_load",
        "tool_load",
        "prompt_build",
        "rag",
        "llm_request",
        "llm_first_token",
        "tts_first_audio",
        "first_audio_to_child",
        "total_response",
    ]

    def __init__(self, session_id: str = ""):
        self.session_id = session_id
        self._marks: Dict[str, float] = {}

    def mark(self, label: str) -> float:
        """
        Record a timestamp for a milestone label.
        Returns the current monotonic time value (seconds).
        """
        t = time.monotonic()
        self._marks[label] = t
        return t

    def elapsed_ms(self, start_label: str, end_label: str) -> Optional[float]:
        """
        Return elapsed milliseconds between two recorded marks.
        Returns None if either mark is missing.
        """
        start = self._marks.get(start_label)
        end = self._marks.get(end_label)
        if start is not None and end is not None:
            return round((end - start) * 1000.0, 1)
        return None

    def elapsed_since_start(self, label: str) -> Optional[float]:
        """Return milliseconds elapsed from 'session_start' to the given label."""
        return self.elapsed_ms("session_start", label)

    def report(self) -> Dict[str, Optional[float]]:
        """
        Return a dict of key latency metrics in milliseconds.
        All values are relative to 'session_start'.
        Missing milestones return None.
        """
        return {
            "persona_load_ms":          self.elapsed_since_start("persona_load"),
            "memory_load_ms":           self.elapsed_since_start("memory_load"),
            "tool_load_ms":             self.elapsed_since_start("tool_load"),
            "prompt_build_ms":          self.elapsed_since_start("prompt_build"),
            "rag_ms":                   self.elapsed_since_start("rag"),
            "llm_request_ms":           self.elapsed_since_start("llm_request"),
            "llm_first_token_ms":       self.elapsed_since_start("llm_first_token"),
            "tts_first_audio_ms":       self.elapsed_since_start("tts_first_audio"),
            "first_audio_to_child_ms":  self.elapsed_since_start("first_audio_to_child"),
            "total_response_ms":        self.elapsed_since_start("total_response"),
        }

    def log_report(self) -> None:
        """Log a human-readable latency summary to the logger."""
        r = self.report()
        logger.info(f"⏱️ [Latency] Session '{self.session_id}' pipeline timing:")
        for key, val in r.items():
            if val is not None:
                logger.info(f"   {key:<32} {val:>8.1f} ms")

    def as_telemetry(self) -> dict:
        """
        Return a flat telemetry dict suitable for inclusion in
        report_call_end payload or logging backends.
        """
        r = self.report()
        return {k: v for k, v in r.items() if v is not None}
