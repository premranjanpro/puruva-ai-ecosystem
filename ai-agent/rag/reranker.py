"""
rag/reranker.py - Stage-2 Hybrid Reranker for Multilingual Kids RAG.
Re-scores Stage-1 bi-encoder candidates using semantic similarity, lexical overlap,
and domain-intent alignment (draw/pic/story/quiz/curiosity), returning full before/after trace.
"""

import re
from typing import Any, Dict, List


_INTENT_BOOSTS = {
    "drawing_sketch": ("draw", "drawing", "sketch", "paint", "color", "colour", "ड्राइंग", "बनाओ", "रंग"),
    "quiz": ("pic", "photo", "image", "quiz", "pehchano", "tasveer", "पिड़", "फोटो", "दिखाओ", "क्विज़"),
    "story": ("story", "kahani", "kissa", "कहानी"),
    "place": ("place", "taj", "mahal", "fort", "temple", "safari", "घूमने"),
    "habit": ("habit", "brush", "sleep", "aadat", "आदत"),
    "curiosity": ("why", "kyun", "kya", "kaise", "traffic", "rainbow", "water", "क्यों", "कैसे"),
}


class HybridReranker:
    """Stateless Stage-2 reranker producing auditable before/after rank telemetry."""

    @staticmethod
    def rerank(
        query: str,
        candidates: List[Dict[str, Any]],
        top_k: int = 3,
    ) -> Dict[str, Any]:
        if not candidates:
            return {"stage1": [], "reranked": [], "selected": []}

        q_low = (query or "").lower().strip()
        q_tokens = {t for t in re.findall(r"\w+", q_low) if len(t) >= 2}

        stage1_trace: List[Dict[str, Any]] = []
        scored: List[Dict[str, Any]] = []

        for idx, cand in enumerate(candidates, start=1):
            meta = cand.get("metadata") or {}
            stype = str(meta.get("source_type") or "study")
            doc_id = str(cand.get("doc_id") or "")
            text = str(cand.get("text") or "")
            vec_score = float(cand.get("score") or 0.0)

            text_low = text.lower()
            doc_tokens = set(re.findall(r"\w+", text_low))
            overlap = len(q_tokens & doc_tokens) / max(1, len(q_tokens)) if q_tokens else 0.0

            intent_bonus = 0.0
            for target_type, kws in _INTENT_BOOSTS.items():
                if stype == target_type and any(k in q_low for k in kws):
                    intent_bonus = 0.15
                    break

            meta = cand.get("metadata") if isinstance(cand.get("metadata"), dict) else {}
            item_id = str(cand.get("item_id") or meta.get("item_id") or doc_id)
            title = str(cand.get("title") or meta.get("title") or "")

            rerank_score = round(min(1.0, (vec_score * 0.72) + (overlap * 0.18) + intent_bonus), 4)

            stage1_trace.append({
                "rank_before": idx,
                "doc_id": doc_id,
                "item_id": item_id,
                "title": title,
                "source_type": stype,
                "vector_score": round(vec_score, 4),
                "text_preview": text[:140],
            })
            scored.append({
                **cand,
                "rank_before": idx,
                "doc_id": doc_id,
                "item_id": item_id,
                "title": title,
                "source_type": stype,
                "vector_score": round(vec_score, 4),
                "rerank_score": rerank_score,
                "text_preview": text[:140],
            })

        scored.sort(key=lambda x: x["rerank_score"], reverse=True)
        reranked_trace: List[Dict[str, Any]] = []
        for new_idx, item in enumerate(scored, start=1):
            is_sel = new_idx <= top_k
            item["rank_after"] = new_idx
            item["selected"] = is_sel
            reranked_trace.append({
                "rank_before": item["rank_before"],
                "rank_after": new_idx,
                "doc_id": item["doc_id"],
                "item_id": item["item_id"],
                "title": item["title"],
                "source_type": item["source_type"],
                "vector_score": item["vector_score"],
                "rerank_score": item["rerank_score"],
                "selected": is_sel,
                "text_preview": item["text_preview"],
            })

        return {
            "stage1": stage1_trace,
            "reranked": reranked_trace,
            "selected": [x for x in scored[:top_k]],
        }
