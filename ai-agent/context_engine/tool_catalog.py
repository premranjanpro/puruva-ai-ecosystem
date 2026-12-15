"""
context_engine/tool_catalog.py - Startup Tool Discovery Catalog + Redis/Memory Cache.

Extracts tool metadata (name, description, args, skill tags, always_on/sticky markers),
computes a deterministic catalog_hash, and caches discovery so repeated sessions do not
rebuild schemas or re-run MCP subprocess discovery.
"""

from __future__ import annotations

import hashlib
import json
import logging
import os
import re
import time
from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional, Set

from skills.registry import SKILL_TOOL_MAP

logger = logging.getLogger("context_engine.tool_catalog")

ALWAYS_ON_TOOLS: Set[str] = {
    "disconnect_call",
    "award_stars_and_celebrate",
    "set_character_emotion",
}

STICKY_ACTIVITY_TOOLS: Dict[str, Set[str]] = {
    "quiz": {"start_visual_image_quiz", "evaluate_visual_quiz_answer"},
    "puzzle": {"start_jigsaw_puzzle", "ask_kids_riddle"},
    "math": {"teach_maths_tables", "start_visual_image_quiz"},
    "english": {"show_alphabet_flashcard", "start_visual_image_quiz"},
    "hindi": {"show_alphabet_flashcard", "start_visual_image_quiz"},
    "story": {"narrate_story"},
    "jungle": {"start_visual_image_quiz", "evaluate_visual_quiz_answer", "ask_kids_riddle"},
    "zoo": {"start_visual_image_quiz", "evaluate_visual_quiz_answer"},
}


@dataclass(frozen=True)
class ToolMetadata:
    name: str
    description: str
    tokens: frozenset[str]
    skills: tuple[str, ...] = field(default_factory=tuple)
    always_on: bool = False


class ToolCatalog:
    """In-memory + Redis-cached metadata catalog of tools available on a FunctionContext."""

    def __init__(self, tools: Dict[str, ToolMetadata], catalog_hash: str) -> None:
        self.tools = tools
        self.catalog_hash = catalog_hash
        self.built_at = time.monotonic()

    @classmethod
    def from_fnc_ctx(cls, fnc_ctx: Any) -> "ToolCatalog":
        fncs = getattr(fnc_ctx, "_fncs", None) or {}
        # Reverse index tool_name -> list of skills from SKILL_TOOL_MAP
        tool_to_skills: Dict[str, List[str]] = {}
        for skill_id, tnames in SKILL_TOOL_MAP.items():
            for tname in tnames:
                tool_to_skills.setdefault(tname, []).append(skill_id)

        items: Dict[str, ToolMetadata] = {}
        hash_parts: List[str] = []

        for name in sorted(fncs.keys()):
            info = fncs[name]
            desc = str(getattr(info, "description", "") or "")
            args = getattr(info, "arguments", {}) or {}
            arg_sig = ",".join(sorted(args.keys()))
            token_src = f"{name.replace('_', ' ')} {desc} {arg_sig}".lower()
            tokens = frozenset(re.findall(r"[a-z0-9]{2,}", token_src))
            skills = tuple(sorted(tool_to_skills.get(name, [])))
            items[name] = ToolMetadata(
                name=name,
                description=desc,
                tokens=tokens,
                skills=skills,
                always_on=(name in ALWAYS_ON_TOOLS),
            )
            hash_parts.append(f"{name}:{arg_sig}:{hashlib.md5(desc.encode('utf-8')).hexdigest()[:8]}")

        catalog_hash = hashlib.sha256("|".join(hash_parts).encode("utf-8")).hexdigest()[:16]
        return cls(tools=items, catalog_hash=catalog_hash)

    def to_cache_payload(self) -> List[Dict[str, Any]]:
        return [
            {
                "name": m.name,
                "description": m.description[:240],
                "skills": list(m.skills),
                "always_on": m.always_on,
            }
            for m in self.tools.values()
        ]


_CATALOG_CACHE: Dict[str, ToolCatalog] = {}
_REDIS_SYNCED_HASHES: Set[str] = set()


def get_tool_catalog(fnc_ctx: Any, cache_key: str = "default") -> ToolCatalog:
    """Return cached ToolCatalog for this tool surface (rebuilds only if tool count changes)."""
    fncs = getattr(fnc_ctx, "_fncs", None) or {}
    existing = _CATALOG_CACHE.get(cache_key)
    if existing is not None and len(existing.tools) == len(fncs):
        return existing

    catalog = ToolCatalog.from_fnc_ctx(fnc_ctx)
    _CATALOG_CACHE[cache_key] = catalog
    logger.info(f"[ToolCatalog] Cached {len(catalog.tools)} tools (key={cache_key}, hash={catalog.catalog_hash})")
    return catalog


async def sync_catalog_to_redis(catalog: ToolCatalog) -> None:
    """Persist catalog discovery metadata to Redis (24h TTL) once per catalog_hash."""
    if catalog.catalog_hash in _REDIS_SYNCED_HASHES:
        return
    redis_url = os.getenv("REDIS_URL", "").strip()
    if not redis_url:
        return
    try:
        import redis.asyncio as aioredis

        client = aioredis.from_url(redis_url, decode_responses=True, socket_connect_timeout=0.5, socket_timeout=0.5)
        try:
            await client.set(
                f"tools:catalog:{catalog.catalog_hash}",
                json.dumps(catalog.to_cache_payload(), ensure_ascii=False),
                ex=86400,
            )
            _REDIS_SYNCED_HASHES.add(catalog.catalog_hash)
        finally:
            await client.aclose()
    except Exception:
        pass
