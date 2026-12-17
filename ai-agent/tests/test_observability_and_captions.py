import asyncio
import json

from core.live_captions import build_live_caption_payload, handle_study_item_opened
from core.observability import SystemLogHandler, fetch_voice_settings


def test_build_live_caption_payload_structure():
    raw = build_live_caption_payload("user", "A for Apple", is_final=False)
    assert isinstance(raw, bytes)
    payload = json.loads(raw.decode("utf-8"))
    assert payload["type"] == "live_caption"
    assert payload["speaker"] == "user"
    assert payload["text"] == "A for Apple"
    assert payload["is_final"] is False


def test_handle_study_item_opened_uses_cached_text_and_cancels_tts():
    events = []

    def cancel_tts():
        events.append("cancelled")

    async def speak(txt):
        events.append(f"spoke:{txt}")

    res = asyncio.run(
        handle_study_item_opened(
            {"item_id": "abc_a", "title": "A for Apple", "ai_persona_hint": "Playful Teacher"},
            cancel_tts_fn=cancel_tts,
            speak_fn=speak,
            cached_text="Cached Apple reply!",
        )
    )
    assert res["cache_hit"] is True
    assert res["spoken"] == "Cached Apple reply!"
    assert events == ["cancelled", "spoke:Cached Apple reply!"]


def test_system_log_handler_instantiation():
    handler = SystemLogHandler(service_name="ai_voice_agent", api_base_url="http://api:8080")
    assert handler.service_name == "ai_voice_agent"
    assert handler.api_base_url == "http://api:8080"


def test_fetch_voice_settings_returns_defaults_when_unreachable():
    cfg = asyncio.run(fetch_voice_settings("http://127.0.0.1:1"))
    assert cfg["turnDetectorEnabled"] is True
    assert cfg["ttsSpeed"] == 1.0
    assert cfg["minEndpointingDelay"] == 0.8
