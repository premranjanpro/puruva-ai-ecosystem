"""Dynamic greeting fetcher for Puruva Kids (zero-embedding, user-wise non-repeating)."""
import os
from datetime import datetime
from typing import Dict, Any, List, Optional
import aiohttp

API_BASE = os.getenv("PURUVA_API_URL", "http://api:8080").rstrip("/")


def _current_time_slot() -> str:
    hour = datetime.now().hour
    if 5 <= hour < 12:
        return "morning"
    if 12 <= hour < 17:
        return "afternoon"
    if 17 <= hour < 22:
        return "evening"
    return "any"


def personalize_greeting(
    template_text: str,
    child_name: str = "Dost",
    gender: str = "",
) -> str:
    """Replace {name} and {gender_word} placeholders cleanly."""
    g = (gender or "").strip().lower()
    gender_word = "princess" if g in ("f", "female", "girl") else "champ"
    return (
        template_text.replace("{name}", child_name or "Dost")
        .replace("{gender_word}", gender_word)
        .strip()
    )


async def fetch_next_greeting(
    child_name: str = "Dost",
    gender: str = "",
    visit_stage: str = "returning",
    lang: str = "hinglish",
    exclude_ids: Optional[List[int]] = None,
) -> Dict[str, Any]:
    """Fetch next non-repeating greeting from api_puruva; fallback safely on error."""
    excl = ",".join(str(i) for i in (exclude_ids or [])[-10:])
    params = {
        "visit_stage": visit_stage or "any",
        "time_slot": _current_time_slot(),
        "lang": lang or "hinglish",
        "exclude_ids": excl,
    }
    try:
        async with aiohttp.ClientSession() as session:
            async with session.get(f"{API_BASE}/api/kids/greetings/next", params=params, timeout=3) as resp:
                if resp.status == 200:
                    data = await resp.json()
                    text = personalize_greeting(data.get("template_text", ""), child_name, gender)
                    return {
                        "id": data.get("id"),
                        "text": text,
                        "emotion": data.get("emotion", "happy"),
                        "suggested_tool": data.get("suggested_tool", "narrate_story"),
                        "suggested_topic": data.get("suggested_topic", ""),
                    }
    except Exception:
        pass

    return {
        "id": None,
        "text": f"Namaste {child_name or 'Dost'}! Bolo aaj kya masti karein?",
        "emotion": "happy",
        "suggested_tool": "narrate_story",
        "suggested_topic": "",
    }
