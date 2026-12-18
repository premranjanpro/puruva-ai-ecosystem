"""
context_engine/turn_embedder.py - Single per-turn embedding with strict timeout, TTL cache, and fail-open.
"""

from __future__ import annotations

import asyncio
import hashlib
import logging
import time
from collections import OrderedDict
from typing import List, Optional

logger = logging.getLogger("context_engine.embedder")

_CACHE_TTL_SEC = 300.0
_CACHE_MAX_ITEMS = 256
_QUERY_VEC_CACHE: "OrderedDict[str, tuple[float, List[float]]]" = OrderedDict()


def _cache_key(text: str) -> str:
    norm = " ".join(text.lower().strip().split())
    return hashlib.sha256(norm.encode("utf-8")).hexdigest()


async def embed_turn_once(text: str, timeout_sec: float = 0.45) -> Optional[List[float]]:
    """
    Generate ONE 768-d embedding per turn to share across answer cache, memory recall,
    and semantic tool selection. Always fails open (returns None on timeout/error).
    """
    clean = (text or "").strip()
    if not clean:
        return None

    key = _cache_key(clean)
    now = time.monotonic()
    cached = _QUERY_VEC_CACHE.get(key)
    if cached is not None:
        ts, vec = cached
        if now - ts < _CACHE_TTL_SEC:
            _QUERY_VEC_CACHE.move_to_end(key)
            return vec
        _QUERY_VEC_CACHE.pop(key, None)

    try:
        from rag.vector_service import embed_text

        vec = await asyncio.wait_for(embed_text(clean, is_query=True), timeout=timeout_sec)
        if vec:
            _QUERY_VEC_CACHE[key] = (now, vec)
            while len(_QUERY_VEC_CACHE) > _CACHE_MAX_ITEMS:
                _QUERY_VEC_CACHE.popitem(last=False)
            return vec
    except asyncio.TimeoutError:
        logger.debug(f"[TurnEmbedder] Timed out after {timeout_sec}s; failing open")
    except Exception as exc:
        logger.debug(f"[TurnEmbedder] Skipped ({exc}); failing open")

    return None
