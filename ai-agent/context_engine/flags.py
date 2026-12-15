"""
context_engine/flags.py - Feature flags (off | shadow | on) for Context Engine layers.
Supports env defaults plus optional live runtime override from backend /api/ai/context-flags.
"""

from __future__ import annotations

import os
import time
from dataclasses import dataclass
from typing import Dict

import aiohttp

_VALID_MODES = {"off", "shadow", "on"}
_API_BASE_URL = (os.getenv("HELLO_API_URL") or "http://api:8080").rstrip("/")
_AI_SERVICE_TOKEN = os.getenv("AI_SERVICE_TOKEN", "")
_REMOTE_CACHE: Dict[str, object] = {"at": 0.0, "flags": {}}
_REMOTE_TTL_SEC = 60.0


def _norm_mode(val: str, default: str) -> str:
    v = (val or default).strip().lower()
    return v if v in _VALID_MODES else default


@dataclass(frozen=True)
class ContextFlags:
    tool_select: str = "on"
    memory: str = "on"
    answer_cache: str = "shadow"


def get_flags() -> ContextFlags:
    remote = _REMOTE_CACHE.get("flags") or {}
    return ContextFlags(
        tool_select=_norm_mode(os.getenv("CTX_TOOL_SELECT", "") or str(remote.get("ctx_tool_select", "")), "on"),
        memory=_norm_mode(os.getenv("CTX_MEMORY", "") or str(remote.get("ctx_memory", "")), "on"),
        answer_cache=_norm_mode(os.getenv("CTX_ANSWER_CACHE", "") or str(remote.get("ctx_answer_cache", "")), "shadow"),
    )


async def refresh_flags_from_api() -> ContextFlags:
    now = time.monotonic()
    if now - float(_REMOTE_CACHE.get("at") or 0.0) < _REMOTE_TTL_SEC:
        return get_flags()
    headers = {"X-Service-Token": _AI_SERVICE_TOKEN} if _AI_SERVICE_TOKEN else {}
    try:
        async with aiohttp.ClientSession() as session:
            async with session.get(
                f"{_API_BASE_URL}/api/ai/context-flags",
                headers=headers,
                timeout=aiohttp.ClientTimeout(total=0.4),
            ) as resp:
                if resp.status == 200:
                    data = await resp.json()
                    _REMOTE_CACHE["flags"] = data.get("flags") or {}
                    _REMOTE_CACHE["at"] = now
    except Exception:
        _REMOTE_CACHE["at"] = now
    return get_flags()
