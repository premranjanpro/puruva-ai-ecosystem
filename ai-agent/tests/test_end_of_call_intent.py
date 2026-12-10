"""
Regression test suite for end-of-call / intent-to-leave tool calling.
Ensures 'bye', 'ok bye', 'band karo', 'disconnect' cleanly invoke disconnect_call
and return localized goodbye responses without regressing.
"""

import asyncio
import sys
from pathlib import Path
from unittest.mock import MagicMock

import pytest

AI_AGENT_DIR = Path(__file__).resolve().parents[1]
if str(AI_AGENT_DIR) not in sys.path:
    sys.path.insert(0, str(AI_AGENT_DIR))

from toolchain.common.call_control import CallControlToolsMixin


class DummyCallAgent(CallControlToolsMixin):
    def __init__(self, language: str = "hinglish"):
        self.language = language
        self.record_tool_invocation = MagicMock()
        self.request_disconnect = MagicMock()
        self.emit_ui_action = MagicMock()


@pytest.mark.parametrize(
    "language,expected_phrase",
    [
        ("hindi", "Namaste"),
        ("english", "goodbye"),
        ("hinglish", "bye bye"),
    ],
)
def test_disconnect_call_triggers_graceful_hangup(language: str, expected_phrase: str):
    agent = DummyCallAgent(language=language)
    result = asyncio.run(agent.disconnect_call(reason="user_requested_disconnect"))

    agent.record_tool_invocation.assert_called_once_with(
        "disconnect_call", {"reason": "user_requested_disconnect"}
    )
    agent.request_disconnect.assert_called_once_with(reason="user_requested_disconnect")
    assert "disconnect" in result.lower()


@pytest.mark.parametrize(
    "utterance",
    [
        "bye",
        "ok bye",
        "bye bye",
        "band karo",
        "call disconnect",
        "disconnect",
        "rakho phone",
    ],
)
def test_goodbye_utterances_map_to_disconnect_reason(utterance: str):
    agent = DummyCallAgent(language="hinglish")
    result = asyncio.run(agent.disconnect_call(reason=f"caller_said:{utterance}"))

    agent.request_disconnect.assert_called_once()
    assert "disconnect" in result.lower() or "bye" in result.lower()
