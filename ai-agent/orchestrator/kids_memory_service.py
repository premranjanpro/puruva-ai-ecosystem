"""
orchestrator/kids_memory_service.py - Dual-Tier Kids Memory (Redis Short-Term + PostgreSQL Long-Term).

Short-Term Memory:
  - Stored in Redis (`kids:st:{user_id}`, 30-minute TTL) so multiple AI Voice & Text workers
    share the exact same live child session state (active 3D world, last object, recent topics).
  - Falls back gracefully to an in-process dict when Redis is not running locally.

Long-Term Memory:
  - Persistent PostgreSQL profile via api_puruva (/api/kids/progress/{userId} & /api/ai/memory).
"""

import json
import logging
import os
from typing import Any, Dict, List, Optional

import aiohttp

try:
    import redis.asyncio as aioredis
except ImportError:
    aioredis = None  # type: ignore

logger = logging.getLogger("orchestrator.kids_memory")

API_BASE_URL = os.getenv("HELLO_API_URL", "http://localhost:5063").rstrip("/")
REDIS_URL = os.getenv("REDIS_URL", "redis://localhost:6379/0").strip()
SHORT_TERM_TTL_SECONDS = 1800  # 30 minutes

# In-process fallback cache if Redis is offline
_SHORT_TERM_SESSIONS: Dict[str, Dict[str, Any]] = {}


