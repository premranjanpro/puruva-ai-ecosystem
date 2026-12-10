"""
pipeline/tts/phrase_cache.py - Fast in-memory + disk cache for repeated kids TTS phrases.
Keyed by (voice_id, sha256(text)) to eliminate live TTS latency & cost on common phrases.
"""

import hashlib
import os
from collections import OrderedDict
from pathlib import Path
from typing import Optional

CACHE_DIR = Path(os.getenv("TTS_CACHE_DIR", "data/tts_cache"))
MAX_MEMORY_ITEMS = 256
_MEMORY_CACHE: OrderedDict[str, bytes] = OrderedDict()


def make_cache_key(voice_id: str, text: str) -> str:
    digest = hashlib.sha256(f"{voice_id.strip().lower()}::{text.strip()}".encode("utf-8")).hexdigest()[:24]
    return f"{voice_id.strip().lower()}_{digest}"


def get_cached_audio(voice_id: str, text: str) -> Optional[bytes]:
    key = make_cache_key(voice_id, text)
    if key in _MEMORY_CACHE:
        _MEMORY_CACHE.move_to_end(key)
        return _MEMORY_CACHE[key]

    file_path = CACHE_DIR / f"{key}.bin"
    if file_path.exists():
        data = file_path.read_bytes()
        _put_memory(key, data)
        return data
    return None


def put_cached_audio(voice_id: str, text: str, audio_bytes: bytes) -> None:
    if not audio_bytes:
        return
    key = make_cache_key(voice_id, text)
    _put_memory(key, audio_bytes)
    try:
        CACHE_DIR.mkdir(parents=True, exist_ok=True)
        (CACHE_DIR / f"{key}.bin").write_bytes(audio_bytes)
    except OSError:
        pass


def _put_memory(key: str, data: bytes) -> None:
    _MEMORY_CACHE[key] = data
    _MEMORY_CACHE.move_to_end(key)
    while len(_MEMORY_CACHE) > MAX_MEMORY_ITEMS:
        _MEMORY_CACHE.popitem(last=False)
