"""
pipeline/tts/phrase_prewarmer.py - Pre-warms phrase_cache.py on startup with
the top repeated kids phrases for <10ms playback and zero live TTS cost.
"""

import logging
from typing import Awaitable, Callable, List
from pipeline.tts.phrase_cache import get_cached_audio, put_cached_audio

logger = logging.getLogger("pipeline.tts.prewarmer")

TOP_KIDS_PHRASES: List[str] = [
    "Shabash! Bahut badhiya!",
    "Waah! Tum jeet gaye!",
    "Achhi chaal! Ab meri baari!",
    "Koi baat nahi, agla try karo!",
    "Bilkul sahi jawab!",
    "A for Apple!",
    "B for Ball!",
    "C for Cat!",
    "D for Dog!",
    "Namaste! Chalo aaj kuch naya seekhte hain!",
    "Aapse baat karke achha laga, bye bye!",
]


async def prewarm_common_phrases(
    voice_id: str,
    synthesize_fn: Callable[[str], Awaitable[bytes]],
) -> int:
    warmed = 0
    for phrase in TOP_KIDS_PHRASES:
        if get_cached_audio(voice_id, phrase) is not None:
            continue
        try:
            audio = await synthesize_fn(phrase)
            if audio:
                put_cached_audio(voice_id, phrase, audio)
                warmed += 1
        except Exception as exc:
            logger.debug(f"[PhrasePrewarmer] Skipped '{phrase}': {exc}")
    logger.info(f"[PhrasePrewarmer] Pre-warmed {warmed} phrases for voice={voice_id}")
    return warmed
