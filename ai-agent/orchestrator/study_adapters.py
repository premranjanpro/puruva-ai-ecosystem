"""
orchestrator/study_adapters.py - Decoupled Redis session store and live RAG/LLM adapters for StudyGraph.
"""

import json
import logging
import os
import time
from typing import Any, Dict, List, Optional

logger = logging.getLogger("orchestrator.study_adapters")

_STUDY_STATE_KEYS = (
    "active_topic",
    "active_mode",
    "game_event",
    "current_group_index",
    "item_index_in_group",
    "target_group_size",
    "retry_count",
    "consecutive_correct",
    "consecutive_wrong",
    "awaiting_topic_choice",
    "required_input_mode",
)


class RedisStudySessionStore:
    """Persists StudyAgentState in Redis (shared by Voice & Text) with in-memory fallback."""

    def __init__(self, redis_url: Optional[str] = None, ttl_seconds: int = 3600):
        self._redis_url = redis_url or os.getenv("REDIS_URL", "")
        self._ttl = ttl_seconds
        self._memory: Dict[str, Dict[str, Any]] = {}
        self._client = None

    def _get_client(self):
        if self._client is not None:
            return self._client
        if not self._redis_url:
            return None
        try:
            import redis.asyncio as aioredis
            self._client = aioredis.from_url(self._redis_url, decode_responses=True)
            return self._client
        except Exception as exc:
            logger.debug(f"[StudyStore] Redis unavailable, using memory fallback: {exc}")
            return None

    async def load(self, session_key: str) -> Optional[Dict[str, Any]]:
        client = self._get_client()
        if client is not None:
            try:
                raw = await client.get(f"puruva:study:{session_key}")
                if raw:
                    return json.loads(raw)
            except Exception as exc:
                logger.debug(f"[StudyStore] Redis load fallback: {exc}")
        return self._memory.get(session_key)

    async def save(self, session_key: str, state: Dict[str, Any]) -> Dict[str, Any]:
        compact = {k: state[k] for k in _STUDY_STATE_KEYS if k in state}
        self._memory[session_key] = compact
        client = self._get_client()
        if client is not None:
            try:
                await client.setex(f"puruva:study:{session_key}", self._ttl, json.dumps(compact))
            except Exception as exc:
                logger.debug(f"[StudyStore] Redis save fallback: {exc}")
        return compact


async def live_rag_fn(query: str, topic: Optional[str]) -> str:
    """Fetch 768-d multilingual RAG context."""
    try:
        from rag.retriever import retrieve_with_rerank
        hits = await retrieve_with_rerank(query, stage1_k=6, final_k=3, min_score=0.2)
        if not hits:
            return ""
        return "\n".join(f"- {h.get('content', '')[:240]}" for h in hits if h.get("content"))
    except Exception as exc:
        logger.debug(f"[StudyAdapters] RAG unavailable: {exc}")
        return ""


async def live_llm_fn(query: str, rag_context: str, channel: str) -> str:
    """Generate warm, non-irritating kids-teacher response via Groq."""
    api_key = os.getenv("GROQ_API_KEY", "").strip()
    if not api_key:
        return rag_context or "Main aapki madad ke liye tayyar hoon! Bolo kya seekhna chahoge?"

    model = os.getenv("GROQ_MODEL", "llama-3.1-8b-instant")
    sys_prompt = (
        "You are Puruva AI, a warm, encouraging, non-irritating kids teacher (ages 3-12). "
        "Speak simply in Hinglish/English/Hindi. Keep voice replies concise (1-2 sentences)."
    )
    user_prompt = f"Context:\n{rag_context}\n\nChild ({channel}): {query}" if rag_context else f"Child ({channel}): {query}"

    try:
        import aiohttp
        async with aiohttp.ClientSession() as session:
            async with session.post(
                "https://api.groq.com/openai/v1/chat/completions",
                headers={"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"},
                json={
                    "model": model,
                    "messages": [
                        {"role": "system", "content": sys_prompt},
                        {"role": "user", "content": user_prompt},
                    ],
                    "max_tokens": 180 if channel == "voice" else 320,
                    "temperature": 0.6,
                },
                timeout=aiohttp.ClientTimeout(total=12),
            ) as resp:
                if resp.status == 200:
                    data = await resp.json()
                    return (data["choices"][0]["message"]["content"] or "").strip()
    except Exception as exc:
        logger.warning(f"[StudyAdapters] Groq call failed: {exc}")
    return rag_context or "Chalo ek baar phir se try karte hain!"


class RedisRateLimiter:
    """Configurable per-user fixed-window rate limiter (default 20 req/min via LLM_RATE_LIMIT_PER_MIN)."""

    def __init__(self, limit_per_min: Optional[int] = None, redis_url: Optional[str] = None):
        self.limit = limit_per_min or int(os.getenv("LLM_RATE_LIMIT_PER_MIN", "20"))
        self._redis_url = redis_url or os.getenv("REDIS_URL", "")
        self._memory_hits: Dict[str, List[float]] = {}
        self._client = None

    def _get_client(self):
        if self._client is not None:
            return self._client
        if not self._redis_url:
            return None
        try:
            import redis.asyncio as aioredis
            self._client = aioredis.from_url(self._redis_url, decode_responses=True)
            return self._client
        except Exception:
            return None

    async def allow(self, user_id: str) -> bool:
        uid = (user_id or "anon").strip() or "anon"
        client = self._get_client()
        if client is not None:
            try:
                key = f"puruva:rl:llm:{uid}"
                count = await client.incr(key)
                if count == 1:
                    await client.expire(key, 60)
                return count <= self.limit
            except Exception:
                pass

        now = time.monotonic()
        hits = [t for t in self._memory_hits.get(uid, []) if now - t < 60.0]
        if len(hits) >= self.limit:
            self._memory_hits[uid] = hits
            return False
        hits.append(now)
        self._memory_hits[uid] = hits
        return True
