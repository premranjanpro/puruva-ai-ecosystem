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
    "language",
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

    async def clear(self, session_key: str) -> None:
        self._memory.pop(session_key, None)
        client = self._get_client()
        if client is not None:
            try:
                await client.delete(f"puruva:study:{session_key}")
            except Exception as exc:
                logger.debug(f"[StudyStore] Redis clear fallback: {exc}")


_SETTINGS_CACHE: Dict[str, Any] = {"at": 0.0, "data": {"llmCacheEnabled": True, "ragMinScore": 0.25, "llmRateLimitPerMin": 20}}


async def fetch_voice_settings() -> Dict[str, Any]:
    """Fetch live Admin voice/RAG/cache settings from api_puruva (15s TTL cache)."""
    now = time.monotonic()
    if now - _SETTINGS_CACHE["at"] < 15.0:
        return _SETTINGS_CACHE["data"]

    base = (os.getenv("HELLO_API_URL") or "http://api:8080").rstrip("/")
    token = os.getenv("AI_SERVICE_TOKEN", "")
    headers = {"X-Service-Token": token} if token else {}
    try:
        import aiohttp
        async with aiohttp.ClientSession() as session:
            async with session.get(f"{base}/api/admin/voice-settings", headers=headers, timeout=aiohttp.ClientTimeout(total=2)) as resp:
                if resp.status == 200:
                    data = await resp.json()
                    _SETTINGS_CACHE["data"] = {
                        "llmCacheEnabled": bool(data.get("llmCacheEnabled", True)),
                        "ragMinScore": float(data.get("ragMinScore", 0.25)),
                        "llmRateLimitPerMin": int(data.get("llmRateLimitPerMin", 20) or 20),
                    }
                    _SETTINGS_CACHE["at"] = now
    except Exception as exc:
        logger.debug(f"[StudyAdapters] voice-settings fetch fallback: {exc}")
    return _SETTINGS_CACHE["data"]


async def live_rag_fn(query: str, topic: Optional[str]) -> str:
    """Fetch 768-d multilingual RAG context using live Admin ragMinScore."""
    try:
        import asyncio
        from rag.retriever import RagRetriever
        settings = await fetch_voice_settings()
        min_score = float(settings.get("ragMinScore", 0.25))
        retriever = RagRetriever.get_instance()
        rr = await asyncio.to_thread(
            retriever.retrieve_with_rerank,
            query,
            "kids",
            6,
            3,
            min_score,
        )
        hits = rr.get("selected") or []
        if not hits:
            return ""
        lines = []
        for h in hits:
            txt = (h.get("text") or h.get("content") or h.get("text_preview") or "").strip()
            if txt:
                src = h.get("source_type") or "study"
                lines.append(f"- [{src}] {txt[:240]}")
        return "\n".join(lines)
    except Exception as exc:
        logger.debug(f"[StudyAdapters] RAG unavailable: {exc}")
        return ""


async def live_cache_fn(query: str, topic: Optional[str], language: str = "hinglish") -> Optional[str]:
    """Lookup answer cache respecting live Admin llmCacheEnabled toggle."""
    try:
        settings = await fetch_voice_settings()
        if not settings.get("llmCacheEnabled", True):
            return None
        from context_engine.answer_cache import build_scope_hash, lookup_cache
        scope = build_scope_hash(f"study:{topic or 'general'}", language or "hinglish")
        res = await lookup_cache(scope, query, None, "talk")
        if res.get("serve") and res.get("reply"):
            return str(res["reply"])
    except Exception as exc:
        logger.debug(f"[StudyAdapters] Cache lookup skipped: {exc}")
    return None