class KidsMemoryService:
    """Manages Redis-backed short-term session context and PostgreSQL long-term child learning memory."""

    @staticmethod
    def _merge_state(
        state: Dict[str, Any],
        world: Optional[str] = None,
        last_object: Optional[str] = None,
        last_topic: Optional[str] = None,
        puzzle_state: Optional[str] = None,
    ) -> Dict[str, Any]:
        if world:
            state["world"] = world
            state["last_world"] = world
        if last_object:
            state["last_object"] = last_object
        if last_topic:
            state["last_topic"] = last_topic
            topics: List[str] = state.setdefault("recent_topics", [])
            if last_topic not in topics:
                topics.append(last_topic)
                if len(topics) > 10:
                    topics.pop(0)
        if puzzle_state:
            state["puzzle_state"] = puzzle_state
        return state

    @staticmethod
    def update_short_term(
        user_id: str,
        world: Optional[str] = None,
        last_object: Optional[str] = None,
        last_topic: Optional[str] = None,
        puzzle_state: Optional[str] = None,
    ) -> Dict[str, Any]:
        if not user_id:
            return {}
        state = _SHORT_TERM_SESSIONS.setdefault(
            user_id,
            {"world": "", "last_world": "", "last_object": "", "last_topic": "", "puzzle_state": "", "recent_topics": []},
        )
        return KidsMemoryService._merge_state(state, world, last_object, last_topic, puzzle_state)

    @staticmethod
    def get_short_term(user_id: str) -> Dict[str, Any]:
        return dict(_SHORT_TERM_SESSIONS.get(user_id, {}))

    @classmethod
    async def update_short_term_async(
        cls,
        user_id: str,
        world: Optional[str] = None,
        last_object: Optional[str] = None,
        last_topic: Optional[str] = None,
        puzzle_state: Optional[str] = None,
    ) -> Dict[str, Any]:
        if not user_id:
            return {}

        local_state = cls.update_short_term(user_id, world, last_object, last_topic, puzzle_state)
        if aioredis is None or not REDIS_URL:
            return local_state

        key = f"kids:st:{user_id}"
        try:
            client = aioredis.from_url(REDIS_URL, decode_responses=True, socket_connect_timeout=0.5, socket_timeout=0.5)
            try:
                raw = await client.get(key)
                state = json.loads(raw) if raw else dict(local_state)
                state = cls._merge_state(state, world, last_object, last_topic, puzzle_state)
                await client.set(key, json.dumps(state), ex=SHORT_TERM_TTL_SECONDS)
                _SHORT_TERM_SESSIONS[user_id] = state
                return state
            finally:
                await client.aclose()
        except Exception:
            return local_state

    @classmethod
    async def get_short_term_async(cls, user_id: str) -> Dict[str, Any]:
        if not user_id:
            return {}
        if aioredis is not None and REDIS_URL:
            key = f"kids:st:{user_id}"
            try:
                client = aioredis.from_url(REDIS_URL, decode_responses=True, socket_connect_timeout=0.5, socket_timeout=0.5)
                try:
                    raw = await client.get(key)
                    if raw:
                        return json.loads(raw)
                finally:
                    await client.aclose()
            except Exception:
                pass
        return cls.get_short_term(user_id)

    @staticmethod
    async def fetch_long_term(user_id: str) -> Dict[str, Any]:
        if not user_id:
            return {}
        try:
            async with aiohttp.ClientSession() as session:
                async with session.get(
                    f"{API_BASE_URL}/api/kids/progress/{user_id}",
                    timeout=aiohttp.ClientTimeout(total=1.5),
                ) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        return data.get("progress") or data
        except Exception as exc:
            logger.debug(f"[KidsMemory] Could not fetch long-term progress: {exc}")
        return {}

    @staticmethod
    async def save_long_term_milestone(
        user_id: str,
        stars_delta: int = 1,
        current_level: int = 1,
        favorite_world: str = "",
        next_recommendation: str = "",
    ) -> bool:
        if not user_id:
            return False
        payload = {
            "userId": user_id,
            "starsDelta": max(0, stars_delta),
            "currentLevel": max(1, current_level),
            "favoriteWorld": favorite_world,
            "nextRecommendation": next_recommendation,
        }
        try:
            async with aiohttp.ClientSession() as session:
                async with session.post(
                    f"{API_BASE_URL}/api/kids/progress/upsert",
                    json=payload,
                    timeout=aiohttp.ClientTimeout(total=2.0),
                ) as resp:
                    return resp.status in (200, 201, 204)
        except Exception as exc:
            logger.debug(f"[KidsMemory] Could not save milestone: {exc}")
        return False

    @classmethod
    async def build_memory_context(cls, user_id: str, base_memory_summary: str = "") -> str:
        """Combines Redis short-term session state + PostgreSQL long-term child progress."""
        parts: List[str] = []
        if base_memory_summary:
            parts.append(f"Long-Term Summary: {base_memory_summary}")

        short_term = await cls.get_short_term_async(user_id)
        if short_term:
            parts.append(
                f"Short-Term Session: world={short_term.get('world') or 'hub'}, "
                f"last_object={short_term.get('last_object') or 'none'}, "
                f"recent_topics={','.join(short_term.get('recent_topics', []))}"
            )

        long_term = await cls.fetch_long_term(user_id)
        if long_term and long_term.get("total_stars") is not None:
            parts.append(
                f"Child Progress: stars={long_term.get('total_stars', 0)}, "
                f"level={long_term.get('current_level', 1)}, "
                f"age_group={long_term.get('age_group', '5-8')}, "
                f"favorite_world={long_term.get('favorite_world', 'zoo')}"
            )

        # Pull recent answer history for warm personal recall (zero extra tokens bloat)
        if user_id:
            try:
                async with aiohttp.ClientSession() as session:
                    async with session.get(
                        f"{API_BASE_URL}/api/admin/kids/answers",
                        params={"user_id": user_id, "limit": 8},
                        timeout=aiohttp.ClientTimeout(total=2.0),
                    ) as resp:
                        if resp.status == 200:
                            ans_data = await resp.json()
                            rows = ans_data.get("answers") or []
                            if rows:
                                correct_cnt = sum(1 for r in rows if r.get("is_correct"))
                                last_q = rows[0].get("question_id", "")
                                last_diff = rows[0].get("difficulty", "Easy")
                                parts.append(
                                    f"Recent Practice: {correct_cnt}/{len(rows)} correct, "
                                    f"last_activity={last_q}, level={last_diff}. "
                                    "Warmly recall this in conversation!"
                                )
            except Exception:
                pass

        return "\n".join(parts)
