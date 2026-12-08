"""
rag/curriculum_loader.py - Age-Graded Study Material Loader & Curriculum Indexer.

Standardizes ai-agent/data/kids/ JSON banks into age-banded study units:
  - '3-5': Nursery / Preschool (Alphabets, Counting 1-20, Good Habits)
  - '6-8': Primary Early (Hindi Varnamala, Phonics, Counting 1-100, Stories)
  - '9-12': Primary Upper (Vocabulary, Science/GK Quizzes, Riddles)
"""

import json
import os
from typing import Any, Dict, List, Optional


class CurriculumLoader:
    """Loads and filters age-graded study material for Puruva Kids."""

    def __init__(self, data_dir: Optional[str] = None):
        if not data_dir:
            agent_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
            data_dir = os.path.join(agent_root, "data", "kids")
        self.data_dir = data_dir

    def _load_json(self, filename: str) -> Any:
        path = os.path.join(self.data_dir, filename)
        if not os.path.exists(path):
            return []
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)

    def load_all_lessons(self) -> List[Dict[str, Any]]:
        lessons: List[Dict[str, Any]] = []

        # 1. English Alphabets (3-5)
        alphabets = self._load_json("alphabet_a_to_z_full.json")
        alpha_items = list(alphabets.values()) if isinstance(alphabets, dict) else (alphabets if isinstance(alphabets, list) else [])
        for idx, item in enumerate(alpha_items):
            if not isinstance(item, dict):
                continue
            letter = item.get("char", item.get("letter", ""))
            word = item.get("word", item.get("example", ""))
            lessons.append({
                "topic_id": f"eng_alpha_{idx}_{letter}",
                "subject": "english",
                "age_band": "3-5",
                "godot_world": "school",
                "title": f"Letter {letter} - {word}",
                "content": json.dumps(item, ensure_ascii=False),
            })

        # 2. Hindi Varnamala (6-8)
        varnamala = self._load_json("hindi_varnamala_full.json")
        varn_items = list(varnamala.values()) if isinstance(varnamala, dict) else (varnamala if isinstance(varnamala, list) else [])
        for idx, item in enumerate(varn_items):
            if not isinstance(item, dict):
                continue
            char = item.get("letter", item.get("character", item.get("swar", "")))
            lessons.append({
                "topic_id": f"hin_varn_{idx}",
                "subject": "hindi",
                "age_band": "6-8",
                "godot_world": "school",
                "title": f"Hindi Varnamala {char}",
                "content": json.dumps(item, ensure_ascii=False),
            })

        # 3. Counting 1-100 (3-5 for 1-20, 6-8 for 21-100)
        counting = self._load_json("counting_1_to_100_full.json")
        if isinstance(counting, list):
            for idx, item in enumerate(counting):
                num = item.get("number", idx + 1)
                band = "3-5" if isinstance(num, int) and num <= 20 else "6-8"
                lessons.append({
                    "topic_id": f"math_count_{num}",
                    "subject": "math",
                    "age_band": band,
                    "godot_world": "school",
                    "title": f"Number {num}",
                    "content": json.dumps(item, ensure_ascii=False),
                })

        # 4. Good Habits (3-5)
        habits = self._load_json("good_habits.json")
        if isinstance(habits, list):
            for idx, item in enumerate(habits):
                lessons.append({
                    "topic_id": f"habit_{idx}",
                    "subject": "habits",
                    "age_band": "3-5",
                    "godot_world": "school",
                    "title": item.get("title", f"Good Habit {idx + 1}"),
                    "content": json.dumps(item, ensure_ascii=False),
                })

        # 5. Quiz Bank (9-12 / GK)
        quizzes = self._load_json("quiz_bank.json")
        if isinstance(quizzes, list):
            for idx, item in enumerate(quizzes):
                lessons.append({
                    "topic_id": f"quiz_gk_{idx}",
                    "subject": "gk",
                    "age_band": "9-12",
                    "godot_world": "zoo",
                    "title": item.get("question", f"Quiz {idx + 1}")[:80],
                    "content": json.dumps(item, ensure_ascii=False),
                })

        return lessons

    def get_lessons(
        self,
        age_band: Optional[str] = None,
        subject: Optional[str] = None,
        limit: int = 20,
    ) -> List[Dict[str, Any]]:
        all_items = self.load_all_lessons()
        filtered = [
            item
            for item in all_items
            if (not age_band or item["age_band"] == age_band)
            and (not subject or item["subject"].lower() == subject.lower())
        ]
        return filtered[:limit]
