"""
learning/catalog_client.py - Central Learning Catalog client for AI Agent.
Fetches published content filtered by subject, tag, age, and class_level
from api_puruva (/api/kids/learning/sync) with Redis caching.
"""

import logging
import os
from typing import Any, Dict, List, Optional
from services.billing_reporter import get_http_client

logger = logging.getLogger("learning.catalog_client")
API_BASE_URL = os.getenv("API_PURUVA_URL", "http://localhost:5000").rstrip("/")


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
