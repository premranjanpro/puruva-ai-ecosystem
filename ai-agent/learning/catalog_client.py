"""
learning/catalog_client.py - Central Learning Catalog client for AI Agent.
Strict API-only source of truth: always syncs from api_puruva
(/api/kids/learning/manifest + /api/kids/learning/sync) by catalog_version.
Never reads static local JSON files at runtime.
"""

import json
import logging
import os
from pathlib import Path
from typing import Any, Dict, List, Optional
from services.billing_reporter import get_http_client

logger = logging.getLogger("learning.catalog_client")
API_BASE_URL = os.getenv("API_PURUVA_URL", "http://localhost:5000").rstrip("/")
CACHE_FILE = Path(os.getenv("CATALOG_CACHE_FILE", "data/catalog_cache.json"))
_CACHED_VERSION: int = 0
_CACHED_ITEMS: List[Dict[str, Any]] = []


async def sync_and_cache_catalog() -> List[Dict[str, Any]]:
    global _CACHED_VERSION, _CACHED_ITEMS
    try:
        client = get_http_client()
        m_resp = await client.get(f"{API_BASE_URL}/api/kids/learning/manifest")
        m_resp.raise_for_status()
        ver = int(m_resp.json().get("catalog_version") or 0)
        if ver > 0 and ver == _CACHED_VERSION and _CACHED_ITEMS:
            return _CACHED_ITEMS

        s_resp = await client.get(f"{API_BASE_URL}/api/kids/learning/sync")
        s_resp.raise_for_status()
        items = list(s_resp.json().get("items") or [])
        _CACHED_VERSION = ver
        _CACHED_ITEMS = items
        CACHE_FILE.parent.mkdir(parents=True, exist_ok=True)
        CACHE_FILE.write_text(json.dumps({"catalog_version": ver, "items": items}), encoding="utf-8")
        return items
    except Exception as exc:
        logger.warning(f"[CatalogClient] Sync fallback to local cache: {exc}")
        if CACHE_FILE.exists():
            data = json.loads(CACHE_FILE.read_text(encoding="utf-8"))
            return list(data.get("items") or [])
        return _CACHED_ITEMS


def get_full_alphabet_deck(items: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
    """Returns the complete A-Z (26-letter) deck sorted A..Z, never truncated to A-D."""
    deck = [it for it in items if it.get("topic") == "alphabet" or str(it.get("id", "")).startswith("alpha_")]
    return sorted(deck, key=lambda x: str(x.get("id", "")))


def find_by_voice_command(items: List[Dict[str, Any]], utterance: str) -> Optional[Dict[str, Any]]:
    """Matches a spoken command (e.g. 'open taj mahal pic', 'taj mahal kholo') directly to a catalog item."""
    text = (utterance or "").strip().lower()
    if not text:
        return None
    for it in items:
        payload = it.get("payload") or {}
        if isinstance(payload, str):
            try:
                payload = json.loads(payload)
            except Exception:
                payload = {}
        commands = payload.get("ai_commands") or []
        for cmd in commands:
            c = str(cmd).strip().lower()
            if c and c in text:
                return it
    return None


async def fetch_learning_items(
    subject: Optional[str] = None,
    tag: Optional[str] = None,
    age: Optional[int] = None,
    class_level: Optional[str] = None,
) -> List[Dict[str, Any]]:
    params: Dict[str, Any] = {}
    if subject:
        params["subject"] = subject
    if tag:
        params["tag"] = tag
    if age is not None:
        params["age"] = age
    if class_level:
        params["class_level"] = class_level

    try:
        client = get_http_client()
        resp = await client.get(f"{API_BASE_URL}/api/kids/learning/sync", params=params)
        resp.raise_for_status()
        data = resp.json()
        return list(data.get("items") or [])
    except Exception as exc:
        logger.warning(f"[CatalogClient] Failed to fetch learning items: {exc}")
        return []
