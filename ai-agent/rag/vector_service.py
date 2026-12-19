"""
ai-agent/rag/vector_service.py
Semantic Embedding & Vector Search (RAG) service for Puruva Kids.

Embedding provider + API key come from the Admin-managed DB table `ai_provider_pool`
(service_type = 'embedding', active + default/sort_order first). No key is read from
code, URL query strings or required in docker-compose. `GEMINI_API_KEY` / `GOOGLE_API_KEY`
env vars are only an optional last-resort fallback.

If no real embedding is available we DO NOT store or search with fake hash vectors
(they are not semantic and are incompatible with real embeddings); indexing is skipped
and search returns no matches, with a clear log line.
"""

from __future__ import annotations

import logging
import math
import os
import time
from typing import Any, Dict, List, Optional

import aiohttp

logger = logging.getLogger("puruva.rag")
API_BASE_URL = (
    os.getenv("HELLO_API_URL") or os.getenv("PURUVA_API_BASE_URL") or "http://api:8080"
).rstrip("/")
AI_SERVICE_TOKEN = os.getenv("AI_SERVICE_TOKEN", "")


def _service_headers() -> Dict[str, str]:
    return {"X-Service-Token": AI_SERVICE_TOKEN} if AI_SERVICE_TOKEN else {}
VECTOR_DIM = int(os.getenv("EMBEDDING_DIM", "768"))  # matches kids_knowledge_vectors, ai_answer_cache, ai_conversation_memory vector(768)
DEFAULT_GEMINI_MODEL = "gemini-embedding-001"
AI_BRAIN_URL = (os.getenv("AI_AGENT_HTTP_URL") or os.getenv("AI_BRAIN_URL") or "http://ai-brain:8090").rstrip("/")
_PROVIDER_CACHE_TTL_SEC = 60.0

_provider_cache: Dict[str, Any] = {"at": 0.0, "items": []}


async def _active_embedding_providers() -> List[Dict[str, Any]]:
    """Active embedding providers from the DB pool (default first, then sort_order). Cached briefly."""
    now = time.monotonic()
    if _provider_cache["items"] and now - _provider_cache["at"] < _PROVIDER_CACHE_TTL_SEC:
        return _provider_cache["items"]

    items: List[Dict[str, Any]] = []
    try:
        from orchestrator.provider_pool_client import ProviderPoolClient

        items = [
            p for p in await ProviderPoolClient.resolve_pool("embedding")
            if (p.get("api_key") or "").strip()
        ]
    except Exception as e:
        logger.warning(f"[VectorService] could not load embedding providers from DB: {e}")

    if not items:
        env_key = os.getenv("GEMINI_API_KEY") or os.getenv("GOOGLE_API_KEY")
        if env_key:
            items = [{"provider": "gemini", "model_name": DEFAULT_GEMINI_MODEL, "api_key": env_key}]

    _provider_cache.update({"at": now, "items": items})
    return items


def _normalize(vec: List[float]) -> List[float]:
    norm = math.sqrt(sum(v * v for v in vec)) or 1.0
    return [v / norm for v in vec]


async def _embed_with_gemini(text: str, model: str, api_key: str) -> Optional[List[float]]:
    model = (model or DEFAULT_GEMINI_MODEL).replace("models/", "")
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:embedContent"
    payload: Dict[str, Any] = {
        "model": f"models/{model}",
        "content": {"parts": [{"text": text[:4000]}]},
    }
    if model != "text-embedding-004":
        payload["outputDimensionality"] = VECTOR_DIM
    headers = {"x-goog-api-key": api_key, "Content-Type": "application/json"}
    async with aiohttp.ClientSession() as session:
        async with session.post(
            url, json=payload, headers=headers, timeout=aiohttp.ClientTimeout(total=8)
        ) as resp:
            if resp.status != 200:
                body = (await resp.text())[:200]
                logger.error(f"[VectorService] Gemini embed HTTP {resp.status} (model={model}): {body}")
                return None
            data = await resp.json()
            values = data.get("embedding", {}).get("values")
            if isinstance(values, list) and len(values) == VECTOR_DIM:
                return _normalize([float(v) for v in values])
            logger.error(
                f"[VectorService] Gemini returned dim={len(values) if isinstance(values, list) else None}, "
                f"expected {VECTOR_DIM} (model={model})"
            )
    return None


