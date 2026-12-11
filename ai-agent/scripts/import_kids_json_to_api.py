"""
scripts/import_kids_json_to_api.py - Imports ai-agent/data/kids/*.json into
api_puruva Central Learning Catalog (POST /api/admin/learning/content).
Usage:
  python ai-agent/scripts/import_kids_json_to_api.py --dry-run
  ADMIN_JWT=... API_PURUVA_URL=http://localhost:5000 python ai-agent/scripts/import_kids_json_to_api.py
"""

import argparse
import json
import os
from pathlib import Path
from typing import Any, Dict, List
import httpx

KIDS_DIR = Path(__file__).resolve().parents[1] / "data" / "kids"
COMMON_DIR = Path(__file__).resolve().parents[1] / "data" / "common"


def _load_json(filename: str, base_dir: Path = KIDS_DIR) -> Any:
    path = base_dir / filename
    if not path.exists():
        return None
    return json.loads(path.read_text(encoding="utf-8"))


def collect_catalog_items() -> List[Dict[str, Any]]:
    items: List[Dict[str, Any]] = []

    alpha = _load_json("alphabet_a_to_z_full.json")
    if isinstance(alpha, list):
        for row in alpha:
            letter = str(row.get("letter") or row.get("id") or "").strip()
            if not letter:
                continue
            items.append({
                "id": f"alpha_{letter.lower()}",
                "title": f"Alphabet {letter}",
                "subjectId": "english",
                "topic": "alphabet",
                "activityType": "flashcard",
                "ageMin": 3,
                "ageMax": 6,
                "difficulty": "easy",
                "status": "published",
                "payloadJson": json.dumps({**row, "image_url": f"/media/kids/alphabets/{letter.lower()}.png"}),
                "tagIds": ["alphabet"],
            })

    varnamala = _load_json("hindi_varnamala_full.json")
    if isinstance(varnamala, dict):
        for idx, (letter, row) in enumerate(varnamala.items()):
            items.append({
                "id": f"varnamala_{idx:02d}",
                "title": f"Varnamala {letter}",
                "subjectId": "hindi",
                "topic": "varnamala",
                "activityType": "flashcard",
                "ageMin": 3,
                "ageMax": 7,
                "difficulty": "easy",
                "status": "published",
                "payloadJson": json.dumps({**(row if isinstance(row, dict) else {"letter": letter}), "image_url": f"/media/kids/varnamala/{idx:02d}.png"}),
                "tagIds": ["varnamala"],
            })

    counting = _load_json("counting_1_to_100_full.json")
    if isinstance(counting, list):
        for row in counting:
            num = str(row.get("number") or row.get("value") or "").strip()
            if not num:
                continue
            items.append({
                "id": f"num_{num}",
                "title": f"Number {num}",
                "subjectId": "math",
                "topic": "counting",
                "activityType": "flashcard",
                "ageMin": 3,
                "ageMax": 7,
                "difficulty": "easy",
                "status": "published",
                "payloadJson": json.dumps({**row, "image_url": f"/media/kids/numbers/{num}.png"}),
                "tagIds": ["counting"],
            })

    stories = _load_json("stories.json")
    if isinstance(stories, list):
        for idx, row in enumerate(stories):
            sid = str(row.get("id") or f"story_{idx:03d}")
            items.append({
                "id": sid,
                "title": str(row.get("title") or sid),
                "subjectId": "english",
                "topic": "story",
                "activityType": "story",
                "ageMin": 4,
                "ageMax": 10,
                "difficulty": "easy",
                "status": "published",
                "payloadJson": json.dumps(row),
                "tagIds": ["story"],
            })

    quotes = _load_json("daily_quotes_365.json")
    if isinstance(quotes, list):
        for idx, row in enumerate(quotes):
            items.append({
                "id": f"quote_{idx:03d}",
                "title": str(row.get("title") or row.get("quote") or f"Daily Quote {idx + 1}")[:120],
                "subjectId": "english",
                "topic": "daily_quote",
                "activityType": "daily_quote",
                "ageMin": 4,
                "ageMax": 12,
                "difficulty": "easy",
                "status": "published",
                "payloadJson": json.dumps(row if isinstance(row, dict) else {"quote": str(row)}),
                "tagIds": ["daily_quote"],
            })

    everyday = _load_json("everyday_knowledge.json", COMMON_DIR)
    if isinstance(everyday, list):
        for idx, row in enumerate(everyday):
            items.append({
                "id": f"everyday_{idx:03d}",
                "title": str(row.get("title") or row.get("topic") or f"Everyday Knowledge {idx + 1}")[:120],
                "subjectId": "science",
                "topic": "everyday_knowledge",
                "activityType": "everyday_knowledge",
                "ageMin": 5,
                "ageMax": 12,
                "difficulty": "easy",
                "status": "published",
                "payloadJson": json.dumps(row if isinstance(row, dict) else {"fact": str(row)}),
                "tagIds": ["everyday_knowledge"],
            })

    places = _load_json("places_landmarks.json", COMMON_DIR) or _load_json("places_landmarks.json", KIDS_DIR)
    if isinstance(places, list):
        for idx, row in enumerate(places):
            items.append({
                "id": f"place_{idx:03d}",
                "title": str(row.get("name") or row.get("title") or f"Landmark {idx + 1}")[:120],
                "subjectId": "social_science",
                "topic": "places_landmarks",
                "activityType": "place_landmark",
                "ageMin": 5,
                "ageMax": 12,
                "difficulty": "easy",
                "status": "published",
                "payloadJson": json.dumps(row if isinstance(row, dict) else {"name": str(row)}),
                "tagIds": ["places_landmarks"],
            })

    for fname, subj, topic, act_type in [
        ("curiosity_bank.json", "science", "curiosity", "curiosity"),
        ("english_reading_words.json", "english", "reading_words", "reading_word"),
        ("hindi_reading_words.json", "hindi", "hindi_reading_words", "reading_word"),
        ("good_habits.json", "social_science", "good_habits", "good_habit"),
        ("visual_quiz_bank.json", "science", "visual_quiz", "image_identification"),
        ("kids_videos.json", "english", "kids_videos", "video"),
        ("learning_cards.json", "english", "learning_cards", "flashcard"),
        ("places_explorer.json", "social_science", "places_explorer", "place_landmark"),
        ("learning_cards.json", "english", "learning_cards", "flashcard"),
        ("places_explorer.json", "social_science", "places_explorer", "place_landmark"),
    ]:
        rows = _load_json(fname)
        if isinstance(rows, list):
            for idx, row in enumerate(rows):
                items.append({
                    "id": f"{topic}_{idx:03d}",
                    "title": str((row.get("title") or row.get("question") or row.get("word") or row.get("habit") or f"{topic} {idx + 1}") if isinstance(row, dict) else str(row))[:120],
                    "subjectId": subj,
                    "topic": topic,
                    "activityType": act_type,
                    "ageMin": 3,
                    "ageMax": 12,
                    "difficulty": "easy",
                    "status": "published",
                    "payloadJson": json.dumps(row if isinstance(row, dict) else {"text": str(row)}),
                    "tagIds": [topic],
                })

    return items


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    items = collect_catalog_items()
    print(f"Collected {len(items)} items from {KIDS_DIR}")
    if args.dry_run:
        return

    base_url = os.getenv("API_PURUVA_URL", "http://localhost:5000").rstrip("/")
    token = os.getenv("ADMIN_JWT", "")
    headers = {"Authorization": f"Bearer {token}"} if token else {}

    uploaded = 0
    unique_tags = sorted({tid for item in items for tid in (item.get("tagIds") or [])})
    with httpx.Client(timeout=10.0) as client:
        for tid in unique_tags:
            client.post(
                f"{base_url}/api/admin/learning/tags",
                json={"id": tid, "slug": tid, "name": tid.replace("_", " ").title(), "color": "#4F46E5"},
                headers=headers,
            ).raise_for_status()
        for item in items:
            resp = client.post(f"{base_url}/api/admin/learning/content", json=item, headers=headers)
            resp.raise_for_status()
            uploaded += 1
    print(f"Synced {len(unique_tags)} tags and uploaded {uploaded} items to {base_url}")


if __name__ == "__main__":
    main()
