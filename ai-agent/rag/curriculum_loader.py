"""
rag/curriculum_loader.py - API-First Age-Graded Study Material Loader.
Loads standardized study units live from PostgreSQL via KidsContentClient (zero static JSON files).
"""

import json
from typing import Any, Dict, List, Optional
from mcp_server.kids_content_client import KidsContentClient


class CurriculumLoader:
    """Loads and filters age-graded study material for Puruva Kids from PostgreSQL API sync."""

    def __init__(self, data_dir: Optional[str] = None):
        self.client = KidsContentClient.get_instance()

    def load_all_lessons(self) -> List[Dict[str, Any]]:
        self.client.sync_fetch_blocking()
        lessons: List[Dict[str, Any]] = []

        for idx, item in enumerate(self.client._alphabets):
            lessons.append({
                "topic_id": f"eng_alpha_{idx}_{item.get('letter', '')}",
                "subject": "english",
                "age_band": "3-5",
                "godot_world": "school",
                "title": f"Letter {item.get('letter', '')} - {item.get('word_en', '')}",
                "content": json.dumps(item, ensure_ascii=False),
            })

        for idx, item in enumerate(self.client._varnamala):
            lessons.append({
                "topic_id": f"hin_varn_{idx}",
                "subject": "hindi",
                "age_band": "6-8",
                "godot_world": "school",
                "title": f"Hindi Varnamala {item.get('letter', '')}",
                "content": json.dumps(item, ensure_ascii=False),
            })

        for idx, item in enumerate(self.client._counting):
            num = int(item.get("num_value") or (idx + 1))
            lessons.append({
                "topic_id": f"math_count_{num}",
                "subject": "math",
                "age_band": "3-5" if num <= 20 else "6-8",
                "godot_world": "school",
                "title": f"Number {num}",
                "content": json.dumps(item, ensure_ascii=False),
            })

        for idx, item in enumerate(self.client._habits):
            lessons.append({
                "topic_id": f"habit_{item.get('id', idx)}",
                "subject": "habits",
                "age_band": "3-5",
                "godot_world": "school",
                "title": str(item.get("title") or "Good Habit"),
                "content": json.dumps(item, ensure_ascii=False),
            })

        for idx, item in enumerate(self.client._questions):
            lessons.append({
                "topic_id": f"quiz_gk_{item.get('id', idx)}",
                "subject": "gk",
                "age_band": "9-12" if int(item.get("age_min") or 3) >= 8 else "6-8",
                "godot_world": "zoo",
                "title": str(item.get("prompt_text") or item.get("title") or "Quiz")[:80],
                "content": json.dumps(item, ensure_ascii=False),
            })

        return lessons

    def get_lessons_for_age(self, age: int) -> List[Dict[str, Any]]:
        band = "3-5" if age <= 5 else ("6-8" if age <= 8 else "9-12")
        return [u for u in self.load_all_lessons() if u.get("age_band") == band]