async def _embed_local(text: str, is_query: bool = False) -> Optional[List[float]]:
    """Compute a 768-d normalized E5 embedding locally (in-process if loaded, else via ai-brain /embed)."""
    try:
        from rag.retriever import RagRetriever

        embedder = getattr(RagRetriever.get_instance(), "embedder", None)
        if embedder is not None and getattr(embedder, "_dense_model", None) is not None and getattr(embedder, "dim", 0) == VECTOR_DIM:
            vec = embedder.embed_query(text) if is_query else embedder.embed_passage(text)
            if isinstance(vec, list) and len(vec) == VECTOR_DIM:
                return _normalize([float(v) for v in vec])
    except Exception as exc:
        logger.debug(f"[VectorService] in-process dense embedder unavailable, trying HTTP: {exc}")

    for base_url in dict.fromkeys([AI_BRAIN_URL, "http://ai-brain:8090", "http://localhost:8090"]):
        try:
            async with aiohttp.ClientSession() as session:
                async with session.post(
                    f"{base_url}/embed",
                    json={"text": text[:4000], "is_query": is_query},
                    timeout=aiohttp.ClientTimeout(total=4),
                ) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        vals = data.get("embedding") or data.get("vector")
                        if isinstance(vals, list) and len(vals) == VECTOR_DIM:
                            return _normalize([float(v) for v in vals])
        except Exception:
            continue
    return None


async def embed_text(text: str, is_query: bool = False) -> Optional[List[float]]:
    """Return a 768-dim embedding from the active DB-configured provider, or None if unavailable."""
    if not text or not text.strip():
        return None
    for prov in await _active_embedding_providers():
        name = str(prov.get("provider") or "").lower()
        key = str(prov.get("api_key") or "").strip()
        try:
            if name == "local":
                vec = await _embed_local(text, is_query=is_query)
                if vec:
                    return vec
            elif name == "gemini":
                vec = await _embed_with_gemini(text, str(prov.get("model_name") or ""), key)
                if vec:
                    return vec
            else:
                logger.warning(f"[VectorService] embedding provider '{name}' is not supported yet; skipping")
        except Exception as e:
            logger.warning(f"[VectorService] embedding via '{name}' failed, trying next provider: {e}")
    # Safe local E5 fallback if pool fetch returned nothing
    vec = await _embed_local(text, is_query=is_query)
    if vec:
        return vec
    logger.error(
        "[VectorService] No working embedding provider. Add an active 'embedding' provider "
        "in Admin -> AI Models."
    )
    return None


async def index_item(
    source_type: str,
    source_id: str,
    title: str,
    content_text: str,
) -> Dict[str, Any]:
    """Embed and upsert a kids knowledge item into PostgreSQL pgvector."""
    embedding = await embed_text(f"{title}\n{content_text}")
    if not embedding:
        return {"success": False, "error": "no_embedding_provider"}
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
            async with session.post(url, json=payload, headers=_service_headers(), timeout=aiohttp.ClientTimeout(total=8)) as resp:
                if resp.status == 200:
                    return await resp.json()
                logger.warning(f"[VectorService] index_item HTTP {resp.status}")
    except Exception as e:
        logger.warning(f"[VectorService] index_item failed: {e}")
    return {"success": False}


async def semantic_search(
    query: str,
    top_k: int = 3,
    min_score: float = 0.45,
) -> List[Dict[str, Any]]:
    """Embed a child's query and run cosine-similarity search against pgvector."""
    query_vec = await embed_text(query, is_query=True)
    if not query_vec:
        return []
    url = f"{API_BASE_URL}/api/kids/rag/search"
    payload = {
        "queryEmbedding": query_vec,
        "topK": top_k,
        "minScore": min_score,
    }
    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(url, json=payload, headers=_service_headers(), timeout=aiohttp.ClientTimeout(total=8)) as resp:
                if resp.status == 200:
                    data = await resp.json()
                    return list(data.get("matches") or [])
                logger.warning(f"[VectorService] semantic_search HTTP {resp.status}")
    except Exception as e:
        logger.warning(f"[VectorService] semantic_search failed: {e}")
    return []
