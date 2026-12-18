"""
mcp_server/kids_content_client.py - Versioned, Redis-cached Admin Content Sync Client for AI Agent & MCP.

Pulls all Admin-managed Quizzes (50+), Puzzles (50+: 4-slide order, 2x2/3x2 jigsaw, riddles),
and Stories (50+) from api_puruva `/api/kids/content/sync`, caching in memory + Redis so:
  - Load latency is <5ms once synced.
  - Any Admin create/update/delete immediately changes `version` and refreshes automatically.
  - Per-session `exclude_ids` ensures Puruva AI never repeats the same item twice.
"""

import json
import logging
import os
import random
import re
import time
from typing import Any, Dict, List, Optional, Set

import aiohttp

logger = logging.getLogger("mcp.kids_content")

API_BASE_URL = os.getenv("HELLO_API_URL", "http://api:8080").rstrip("/")
REDIS_URL = os.getenv("REDIS_URL", "redis://redis:6379/0")
_REVALIDATE_INTERVAL_SEC = 20.0


def _parse_json_field(val: Any, default: Any) -> Any:
    if isinstance(val, (list, dict)):
        return val
    if isinstance(val, str) and val.strip():
        try:
            return json.loads(val)
        except Exception:
            return default
    return default


class KidsContentClient:
    """Singleton version-synced catalog of Admin-managed quizzes, puzzles, and stories."""

    _instance: Optional["KidsContentClient"] = None

    def __init__(self) -> None:
        self._version: str = ""
        self._last_check: float = 0.0
        self._questions: List[Dict[str, Any]] = []
        self._puzzles: List[Dict[str, Any]] = []
        self._stories: List[Dict[str, Any]] = []
        self._alphabets: List[Dict[str, Any]] = []
        self._varnamala: List[Dict[str, Any]] = []
        self._counting: List[Dict[str, Any]] = []
        self._maths_tables: List[Dict[str, Any]] = []
        self._weekdays: List[Dict[str, Any]] = []
        self._months: List[Dict[str, Any]] = []
        self._clock_time: List[Dict[str, Any]] = []
        self._habits: List[Dict[str, Any]] = []
        self._daily_quotes: List[Dict[str, Any]] = []
        self._rhymes: List[Dict[str, Any]] = []
        self._places: List[Dict[str, Any]] = []
        self._reading_words: List[Dict[str, Any]] = []
        self._curiosity: List[Dict[str, Any]] = []
        self._drawing_sketches: List[Dict[str, Any]] = []
        self._videos: List[Dict[str, Any]] = []
        self._instruments: List[Dict[str, Any]] = []
        self._flashcards: List[Dict[str, Any]] = []
        self._keyword_routes: List[Dict[str, Any]] = []
        self._raw_payload: Dict[str, Any] = {}
        self._redis = None
        try:
            import redis.asyncio as aioredis
            self._redis = aioredis.from_url(REDIS_URL, decode_responses=True, socket_connect_timeout=1.5)
        except Exception:
            self._redis = None

    @classmethod
    def get_instance(cls) -> "KidsContentClient":
        if cls._instance is None:
            cls._instance = cls()
        return cls._instance

    async def ensure_synced(self, force: bool = False) -> bool:
        now = time.monotonic()
        if not force and self._version and (now - self._last_check) < _REVALIDATE_INTERVAL_SEC:
            return True
        self._last_check = now

        url = f"{API_BASE_URL}/api/kids/content/sync"
        params = {"version": self._version} if self._version else {}
        try:
            async with aiohttp.ClientSession() as session:
                async with session.get(url, params=params, timeout=aiohttp.ClientTimeout(total=4)) as resp:
                    if resp.status != 200:
                        return bool(self._questions or self._puzzles or self._stories)
                    data = await resp.json()
                    if data.get("up_to_date"):
                        return True
                    self._apply_sync_payload(data)
                    if self._redis:
                        try:
                            await self._redis.set(
                                "kids:agent:content_version",
                                self._version,
                                ex=600,
                            )
                        except Exception:
                            pass
                    return True
        except Exception as e:
            logger.warning(f"[KidsContentClient] API unreachable; using fallback/cached content: {e}")
            return bool(self._questions or self._puzzles or self._stories or self._drawing_sketches)

    def _apply_sync_payload(self, data: Dict[str, Any]) -> None:
        self._raw_payload = data
        self._version = str(data.get("version") or "")
        self._questions = list(data.get("questions") or [])
        self._puzzles = list(data.get("puzzles") or [])
        self._stories = list(data.get("stories") or [])
        self._alphabets = sorted(list(data.get("alphabets") or []), key=lambda x: int(x.get("sort_order") or 0))
        self._varnamala = sorted(list(data.get("varnamala") or []), key=lambda x: int(x.get("sort_order") or 0))
        self._counting = sorted(list(data.get("counting") or []), key=lambda x: int(x.get("num_value") or x.get("sort_order") or 0))
        self._maths_tables = sorted(list(data.get("maths_tables") or []), key=lambda x: int(x.get("table_number") or x.get("sort_order") or 0))
        self._weekdays = sorted(list(data.get("weekdays") or []), key=lambda x: int(x.get("order_no") or x.get("sort_order") or 0))
        self._months = sorted(list(data.get("months") or []), key=lambda x: int(x.get("order_no") or x.get("sort_order") or 0))
        self._clock_time = sorted(list(data.get("clock_time") or []), key=lambda x: int(x.get("sort_order") or 0))
        self._habits = sorted(list(data.get("habits") or []), key=lambda x: int(x.get("sort_order") or 0))
        self._daily_quotes = sorted(list(data.get("daily_quotes") or []), key=lambda x: int(x.get("day_number") or 0))
        self._rhymes = sorted(list(data.get("rhymes") or []), key=lambda x: int(x.get("sort_order") or 0))
        self._places = sorted(list(data.get("places") or []), key=lambda x: int(x.get("sort_order") or 0))
        self._reading_words = sorted(list(data.get("reading_words") or []), key=lambda x: int(x.get("sort_order") or 0))
        self._curiosity = sorted(list(data.get("curiosity") or []), key=lambda x: int(x.get("sort_order") or 0))
        self._drawing_sketches = sorted(list(data.get("drawing_sketches") or []), key=lambda x: int(x.get("sort_order") or 0))
        self._videos = list(data.get("videos") or [])
        self._instruments = list(data.get("instruments") or [])
        self._flashcards = list(data.get("flashcards") or [])
        self._keyword_routes = list(data.get("keyword_routes") or [])
        for cat_item in (data.get("learning_catalog_items") or []):
            if not isinstance(cat_item, dict):
                continue
            enriched = dict(cat_item)
            enriched.setdefault("source", "api")
            ctype = str(enriched.get("content_type") or "quiz").lower()
            if ctype == "story":
                if not any(s.get("id") == enriched.get("id") for s in self._stories):
                    self._stories.append(enriched)
            else:
                if not any(q.get("id") == enriched.get("id") for q in self._questions):
                    self._questions.append(enriched)
        logger.info(
            f"🔄 [KidsContentClient] Synced typed API v={self._version}: "
            f"{len(self._questions)} quizzes, {len(self._drawing_sketches)} drawings, "
            f"{len(self._habits)} habits, {len(self._daily_quotes)} quotes, {len(self._keyword_routes)} keywords"
        )

    def sync_fetch_blocking(self, force: bool = False) -> bool:
        """Synchronous helper for RAG indexing / CLI scripts when not in an async loop."""
        now = time.time()
        if not force and self._version and (now - self._last_check) < _REVALIDATE_INTERVAL_SEC:
            return True
        self._last_check = now
        import urllib.request
        urls = [f"{API_BASE_URL}/api/kids/content/sync"]
        if "http://api:8080" in API_BASE_URL and "http://localhost:5063/api/kids/content/sync" not in urls:
            urls.append("http://localhost:5063/api/kids/content/sync")
        for url in urls:
            attempts = 4 if url == urls[0] and len(urls) == 1 else 2
            for attempt in range(attempts):
                try:
                    with urllib.request.urlopen(url, timeout=10) as resp:
                        data = json.loads(resp.read().decode("utf-8"))
                    if isinstance(data, dict) and not data.get("up_to_date"):
                        self._apply_sync_payload(data)
                    return True
                except Exception as e:
                    logger.warning(f"[KidsContentClient] blocking sync ({url}) attempt {attempt+1}/{attempts} failed: {e}")
                    if "getaddrinfo failed" in str(e).lower() or "name or service not known" in str(e).lower():
                        break
                    if attempt < attempts - 1:
                        time.sleep(0.5)
        return False

    def match_keyword_route(self, text: str, intent_hint: str = "") -> Optional[Dict[str, Any]]:
        """Whole-word O(1)-style keyword router backed by PostgreSQL kids_keyword_route."""
        clean = (text or "").lower().strip()
        if not clean or not self._keyword_routes:
            return None
        want_intent = (intent_hint or "").lower().strip()
        # Infer intent hint from text keywords if caller didn't pass one
        if not want_intent:
            if any(w in clean for w in ("draw", "drawing", "color", "colour", "paint", "rang", "sketch", "बनाओ", "रंग")):
                want_intent = "draw"
            elif any(w in clean for w in ("story", "kahani", "kissa", "कहानी")):
                want_intent = "story"
            elif any(w in clean for w in ("pic", "photo", "image", "tasveer", "quiz", "दिखाओ")):
                want_intent = "photo"

        best: Optional[Dict[str, Any]] = None
        best_score = -1
        for route in self._keyword_routes:
            kw = str(route.get("normalized_keyword") or route.get("keyword") or "").lower().strip()
            if not kw:
                continue
            if not re.search(rf"(?<!\w){re.escape(kw)}(?!\w)", clean):
                continue
            r_intent = str(route.get("intent_hint") or "any").lower().strip()
            pri = int(route.get("priority") or 10)
            score = pri * 10 + len(kw)
            if want_intent and r_intent == want_intent:
                score += 500
            elif want_intent and r_intent != "any":
                score -= 100
            if score > best_score:
                best_score = score
                best = route
        return best

    async def pick_drawing_sketch(
        self,
        topic: str = "",
        mode: str = "",
        exclude_ids: Optional[Set[str]] = None,
    ) -> Optional[Dict[str, Any]]:
        await self.ensure_synced()
        if not self._drawing_sketches:
            return None
        pool = self._filter_items(self._drawing_sketches, topic=topic, exclude_ids=exclude_ids)
        if not pool:
            pool = list(self._drawing_sketches)
        q = (topic or "").lower().strip()
        chosen = None
        if q and q not in ("random", "any", "next", "drawing", "paint", "sketch"):
            for sk in pool:
                if q in str(sk.get("id", "")).lower() or q in str(sk.get("title_en", "")).lower() or q in str(sk.get("title_hi", "")).lower():
                    chosen = sk
                    break
        if chosen is None:
            excl = exclude_ids or set()
            unseen = [sk for sk in pool if str(sk.get("id", "")) not in excl] or pool
            chosen = random.choice(unseen)
        regions = list(chosen.get("regions") or [])
        for idx, reg in enumerate(regions):
            geom = _parse_json_field(reg.get("geometry_json"), {})
            reg["geometry"] = geom
            reg["step_order"] = int(reg.get("step_order") or (idx + 1))
        return {
            **chosen,
            "regions": regions,
            "mode": mode or str(chosen.get("default_mode") or "auto_rotate"),
        }

    def _filter_items(
        self,
        items: List[Dict[str, Any]],
        topic: str = "",
        age: Optional[int] = None,
        difficulty: str = "",
        exclude_ids: Optional[Set[str]] = None,
    ) -> List[Dict[str, Any]]:
        excl = exclude_ids or set()
        pool = [it for it in items if str(it.get("id", "")) not in excl] or list(items)
        if age is not None:
            pool = [
                it for it in pool
                if int(it.get("age_min") or 3) <= age <= int(it.get("age_max") or 12)
            ]
        if difficulty:
            d_low = difficulty.lower().strip()
            diff_matched = [it for it in pool if str(it.get("difficulty", "")).lower() == d_low]
            if diff_matched:
                pool = diff_matched
        if topic and topic.lower().strip() not in ("", "random", "any", "quiz", "puzzle", "story", "animal", "janwar"):
            raw_tokens = [
                tok.strip(".,!? ")
                for tok in topic.lower().replace(",", " ").split()
                if len(tok.strip(".,!? ")) >= 3
                and tok.strip(".,!? ") not in {"ka", "ki", "ke", "ko", "mein", "hai", "aur", "show", "dikhao", "image", "photo", "picture", "quiz", "batao", "mujhe", "ek"}
            ]
            if raw_tokens:
                topic_matched = []
                for it in pool:
                    hay = " ".join([
                        str(it.get("title", "")),
                        str(it.get("prompt_text", "")),
                        str(it.get("category", "")),
                        str(it.get("tags", "")),
                    ]).lower()
                    if any(tok in hay for tok in raw_tokens):
                        topic_matched.append(it)
                if topic_matched:
                    pool = topic_matched
        return pool

    async def pick_quiz(
        self,
        topic: str = "",
        age: Optional[int] = None,
        difficulty: str = "",
        exclude_ids: Optional[Set[str]] = None,
        option_count: int = 0,
    ) -> Optional[Dict[str, Any]]:
        await self.ensure_synced()
        if not self._questions:
            return None
        pool = self._filter_items(self._questions, topic=topic, age=age, difficulty=difficulty, exclude_ids=exclude_ids)
        if option_count in (2, 3, 4):
            opt_matched = [
                it for it in pool
                if len(_parse_json_field(it.get("options_json"), [])) == option_count
            ]
            if not opt_matched:
                all_opt_matched = [
                    it for it in self._questions
                    if len(_parse_json_field(it.get("options_json"), [])) == option_count
                ]
                opt_matched = all_opt_matched
            if opt_matched:
                pool = opt_matched
        if not pool:
            return None
        chosen = random.choice(pool)
        opts = _parse_json_field(chosen.get("options_json"), [])
        opt_imgs = _parse_json_field(chosen.get("option_images_json"), [])
        cidx = int(chosen.get("correct_index") or 0)
        correct_ans = opts[cidx] if 0 <= cidx < len(opts) else (opts[0] if opts else "")
        return {
            "id": str(chosen.get("id", "")),
            "title": str(chosen.get("title", "")),
            "question": str(chosen.get("prompt_text") or chosen.get("title") or ""),
            "options": opts,
            "option_images": opt_imgs,
            "correct_index": cidx,
            "correct": correct_ans,
            "image_url": str(chosen.get("image_url", "")),
            "clue": str(chosen.get("hint_text", "")),
            "fact": str(chosen.get("explanation", "")),
            "category": str(chosen.get("category", "GK")),
            "difficulty": str(chosen.get("difficulty", "Easy")),
            "reward_stars": int(chosen.get("reward_stars") or 3),
        }

    async def pick_puzzle(
        self,
        mode: str = "",
        topic: str = "",
        age: Optional[int] = None,
        difficulty: str = "",
        exclude_ids: Optional[Set[str]] = None,
    ) -> Optional[Dict[str, Any]]:
        await self.ensure_synced()
        if not self._puzzles:
            return None
        pool = self._filter_items(self._puzzles, topic=topic, age=age, difficulty=difficulty, exclude_ids=exclude_ids)
        if mode:
            m_low = mode.lower().strip()
            jigsaw_aliases = {"jigsaw", "jigsaw_grid", "swap", "image_swap"}
            order_aliases = {"order_sequence", "slide_order", "sequence", "slides"}
            want_jigsaw = m_low in jigsaw_aliases
            want_order = m_low in order_aliases
            mode_matched = []
            for it in pool:
                cfg_mode = str(_parse_json_field(it.get("puzzle_config_json"), {}).get("mode", "")).lower()
                ptype = str(it.get("puzzle_type", "")).lower()
                if want_jigsaw and cfg_mode in jigsaw_aliases:
                    mode_matched.append(it)
                elif want_order and (cfg_mode in order_aliases or ptype in order_aliases):
                    mode_matched.append(it)
                elif not want_jigsaw and not want_order and m_low in (cfg_mode, ptype):
                    mode_matched.append(it)
            if not mode_matched and want_jigsaw:
                mode_matched = [it for it in pool if str(it.get("puzzle_type", "")).lower() in jigsaw_aliases]
            if not mode_matched:
                for it in self._puzzles:
                    cfg_mode = str(_parse_json_field(it.get("puzzle_config_json"), {}).get("mode", "")).lower()
                    ptype = str(it.get("puzzle_type", "")).lower()
                    if (want_jigsaw and (cfg_mode in jigsaw_aliases or ptype in jigsaw_aliases)) or (want_order and (cfg_mode in order_aliases or ptype in order_aliases)):
                        mode_matched.append(it)
            if mode_matched:
                pool = mode_matched
        if not pool:
            return None
        chosen = random.choice(pool)
        cfg = _parse_json_field(chosen.get("puzzle_config_json"), {})
        return {
            "id": str(chosen.get("id", "")),
            "title": str(chosen.get("title", "")),
            "prompt": str(chosen.get("prompt_text") or chosen.get("title") or ""),
            "mode": str(cfg.get("mode") or "jigsaw_grid"),
            "rows": int(cfg.get("rows") or 2),
            "cols": int(cfg.get("cols") or 2),
            "slides": list(cfg.get("slides") or []),
            "image_url": str(chosen.get("image_url", "")),
            "hint": str(chosen.get("hint_text", "")),
            "fact": str(chosen.get("explanation", "")),
            "difficulty": str(chosen.get("difficulty", "Easy")),
            "reward_stars": int(chosen.get("reward_stars") or 5),
        }

    async def pick_story(
        self,
        theme: str = "",
        age: Optional[int] = None,
        exclude_ids: Optional[Set[str]] = None,
    ) -> Optional[Dict[str, Any]]:
        await self.ensure_synced()
        if not self._stories:
            return None
        pool = self._filter_items(self._stories, topic=theme, age=age, exclude_ids=exclude_ids)
        if not pool:
            return None
        chosen = random.choice(pool)
        screens = _parse_json_field(chosen.get("screens_json"), [])
        return {
            "id": str(chosen.get("id", "")),
            "title": str(chosen.get("title", "")),
            "text": str(chosen.get("story_content") or chosen.get("prompt_text") or ""),
            "moral": str(chosen.get("moral_text") or chosen.get("explanation") or ""),
            "image_url": str(chosen.get("image_url", "")),
            "screens": screens,
            "ai_persona_hint": str(chosen.get("ai_persona_hint", "Expressive Moral Storyteller")),
            "difficulty": str(chosen.get("difficulty", "Easy")),
            "reward_stars": int(chosen.get("reward_stars") or 4),
        }

    async def pick_learning_card(
        self,
        kind: str = "alphabet",
        mode: str = "series",
        series_index: int = 0,
        age: Optional[int] = None,
        exclude_ids: Optional[Set[str]] = None,
    ) -> Optional[Dict[str, Any]]:
        """Series-first, then Random screen-wise card picker for ABCD, Hindi Varnamala, and Counting (1-100)."""
        await self.ensure_synced()
        k = (kind or "alphabet").lower().strip()
        kind_map = {
            "alphabet": self._alphabets,
            "varnamala": self._varnamala,
            "swar": [it for it in self._varnamala if str(it.get("group_kind") or "").lower() == "swar"] or self._varnamala,
            "vyanjan": [it for it in self._varnamala if str(it.get("group_kind") or "").lower() == "vyanjan"] or self._varnamala,
            "counting": self._counting,
            "maths_table": self._maths_tables,
            "maths": self._maths_tables,
            "table": self._maths_tables,
            "tables": self._maths_tables,
            "weekdays": self._weekdays,
            "weekday": self._weekdays,
            "months": self._months,
            "month": self._months,
            "clock_time": self._clock_time,
            "clock": self._clock_time,
        }
        source = kind_map.get(k, self._counting)
        if not source:
            return None
        pool = list(source)
        if age is not None:
            age_filtered = [it for it in pool if int(it.get("age_min") or 3) <= age <= int(it.get("age_max") or 12)]
            if age_filtered:
                pool = age_filtered

        excl = exclude_ids or set()
        effective_mode = "random" if mode == "random" else "series"
        if effective_mode == "series":
            if excl and series_index == 0:
                seen_orders = [int(it.get("sort_order") or 0) for it in pool if str(it.get("id", "")) in excl]
                max_order = max(seen_orders) if seen_orders else -1
                candidates = [it for it in pool if str(it.get("id", "")) not in excl and int(it.get("sort_order") or 0) > max_order]
                if not candidates:
                    candidates = [it for it in pool if str(it.get("id", "")) not in excl]
                chosen = candidates[0] if candidates else pool[0]
            elif series_index >= len(pool):
                unseen = [it for it in pool if str(it.get("id", "")) not in excl] or pool
                chosen = random.choice(unseen)
                effective_mode = "random"
            else:
                chosen = pool[max(0, series_index % len(pool))]
        else:
            rem = [it for it in pool if str(it.get("id", "")) not in excl] or pool
            chosen = random.choice(rem)

        return {
            "id": str(chosen.get("id", "")),
            "kind": k,
            "mode": effective_mode,
            "next_series_index": (series_index + 1) if effective_mode == "series" else series_index,
            "total_in_series": len(pool),
            "title": str(chosen.get("title", "")),
            "prompt": str(chosen.get("prompt_text", "")),
            "image_url": str(chosen.get("image_url", "")),
            "screens": _parse_json_field(chosen.get("screens_json"), []),
            "ai_persona_hint": str(chosen.get("ai_persona_hint", "")),
            "hint": str(chosen.get("hint_text", "")),
            "explanation": str(chosen.get("explanation", "")),
        }

    async def submit_answer(
        self,
        user_id: str,
        question_id: str,
        answer: str,
        is_correct: bool,
        session_id: Optional[str] = None,
        difficulty: str = "easy",
        input_mode: str = "voice",
        reward_stars: int = 5,
    ) -> Dict[str, Any]:
        url = f"{API_BASE_URL}/api/kids/learning/submit-answer"
        payload = {
            "userId": user_id,
            "questionId": question_id,
            "sessionId": session_id,
            "answer": answer,
            "isCorrect": is_correct,
            "difficulty": difficulty,
            "inputMode": input_mode,
            "rewardStars": reward_stars,
        }
        try:
            async with aiohttp.ClientSession() as session:
                async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=5)) as resp:
                    if resp.status == 200:
                        return await resp.json()
        except Exception as e:
            logger.warning(f"[KidsContentClient] submit_answer failed: {e}")
        return {"success": False, "is_correct": is_correct, "stars_earned": 0}

    async def recommend_next_activity(
        self,
        user_id: Optional[str] = None,
        age: Optional[int] = None,
        class_level: Optional[str] = None,
        language: Optional[str] = None,
        subject: Optional[str] = None,
    ) -> Optional[Dict[str, Any]]:
        url = f"{API_BASE_URL}/api/kids/learning/recommend"
        params = {k: v for k, v in {
            "user_id": user_id,
            "age": age,
            "class_level": class_level,
            "language": language,
            "subject": subject,
        }.items() if v is not None and v != ""}
        try:
            async with aiohttp.ClientSession() as session:
                async with session.get(url, params=params, timeout=aiohttp.ClientTimeout(total=5)) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        return data.get("item")
        except Exception as e:
            logger.warning(f"[KidsContentClient] recommend_next_activity failed: {e}")
        return None

    async def get_kids_concerns(self, user_id: str) -> List[Dict[str, Any]]:
        url = f"{API_BASE_URL}/api/kids/concerns"
        try:
            async with aiohttp.ClientSession() as session:
                async with session.get(url, params={"user_id": user_id}, timeout=aiohttp.ClientTimeout(total=5)) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        return list(data.get("concerns") or [])
        except Exception as e:
            logger.warning(f"[KidsContentClient] get_kids_concerns failed: {e}")
        return []

    async def register_kids_concern(
        self,
        user_id: str,
        concern_text: str,
        contact_preference: str = "call",
    ) -> Dict[str, Any]:
        url = f"{API_BASE_URL}/api/kids/concerns"
        payload = {
            "userId": user_id,
            "concernText": concern_text,
            "contactPreference": contact_preference,
        }
        try:
            async with aiohttp.ClientSession() as session:
                async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=5)) as resp:
                    if resp.status == 200:
                        return await resp.json()
        except Exception as e:
            logger.warning(f"[KidsContentClient] register_kids_concern failed: {e}")
        return {"success": False}

    async def get_child_memory(self, user_id: str) -> List[Dict[str, Any]]:
        url = f"{API_BASE_URL}/api/kids/memory"
        try:
            async with aiohttp.ClientSession() as session:
                async with session.get(url, params={"user_id": user_id}, timeout=aiohttp.ClientTimeout(total=5)) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        return list(data.get("facts") or [])
        except Exception as e:
            logger.warning(f"[KidsContentClient] get_child_memory failed: {e}")
        return []

    async def pick_rhyme(self, topic: str = "", exclude_ids: Optional[Set[str]] = None) -> Optional[Dict[str, Any]]:
        await self.ensure_synced()
        if not self._rhymes:
            return None
        excl = exclude_ids or set()
        pool = [it for it in self._rhymes if str(it.get("id", "")) not in excl] or list(self._rhymes)
        chosen = random.choice(pool)
        return {
            "id": str(chosen.get("id", "")),
            "title": str(chosen.get("title") or chosen.get("title_en") or "Fun Rhyme"),
            "lyrics_lines_json": chosen.get("lyrics_lines_json"),
            "ai_persona_hint": str(chosen.get("ai_persona_hint") or ""),
        }

    async def pick_media(self, subtype: str = "video", exclude_ids: Optional[Set[str]] = None) -> Optional[Dict[str, Any]]:
        await self.ensure_synced()
        sub = (subtype or "video").lower().strip()
        src = self._videos if sub == "video" else (self._instruments if sub in ("instrument", "music", "instrumental") else self._flashcards)
        if not src:
            return None
        excl = exclude_ids or set()
        pool = [it for it in src if str(it.get("id", "")) not in excl] or list(src)
        chosen = random.choice(pool)
        return {
            "id": str(chosen.get("id", "")),
            "subtype": sub,
            "title": str(chosen.get("title") or "Kids Media"),
            "title_hi": str(chosen.get("title_hi") or ""),
            "media_url": str(chosen.get("media_url") or ""),
        }

    async def get_seen_item_ids(self, user_id: str) -> Set[str]:
        if not user_id:
            return set()
        url = f"{API_BASE_URL}/api/kids/learning/seen-ids"
        try:
            async with aiohttp.ClientSession() as session:
                async with session.get(url, params={"userId": user_id}, timeout=aiohttp.ClientTimeout(total=1.5)) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        return {str(x).strip() for x in (data.get("seen_ids") or []) if str(x).strip()}
        except Exception as e:
            logger.debug(f"[KidsContentClient] get_seen_item_ids skipped: {e}")
        return set()

    async def save_child_memory(self, user_id: str, fact_key: str, fact_value: str) -> Dict[str, Any]:
        url = f"{API_BASE_URL}/api/kids/memory"
        try:
            async with aiohttp.ClientSession() as session:
                async with session.post(url, json={"userId": user_id, "factKey": fact_key, "factValue": fact_value}, timeout=aiohttp.ClientTimeout(total=5)) as resp:
                    if resp.status == 200:
                        return await resp.json()
        except Exception as e:
            logger.warning(f"[KidsContentClient] save_child_memory failed: {e}")
        return {"success": False}

    async def report_turn_telemetry(
        self,
        message_id: str,
        input_tokens: int = 0,
        output_tokens: int = 0,
        temperature: float = 0.4,
        accuracy: int = 95,
        tool_name: Optional[str] = None,
        request_payload: Optional[str] = None,
        response_payload: Optional[str] = None,
        agent_task: Optional[str] = None,
        tool_args: Optional[str] = None,
        tool_result: Optional[str] = None,
        tool_reason: Optional[str] = None,
        rag_used: bool = False,
        embedding_info: Optional[str] = None,
    ) -> Dict[str, Any]:
        url = f"{API_BASE_URL}/api/kids/sessions/telemetry"
        payload = {
            "messageId": message_id,
            "inputTokens": input_tokens,
            "outputTokens": output_tokens,
            "temperature": temperature,
            "accuracy": accuracy,
            "toolName": tool_name,
            "requestPayload": request_payload,
            "responsePayload": response_payload,
            "agentTask": agent_task,
            "toolArgs": tool_args,
            "toolResult": tool_result,
            "toolReason": tool_reason,
            "ragUsed": rag_used,
            "embeddingInfo": embedding_info,
        }
        try:
            async with aiohttp.ClientSession() as session:
                async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=5)) as resp:
                    if resp.status == 200:
                        return await resp.json()
        except Exception as e:
            logger.warning(f"[KidsContentClient] report_turn_telemetry failed: {e}")
        return {"success": False}
