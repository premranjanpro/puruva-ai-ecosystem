"""
services/redis_session_state.py - Single Source of Truth for Voice Agent (agent.py)
and Text Brain (text_chat_server.py), keyed by user_id in Redis.
"""

import json
import logging
import os
from typing import Any, Dict, List, Optional

logger = logging.getLogger("services.redis_session_state")

REDIS_URL = os.getenv("REDIS_URL", "redis://localhost:6379/0")
SESSION_TTL_SECONDS = int(os.getenv("SESSION_STATE_TTL_SECONDS", "86400"))

_MEMORY_FALLBACK: Dict[str, Dict[str, Any]] = {}


def _get_redis_client():
    try:
        import redis
        return redis.from_url(REDIS_URL, decode_responses=True, socket_connect_timeout=1.5)
    except Exception:
        return None


def _key(user_id: str) -> str:
    return f"puruva:session:{user_id.strip()}"


def get_session_state(user_id: str) -> Dict[str, Any]:
    if not user_id:
        return {}
    k = _key(user_id)
    client = _get_redis_client()
    if client is not None:
        try:
            raw = client.get(k)
            if raw:
                return json.loads(raw)
        except Exception as exc:
            logger.debug(f"[SessionState] Redis read fallback for {user_id}: {exc}")
    return dict(_MEMORY_FALLBACK.get(k, {}))


def update_session_state(user_id: str, patch: Dict[str, Any]) -> Dict[str, Any]:
    if not user_id:
        return {}
    k = _key(user_id)
    state = get_session_state(user_id)
    state.update(patch)
    _MEMORY_FALLBACK[k] = state

    client = _get_redis_client()
    if client is not None:
        try:
            client.setex(k, SESSION_TTL_SECONDS, json.dumps(state))
        except Exception as exc:
            logger.debug(f"[SessionState] Redis write fallback for {user_id}: {exc}")
    return state


def record_recent_game(user_id: str, game_id: str, max_items: int = 5) -> List[str]:
    state = get_session_state(user_id)
    recent = [g for g in state.get("recent_games", []) if g != game_id]
    recent.insert(0, game_id)
    recent = recent[:max_items]
    update_session_state(user_id, {"recent_games": recent})
    return recent


def set_current_story(user_id: str, story_id: str, scene_index: int, total_scenes: int) -> Dict[str, Any]:
    story = {
        "story_id": story_id,
        "scene_index": scene_index,
        "total_scenes": total_scenes,
    }
    return update_session_state(user_id, {"current_story": story})
