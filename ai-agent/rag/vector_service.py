"""
ai-agent/rag/vector_service.py
Semantic Embedding & Vector Search (RAG) service for Puruva Kids.
"""

from __future__ import annotations

import hashlib
import logging
import math
import os
from typing import Any, Dict, List, Optional

import aiohttp

logger = logging.getLogger("puruva.rag")
API_BASE_URL = os.getenv("PURUVA_API_BASE_URL", "http://localhost:5063").rstrip("/")
VECTOR_DIM = 768


def _fallback_embedding(text: str, dim: int = VECTOR_DIM) -> List[float]:
    """Deterministic normalized 768-d fallback vector when no external embedding key is configured."""
    vec = [0.0] * dim
    tokens = [t for t in text.lower().split() if t]
    if not tokens:
        return vec
    for tok in tokens:
        digest = hashlib.sha256(tok.encode("utf-8")).digest()
        idx = int.from_bytes(digest[:2], "big") % dim
        sign = 1.0 if (digest[2] % 2 == 0) else -1.0
        vec[idx] += sign
    norm = math.sqrt(sum(v * v for v in vec)) or 1.0
    return [round(v / norm, 6) for v in vec]


async def embed_text(text: str) -> List[float]:
    """Generate a 768-dim embedding vector using Gemini text-embedding-004 or deterministic fallback."""
    api_key = os.getenv("GEMINI_API_KEY") or os.getenv("GOOGLE_API_KEY")
    if api_key and text.strip():
        url = f"https://generativelanguage.googleapis.com/v1beta/models/text-embedding-004:embedContent?key={api_key}"
        payload = {
            "model": "models/text-embedding-004",
            "content": {"parts": [{"text": text[:4000]}]},
        }
        try:
            async with aiohttp.ClientSession() as session:
                async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=8)) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        values = data.get("embedding", {}).get("values")
                        if isinstance(values, list) and len(values) == VECTOR_DIM:
                            return values
        except Exception as e:
            logger.warning(f"[VectorService] Gemini embedContent failed, using fallback: {e}")
    return _fallback_embedding(text)


async def index_item(
    source_type: str,
    source_id: str,
    title: str,
    content_text: str,
) -> Dict[str, Any]:
    """Embed and upsert a kids knowledge item into PostgreSQL pgvector."""
    embedding = await embed_text(f"{title}\n{content_text}")
    url = f"{API_BASE_URL}/api/kids/rag/index"
    payload = {
        "sourceType": source_type,
        "sourceId": source_id,
        "title": title,
        "contentText": content_text,
        "embedding": embedding,
    }
    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=8)) as resp:
                if resp.status == 200:
                    return await resp.json()
    except Exception as e:
        logger.warning(f"[VectorService] index_item failed: {e}")
    return {"success": False}


async def semantic_search(
    query: str,
    top_k: int = 3,
    min_score: float = 0.45,
) -> List[Dict[str, Any]]:
    """Embed a child's query and run cosine-similarity search against pgvector."""
    query_vec = await embed_text(query)
    url = f"{API_BASE_URL}/api/kids/rag/search"
    payload = {
        "queryEmbedding": query_vec,
        "topK": top_k,
        "minScore": min_score,
    }
    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=8)) as resp:
                if resp.status == 200:
                    data = await resp.json()
                    return list(data.get("matches") or [])
    except Exception as e:
        logger.warning(f"[VectorService] semantic_search failed: {e}")
    return []
