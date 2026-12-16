"""Real-time live captions & instant study-item narration helper for Puruva Kids."""
import json
from typing import Optional, Dict, Any
from core.micro_persona import build_micro_persona_block


def build_live_caption_payload(speaker: str, text: str, is_final: bool = False) -> bytes:
    """Serialize a live_caption event for LiveKit data channel."""
    return json.dumps({
        "type": "live_caption",
        "speaker": speaker,  # "user" | "ai"
        "text": text,
        "is_final": is_final,
    }).encode("utf-8")


async def handle_study_item_opened(
    event: Dict[str, Any],
    cancel_tts_fn=None,
    speak_fn=None,
    cached_text: Optional[str] = None,
) -> Dict[str, Any]:
    """
    Triggered when child opens a study material (e.g. Indradhanush).
    - Cancels stale TTS immediately.
    - If cached_text exists (0-token repeat): speaks cached_text directly.
    - Otherwise returns micro-persona prompt for 1st-time LLM generation.
    """
    if callable(cancel_tts_fn):
        cancel_tts_fn()

    title = str(event.get("title") or event.get("item_id") or "Study Item")
    persona_hint = str(event.get("ai_persona_hint") or "")

    if cached_text:
        if callable(speak_fn):
            await speak_fn(cached_text)
        return {"cache_hit": True, "spoken": cached_text}

    prompt_block = build_micro_persona_block(persona_hint, item_title=title)
    return {
        "cache_hit": False,
        "prompt_block": prompt_block,
        "title": title,
    }


async def lookup_or_save_study_cache(
    api_base_url: str,
    user_id: str,
    item_id: str,
    language_code: str = "hinglish",
    ai_response_text: str | None = None,
) -> dict:
    """Lookup cached AI response (incrementing times_opened) or save a new one."""
    import aiohttp

    url = f"{api_base_url.rstrip('/')}/api/kids/study-cache/lookup-or-upsert"
    payload = {
        "userId": user_id,
        "itemId": item_id,
        "languageCode": language_code or "hinglish",
        "aiResponseText": ai_response_text,
    }
    async with aiohttp.ClientSession() as session:
        async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=5)) as resp:
            if resp.status >= 400:
                return {"hit": False, "error": f"HTTP {resp.status}"}
            return await resp.json()
