"""Real-time activity state & instant TTS interrupt handler for games, drawing, and puzzles."""
from typing import Optional, Dict, Any


def handle_activity_event(
    event: Dict[str, Any],
    session_state: Any = None,
    cancel_tts_fn=None,
) -> Optional[str]:
    """
    Process a LiveKit data-channel activity event.
    - On 'ended' or 'closed': immediately cancel active TTS, clear active_activity,
      and return a 1-sentence closing reaction (or None if silently closed).
    - On micro-move: return a short 1-sentence encouragement.
    """
    activity = str(event.get("activity") or "").lower()
    status = str(event.get("status") or "").lower()
    summary = str(event.get("summary") or "")

    if status in ("ended", "closed", "completed"):
        if callable(cancel_tts_fn):
            cancel_tts_fn()
        if session_state is not None and hasattr(session_state, "active_activity"):
            session_state.active_activity = None
        if status == "closed":
            return None
        if activity == "game":
            return f"Wah, game complete! {summary}".strip()
        if activity == "drawing":
            return "Bahut sundar drawing banayi aapne! ⭐"
        if activity == "puzzle":
            return "Shabash! Puzzle solve ho gaya! 🎉"
        return "Shabash! Bahut badhiya kiya!"

    if status == "move":
        return "Good move! Aage badho!"

    return None
