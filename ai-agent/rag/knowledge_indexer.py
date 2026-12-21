"""
rag/knowledge_indexer.py - API-First In-Memory + PostgreSQL RAG Knowledge Indexer.
Pulls ALL active Kids Study Material domains (Drawings, Stories + Scenes, Habits, Weekdays, Months,
Clock, Quizzes, Puzzles, Alphabets, Varnamala, Counting, Places, Rhymes, Quotes, Curiosity) +
Persona RAG docs dynamically from api_puruva (zero static ai-agent/data/kids/*.json files).
"""

import json
import logging
import os
import urllib.request
from typing import Any

from rag.vector_store import VectorStore

logger = logging.getLogger("rag.indexer")


class KnowledgeIndexer:
    """Indexes API-synced Kids Study Materials & Persona docs into VectorStore."""

    @classmethod
    def index_all(cls, data_dir: str, vector_store: VectorStore) -> int:
        return cls.index_all_knowledge(data_dir, vector_store)

    @classmethod
    def index_all_knowledge(cls, data_dir: str, vector_store: VectorStore) -> int:
        initial_count = vector_store.count()
        from mcp_server.kids_content_client import KidsContentClient
        client = KidsContentClient.get_instance()
        client.sync_fetch_blocking(force=True)

        # Index unified typed sync collections from PostgreSQL
        cls._index_from_kids_client(client, vector_store)

        if vector_store.count() - initial_count < 60:
            # Offline/test fallback: index CurriculumLoader lessons so RAG always has kids curriculum chunks
            from rag.curriculum_loader import CurriculumLoader
            fallback_lessons = CurriculumLoader().load_all_lessons()
            fb_batch = [
                {
                    "doc_id": f"fb_{it['topic_id']}",
                    "text": f"{it['title']} {it['content']}",
                    "category": "kids",
                    "metadata": {"source_table": "offline_curriculum", "item_id": it["topic_id"]},
                }
                for it in fallback_lessons
            ]
            if fb_batch:
                vector_store.add_documents(fb_batch)

        # Index non-kids persona/adult JSON files if present under data/romantic or data/younger
        cls._index_optional_persona_file(os.path.join(data_dir, "romantic", "shayari_and_poetry.json"), "romantic", vector_store)
        cls._index_optional_persona_file(os.path.join(data_dir, "romantic", "romantic_songs.json"), "romantic", vector_store)
        cls._index_optional_persona_file(os.path.join(data_dir, "younger", "career_tech_prep.json"), "younger", vector_store)
        cls._index_optional_persona_file(os.path.join(data_dir, "younger", "trending_songs.json"), "younger", vector_store)

        # Also pull active per-persona DB docs
        cls.index_persona_rag_from_api("persona_role_kids_learning", vector_store)

        total_indexed = vector_store.count() - initial_count
        logger.info(f"API-first indexing complete: {total_indexed} total vector chunks indexed.")
        return total_indexed

    @classmethod
    def _index_from_kids_client(cls, client: Any, store: VectorStore) -> None:
        collections = [
            ("question", "kids_quiz_detail", client._questions),
            ("puzzle", "kids_puzzle_detail", client._puzzles),
            ("story", "kids_story_detail", client._stories),
            ("drawing_sketch", "kids_drawing_detail", client._drawing_sketches),
            ("alphabet", "kids_alphabet_detail", client._alphabets),
            ("varnamala", "kids_varnamala_detail", client._varnamala),
            ("counting", "kids_counting_detail", client._counting),
            ("maths_table", "kids_maths_table_detail", client._maths_tables),
            ("weekday", "kids_calendar_detail", client._weekdays),
            ("month", "kids_calendar_detail", client._months),
            ("clock_time", "kids_clock_detail", client._clock_time),
            ("habit", "kids_habit_detail", client._habits),
            ("daily_quote", "kids_quote_detail", client._daily_quotes),
            ("rhyme", "kids_rhyme_detail", client._rhymes),
            ("place", "kids_place_detail", client._places),
            ("reading_word", "kids_reading_detail", client._reading_words),
            ("curiosity", "kids_curiosity_detail", client._curiosity),
            ("video", "kids_media_detail", client._videos),
            ("instrument", "kids_media_detail", client._instruments),
            ("flashcard", "kids_media_detail", client._flashcards),
        ]
        batch = []
        for stype, stable, rows in collections:
            for idx, it in enumerate(rows):
                item_id = str(it.get("id") or f"{stype}_{idx}")
                title_val = str(it.get("title") or it.get("title_en") or it.get("name_en") or it.get("word") or it.get("place_name") or "").strip()
                text_parts = [
                    title_val,
                    str(it.get("title_hi") or it.get("name_hi") or it.get("hindi_meaning") or ""),
                    str(it.get("prompt_text") or it.get("question_prompt") or it.get("explanation") or it.get("moral_text") or ""),
                    str(it.get("good_action_hi") or it.get("rule_hi") or it.get("speech_script") or it.get("tip") or it.get("quote_hindi") or it.get("fun_fact_hi") or ""),
                ]
                text = " ".join(p for p in text_parts if p).strip()
                if text:
                    batch.append({
                        "doc_id": f"{stype}_{item_id}",
                        "text": text[:1500],
                        "category": "kids",
                        "metadata": {"source_table": stable, "source_type": stype, "item_id": item_id, "title": title_val},
                    })
        if batch:
            store.add_documents(batch)

    @classmethod
    def _index_optional_persona_file(cls, filepath: str, category: str, store: VectorStore) -> None:
        if not os.path.exists(filepath):
            return
        try:
            with open(filepath, "r", encoding="utf-8") as f:
                data = json.load(f)
            if isinstance(data, list):
                for idx, row in enumerate(data):
                    store.add_document(
                        doc_id=f"{category}_{os.path.basename(filepath)}_{idx}",
                        text=json.dumps(row, ensure_ascii=False)[:1500],
                        category=category,
                        metadata={"type": category},
                    )
        except Exception:
            pass

    @classmethod
    def index_persona_rag_from_api(cls, persona_id: str, store: VectorStore, api_base_url: str = "") -> int:
        base = (api_base_url or os.getenv("HELLO_API_URL") or os.getenv("PURUVA_API_URL") or "http://api:8080").rstrip("/")
        url = f"{base}/api/public/persona/{persona_id}/rag"
        indexed = 0
        try:
            with urllib.request.urlopen(url, timeout=5) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            for item in (data.get("items") or []):
                content_id = str(item.get("id") or "")
                version = int(item.get("version") or 1)
                store.add_document(
                    doc_id=f"persona_{persona_id}_{content_id}_v{version}",
                    text=f"[{item.get('title', '')}] {item.get('content_text', '')}",
                    category=persona_id,
                    metadata={
                        "type": "persona_rag",
                        "persona_id": persona_id,
                        "content_id": content_id,
                        "version": version,
                    },
                )
                indexed += 1
        except Exception as e:
            logger.debug(f"[KnowledgeIndexer] persona API skip: {e}")
        return indexed
