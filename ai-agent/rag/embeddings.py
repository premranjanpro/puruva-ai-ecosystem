"""
rag/embeddings.py - Deterministic Multilingual Semantic Vectorizer.
Supports:
  1. Optional dense multilingual embeddings via sentence-transformers (intfloat/multilingual-e5-base, 768-dim)
     when USE_DENSE_EMBEDDINGS=true and sentence-transformers is installed.
  2. Deterministic CRC32-hashed sub-word & bi-gram semantic vectors (offline-safe, zero-dependency,
     consistent across process restarts for PostgreSQL persistence).
"""

import logging
import math
import os
import re
import zlib
from typing import List, Optional

logger = logging.getLogger("rag.embeddings")

VECTOR_DIM = int(os.getenv("EMBEDDING_DIM", "768"))


class EmbeddingUnavailableError(RuntimeError):
    """Raised in production when the configured semantic embedding model fails to load."""


def _is_production_env() -> bool:
    env = (
        os.getenv("ENVIRONMENT")
        or os.getenv("APP_ENV")
        or os.getenv("ASPNETCORE_ENVIRONMENT")
        or os.getenv("NODE_ENV")
        or ""
    ).strip().lower()
    return env in ("prod", "production") or os.getenv("REQUIRE_DENSE_EMBEDDINGS", "false").lower() == "true"


def _stable_hash(token: str) -> int:
    """Process-independent deterministic hash using CRC32 (dev/offline CI only)."""
    return zlib.crc32(token.encode("utf-8"))


class FastSemanticEmbedder:
    """Semantic vectorizer supporting local SentenceTransformer models (e5 / MiniLM).

    In production (or when REQUIRE_DENSE_EMBEDDINGS=true), a failure to load the
    dense model raises EmbeddingUnavailableError and emits a CRITICAL alert instead
    of silently falling back to non-semantic CRC32 hash vectors.
    """

    def __init__(self, dim: int = VECTOR_DIM, allow_hash_fallback: Optional[bool] = None):
        self.dim = dim
        self._dense_model: Optional[object] = None
        self._model_name = os.getenv("EMBEDDING_MODEL", "intfloat/multilingual-e5-base")
        self._is_e5 = "e5" in self._model_name.lower()
        self._is_prod = _is_production_env()
        self._allow_hash = (not self._is_prod) if allow_hash_fallback is None else allow_hash_fallback

        use_dense = os.getenv("USE_DENSE_EMBEDDINGS", "false").lower() == "true"
        if self._is_prod and not use_dense and not self._allow_hash:
            msg = (
                f"🚨 [EMBEDDING ALERT] Production requires dense semantic embeddings "
                f"(model='{self._model_name}'), but USE_DENSE_EMBEDDINGS is not enabled."
            )
            logger.critical(msg)
            raise EmbeddingUnavailableError(msg)

        if use_dense:
            try:
                from sentence_transformers import SentenceTransformer  # type: ignore

                self._dense_model = SentenceTransformer(self._model_name)
                self.dim = self._dense_model.get_sentence_embedding_dimension()
                logger.info(
                    f"[Embeddings] Loaded dense model '{self._model_name}' (dim={self.dim}, e5_prefix={self._is_e5})"
                )
            except Exception as exc:
                alert_msg = (
                    f"🚨 [EMBEDDING ALERT] Failed to load dense model '{self._model_name}': {exc}"
                )
                if not self._allow_hash:
                    logger.critical(alert_msg)
                    raise EmbeddingUnavailableError(alert_msg) from exc
                logger.warning(f"{alert_msg} — using deterministic local hash embedder (non-prod only).")

    @property
    def is_dense(self) -> bool:
        return self._dense_model is not None

    @property
    def embedding_space(self) -> str:
        """Unique model+dimension namespace so incompatible vector spaces are never mixed."""
        if self._dense_model is not None:
            return f"dense:{self._model_name}:{self.dim}"
        return f"hash:crc32:{self.dim}"

    def embed_query(self, text: str) -> List[float]:
        """Embeds a search query (automatically applies E5 'query: ' prefix when using E5 models)."""
        return self.embed_text(text, is_query=True)

    def embed_passage(self, text: str) -> List[float]:
        """Embeds an indexed document/passage (automatically applies E5 'passage: ' prefix when using E5 models)."""
        return self.embed_text(text, is_query=False)

    def embed_passages(self, texts: List[str], batch_size: int = 64) -> List[List[float]]:
        """Batch-encodes passages in a single SentenceTransformer pass to avoid startup CPU stalls."""
        if not texts:
            return []
        if self._dense_model is not None:
            payloads = [f"passage: {t}" if (self._is_e5 and t) else (t or "") for t in texts]
            vecs_np = self._dense_model.encode(  # type: ignore
                payloads,
                batch_size=batch_size,
                normalize_embeddings=True,
                show_progress_bar=False,
            )
            out: List[List[float]] = []
            for idx, row in enumerate(vecs_np):
                out.append([float(x) for x in row] if texts[idx] else [0.0] * self.dim)
            return out
        return [self.embed_passage(t) for t in texts]

    def embed_text(self, text: str, is_query: bool = False) -> List[float]:
        """Generates a normalized dense vector of length `self.dim` for input text."""
        if not text:
            return [0.0] * self.dim

        if self._dense_model is not None:
            payload = f"{'query' if is_query else 'passage'}: {text}" if self._is_e5 else text
            vec_np = self._dense_model.encode(payload, normalize_embeddings=True)  # type: ignore
            return [float(x) for x in vec_np]

        vec = [0.0] * self.dim
        clean = text.lower().strip()
        words = re.findall(r"\w+", clean)

        # 1. Word hashing with position & length weighting
        for idx, word in enumerate(words):
            w_len = len(word)
            h1 = _stable_hash(word) % self.dim
            vec[h1] += 1.0 + 0.1 * min(w_len, 8)

            # Bi-grams for local context
            if idx > 0:
                bigram = f"{words[idx - 1]}_{word}"
                h2 = _stable_hash(bigram) % self.dim
                vec[h2] += 1.5

            # Subword 3-grams for Hindi / Hinglish morphological variance
            if len(word) >= 3:
                for i in range(len(word) - 2):
                    trigram = word[i : i + 3]
                    h3 = _stable_hash(trigram) % self.dim
                    vec[h3] += 0.5

        # 2. L2 Normalization (for exact cosine similarity via dot product)
        norm = math.sqrt(sum(x * x for x in vec))
        if norm > 1e-9:
            vec = [x / norm for x in vec]
        else:
            vec = [0.0] * self.dim

        return vec

    @staticmethod
    def cosine_similarity(vec_a: List[float], vec_b: List[float]) -> float:
        """Dot product of two L2-normalized vectors."""
        if len(vec_a) != len(vec_b):
            return 0.0
        return sum(a * b for a, b in zip(vec_a, vec_b))
