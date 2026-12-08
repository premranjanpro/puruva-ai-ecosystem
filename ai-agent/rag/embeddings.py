"""
rag/embeddings.py - Deterministic Multilingual Semantic Vectorizer.
Supports:
  1. Optional dense multilingual embeddings via sentence-transformers (paraphrase-multilingual-MiniLM-L12-v2)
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

VECTOR_DIM = 128


def _stable_hash(token: str) -> int:
    """Process-independent deterministic hash using CRC32."""
    return zlib.crc32(token.encode("utf-8"))


class FastSemanticEmbedder:
    """Semantic vectorizer for local RAG and PostgreSQL vector retrieval."""

    def __init__(self, dim: int = VECTOR_DIM):
        self.dim = dim
        self._dense_model: Optional[object] = None
        if os.getenv("USE_DENSE_EMBEDDINGS", "false").lower() == "true":
            try:
                from sentence_transformers import SentenceTransformer  # type: ignore

                model_name = os.getenv("EMBEDDING_MODEL", "paraphrase-multilingual-MiniLM-L12-v2")
                self._dense_model = SentenceTransformer(model_name)
                self.dim = self._dense_model.get_sentence_embedding_dimension()
                logger.info(f"[Embeddings] Loaded dense model '{model_name}' (dim={self.dim})")
            except Exception as exc:
                logger.warning(f"[Embeddings] Dense model unavailable, using deterministic local embedder: {exc}")

    def embed_text(self, text: str) -> List[float]:
        """Generates a normalized dense vector of length `self.dim` for input text."""
        if not text:
            return [0.0] * self.dim

        if self._dense_model is not None:
            vec_np = self._dense_model.encode(text, normalize_embeddings=True)  # type: ignore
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
