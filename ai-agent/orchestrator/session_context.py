"""
orchestrator/session_context.py - In-Memory Kids AI Session Context Cache.

Holds the compiled static persona prefix, child profile, and activity state
per active session. Enables:
  - Compile-once, reuse-all-turns pattern for the static persona prefix.
  - Clean separation between stable persona and mutable session state.
  - Activity-aware tool filtering via get_current_activity().
  - Deterministic activity state updates without LLM calls.
"""

import logging
import time
from dataclasses import dataclass, field
from typing import Dict, List, Optional, Any

logger = logging.getLogger("orchestrator.session_context")

# Module-level in-memory session cache (keyed by session_id / call_id)
_SESSION_CACHE: Dict[str, "KidsSessionContext"] = {}


@dataclass
class KidsSessionContext:
    """
    Per-session context for Kids AI persona calls.

    static_prefix: The compiled full persona — built once at session start,
                   reused unchanged across ALL LLM turns of this session.
    activity_state: Mutable per-turn state (letter, score, question, etc.)
                    Updated deterministically by tool calls — no LLM needed.
    """
    session_id: str
    persona_id: str
    character_id: str             # "puruva" | "kairi" | "tray"
    language: str
    persona_version: int
    static_prefix: str            # Full persona — compiled once, reused all turns

    # Child profile (loaded once at session start from memory API)
    child_name: str = ""
    child_age: int = 0
    learning_level: str = ""
    child_likes: List[str] = field(default_factory=list)

    # Memory (loaded once at session start)
    memory_summary: str = ""
    days_since_last_call: Optional[int] = None
    family_context: str = ""

    # Runtime activity state (updated deterministically, never via LLM)
    current_activity: str = ""
    activity_state: Dict[str, Any] = field(default_factory=dict)

    # Timestamps
    created_at: float = field(default_factory=time.time)
    last_updated: float = field(default_factory=time.time)


def create_session(
    session_id: str,
    persona_id: str,
    character_id: str,
    language: str,
    static_prefix: str,
    persona_version: int = 1,
    child_name: str = "",
    child_age: int = 0,
    learning_level: str = "",
    child_likes: Optional[List[str]] = None,
    memory_summary: str = "",
    days_since_last_call: Optional[int] = None,
    family_context: str = "",
) -> KidsSessionContext:
    """
    Create and register a new session context.
    Always replaces any existing session with the same session_id.
    """
    ctx = KidsSessionContext(
        session_id=session_id,
        persona_id=persona_id,
        character_id=character_id,
        language=language,
        persona_version=persona_version,
        static_prefix=static_prefix,
        child_name=child_name,
        child_age=child_age,
        learning_level=learning_level,
        child_likes=child_likes or [],
        memory_summary=memory_summary,
        days_since_last_call=days_since_last_call,
        family_context=family_context,
    )
    _SESSION_CACHE[session_id] = ctx
    logger.info(
        f"[SessionContext] Created | session='{session_id}' persona='{persona_id}' "
        f"character='{character_id}' lang='{language}' | "
        f"static_prefix={len(static_prefix)} chars | child='{child_name}'"
    )
    return ctx


def get_session(session_id: str) -> Optional[KidsSessionContext]:
    """Retrieve existing session context, or None if not found."""
    return _SESSION_CACHE.get(session_id)


def update_activity(
    session_id: str,
    activity: str,
    activity_state: Optional[dict] = None,
) -> None:
    """
    Update the current activity and runtime state for a session.
    Called deterministically by tool functions — no LLM call needed.
    """
    ctx = _SESSION_CACHE.get(session_id)
    if ctx:
        ctx.current_activity = activity
        if activity_state:
            ctx.activity_state.update(activity_state)
        ctx.last_updated = time.time()
        logger.debug(
            f"[SessionContext] Activity updated | session='{session_id}' "
            f"activity='{activity}' state={activity_state}"
        )


def update_character(
    session_id: str,
    character_id: str,
    new_static_prefix: str,
) -> None:
    """
    Rebuild static prefix after a character switch.
    Called when switch_active_character tool fires.
    """
    ctx = _SESSION_CACHE.get(session_id)
    if ctx:
        old_char = ctx.character_id
        ctx.character_id = character_id
        ctx.static_prefix = new_static_prefix
        ctx.last_updated = time.time()
        logger.info(
            f"[SessionContext] Character switched | session='{session_id}' "
            f"'{old_char}' -> '{character_id}' | new_prefix={len(new_static_prefix)} chars"
        )


def get_current_activity(session_id: str) -> str:
    """Return the current activity name for a session (used for tool filtering)."""
    ctx = _SESSION_CACHE.get(session_id)
    return ctx.current_activity if ctx else ""


def close_session(session_id: str) -> None:
    """Remove session from cache on call end to free memory."""
    if session_id in _SESSION_CACHE:
        ctx = _SESSION_CACHE.pop(session_id)
        duration = round(time.time() - ctx.created_at, 1)
        logger.info(
            f"[SessionContext] Closed | session='{session_id}' "
            f"duration={duration}s | character='{ctx.character_id}'"
        )


def cleanup_stale_sessions(max_age_seconds: float = 7200.0) -> int:
    """
    Remove sessions that haven't been updated in max_age_seconds (default 2 hours).
    Should be called periodically or at worker startup.
    Returns count of sessions removed.
    """
    now = time.time()
    stale = [
        sid for sid, ctx in _SESSION_CACHE.items()
        if (now - ctx.last_updated) > max_age_seconds
    ]
    for sid in stale:
        _SESSION_CACHE.pop(sid, None)
    if stale:
        logger.info(f"[SessionContext] Cleaned up {len(stale)} stale sessions.")
    return len(stale)


def active_session_count() -> int:
    """Return the number of currently active sessions in cache."""
    return len(_SESSION_CACHE)
