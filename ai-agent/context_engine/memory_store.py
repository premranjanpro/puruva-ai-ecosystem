"""
context_engine/memory_store.py - Per-child Vector Conversation Memory client.

Calls api_puruva pgvector memory endpoints with X-Service-Token, strictly scoped
by authenticated user_id. Always fails open and never blocks voice/text latency.
"""

from __future__ import annotations

import logging
import os
import re
from typing import Any, Dict, List, Optional

import aiohttp

from context_engine.flags import get_flags
from context_engine.turn_embedder import embed_turn_once
from safety.kids_guard import redact_pii

logger = logging.getLogger("context_engine.memory")

API_BASE_URL = (os.getenv("HELLO_API_URL") or "http://api:8080").rstrip("/")
AI_SERVICE_TOKEN = os.getenv("AI_SERVICE_TOKEN", "")

_FACT_PATTERNS = [
    re.compile(r"\b(?:my name is|mera naam|main)\s+([A-Za-z]{2,24})\b", re.I),
    re.compile(r"\b(?:mummy|mom|papa|dad|sister|brother|best friend)\s+(?:ka naam|name is)\s+([A-Za-z ]{2,30})\b", re.I),
    re.compile(r"\b(?:i like|i love|my favorite|mujhe)\s+(.{3,45}?)(?:\s+pasand|\s+bahut|$|[.!?])", re.I),
    re.compile(r"\b(?:i am|main)\s+(\d{1,2})\s+(?:years old|saal ka|saal ki)\b", re.I),
]


def _headers() -> Dict[str, str]:
    return {"X-Service-Token": AI_SERVICE_TOKEN} if AI_SERVICE_TOKEN else {}


def extract_memory_candidates(user_text: str) -> List[Dict[str, Any]]:
    """Extract 0-2 clean, PII-safe atomic facts/preferences from the child's own message."""
    clean = redact_pii((user_text or "").strip())
    if not clean or len(clean) < 6 or "[phone-hidden]" in clean or "[email-hidden]" in clean:
        return []

    candidates: List[Dict[str, Any]] = []
    for pat in _FACT_PATTERNS:
        if pat.search(clean):
            candidates.append({"kind": "preference" if "like" in clean.lower() or "pasand" in clean.lower() else "fact", "text": clean[:240], "importance": 0.75})
            break
    return candidates


async def search_memories(
    user_id: str,
    query_embedding: Optional[List[float]],
    top_k: int = 3,
    min_score: float = 0.55,
) -> List[Dict[str, Any]]:
    """Fetch top-k vector memories strictly scoped to `user_id`."""
    if get_flags().memory == "off" or not user_id or not query_embedding:
        return []
    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(
                f"{API_BASE_URL}/api/ai/memory/vector/search",
                json={
                    "userId": user_id,
                    "queryEmbedding": query_embedding,
                    "topK": top_k,
                    "minScore": min_score,
                },
                headers=_headers(),
                timeout=aiohttp.ClientTimeout(total=0.6),
            ) as resp:
                if resp.status == 200:
                    data = await resp.json()
                    return list(data.get("memories") or [])
    except Exception as exc:
        logger.debug(f"[MemoryStore] search_memories skipped: {exc}")
    return []


async def record_memory_async(
    user_id: str,
    persona_id: str,
    user_text: str,
    query_embedding: Optional[List[float]] = None,
    session_key: Optional[str] = None,
) -> None:
    """Background write of atomic child memories (never blocks turn latency)."""
    if get_flags().memory != "on" or not user_id or not user_text:
        return

    candidates = extract_memory_candidates(user_text)
    if not candidates:
        return

    for cand in candidates:
        vec = query_embedding or await embed_turn_once(cand["text"], timeout_sec=1.5)
        if not vec:
            continue
        try:
            async with aiohttp.ClientSession() as session:
                await session.post(
                    f"{API_BASE_URL}/api/ai/memory/vector/upsert",
                    json={
                        "userId": user_id,
                        "personaId": persona_id,
                        "sessionKey": session_key,
                        "kind": cand["kind"],
                        "text": cand["text"],
                        "embedding": vec,
                        "importance": cand["importance"],
                        "confidence": 0.8,
                        "ttlDays": 90,
                    },
                    headers=_headers(),
                    timeout=aiohttp.ClientTimeout(total=1.5),
                )
        except Exception as exc:
            logger.debug(f"[MemoryStore] record_memory skipped: {exc}")
