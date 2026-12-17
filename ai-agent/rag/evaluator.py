"""Automated RAG Evaluation (Hit@3, MRR, Avg Rerank Score) on golden kid queries."""

from typing import Any, Dict, List


GOLDEN_EVAL_SET: List[Dict[str, str]] = [
    {"query": "lion jungle king", "expected_keyword": "lion"},
    {"query": "A for apple", "expected_keyword": "apple"},
    {"query": "baadal kaise bante hain", "expected_keyword": "baadal"},
    {"query": "good habit brush teeth", "expected_keyword": "brush"},
    {"query": "counting numbers 1 to 10", "expected_keyword": "one"},
]


def evaluate_rag(retriever: Any, top_k: int = 3) -> Dict[str, Any]:
    hits = 0
    mrr_sum = 0.0
    score_sum = 0.0
    details: List[Dict[str, Any]] = []

    for case in GOLDEN_EVAL_SET:
        q = case["query"]
        kw = case["expected_keyword"].lower()
        rr = retriever.retrieve_with_rerank(q, category="kids", stage1_k=10, final_k=top_k, min_score=0.10)
        reranked = rr.get("reranked") or []

        rank = 0
        top_score = 0.0
        for idx, item in enumerate(reranked, start=1):
            if idx == 1:
                top_score = float(item.get("rerank_score", 0.0) or 0.0)
            blob = f"{item.get('title', '')} {item.get('text', '')}".lower()
            if kw in blob and rank == 0:
                rank = idx

        if rank > 0:
            hits += 1
            mrr_sum += 1.0 / rank
        score_sum += top_score

        details.append({
            "query": q,
            "expected_keyword": kw,
            "hit": rank > 0,
            "rank": rank,
            "top_score": round(top_score, 4),
            "citations": [
                {
                    "item_id": x.get("item_id") or x.get("id", ""),
                    "title": x.get("title", ""),
                    "rerank_score": x.get("rerank_score", 0),
                }
                for x in reranked
            ],
        })

    n = max(1, len(GOLDEN_EVAL_SET))
    return {
        "total_queries": len(GOLDEN_EVAL_SET),
        "hit_at_3": round(hits / n, 4),
        "mrr": round(mrr_sum / n, 4),
        "avg_top_rerank_score": round(score_sum / n, 4),
        "details": details,
    }
