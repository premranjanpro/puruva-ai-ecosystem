"""kids_media_and_phonics.py - Curiosity Q&A, riddles, roleplay, videos, music, Hindi/English phonics, and family photos."""

import os
import json
import logging
import random
import asyncio
import time
from typing import Annotated, Dict, Any, List, Optional
from livekit.agents import llm
from mcp_server.kids_content_client import KidsContentClient, _parse_json_field
from .kids_games_data import TOPIC_ROTATION_CATALOG

logger = logging.getLogger("toolchain.interactive.kids_games")


class KidsMediaAndPhonicsMixin:
    """Curiosity Q&A, riddles, roleplay, videos, music, Hindi/English phonics, and family photos."""

    @llm.ai_callable(description="Answer child's 'Kyun?' (Why?) curiosity questions (e.g. why sky is blue, why fish live in water, where sun goes at night, why stars twinkle) with a fun physical metaphor and visual card.")
    async def answer_kids_curiosity(
        self,
        question_or_topic: Annotated[str, "The child's question or topic keyword e.g. 'aasman neela', 'sooraj raat', 'machhli', 'taare'"] = "aasman neela",
    ) -> str:
        """Explains kids why questions using relatable metaphors with 0 Groq tokens."""
        logger.info(f"🧠 [KidsGame] answer_kids_curiosity: topic='{question_or_topic}'")
        self.record_tool_invocation("answer_kids_curiosity", {"question_or_topic": question_or_topic})
        self._ensure_game_state()

        clean = question_or_topic.lower().strip()
        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        curiosity_list = [
            c for c in client._curiosity
            if str(c.get("item_subtype") or "curiosity") in ("curiosity", "everyday_knowledge")
        ]
        if not curiosity_list:
            return "Aasman neela isliye dikhta hai kyunki sunlight ki neeli roshni aasman mein sabse zyada phailti hai!"
        tokens = [t for t in clean.replace("?", " ").split() if len(t) >= 3]
        matched_row = next(
            (c for c in curiosity_list if clean in f"{c.get('question_prompt','')} {c.get('topic_tag','')}".lower()),
            None,
        )
        if not matched_row and tokens:
            scored = sorted(
                curiosity_list,
                key=lambda c: sum(1 for t in tokens if t in f"{c.get('question_prompt','')} {c.get('topic_tag','')} {c.get('answer_text','')}".lower()),
                reverse=True,
            )
            matched_row = scored[0] if scored else curiosity_list[0]
        if not matched_row:
            matched_row = curiosity_list[0]
        matched = {
            "id": str(matched_row.get("id") or "cur_1"),
            "question": str(matched_row.get("question_prompt") or ""),
            "simple_explanation": str(matched_row.get("answer_text") or ""),
            "fun_fact": str(matched_row.get("fun_fact") or ""),
            "image_url": str(matched_row.get("image_url") or ""),
            "speech": f"{matched_row.get('answer_text', '')} {matched_row.get('fun_fact', '')}".strip(),
        }

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Curiosity: {matched['question']}")
        gam_meta = self._add_star_and_check_level(1)

        sheet_payload = {
            "action": "open",
            "sheet_id": f"curiosity_{matched['id']}",
            "component": "media_card",
            "title": matched["question"],
            "subtitle": f"🌟 {matched['simple_explanation']}",
            "badge": "LITTLE SCIENTIST 🔬",
            "auto_dismiss_seconds": 30,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "match_chime"
            },
            "media": {
                "image_url": matched["image_url"],
                "caption": f"💡 Fun Fact: {matched['fun_fact']}",
                "aspect_ratio": 1.4
            },
            "speech_hint": matched["speech"]
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return matched["speech"]

    @llm.ai_callable(description="Ask the child an interactive Hindi Paheli (Riddle) with 4 clickable options on the screen and voice evaluation.")
    async def ask_kids_riddle(
        self,
        topic: Annotated[str, "Optional topic for riddle e.g. 'animals', 'fruits', or 'random'"] = "random",
    ) -> str:
        """Presents an interactive 4-option Hindi riddle on bottom sheet."""
        logger.info(f"🧩 [KidsGame] ask_kids_riddle: topic='{topic}'")
        self.record_tool_invocation("ask_kids_riddle", {"topic": topic})
        self._ensure_game_state()

        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        riddles = [_parse_json_field(r.get("extra_json"), {}) or r for r in client._curiosity if str(r.get("item_subtype") or "") == "riddle"]
        if not riddles:
            return "Chalo ek paheli puchte hain: Hara hoon par tota nahi... Batao kya? Tarbooz!"

        riddle = random.choice(riddles)
        self.session_data["current_riddle"] = riddle
        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append("Hindi Paheli (Riddle)")

        options = [
            {"id": f"riddle_opt_{i}", "label": opt}
            for i, opt in enumerate(riddle.get("options", []))
        ]

        sheet_payload = {
            "action": "open",
            "sheet_id": f"riddle_{riddle['id']}",
            "component": "quiz",
            "title": "Hindi Paheli 🧩",
            "subtitle": riddle["riddle"],
            "badge": "SOLVE & WIN ⭐",
            "auto_dismiss_seconds": 45,
            "gamification": {
                "stars": gam["stars"],
                "level": gam["level"],
                "level_title": gam["level_title"],
                "curriculum_tier": gam["curriculum_tier"],
                "sfx": "game_pop"
            },
            "question": {
                "id": riddle["id"],
                "text": riddle["riddle"],
                "options": options,
                "hint": riddle.get("hint", "")
            },
            "speech_hint": f"Paheli suno dhyan se: {riddle['riddle']} Options screen par hain, sahi option par tap karo!"
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return f"Paheli suno dhyan se: {riddle['riddle']} Screen par 4 options hain, batao kaun sa sahi hai!"

    @llm.ai_callable(description="Validate child's answer to the active riddle and reward stars.")
    async def solve_kids_riddle(
        self,
        answer: Annotated[str, "The child's answer or tapped option index/text e.g. 'Khargosh', 'Tarbooz', or '0'"] = "",
    ) -> str:
        """Checks riddle answer locally with 0 Groq tokens and awards stars."""
        logger.info(f"🧩 [KidsGame] solve_kids_riddle: answer='{answer}'")
        self.record_tool_invocation("solve_kids_riddle", {"answer": answer})
        self._ensure_game_state()

        riddle = self.session_data.get("current_riddle")
        if not riddle:
            return "Arre wah! Aapne bahut achha try kiya! Agli paheli ke liye bolo: Ek aur paheli pucho!"

        clean_ans = str(answer).lower().strip()
        correct_opt = riddle.get("correct_option", "").lower()
        correct_idx = str(riddle.get("correct_index", 0))

        is_correct = (
            correct_opt in clean_ans
            or clean_ans in correct_opt
            or f"riddle_opt_{correct_idx}" in clean_ans
            or clean_ans == correct_idx
        )

        gam = self.session_data["kids_gamification"]
        if is_correct:
            gam_meta = self._add_star_and_check_level(1)
            gam["games_won"] += 1
            sfx = "celebration_fanfare"
            reply = riddle.get("celebration", f"Arre wah superstar! Sahi jawab! Total Stars: {gam_meta['stars']} ⭐!")
        else:
            sfx = "game_pop"
            reply = riddle.get("wrong_cheer", f"Thoda sa socho champ! Hint: {riddle.get('hint', '')} Ek baar fir try karo!")

        sheet_update = {
            "action": "update",
            "sheet_id": f"riddle_{riddle['id']}",
            "gamification": {
                "stars": gam["stars"],
                "level": gam["level"],
                "level_title": gam["level_title"],
                "curriculum_tier": gam["curriculum_tier"],
                "sfx": sfx
            },
            "feedback": {
                "is_correct": is_correct,
                "message": reply
            }
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_update)

        return reply

    @llm.ai_callable(description="Teach child essential good habits and moral values (e.g. brushing twice, handwash rule, 4 magic words, eating veggies, clean up toys) with fun rules and rhymes.")
    async def teach_good_habit(
        self,
        habit_topic: Annotated[str, "Habit topic: 'brush', 'handwash', 'magic_words', 'veggies', or 'toys'"] = "brush",
    ) -> str:
        """Teaches daily good habits and etiquette with visual card."""
        logger.info(f"🌱 [KidsGame] teach_good_habit: topic='{habit_topic}'")
        self.record_tool_invocation("teach_good_habit", {"habit_topic": habit_topic})
        self._ensure_game_state()

        clean = habit_topic.lower().strip()
        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        if not client._habits:
            return "Har roz brush aur haath dhona bahut achhi aadat hai!"
        h_row = next((h for h in client._habits if clean in f"{h.get('title','')} {h.get('topic_key','')} {h.get('good_action_en','')}".lower()), client._habits[0])
        matched = {
            "id": str(h_row.get("id") or "1"),
            "title": str(h_row.get("title") or "Good Habit"),
            "rule": str(h_row.get("good_action_en") or ""),
            "rhyme": str(h_row.get("moral_tip") or ""),
            "image_url": str(h_row.get("image_url") or ""),
            "speech": str(h_row.get("good_action_hi") or h_row.get("moral_tip") or "Achhi aadat apnao!"),
        }

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Good Habit: {matched['title']}")
        gam_meta = self._add_star_and_check_level(1)

        sheet_payload = {
            "action": "open",
            "sheet_id": f"habit_{matched['id']}",
            "component": "media_card",
            "title": matched["title"],
            "subtitle": f"🌟 {matched['rule']}",
            "badge": "GOOD HABITS 🌱",
            "auto_dismiss_seconds": 30,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "match_chime"
            },
            "media": {
                "image_url": matched["image_url"],
                "caption": f"🎵 Rhyme: {matched['rhyme']}",
                "aspect_ratio": 1.4
            },
            "speech_hint": matched["speech"]
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return matched["speech"]

    async def start_roleplay_adventure(
        self,
        mission: Annotated[str, "Mission type: 'space', 'jungle', or 'chef'"] = "space",
    ) -> str:
        """Launches interactive roleplay mission with step-by-step guidance."""
        logger.info(f"🚀 [KidsGame] start_roleplay_adventure: mission='{mission}'")
        self.record_tool_invocation("start_roleplay_adventure", {"mission": mission})
        self._ensure_game_state()

        clean = mission.lower().strip()
        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        missions = [_parse_json_field(m.get("extra_json"), {}) or m for m in client._curiosity if str(m.get("item_subtype") or "") == "roleplay"]
        if not missions:
            return "Chalo Astronaut bankar Space Explorer roleplay khelte hain!"
        matched = next((m for m in missions if any(k in clean for k in m.get("keywords", []))), missions[0])

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Roleplay: {matched['title']}")
        gam_meta = self._add_star_and_check_level(2)

        steps = matched.get("steps", [])
        step1 = steps[0] if steps else {}

        sheet_payload = {
            "action": "open",
            "sheet_id": f"roleplay_{matched['id']}",
            "component": "media_card",
            "title": matched["title"],
            "subtitle": f"You: {matched['role_child']} • AI: {matched['role_ai']}",
            "badge": "ROLEPLAY MISSION 🚀",
            "auto_dismiss_seconds": 45,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": step1.get("sfx", "celebration_fanfare")
            },
            "media": {
                "image_url": matched["image_url"],
                "caption": f"Step 1: {step1.get('instruction', '')}",
                "aspect_ratio": 1.4
            },
            "speech_hint": step1.get("speech", "")
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return step1.get("speech", f"Chalo {matched['title']} shuru karte hain! Kya aap ready ho?")

    async def play_kids_video(
        self,
        topic: Annotated[str, "The video topic, e.g. 'chanda mama', 'rhyme'"] = "rhyme",
    ) -> str:
        """Plays high-definition educational cartoon video in the dynamic bottom sheet."""
        logger.info(f"📺 [KidsGame] play_kids_video: topic='{topic}'")
        self.record_tool_invocation("play_kids_video", {"topic": topic})
        self._ensure_game_state()

        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        videos_pool = [
            {**_parse_json_field(v.get("config_json"), {}), "id": v.get("id"), "title": v.get("title", ""), "video_url": v.get("media_url", "")}
            for v in client._videos
        ]
        if not videos_pool:
            return "Arre, abhi mere paas videos load nahi ho paayi hain! Kya hum pyara Zero-Kaata game khelein?"

        clean = (topic or "").lower().strip()
        current_idx = getattr(self, "_current_video_idx", 0)
        if clean in ["next", "next_video", "dusra", "aur", "change"]:
            current_idx = (current_idx + 1) % len(videos_pool)
            selected = videos_pool[current_idx]
            self._current_video_idx = current_idx
        elif clean in ["prev", "prev_video", "pichla", "back"]:
            current_idx = (current_idx - 1) % len(videos_pool)
            selected = videos_pool[current_idx]
            self._current_video_idx = current_idx
        else:
            selected = None
            for v in videos_pool:
                v_title = str(v.get("title", "")).lower()
                v_topic = str(v.get("topic", "")).lower()
                v_desc = str(v.get("description", "")).lower()
                if clean not in ["video", "dikhao", "video dikhao", "cartoon", "poem", "rhyme"] and (clean in v_topic or clean in v_title or clean in v_desc):
                    selected = v
                    break
            if not selected:
                selected = videos_pool[current_idx % len(videos_pool)]
                self._current_video_idx = (current_idx + 1) % len(videos_pool)
        if False:
            for v in []:
                pass
                if any(w in clean for w in ["chanda", "mama", "lori", "bedtime"]) and "chanda" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["abc", "abcd", "alphabet", "phonics"]) and "abc" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["number", "counting", "ginti", "train"]) and "number" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["planet", "solar", "suraj", "space", "antariksh"]) and "solar" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["crow", "kauwa", "kahani", "story", "thirsty"]) and "crow" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["color", "rang", "shape"]) and "color" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["varnamala", "hindi", "kabootar"]) and "varnamala" in v.get("id", ""):
                    selected = v
                    break
                if any(w in clean for w in ["animal", "sound", "janwar", "lion", "safari"]) and "animal" in v.get("id", ""):
                    selected = v
                    break

            if not selected:
                # Default to selected index (e.g. Chanda Mama or ABC Phonics)
                selected = KIDS_VIDEOS[current_idx % len(KIDS_VIDEOS)]
                self._current_video_idx = (current_idx + 1) % len(KIDS_VIDEOS)

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Video: {selected.get('title')}")
        gam_meta = self._add_star_and_check_level(2)

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "media_player",
            "media_type": "video",
            "sheet_id": f"vid_{selected.get('id')}",
            "title": selected.get("title"),
            "topic": selected.get("topic", "kids"),
            "duration": selected.get("duration", "3:00"),
            "video_url": selected.get("video_url"),
            "youtube_id": selected.get("youtube_id"),
            "thumbnail_url": selected.get("thumbnail_url"),
            "description": selected.get("description", ""),
            "badge": "CARTOON VIDEO 🎬",
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "celebration_fanfare"
            },
            "actions": [
                {"id": "prev_video", "label": "⬅️ Prev", "action": "prev_video"},
                {"id": "next_video", "label": "Next ➡️", "action": "next_video"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        # Cheerful, 100% FEMININE voice response
        return (
            f"Yaaay! Maine aapke liye '{selected.get('title')}' video screen par chala di hai! "
            f"Dekhiye kitna pyara video hai! Aap ise aaram se enjoy kijiye, main yahin aapke paas baithi hoon!"
        )

    async def play_musical_instrument(
        self,
        instrument_name: Annotated[str, "Name of instrument, e.g. 'Piano', 'Tabla', 'Bansuri', 'Guitar', 'Dholak', 'Xylophone', 'Drums', 'Sitar'"] = "piano",
        note: Annotated[str, "Note to sound, e.g. 'Sa', 'Re', 'Ga', 'Ma', 'Pa', 'Dha', 'Ni' or empty"] = "",
    ) -> str:
        logger.info(f"🎵 [KidsTools] play_musical_instrument: inst='{instrument_name}', note='{note}'")
        self._ensure_game_state()

        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        inst_list = [_parse_json_field(m.get("config_json"), {}) or {"id": m.get("id"), "name": m.get("title"), "hindi_name": m.get("title_hi"), "image_url": m.get("media_url")} for m in client._instruments]
        rainbow_keys = []

        clean_name = instrument_name.lower().strip()
        matched = None
        for inst in inst_list:
            if clean_name in inst.get("name", "").lower() or clean_name in inst.get("hindi_name", "").lower() or clean_name in inst.get("id", "").lower():
                matched = inst
                break

        if not matched:
            matched = inst_list[0] if inst_list else {
                "id": "inst_piano", "name": "Piano", "hindi_name": "पियानो", "family": "Keys",
                "image_url": "https://images.unsplash.com/photo-1520523839898-507127053c17?w=700&q=80",
                "sound_desc": "Ting ting ting!", "fun_fact": "Piano me 88 keys hoti hain.",
                "speech": "Ye dekhiye Piano! Aao mere sath Sa Re Ga Ma bajao!"
            }

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Music: {matched.get('name')}")
        gam_meta = self._add_star_and_check_level(1)

        keys_to_show = matched.get("interactive_keys") or rainbow_keys

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "musical_instrument",
            "sheet_id": f"inst_{matched.get('id')}",
            "title": f"🎵 {matched.get('name')} ({matched.get('hindi_name')})",
            "subtitle": f"Family: {matched.get('family', 'Music')} • Interactive Sound Pad",
            "badge": "MUSICAL INSTRUMENT 🎹",
            "bgm_track": "playful_tinkle",
            "auto_dismiss_seconds": 60,
            "media": {
                "image_url": matched.get("image_url"),
                "caption": matched.get("sound_desc"),
                "aspect_ratio": 1.5
            },
            "musical_instrument": {
                "id": matched.get("id"),
                "name": matched.get("name"),
                "hindi_name": matched.get("hindi_name"),
                "family": matched.get("family"),
                "sound_desc": matched.get("sound_desc"),
                "fun_fact": matched.get("fun_fact"),
                "keys": keys_to_show,
                "active_note": note
            },
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "sfx": "celebration_fanfare"
            },
            "actions": [
                {"id": "inst_piano", "label": "Piano 🎹", "action": "inst_piano"},
                {"id": "inst_tabla", "label": "Tabla 🥁", "action": "inst_tabla"},
                {"id": "inst_flute", "label": "Bansuri 🪈", "action": "inst_flute"},
                {"id": "inst_xylophone", "label": "Xylophone 🎶", "action": "inst_xylophone"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return matched.get("speech", f"Ye hai {matched.get('name')}! Screen par colorful keys par tap karke sur bajao!")

    @llm.ai_callable(description="Teach Hindi reading step-by-step with interactive letter blocks: 2-akshar (नल, जल, घर, फल), 3-akshar (कमल, मटर, सड़क), 4-akshar (अजगर, बरगद, कसरत) with phonics audio.")
    async def teach_hindi_reading(
        self,
        word: Annotated[str, "Hindi word to teach, e.g. 'कमल', 'नल', 'जल', 'घर', 'फल', 'मटर', 'सड़क', 'बरगद', or 'next'"] = "कमल",
        tier: Annotated[str, "Tier: 'nursery' (2-letter), 'primary' (3-letter), 'advanced' (4-letter), or 'all'"] = "all",
    ) -> str:
        logger.info(f"📖 [KidsTools] teach_hindi_reading: word='{word}', tier='{tier}'")
        self._ensure_game_state()

        clean_word = word.strip()
        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        h_words = [
            {
                "id": w.get("id"), "word": w.get("word", ""), "english": w.get("word", ""),
                "meaning": w.get("hindi_meaning", ""), "letters": list(w.get("word", "")),
                "letter_count": len(str(w.get("word", ""))), "curriculum_tier": w.get("curriculum_tier", "primary"),
                "sentence": w.get("example_sentence", ""), "phonics_speech": w.get("phonetic_tip", ""),
                "image_url": w.get("image_url", ""),
            }
            for w in client._reading_words if str(w.get("language_tag") or "") == "hindi"
        ]
        if not h_words:
            return "Aao Hindi shabd padhte hain: क + म + ल = कमल!"
        matched = None
        if clean_word and clean_word != "next":
            for item in h_words:
                if clean_word in item["word"] or clean_word.lower() in item["english"].lower():
                    matched = item
                    break
        if not matched:
            pool = [w for w in h_words if tier in ["all", "", "any"] or w.get("curriculum_tier") == tier] or h_words
            matched = random.choice(pool)

        gam = self.session_data["kids_gamification"]
        if matched.get("word") not in gam["words_learned"]:
            gam["words_learned"].append(matched.get("word"))
        gam["topics_explored"].append(f"Hindi Reading: {matched.get('word')}")
        gam_meta = self._add_star_and_check_level(2)

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "hindi_reading",
            "sheet_id": f"hread_{matched.get('id')}",
            "title": f"📖 Hindi Padhna: {matched.get('word')} ({matched.get('english')})",
            "subtitle": f"{matched.get('letter_count')}-Akshar Shabd • {matched.get('curriculum_tier', 'Primary').capitalize()}",
            "badge": "HINDI PHONICS 🔤",
            "bgm_track": "playful_tinkle",
            "auto_dismiss_seconds": 60,
            "media": {
                "image_url": matched.get("image_url"),
                "caption": matched.get("meaning"),
                "aspect_ratio": 1.5
            },
            "hindi_reading": {
                "id": matched.get("id"),
                "word": matched.get("word"),
                "english": matched.get("english"),
                "meaning": matched.get("meaning"),
                "letters": matched.get("letters", []),
                "letter_count": matched.get("letter_count", 2),
                "sentence": matched.get("sentence", ""),
                "phonics_speech": matched.get("phonics_speech", "")
            },
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "sfx": "celebration_fanfare"
            },
            "actions": [
                {"id": "hread_next", "label": "Agla Shabd ➡️", "action": "hread_next"},
                {"id": "hread_repeat", "label": "Phir Se Bolo 🔁", "action": "hread_repeat"},
                {"id": "hread_sentence", "label": "Vakya 📝", "action": "hread_sentence"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return matched.get("phonics_speech", f"Aao padhte hain: {matched.get('word')}! {' + '.join(matched.get('letters', []))} = {matched.get('word')}!")

    @llm.ai_callable(description="Teach English Phonics with CVC words (CAT, BAT, HEN, PIN, SUN, DOG, CUP) and phonetic sounds (/k/ /æ/ /t/ = CAT).")
    async def teach_english_phonics(
        self,
        word: Annotated[str, "CVC word, e.g. 'CAT', 'BAT', 'HEN', 'PIN', 'SUN', 'DOG', 'CUP' or 'next'"] = "CAT",
        vowel_group: Annotated[str, "Vowel group: 'short_a', 'short_e', 'short_i', 'short_o', 'short_u', or 'any'"] = "any",
    ) -> str:
        logger.info(f"🔤 [KidsTools] teach_english_phonics: word='{word}', vowel='{vowel_group}'")
        self._ensure_game_state()

        clean_word = word.strip().upper()
        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        e_words = [
            {
                "id": w.get("id"), "word": str(w.get("word", "")).upper(), "hindi_word": w.get("hindi_meaning", ""),
                "vowel_group": w.get("vowel_group", "short_a"), "letters": list(str(w.get("word", "")).upper()),
                "letter_sounds": list(str(w.get("word", "")).upper()), "sentence": w.get("example_sentence", ""),
                "phonics_speech": w.get("phonetic_tip", ""), "image_url": w.get("image_url", ""),
            }
            for w in client._reading_words if str(w.get("language_tag") or "english") == "english"
        ]
        if not e_words:
            return "Let's read CAT: /k/ /æ/ /t/ = CAT!"
        matched = None
        if clean_word and clean_word != "NEXT":
            for item in e_words:
                if clean_word in item["word"]:
                    matched = item
                    break
        if not matched:
            pool = [w for w in e_words if vowel_group in ["any", "", "all"] or w.get("vowel_group") == vowel_group] or e_words
            matched = random.choice(pool)

        gam = self.session_data["kids_gamification"]
        if matched.get("word") not in gam["words_learned"]:
            gam["words_learned"].append(matched.get("word"))
        gam["topics_explored"].append(f"English Phonics: {matched.get('word')}")
        gam_meta = self._add_star_and_check_level(2)

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "english_phonics",
            "sheet_id": f"eread_{matched.get('id')}",
            "title": f"🔤 English Phonics: {matched.get('word')} ({matched.get('hindi_word')})",
            "subtitle": f"CVC Word • Sound Group: {matched.get('vowel_group', 'short_a').replace('_', ' ').capitalize()}",
            "badge": "ENGLISH PHONICS 🅰️",
            "bgm_track": "playful_tinkle",
            "auto_dismiss_seconds": 60,
            "media": {
                "image_url": matched.get("image_url"),
                "caption": matched.get("sentence"),
                "aspect_ratio": 1.5
            },
            "english_phonics": {
                "id": matched.get("id"),
                "word": matched.get("word"),
                "hindi_word": matched.get("hindi_word"),
                "letters": matched.get("letters", []),
                "letter_sounds": matched.get("letter_sounds", []),
                "sentence": matched.get("sentence", ""),
                "phonics_speech": matched.get("phonics_speech", "")
            },
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "sfx": "celebration_fanfare"
            },
            "actions": [
                {"id": "eread_next", "label": "Next Word ➡️", "action": "eread_next"},
                {"id": "eread_repeat", "label": "Sound Again 🔁", "action": "eread_repeat"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return matched.get("phonics_speech", f"Let's read: {matched.get('word')}! {' - '.join(matched.get('letters', []))} = {matched.get('word')}!")

    @llm.ai_callable(
        description="Teach syllable counting, clapping, and phonics for Class 2 syllabus words (e.g. 'dog' -> 1 clap, 'rabbit' -> 2 claps, 'elephant' -> 3 claps) with celebration."
    )
    async def teach_syllables_and_phonics(
        self,
        word: Annotated[str, "Word to teach syllable clapping for, e.g. 'dog', 'cat', 'rat', 'mat', 'fish', 'rabbit', 'monkey', 'elephant'"] = "dog"
    ) -> str:
        """Teaches syllable segmentation, counting, and clapping for children up to Class 2."""
        logger.info(f"👏 [KidsTools] teach_syllables_and_phonics: word='{word}'")
        self._ensure_game_state()

        clean_word = word.strip().upper()
        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        vocab = [
            {
                "word": str(w.get("word", "")).upper(),
                "syllables": str(w.get("syllables", "")).split("-") if w.get("syllables") else [str(w.get("word", "")).upper()],
                "syllable_count": len(str(w.get("syllables", "")).split("-")) if w.get("syllables") else 1,
                "hindi_word": w.get("hindi_meaning", ""),
                "image_url": w.get("image_url", ""),
                "phonics_speech": w.get("phonetic_tip", ""),
                "sample_sentence": w.get("example_sentence", ""),
            }
            for w in client._reading_words
        ]
        if not vocab:
            return "Chalo syllables clap karte hain: RAB-BIT (2 claps 👏👏)!"
        matched = next((it for it in vocab if it["word"] == clean_word), random.choice(vocab))

        gam = self.session_data["kids_gamification"]
        if matched.get("word") not in gam["words_learned"]:
            gam["words_learned"].append(matched.get("word"))
        gam_meta = self._add_star_and_check_level(2)

        syl_count = matched.get("syllable_count", 1)
        claps_str = " 👏" * syl_count
        syllables_display = " - ".join(matched.get("syllables", [matched.get("word")]))

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "english_phonics",
            "sheet_id": f"syl_{matched.get('id')}",
            "title": f"👏 Syllables: {matched.get('word')} ({syl_count} Clap{'s' if syl_count > 1 else ''}{claps_str})",
            "subtitle": f"{syllables_display} • {matched.get('hindi_translit')} ({matched.get('hindi_word')})",
            "badge": f"CLASS 2 SYLLABLES ({syl_count} CLAP{'S' if syl_count > 1 else ''})",
            "bgm_track": "playful_tinkle",
            "auto_dismiss_seconds": 60,
            "media": {
                "image_url": matched.get("image_url"),
                "caption": matched.get("sample_sentence"),
                "aspect_ratio": 1.5
            },
            "english_phonics": {
                "id": matched.get("id"),
                "word": matched.get("word"),
                "hindi_word": f"{matched.get('hindi_translit')} ({matched.get('hindi_word')})",
                "syllables": matched.get("syllables", []),
                "syllable_count": syl_count,
                "letters": matched.get("spelling_letters", list(matched.get("word"))),
                "sentence": matched.get("sample_sentence", ""),
                "phonics_speech": matched.get("syllable_speech", "")
            },
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "sfx": "celebration_fanfare"
            }
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return matched.get("syllable_speech", f"{matched.get('word')} mein {syl_count} syllable hota hai! Taali bajao: {matched.get('word')}!{claps_str}")

    @llm.ai_callable(
        description="Launch the interactive photo capture camera sheet to take or save a photo of child's family member (mummy, papa, brother, sister, etc.)."
    )
    async def capture_family_photo(
        self,
        relation: Annotated[str, "Family relation: 'mummy', 'papa', 'bhai', 'behan', 'dadi', 'dada', 'friend'"] = "mummy",
        name: Annotated[str, "Name of person if mentioned, e.g. 'Pooja', 'Rahul'"] = "",
    ) -> str:
        logger.info(f"📸 [KidsTools] capture_family_photo: relation='{relation}', name='{name}'")
        self._ensure_game_state()

        rel_clean = relation.lower().strip()
        disp_name = name if name else rel_clean.capitalize()

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "capture_photo",
            "sheet_id": f"family_{rel_clean}",
            "title": f"📸 {disp_name} Ki Photo Khinchein",
            "subtitle": f"Namaste {disp_name}! Aaiye ek pyari photo click karte hain!",
            "badge": "FAMILY MEMORY ❤️",
            "auto_dismiss_seconds": 90,
            "family_member": {
                "relation": rel_clean,
                "name": disp_name,
                "prompt": f"Apne {disp_name} ko camera ke samne layein aur 'Click Photo' dabayein!"
            },
            "actions": [
                {"id": f"photo_captured_{rel_clean}", "label": "Photo Click Karein 📸", "action": f"photo_captured_{rel_clean}"},
                {"id": "photo_cancel", "label": "Baad Me ❌", "action": "photo_cancel"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return (
            f"Arrey waah! {disp_name} se milwao! "
            f"Camera ke samne aaiye aur ek pyari si smile kijiye! "
            f"Main aapki sundar photo save kar rahi hoon!"
        )

    @llm.ai_callable(
        description="Display a saved or family member photo card on the child's screen (e.g. Mummy, Papa, Brother, Sister)."
    )
    async def show_family_photo(
        self,
        relation: Annotated[str, "Family relation: 'mummy', 'papa', 'bhai', 'behan', 'friend'"] = "mummy",
        name: Annotated[str, "Name of person"] = "",
    ) -> str:
        logger.info(f"🖼️ [KidsTools] show_family_photo: relation='{relation}', name='{name}'")
        self._ensure_game_state()

        rel_clean = relation.lower().strip()
        disp_name = name if name else rel_clean.capitalize()

        # Demo photo fallback or retrieved
        photo_url = "https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=700&q=80" if rel_clean == "mummy" else "https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=700&q=80"

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "component": "family_photo",
            "sheet_id": f"show_fam_{rel_clean}",
            "title": f"❤️ Meri Pyari {disp_name}",
            "subtitle": f"Family Memory • {disp_name}",
            "badge": "FAMILY LOVE ❤️",
            "auto_dismiss_seconds": 60,
            "media": {
                "image_url": photo_url,
                "caption": f"Hamari pyari {disp_name}!",
                "aspect_ratio": 1.2
            },
            "family_member": {
                "relation": rel_clean,
                "name": disp_name,
                "image_url": photo_url
            },
            "actions": [
                {"id": "love_family", "label": "I Love You ❤️", "action": "love_family"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return f"Dekhiye screen par aapki pyari {disp_name} ki sundar photo! {disp_name} kitni achhi lag rahi hain!"

    @llm.ai_callable(
        description="Play an educational cartoon or rhyme video on the child's screen (e.g. Lakdi Ki Kathi, Chanda Mama, Twinkle Star, Jungle Safari Animals, Birds) with video player and playback controls."
    )
    async def play_educational_video(
        self,
        topic_or_title: Annotated[str, "Video title or topic (e.g. 'lakdi ki kathi', 'chanda mama', 'twinkle star', 'animals', 'solar system')"] = "lakdi ki kathi",
        category: Annotated[str, "Category filter: 'rhymes', 'animals'"] = "rhymes"
    ) -> str:
        """Plays an animated video clip with audio, captions, and playback controls in the interactive bottom sheet."""
        self._ensure_game_state()
        topic_clean = topic_or_title.strip().lower()
        cat_clean = category.strip().lower()

        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        vid_rows = [
            {**_parse_json_field(v.get("config_json"), {}), "id": v.get("id"), "title": v.get("title", ""), "video_url": v.get("media_url", "")}
            for v in client._videos
        ]
        matched_video = next((vid for vid in vid_rows if topic_clean in str(vid.get("title", "")).lower() or topic_clean in str(vid.get("id", "")).lower()), None)
        if not matched_video:
            matched_video = vid_rows[0] if vid_rows else {
                "id": "vid_lakdi_kathi",
                "title": "Lakdi Ki Kathi",
                "video_url": "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4",
                "poster_url": "https://images.unsplash.com/photo-1596461404969-9ae70f2830c1?w=800&auto=format&fit=crop&q=80",
                "duration": "1:20",
                "description": "Lakdi ki kathi animated video!"
            }

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Video: {matched_video.get('title')}")
        gam_meta = self._add_star_and_check_level(2)

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "sheet_id": f"video_{matched_video.get('id', 'player')}",
            "component": "video_player",
            "title": f"🎬 {matched_video.get('title', 'Kids Video')}",
            "subtitle": f"{matched_video.get('description', '')} ({matched_video.get('duration', '1:30')})",
            "badge": "VIDEO LEARNING 🎬",
            "auto_dismiss_seconds": 180,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "celebration_fanfare"
            },
            "video": {
                "title": matched_video.get("title", "Kids Video"),
                "video_url": matched_video.get("video_url"),
                "poster_url": matched_video.get("poster_url"),
                "duration": matched_video.get("duration", "1:30"),
                "category": cat_clean,
                "moral": matched_video.get("moral", "Roz naya seekhein aur khush rahein!")
            },
            "actions": [
                {"id": "play_pause", "label": "⏯️ Play/Pause", "action": "toggle_video"},
                {"id": "next_video", "label": "⏭️ Agla Video", "action": "next_video"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ]
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return f"Arrey waah! Screen par dekhiye, '{matched_video.get('title')}' ka animated video shuru ho gaya hai! Chalo milkar enjoy karte hain!"

    async def _fetch_rag_doc_by_id(self, doc_id: str, fallback_title: str, fallback_body: str) -> Dict[str, str]:
        import os, aiohttp
        api_base = (os.getenv("HELLO_API_URL") or "http://api:8080").rstrip("/")
        try:
            async with aiohttp.ClientSession() as session:
                async with session.get(f"{api_base}/api/public/persona/persona_role_kids_learning/rag", timeout=aiohttp.ClientTimeout(total=4)) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        for it in (data.get("items") or []):
                            if str(it.get("id") or "") == doc_id:
                                return {"title": str(it.get("title") or fallback_title), "body": str(it.get("content_text") or fallback_body), "file_name": str(it.get("file_name") or "")}
        except Exception:
            pass
        return {"title": fallback_title, "body": fallback_body, "file_name": ""}

    @llm.ai_callable(description="Show Support Number, Contact Details & Admin WhatsApp button in a bottom sheet from RAG documents.")
    async def show_support_contact_sheet(self) -> str:
        self.record_tool_invocation("show_support_contact_sheet", {})
        doc = await self._fetch_rag_doc_by_id(
            "rag_support_contact",
            "Puruva Kids Support & Admin Contact",
            "Support Phone / WhatsApp: +91-9876543210\nSupport Email: support@puruva.ai\nAdmin Contact: Mon-Sat, 9 AM - 7 PM IST",
        )
        payload = {
            "action": "open",
            "sheet_id": "info_support_contact",
            "component": "info_document",
            "title": doc["title"],
            "subtitle": "Support Number, Email & Direct WhatsApp Admin",
            "badge": "SUPPORT & CONTACT",
            "info_doc": {
                "doc_id": "rag_support_contact",
                "title": doc["title"],
                "content": doc["body"],
                "source_file": doc["file_name"],
                "whatsapp_phone": "919876543210",
                "whatsapp_label": "WhatsApp Admin Support",
                "whatsapp_message": "Namaste Puruva Admin, mujhe Puruva Kids app ke baare mein help chahiye.",
            },
            "speech_hint": "Screen par Puruva Kids Support Number, Email aur Admin WhatsApp button aa gaya hai!",
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(payload)
        return payload["speech_hint"]

    @llm.ai_callable(description="Show Terms & Conditions in a bottom sheet from RAG documents.")
    async def show_terms_and_conditions(self) -> str:
        self.record_tool_invocation("show_terms_and_conditions", {})
        doc = await self._fetch_rag_doc_by_id(
            "rag_terms_conditions",
            "Puruva Kids Terms & Conditions",
            "1. Safe Learning Environment (Ages 3-12).\n2. Parental Consent for calls & friends.\n3. Fair Play for stars & badges.",
        )
        payload = {
            "action": "open",
            "sheet_id": "info_terms_conditions",
            "component": "info_document",
            "title": doc["title"],
            "subtitle": "Puruva Kids Rules & Guidelines",
            "badge": "TERMS & CONDITIONS",
            "info_doc": {"doc_id": "rag_terms_conditions", "title": doc["title"], "content": doc["body"], "source_file": doc["file_name"]},
            "speech_hint": "Screen par Puruva Kids ke Terms and Conditions open ho gaye hain!",
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(payload)
        return payload["speech_hint"]

    @llm.ai_callable(description="Show Privacy Policy in a bottom sheet from RAG documents.")
    async def show_privacy_policy(self) -> str:
        self.record_tool_invocation("show_privacy_policy", {})
        doc = await self._fetch_rag_doc_by_id(
            "rag_privacy_policy",
            "Puruva Kids Privacy Policy",
            "1. Child Data Protection: No personal info shared publicly.\n2. Safe AI Guardrails.\n3. Parent Control via support@puruva.ai.",
        )
        payload = {
            "action": "open",
            "sheet_id": "info_privacy_policy",
            "component": "info_document",
            "title": doc["title"],
            "subtitle": "Child Safety & Data Protection",
            "badge": "PRIVACY POLICY",
            "info_doc": {"doc_id": "rag_privacy_policy", "title": doc["title"], "content": doc["body"], "source_file": doc["file_name"]},
            "speech_hint": "Screen par Puruva Kids ki Privacy Policy open ho gayi hai!",
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(payload)
        return payload["speech_hint"]

    @llm.ai_callable(description="Show child's approved Friend List in a bottom sheet with direct call buttons.")
    async def show_friend_list(self) -> str:
        import os, aiohttp
        self.record_tool_invocation("show_friend_list", {})
        api_base = (os.getenv("HELLO_API_URL") or "http://api:8080").rstrip("/")
        uid = getattr(self, "user_id", "") or ""
        friends: List[Dict[str, Any]] = []
        try:
            async with aiohttp.ClientSession() as session:
                async with session.get(f"{api_base}/api/kids/friends", params={"user_id": uid}, timeout=aiohttp.ClientTimeout(total=4)) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        friends = list(data.get("friends") or [])
        except Exception:
            pass
        payload = {
            "action": "open",
            "sheet_id": "kids_friend_list",
            "component": "friend_list",
            "title": "My Friend List",
            "subtitle": f"{len(friends)} Friends Connected",
            "badge": "FRIENDS",
            "friends": friends,
            "speech_hint": "Yeh rahi aapki Friend List! Kisi bhi dost ko call karne ke liye Call button dabao.",
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(payload)
        return payload["speech_hint"]

    @llm.ai_callable(description="Show interactive Game List in a bottom sheet so the child can tap any game to play.")
    async def show_game_list(self) -> str:
        self.record_tool_invocation("show_game_list", {})
        games = [
            {"id": "tic_tac_toe", "title": "Tic-Tac-Toe (Zero Kaata)", "emoji": "❌⭕", "action": "game_tic_tac_toe"},
            {"id": "memory_match", "title": "Memory Match Cards", "emoji": "🃏", "action": "game_memory_match"},
            {"id": "jigsaw_puzzle", "title": "Jigsaw Photo Puzzle", "emoji": "🧩", "action": "game_jigsaw"},
            {"id": "drawing_studio", "title": "Drawing & Coloring Studio", "emoji": "🎨", "action": "game_drawing"},
            {"id": "visual_quiz", "title": "Pehchano Kaun? Quiz", "emoji": "🦁", "action": "game_visual_quiz"},
            {"id": "clock_puzzle", "title": "Set the Clock Puzzle", "emoji": "⏰", "action": "game_clock"},
            {"id": "slide_puzzle", "title": "4-Slide Order Puzzle", "emoji": "🔢", "action": "game_slide_order"},
        ]
        payload = {
            "action": "open",
            "sheet_id": "kids_game_list",
            "component": "game_list",
            "title": "Fun Games List",
            "subtitle": "Tap any game to start playing!",
            "badge": "GAME ZONE",
            "games": games,
            "speech_hint": "Yeh rahi saari games ki list! Jo game khelna hai us par tap karo.",
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(payload)
        return payload["speech_hint"]

    @llm.ai_callable(description="Show child's usage summary (total, today, week, month, day_wise) in a bottom sheet with WhatsApp share.")
    async def show_usage_summary(self, period: Annotated[str, "Period: total, today, week, month, or day_wise"] = "total") -> str:
        import os, aiohttp
        self.record_tool_invocation("show_usage_summary", {"period": period})
        api_base = (os.getenv("HELLO_API_URL") or "http://api:8080").rstrip("/")
        uid = getattr(self, "user_id", "") or ""
        p = (period or "total").lower().strip()
        summary: Dict[str, Any] = {"period": p, "total_calls": 0, "total_minutes": 0, "total_activities": 0, "stars_earned": 0, "whatsapp_phone": "", "daily_breakdown": []}
        try:
            async with aiohttp.ClientSession() as session:
                async with session.get(f"{api_base}/api/kids/usage/summary", params={"user_id": uid, "period": p}, timeout=aiohttp.ClientTimeout(total=5)) as resp:
                    if resp.status == 200:
                        summary = await resp.json()
        except Exception:
            pass
        label_map = {"today": "Today's Usage", "week": "This Week's Usage", "month": "This Month's Usage", "day_wise": "Day-Wise Usage", "total": "Total Usage"}
        title = label_map.get(p, "Usage Summary")
        wa_msg = f"Puruva Kids {title}: {summary.get('total_calls', 0)} calls, {summary.get('total_minutes', 0)} mins, {summary.get('stars_earned', 0)} stars earned!"
        payload = {
            "action": "open",
            "sheet_id": f"usage_summary_{p}",
            "component": "usage_summary",
            "title": title,
            "subtitle": f"{summary.get('total_calls', 0)} Calls • {summary.get('total_minutes', 0)} Mins • {summary.get('stars_earned', 0)} Stars",
            "badge": "USAGE REPORT",
            "usage": {**summary, "whatsapp_message": wa_msg},
            "speech_hint": f"Screen par aapka {title} dikh raha hai! WhatsApp par bhejne ke liye niche button dabao.",
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(payload)
        return payload["speech_hint"]

    @llm.ai_callable(description="Show Drawing Sketches List in a bottom sheet so the child can pick any sketch.")
    async def show_drawing_list(self) -> str:
        self.record_tool_invocation("show_drawing_list", {})
        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        sketches = [
            {"id": str(s.get("id") or ""), "title": str(s.get("title_en") or ""), "title_hi": str(s.get("title_hi") or ""), "emoji": str(s.get("emoji") or "🎨"), "svg_url": str(s.get("svg_url") or "")}
            for s in (client._drawing_sketches or [])[:40]
        ]
        payload = {
            "action": "open",
            "sheet_id": "kids_drawing_list",
            "component": "drawing_list",
            "title": "Drawing Sketches List",
            "subtitle": f"{len(sketches)} Sketches Ready to Color!",
            "badge": "DRAWING LIST",
            "drawings": sketches,
            "speech_hint": "Yeh rahi drawing list! Jo drawing banani hai us par tap karo.",
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(payload)
        return payload["speech_hint"]

    @llm.ai_callable(description="Show child's last submitted drawing in a bottom sheet with a Send on WhatsApp button.")
    async def show_my_last_drawing(self) -> str:
        import os, aiohttp
        self.record_tool_invocation("show_my_last_drawing", {})
        api_base = (os.getenv("HELLO_API_URL") or "http://api:8080").rstrip("/")
        uid = getattr(self, "user_id", "") or ""
        last_art: Optional[Dict[str, Any]] = None
        try:
            async with aiohttp.ClientSession() as session:
                async with session.get(f"{api_base}/api/kids/drawing/gallery", params={"user_id": uid}, timeout=aiohttp.ClientTimeout(total=5)) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        gal = list(data.get("gallery") or [])
                        if gal:
                            last_art = gal[0]
        except Exception:
            pass
        title = str((last_art or {}).get("sketch_title") or "My Last Drawing")
        stars = int((last_art or {}).get("stars_earned") or 3)
        snap = str((last_art or {}).get("snapshot_url") or "")
        wa_msg = f"Dekho meri Puruva Kids drawing: {title}! Mujhe {stars} stars mile!"
        payload = {
            "action": "open",
            "sheet_id": "kids_last_drawing",
            "component": "last_drawing",
            "title": title,
            "subtitle": f"{stars} Stars Earned",
            "badge": "MY LAST DRAWING",
            "drawing_art": {
                "has_art": last_art is not None,
                "snapshot_url": snap,
                "feedback": str((last_art or {}).get("ai_feedback") or "Bahut sundar drawing!"),
                "stars_earned": stars,
                "whatsapp_message": wa_msg,
            },
            "speech_hint": "Yeh rahi aapki last drawing! Aap ise WhatsApp par bhi bhej sakte ho." if last_art else "Abhi aapne koi drawing submit nahi ki hai, chalo ek drawing banate hain!",
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(payload)
        return payload["speech_hint"]
