"""
context_engine/answer_cache.py - Semantic Answer Cache (Redis exact + pgvector similarity).

Supports off / shadow / on modes via CTX_ANSWER_CACHE. Strict eligibility rules prevent
caching personal replies, game state, unsafe turns, or time-sensitive answers.
"""

from __future__ import annotations

import asyncio
import hashlib
import logging
import os
import re
from typing import Any, Dict, List, Optional

import aiohttp

from context_engine.flags import get_flags
from safety.kids_guard import sanitize_kids_output

logger = logging.getLogger("context_engine.answer_cache")

API_BASE_URL = (os.getenv("HELLO_API_URL") or "http://api:8080").rstrip("/")
AI_SERVICE_TOKEN = os.getenv("AI_SERVICE_TOKEN", "")
REDIS_URL = os.getenv("REDIS_URL", "").strip()

_TIME_SENSITIVE_RE = re.compile(r"\b(weather|mausam|time|baje|today|aaj ki|news|khabar|score|live)\b", re.I)


def _headers() -> Dict[str, str]:
    return {"X-Service-Token": AI_SERVICE_TOKEN} if AI_SERVICE_TOKEN else {}


def build_scope_hash(persona_id: str, language: str, age_band: str = "6-8", content_version: str = "v3") -> str:
    return f"{(persona_id or 'kids').lower()}|{(language or 'hinglish').lower()}|{age_band}|{content_version}"


def _normalize_q(text: str) -> str:
    return " ".join((text or "").lower().strip().split())


def is_eligible_for_cache(
    app_type: str,
    mode: str,
    mcp_action: Optional[Dict[str, Any]],
    question: str,
    reply: str,
    rag_context: str = "",
    child_name: str = "",
) -> bool:
    if app_type != "puruva_kids":
        return False
    if mode not in ("teacher", "talk"):
        return False
    if mcp_action is not None:
        return False
    if not reply or not (20 <= len(reply.strip()) <= 600):
        return False
    if _TIME_SENSITIVE_RE.search(question or ""):
        return False
    if child_name and len(child_name.strip()) >= 3 and child_name.strip().lower() in reply.lower():
        return False
    if "[phone-hidden]" in reply or "[email-hidden]" in reply:
        return False
    # Require curriculum/RAG grounding for factual answers in talk mode
    if mode == "talk" and not rag_context.strip():
        return False
    return True


async def _record_l1_hit_async(scope_hash: str, q_norm: str) -> None:
    try:
        async with aiohttp.ClientSession() as session:
            await session.post(
                f"{API_BASE_URL}/api/ai/cache/record-hit",
                json={"scopeHash": scope_hash, "questionNorm": q_norm},
                headers=_headers(),
                timeout=aiohttp.ClientTimeout(total=1.0),
            )
    except Exception:
        pass


async def lookup_cache(
    scope_hash: str,
    question: str,
    query_embedding: Optional[List[float]],
    mode: str,
    content_version: str = "",
    min_score: float = 0.92,
) -> Dict[str, Any]:
    """Check exact Redis cache then pgvector cache. Respects shadow vs on mode."""
    flag_mode = get_flags().answer_cache
    if flag_mode == "off" or mode not in ("teacher", "talk") or _TIME_SENSITIVE_RE.search(question or ""):
        return {"hit": False, "serve": False}

    q_norm = _normalize_q(question)
    q_hash = hashlib.sha256(q_norm.encode("utf-8")).hexdigest()

    # 1. Exact Redis hit (sub-ms)
    if REDIS_URL:
        try:
            import redis.asyncio as aioredis

            client = aioredis.from_url(REDIS_URL, decode_responses=True, socket_connect_timeout=0.3, socket_timeout=0.3)
            try:
                cached_txt = await client.get(f"ansc:{scope_hash}:{q_hash}")
                if cached_txt:
                    safe_txt = sanitize_kids_output(cached_txt)
                    if flag_mode == "shadow":
                        logger.info(f"[AnswerCache:SHADOW] Exact hit would serve for '{q_norm[:40]}'")
                        return {"hit": True, "serve": False, "shadow": True, "score": 1.0, "reply": safe_txt}
                    asyncio.create_task(_record_l1_hit_async(scope_hash, q_norm))
                    return {"hit": True, "serve": True, "score": 1.0, "reply": safe_txt}
            finally:
                await client.aclose()
        except Exception:
            pass

    if not query_embedding:
        return {"hit": False, "serve": False}

    # 2. pgvector semantic cache lookup
    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(
                f"{API_BASE_URL}/api/ai/cache/search",
                json={
                    "scopeHash": scope_hash,
                    "queryEmbedding": query_embedding,
                    "contentVersion": content_version,
                    "minScore": min_score,
                    "recordHit": flag_mode == "on",
                },
                headers=_headers(),
                timeout=aiohttp.ClientTimeout(total=0.5),
            ) as resp:
                if resp.status == 200:
                    data = await resp.json()
                    if data.get("hit") and data.get("entry"):
                        entry = data["entry"]
                        safe_txt = sanitize_kids_output(entry.get("answer_text") or "")
                        score = float(entry.get("score") or 0.0)
                        if flag_mode == "shadow":
                            logger.info(f"[AnswerCache:SHADOW] Semantic hit score={score:.3f} for '{q_norm[:40]}'")
                            return {"hit": True, "serve": False, "shadow": True, "score": score, "reply": safe_txt}
                        return {"hit": True, "serve": True, "score": score, "cache_id": entry.get("id"), "reply": safe_txt}
    except Exception as exc:
        logger.debug(f"[AnswerCache] lookup skipped: {exc}")

    return {"hit": False, "serve": False}


async def store_cache_async(
    scope_hash: str,
    question: str,
    query_embedding: Optional[List[float]],
    answer_text: str,
    model: str = "",
    content_version: str = "",
    source_ids: Optional[List[str]] = None,
) -> None:
    """Store an eligible answer in Redis exact cache + pgvector answer cache."""
    if get_flags().answer_cache == "off" or not query_embedding or not answer_text:
        return

    q_norm = _normalize_q(question)
    q_hash = hashlib.sha256(q_norm.encode("utf-8")).hexdigest()
    safe_answer = sanitize_kids_output(answer_text)

    if REDIS_URL:
        try:
            import redis.asyncio as aioredis

            client = aioredis.from_url(REDIS_URL, decode_responses=True, socket_connect_timeout=0.3, socket_timeout=0.3)
            try:
                await client.set(f"ansc:{scope_hash}:{q_hash}", safe_answer, ex=86400)
            finally:
                await client.aclose()
        except Exception:
            pass

    try:
        async with aiohttp.ClientSession() as session:
            await session.post(
                f"{API_BASE_URL}/api/ai/cache/upsert",
                json={
                    "scopeHash": scope_hash,
                    "questionNorm": q_norm,
                    "questionEmbedding": query_embedding,
                    "answerText": safe_answer,
                    "sourceIds": source_ids or [],
                    "contentVersion": content_version,
                    "model": model,
                    "ttlDays": 7,
                },
                headers=_headers(),
                timeout=aiohttp.ClientTimeout(total=1.5),
            )
    except Exception as exc:
        logger.debug(f"[AnswerCache] store skipped: {exc}")
