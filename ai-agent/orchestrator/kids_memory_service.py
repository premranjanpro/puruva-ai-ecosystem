"""
orchestrator/kids_memory_service.py - Dual-Tier Kids Memory (Short-Term + Long-Term).

Short-Term Memory:
  - In-session sliding window (recent turns, active 3D world, last object, active puzzle).
Long-Term Memory:
  - Persistent PostgreSQL profile via api_puruva (/api/kids/progress/{userId} & /api/ai/memory).
"""

import logging
import os
from typing import Any, Dict, List, Optional

import aiohttp

logger = logging.getLogger("orchestrator.kids_memory")

API_BASE_URL = os.getenv("HELLO_API_URL", "http://localhost:5063").rstrip("/")

# In-process short-term session cache keyed by user_id (fast O(1) lookup)
_SHORT_TERM_SESSIONS: Dict[str, Dict[str, Any]] = {}


class KidsMemoryService:
    """Manages short-term session context and long-term persistent child learning memory."""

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
            {"world": "", "last_object": "", "last_topic": "", "puzzle_state": "", "recent_topics": []},
        )
        if world:
            state["world"] = world
        if last_object:
            state["last_object"] = last_object
        if last_topic:
            state["last_topic"] = last_topic
            topics: List[str] = state["recent_topics"]
            if last_topic not in topics:
                topics.append(last_topic)
                if len(topics) > 10:
                    topics.pop(0)
        if puzzle_state:
            state["puzzle_state"] = puzzle_state
        return state

    @staticmethod
    def get_short_term(user_id: str) -> Dict[str, Any]:
        return dict(_SHORT_TERM_SESSIONS.get(user_id, {}))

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
        """Combines short-term session state + long-term PostgreSQL child progress."""
        parts: List[str] = []
        if base_memory_summary:
            parts.append(f"Long-Term Summary: {base_memory_summary}")

        short_term = cls.get_short_term(user_id)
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

        return "\n".join(parts)