async def live_tool_fn(tool_name: str, payload: Dict[str, Any]) -> Optional[Dict[str, Any]]:
    """Bridge StudyGraph MCP tool calls into FastMCP tool client and return payload."""
    try:
        from mcp_server.tool_client import get_default_tool_client
        mcp_map = {
            "show_study_card": "get_kids_learning_card",
            "show_story_card": "get_kids_story",
            "show_quiz": "get_kids_quiz",
            "show_rhyme": "get_kids_rhyme",
            "show_media": "get_kids_media",
            "open_drawing_canvas": "get_kids_drawing_sketch",
            "open_game": "get_kids_puzzle",
            "open_mystery_box": "suggest_companion_activity",
            "award_stars": "suggest_companion_activity",
            "submit_answer": "submit_kids_answer",
            "adaptive_difficulty": "get_adaptive_difficulty",
            "save_memory": "save_child_memory",
            "get_memory": "get_child_memory",
        }
        target = mcp_map.get(tool_name, tool_name)
        res = await get_default_tool_client().call_tool(target, payload or {}, timeout_sec=2.0)
        return res if isinstance(res, dict) else {"tool": target, "result": res}
    except Exception as exc:
        logger.debug(f"[StudyAdapters] MCP tool bridge '{tool_name}' skipped: {exc}")
    return {"tool": tool_name, "payload": payload or {}}


async def live_llm_fn(query: str, rag_context: str, channel: str, language: str = "hinglish") -> str:
    """Generate warm, non-irritating kids-teacher response via Groq respecting child profile language."""
    lang = (language or "hinglish").strip().lower()
    if lang in ("english", "en", "en-in", "en-us"):
        lang_rule = "ALWAYS reply in warm, simple English for kids (ages 3-12). Keep voice replies concise (1-2 sentences)."
        offline_fallback = "I am ready to help you learn! What would you like to play or learn today?"
    elif lang in ("hindi", "hi", "hi-in"):
        lang_rule = "ALWAYS reply in warm, simple Devanagari Hindi for kids (ages 3-12). Keep voice replies concise (1-2 sentences)."
        offline_fallback = "मैं आपकी मदद के लिए तैयार हूँ! बोलो आज क्या सीखना चाहोगे?"
    else:
        lang_rule = (
            "ALWAYS reply in natural Hinglish (Roman Hindi + simple English, e.g. 'Waah! Chalo ek mazedar kahani sunte hain!'). "
            "Do NOT reply in pure English unless the child explicitly asks for English. Keep voice replies concise (1-2 sentences)."
        )
        offline_fallback = "Main aapki madad ke liye tayyar hoon! Bolo kya seekhna chahoge?"

    api_key = os.getenv("GROQ_API_KEY", "").strip()
    if not api_key:
        return rag_context or offline_fallback

    model = os.getenv("GROQ_MODEL", "llama-3.1-8b-instant")
    sys_prompt = f"You are Puruva AI, a warm, encouraging, non-irritating kids teacher (ages 3-12). {lang_rule}"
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
    return rag_context or offline_fallback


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

    async def allow(self, user_id: str, max_per_min: Optional[int] = None) -> bool:
        uid = (user_id or "anon").strip() or "anon"
        effective_limit = int(max_per_min) if max_per_min and max_per_min > 0 else self.limit
        client = self._get_client()
        if client is not None:
            try:
                key = f"puruva:rl:llm:{uid}"
                count = await client.incr(key)
                if count == 1:
                    await client.expire(key, 60)
                return count <= effective_limit
            except Exception:
                pass

        now = time.monotonic()
        hits = [t for t in self._memory_hits.get(uid, []) if now - t < 60.0]
        if len(hits) >= effective_limit:
            self._memory_hits[uid] = hits
            return False
        hits.append(now)
        self._memory_hits[uid] = hits
        return True


_DEFAULT_RATE_LIMITER: Optional[RedisRateLimiter] = None


def get_rate_limiter() -> RedisRateLimiter:
    global _DEFAULT_RATE_LIMITER
    if _DEFAULT_RATE_LIMITER is None:
        _DEFAULT_RATE_LIMITER = RedisRateLimiter()
    return _DEFAULT_RATE_LIMITER
