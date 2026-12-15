"""
context_engine/tool_selector.py - Non-destructive per-turn Dynamic Tool Selector.

Selects up to `max_tools` tools per turn combining:
  1. always_on tools (disconnect_call, award_stars_and_celebrate, set_character_emotion)
  2. sticky tools for any active puzzle/quiz/skill
  3. SKILL_TOOL_MAP[active_skill]
  4. keyword/lexical relevance matches across the full catalog

Crucially, `build_subset_fnc_ctx()` returns a lightweight FunctionContext proxy without
ever mutating the parent session's `_fncs` dictionary.
"""

from __future__ import annotations

import logging
import re
from typing import Any, Dict, List, Optional, Sequence, Set

from context_engine.tool_catalog import (
    ALWAYS_ON_TOOLS,
    STICKY_ACTIVITY_TOOLS,
    ToolCatalog,
    get_tool_catalog,
)
from skills.registry import SKILL_TOOL_MAP

logger = logging.getLogger("context_engine.tool_selector")

DEFAULT_VOICE_CORE_TOOLS: List[str] = [
    "show_alphabet_flashcard",
    "narrate_story",
    "play_tic_tac_toe",
    "start_visual_image_quiz",
    "evaluate_visual_quiz_answer",
    "start_jigsaw_puzzle",
    "start_photo_memory_game",
    "award_stars_and_celebrate",
]


def select_tools_for_turn(
    fnc_ctx: Any,
    user_text: str = "",
    active_skill: str = "",
    has_active_puzzle: bool = False,
    max_tools: int = 9,
    catalog_key: str = "default",
) -> List[str]:
    """Deterministically rank and select up to `max_tools` tools for this turn."""
    fncs: Dict[str, Any] = getattr(fnc_ctx, "_fncs", None) or {}
    if not fncs or len(fncs) <= max_tools:
        return list(fncs.keys())

    catalog: ToolCatalog = get_tool_catalog(fnc_ctx, cache_key=catalog_key)
    selected: List[str] = []
    seen: Set[str] = set()

    def _add(name: str) -> None:
        if name in fncs and name not in seen and len(selected) < max_tools:
            seen.add(name)
            selected.append(name)

    # 1. Always-on core controls (<= 3)
    for t in sorted(ALWAYS_ON_TOOLS):
        _add(t)

    # 2. Sticky activity tools if a quiz/puzzle/game is active
    skill_norm = (active_skill or "").strip().lower()
    if has_active_puzzle:
        for t in ("evaluate_visual_quiz_answer", "start_jigsaw_puzzle", "ask_kids_riddle"):
            _add(t)
    if skill_norm in STICKY_ACTIVITY_TOOLS:
        for t in sorted(STICKY_ACTIVITY_TOOLS[skill_norm]):
            _add(t)

    # 3. SKILL_TOOL_MAP allow-list for the classified skill
    for t in SKILL_TOOL_MAP.get(skill_norm, []):
        _add(t)

    # 4. Lexical / intent scoring across the remaining catalog tools
    query_tokens = set(re.findall(r"[a-z0-9]{2,}", (user_text or "").lower()))
    if query_tokens:
        scored: List[tuple[int, str]] = []
        for name, meta in catalog.tools.items():
            if name in seen:
                continue
            overlap = len(query_tokens & meta.tokens)
            if overlap > 0:
                scored.append((overlap, name))
        scored.sort(key=lambda item: (-item[0], item[1]))
        for _, name in scored[:3]:
            _add(name)

    # 5. Pad remaining slots with default voice core tools
    for t in DEFAULT_VOICE_CORE_TOOLS:
        _add(t)

    return selected


def build_subset_fnc_ctx(fnc_ctx: Any, selected_names: Sequence[str]) -> Any:
    """
    Return a non-destructive FunctionContext view containing only `selected_names`.
    Never mutates `fnc_ctx._fncs`.
    """
    if fnc_ctx is None:
        return None
    fncs: Dict[str, Any] = getattr(fnc_ctx, "_fncs", None) or {}
    if not fncs:
        return fnc_ctx

    from livekit.agents import llm

    class _ToolSubsetContext(llm.FunctionContext):
        def __init__(self, subset_fncs: Dict[str, Any]) -> None:
            # Skip super().__init__() method reflection; reuse already-bound FunctionInfo entries
            self._fncs = subset_fncs

    subset = {name: fncs[name] for name in selected_names if name in fncs}
    if not subset:
        return fnc_ctx
    return _ToolSubsetContext(subset)


# Alias exposed cleanly for imports
ToolSubsetContext = build_subset_fnc_ctx
