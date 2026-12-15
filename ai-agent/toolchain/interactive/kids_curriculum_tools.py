"""kids_curriculum_tools.py - Maths tables, Hindi Varnamala, 1-100 counting, habits, city friends, and daily quotes."""

import os
import json
import logging
import random
import asyncio
import time
from typing import Annotated, Dict, Any, List, Optional
from livekit.agents import llm
from .kids_games_data import (
    TOPIC_ROTATION_CATALOG,
)
from mcp_server.kids_content_client import KidsContentClient, _parse_json_field

logger = logging.getLogger("toolchain.interactive.kids_games")


class KidsCurriculumToolsMixin:
    """Maths tables, Hindi Varnamala, 1-100 counting, habits, city friends, and daily quotes."""

    @llm.ai_callable(description="Teach child Maths Tables (Pahade e.g., 2 ka pahada, 3 ka pahada, 5 ka pahada) with a vibrant visual card in the bottom sheet.")
    async def teach_maths_tables(
        self,
        number: Annotated[int, "The multiplication table number to teach (e.g. 2, 3, 4, 5, 10)"] = 2,
    ) -> str:
        """Teaches multiplication tables with colorful step-by-step visual card."""
        logger.info(f"🔢 [KidsGame] teach_maths_tables: num={number}")
        self.record_tool_invocation("teach_maths_tables", {"number": number})
        self._ensure_game_state()

        num = max(1, min(20, number))
        steps = [f"{num} × {i} = {num * i}" for i in range(1, 11)]
        spoken = f"Chalo sikhte hain {num} ka pahada! {num} ekam {num}, {num} dooni {num*2}, {num} tiya {num*3}, {num} chauke {num*4}, {num} panje {num*5}!"

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Maths Table of {num}")
        gam_meta = self._add_star_and_check_level(1)

        sheet_payload = {
            "action": "open",
            "sheet_id": f"maths_table_{num}",
            "component": "maths_table",
            "title": f"Maths Table of {num} • {num} का पहाड़ा",
            "subtitle": f"Learn & Recite Together 🧮 • {gam_meta['level_title']}",
            "badge": "MATHS MAGIC",
            "auto_dismiss_seconds": 30,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "match_chime"
            },
            "table_data": {
                "number": num,
                "steps": steps,
                "title": f"Table of {num}",
                "tip": f"Pro Tip: Har step me {num} jodte jao!"
            },
            "speech_hint": spoken
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return spoken

    @llm.ai_callable(
        description="Teach child Hindi Varnamala letters (all 52 Swar & Vyanjan like अ से अनार, आ से आम, क से कबूतर, ख से खरगोश, ग से गमला, ज्ञ से ज्ञानी, or 'next' for sequential letter) with visual cards, illustrations, and phonetics."
    )
    async def teach_hindi_varnamala(
        self,
        letter: Annotated[str, "The Hindi letter e.g., 'क', 'ख', 'अ', 'आ', 'च', 'ट', 'ज्ञ', or 'next'"] = "क",
    ) -> str:
        """Teaches Hindi Varnamala with picture and phonetics in bottom sheet (all 52 letters)."""
        logger.info(f"🔤 [KidsGame] teach_hindi_varnamala: letter='{letter}'")
        self.record_tool_invocation("teach_hindi_varnamala", {"letter": letter})
        self._ensure_game_state()

        clean_letter = letter.strip()
        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        varn_list = client._varnamala
        if not varn_list:
            return "Hindi Varnamala mein Swar aur Vyanjan hote hain — jaise अ से अनार aur क से कमल!"
        letters = [str(v.get("letter") or "") for v in varn_list if v.get("letter")]
        if clean_letter.lower() in ["next", "agla", "aur", "next_varnamala"]:
            current = self.session_data.get("last_varnamala", letters[0] if letters else "अ")
            idx = (letters.index(current) + 1) % len(letters) if current in letters else 0
            clean_letter = letters[idx]
        elif clean_letter.lower() in ["prev", "pichla", "peeche", "prev_varnamala"]:
            current = self.session_data.get("last_varnamala", letters[0] if letters else "अ")
            idx = (letters.index(current) - 1) % len(letters) if current in letters else 0
            clean_letter = letters[idx]

        matched_row = next((v for v in varn_list if str(v.get("letter", "")) == clean_letter), None)
        if not matched_row:
            matched_row = next((v for v in varn_list if clean_letter.lower() in str(v.get("word_hi", "")).lower() or clean_letter.lower() in str(v.get("roman", "")).lower()), varn_list[0])
        matched = {
            "letter": str(matched_row.get("letter") or "अ"),
            "word": str(matched_row.get("word_hi") or ""),
            "english": str(matched_row.get("roman") or ""),
            "image_url": str(matched_row.get("image_url") or ""),
            "fun_fact": str(matched_row.get("explanation") or ""),
            "speech": str(matched_row.get("explanation") or f"{matched_row.get('letter')} se {matched_row.get('word_hi')}!"),
        }

        self.session_data["last_varnamala"] = matched["letter"]

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Hindi Varnamala: {matched['letter']}")
        gam["words_learned"].append(matched["word"])
        gam_meta = self._add_star_and_check_level(1)

        sheet_payload = {
            "action": "open",
            "sheet_id": f"varnamala_{matched['letter']}",
            "component": "hindi_varnamala",
            "title": f"हिन्दी वर्णमाला: {matched['letter']}",
            "subtitle": f"{matched['word']} • {matched['english']}",
            "badge": "HINDI VARNAMALA 🔤",
            "auto_dismiss_seconds": 35,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "match_chime"
            },
            "media": {
                "image_url": matched["image_url"],
                "caption": matched["fun_fact"],
                "aspect_ratio": 1.4
            },
            "varnamala_data": matched,
            "actions": [
                {"id": "prev_varnamala", "label": "⬅️ Prev", "action": "prev_varnamala"},
                {"id": "next_varnamala", "label": "Next ➡️", "action": "next_varnamala"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ],
            "speech_hint": matched["speech"]
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return matched["speech"]

    @llm.ai_callable(
        description="Teach counting from 1 to 100 in Hindi and English (e.g. 1 to 10, 11 to 20, 21 to 30, up to 100, or a specific number) with numbers table, pronunciations, and visual cards."
    )
    async def teach_counting_1_to_100(
        self,
        start_num: Annotated[int, "Starting number (1 to 100), e.g. 1 for 1-10, 11 for 11-20, 91 for 91-100"] = 1,
        count: Annotated[int, "How many numbers to recite/show (e.g. 10)"] = 10,
    ) -> str:
        """Teaches counting 1 to 100 in Hindi & English in the interactive bottom sheet."""
        logger.info(f"🔢 [KidsGame] teach_counting_1_to_100: start={start_num}, count={count}")
        self.record_tool_invocation("teach_counting_1_to_100", {"start_num": start_num, "count": count})
        self._ensure_game_state()

        start = max(1, min(100, start_num))
        end = min(100, start + count - 1)

        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        counting_rows = client._counting
        selected_slice = [
            {
                "number": int(n.get("num_value") or 1),
                "english_name": str(n.get("word_en") or ""),
                "hindi_name": str(n.get("word_hi") or ""),
                "roman_hindi": str(n.get("roman") or ""),
            }
            for n in counting_rows
            if start <= int(n.get("num_value") or 0) <= end
        ]
        if not selected_slice:
            selected_slice = [{"number": k, "english_name": str(k), "hindi_name": str(k), "roman_hindi": str(k)} for k in range(start, end + 1)]

        steps = [f"{item['number']}: {item['english_name']} • {item['hindi_name']} ({item['roman_hindi']})" for item in selected_slice]
        spoken_numbers = ", ".join([f"{item['number']} ({item['roman_hindi']})" for item in selected_slice[:5]])
        spoken = f"Chalo ginti sikhte hain {start} se {end} tak! {spoken_numbers}, aur aage tak! Screen par poori list dekhiye!"

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Counting {start}-{end}")
        gam_meta = self._add_star_and_check_level(1)

        sheet_payload = {
            "action": "open",
            "sheet_id": f"counting_{start}_{end}",
            "component": "maths_table",
            "title": f"Numbers Counting: {start} to {end}",
            "subtitle": f"English & Hindi Pronunciation • 1 to 100",
            "badge": "1-100 COUNTING 🔢",
            "auto_dismiss_seconds": 35,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "match_chime"
            },
            "table_data": {
                "number": start,
                "steps": steps,
                "title": f"Counting {start} to {end}",
                "tip": f"Pro Tip: Har number ko Hindi aur English dono me bolo!"
            },
            "actions": [
                {"id": f"prev_counting_{max(1, start-10)}", "label": "⬅️ Prev 10", "action": "prev_counting"},
                {"id": f"next_counting_{min(91, end+1)}", "label": "Next 10 ➡️", "action": "next_counting"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ],
            "speech_hint": spoken
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return spoken

    @llm.ai_callable(
        description="Teach child Good Habits vs Bad Habits (brushing teeth, hand wash, screen time, sleep early, healthy food) with comparison card and golden rules."
    )
    async def teach_good_and_bad_habit(
        self,
        habit_topic: Annotated[str, "The habit topic, e.g. 'brush', 'handwash', 'screen', 'sleep', 'food'"] = "brush",
    ) -> str:
        """Presents Good Habit vs Bad Habit comparison card with marquee golden rules and karaoke rhyme."""
        logger.info(f"🌟 [KidsGame] teach_good_and_bad_habit: topic='{habit_topic}'")
        self.record_tool_invocation("teach_good_and_bad_habit", {"habit_topic": habit_topic})
        self._ensure_game_state()

        clean = habit_topic.lower().strip()
        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        habits = client._habits
        if not habits:
            return "Subah jaldi uthna, brush karna aur haath dhona bahut achhi aadatein hain!"
        matched_row = None
        if clean in ["next", "next_habit", "dusra", "aage", "aur"]:
            curr_idx = (self.session_data.get("last_habit_idx", 0) + 1) % len(habits)
            matched_row = habits[curr_idx]
            self.session_data["last_habit_idx"] = curr_idx
        elif clean in ["prev", "prev_habit", "pichla", "peeche", "back"]:
            curr_idx = (self.session_data.get("last_habit_idx", 0) - 1) % len(habits)
            matched_row = habits[curr_idx]
            self.session_data["last_habit_idx"] = curr_idx
        else:
            for idx, h in enumerate(habits):
                hay = f"{h.get('id', '')} {h.get('title', '')} {h.get('topic_key', '')} {h.get('good_action_en', '')}".lower()
                if clean and clean in hay:
                    matched_row = h
                    self.session_data["last_habit_idx"] = idx
                    break
            if not matched_row:
                matched_row = habits[0]
                self.session_data["last_habit_idx"] = 0
        matched = {
            "id": str(matched_row.get("id") or "1"),
            "title": str(matched_row.get("title") or "Good vs Bad Habit"),
            "good_habit": str(matched_row.get("good_action_en") or ""),
            "bad_habit": str(matched_row.get("bad_action_en") or "Not following healthy routine"),
            "why_bad": str(matched_row.get("bad_action_hi") or ""),
            "kid_rule": str(matched_row.get("moral_tip") or ""),
            "image_url": str(matched_row.get("image_url") or ""),
            "speech": str(matched_row.get("good_action_hi") or matched_row.get("moral_tip") or "Chalo achhi aadat seekhte hain!"),
            "superhero_reward": "Golden Star ⭐",
        }

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Habit: {matched['title']}")
        gam_meta = self._add_star_and_check_level(1)

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "sheet_id": f"habit_{matched.get('id', '1')}",
            "component": "good_bad_habit",
            "title": f"Good vs Bad Habit: {matched.get('title', 'Habit')}",
            "subtitle": f"Superhero Reward: {matched.get('superhero_reward', 'Golden Star ⭐')}",
            "badge": "GOOD VS BAD HABIT 🌟",
            "auto_dismiss_seconds": 45,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "celebration_fanfare"
            },
            "good_habit": {
                "title": "GOOD HABIT (DO)",
                "text": matched.get("good_habit", ""),
                "image_url": matched.get("good_image_url", matched.get("image_url", "")),
                "badge": "🟢 DO THIS"
            },
            "bad_habit": {
                "title": "BAD HABIT (DON'T)",
                "text": matched.get("bad_habit", ""),
                "why_bad": matched.get("why_bad", ""),
                "image_url": matched.get("bad_image_url", "https://images.unsplash.com/photo-1576091160550-2173dba999ef?w=600&auto=format&fit=crop&q=80"),
                "badge": "🔴 DON'T DO THIS"
            },
            "marquee_ticker": matched.get("marquee_items", [
                f"🟢 DO: {matched.get('good_habit', '')}",
                f"🔴 DON'T: {matched.get('bad_habit', '')}",
                f"🦸 GOLDEN RULE: {matched.get('kid_rule', '')}",
                f"⭐ REWARD: {matched.get('superhero_reward', '')}"
            ]),
            "karaoke": matched.get("karaoke", {
                "rhyme_title": f"🎶 {matched.get('title', 'Habit')} Rhyme",
                "lyrics": matched.get("speech", ""),
                "words": matched.get("speech", "").split()
            }),
            "kid_rule": matched.get("kid_rule", ""),
            "superhero_reward": matched.get("superhero_reward", "Golden Star ⭐"),
            "quick_facts": [
                f"✅ GOOD HABIT: {matched.get('good_habit', '')}",
                f"❌ BAD HABIT: {matched.get('bad_habit', '')}",
                f"⚠️ KYUN BURA HAI: {matched.get('why_bad', '')}",
                f"🦸 GOLDEN RULE: {matched.get('kid_rule', '')}"
            ],
            "actions": [
                {"id": "prev_habit", "label": "⬅️ Prev", "action": "prev_habit"},
                {"id": "next_habit", "label": "Next ➡️", "action": "next_habit"},
                {"id": "sing_karaoke", "label": "🎤 Karaoke Gaao", "action": "sing_karaoke"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ],
            "speech_hint": matched.get("speech", "")
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return matched.get("speech", "Aao achhi aadatein seekhein!")

    async def connect_friend_from_city(
        self,
        city: Annotated[str, "The city requested by the child, e.g. 'Delhi', 'Mumbai'"] = "Delhi",
    ) -> str:
        """Connects child to a live friend from the requested city via LiveKit room bridge."""
        logger.info(f"📞 [KidsTool] connect_friend_from_city: city='{city}'")
        self.record_tool_invocation("connect_friend_from_city", {"city": city})

        room_name = getattr(getattr(self, "room", None), "name", None) or getattr(self, "call_session_id", "call_room")
        api_url = getattr(self, "api_base_url", "http://localhost:5063")
        caller_id = getattr(self, "user_id", "")

        try:
            import aiohttp
            async with aiohttp.ClientSession() as session:
                payload = {
                    "roomName": room_name,
                    "city": city,
                    "desiredGender": "any",
                    "requirement": "kids friendly chat",
                    "callerUserId": caller_id
                }
                async with session.post(f"{api_url}/api/ai/bridge-call", json=payload, timeout=aiohttp.ClientTimeout(total=5.0)) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        if data.get("success"):
                            host_name = data.get("hostUsername", "Dost")
                            return f"Bilkul champ! Maine {city} ke online dost @{host_name} ko call ring kar di hai! Bas 2 second line pe rahiye, wo connect ho rahe hain!"
                        return f"Arre champ, abhi {city} se koi dost online nahi hai. Thodi der me call lagayein ya tab tak mast cartoon video dekhein?"
        except Exception as e:
            logger.error(f"Error bridging friend from {city}: {e}", exc_info=True)

        return f"Champ, maine {city} me call connect karne ki koshish ki hai! Line pe bane rahiye!"

    async def get_daily_quote(
        self,
        day_or_topic: Annotated[str, "Day of year ('today', '1' to '365')"] = "today",
    ) -> str:
        """Presents 365-day Daily Kid Quote banner in bottom sheet with moral lesson and 2 stars."""
        from datetime import datetime, timezone, timedelta
        logger.info(f"📜 [KidsGame] get_daily_quote: query='{day_or_topic}'")
        self.record_tool_invocation("get_daily_quote", {"query": day_or_topic})
        self._ensure_game_state()

        # IST timezone
        ist_now = datetime.now(timezone(timedelta(hours=5, minutes=30)))
        current_day_of_year = ist_now.timetuple().tm_yday
        today_date_str = ist_now.strftime("%m-%d")

        clean = (day_or_topic or "").lower().strip()
        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        quotes = client._daily_quotes
        if not quotes:
            return "Hamesha seekhte raho aur muskurate raho champ!"
        matched_q = None
        if clean in ["next", "next_quote", "kal", "agla"]:
            curr_day = self.session_data.get("last_quote_day", current_day_of_year)
            next_day = (curr_day % len(quotes)) + 1
            matched_q = next((q for q in quotes if int(q.get("day_number") or 0) == next_day), quotes[0])
            self.session_data["last_quote_day"] = next_day
        elif clean in ["prev", "prev_quote", "pichla", "kal_ka"]:
            curr_day = self.session_data.get("last_quote_day", current_day_of_year)
            prev_day = len(quotes) if curr_day <= 1 else curr_day - 1
            matched_q = next((q for q in quotes if int(q.get("day_number") or 0) == prev_day), quotes[0])
            self.session_data["last_quote_day"] = prev_day
        elif clean.isdigit():
            day_num = int(clean)
            matched_q = next((q for q in quotes if int(q.get("day_number") or 0) == day_num), quotes[0])
            self.session_data["last_quote_day"] = int(matched_q.get("day_number") or day_num)
        else:
            matched_q = next((q for q in quotes if int(q.get("day_number") or 0) == current_day_of_year), None)
            if not matched_q:
                matched_q = next((q for q in quotes if clean in str(q.get("theme", "")).lower() or clean in str(q.get("author", "")).lower()), quotes[0])
            self.session_data["last_quote_day"] = int(matched_q.get("day_number") or current_day_of_year)
        matched = {
            "day": int(matched_q.get("day_number") or 1),
            "theme": str(matched_q.get("theme") or "Wisdom"),
            "theme_hindi": str(matched_q.get("theme") or "सुविचार"),
            "quote_english": str(matched_q.get("quote_en") or ""),
            "quote_hindi": str(matched_q.get("quote_hi") or ""),
            "author_or_character": str(matched_q.get("author") or "Puruva"),
            "kid_takeaway": str(matched_q.get("kid_takeaway") or ""),
            "image_url": "",
            "speech": f"Aaj ka suvichar: {matched_q.get('quote_hindi') or matched_q.get('quote_en')} — {matched_q.get('kid_takeaway')}",
        }

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Daily Quote: Day {matched['day']}")
        gam_meta = self._add_star_and_check_level(2)

        sheet_payload = {
            "action": "open",
            "sheet_id": f"quote_day_{matched['day']}",
            "component": "media_card",
            "title": f"🌟 Aaj Ka Jadooi Quote (Day {matched['day']} of 365)",
            "subtitle": f"Theme: {matched['theme_hindi']} ({matched['theme']})",
            "badge": f"DAY {matched['day']} QUOTE 📜",
            "auto_dismiss_seconds": 40,
            "gamification": {
                "stars": gam_meta["stars"],
                "level": gam_meta["level"],
                "level_title": gam_meta["level_title"],
                "curriculum_tier": gam_meta["curriculum_tier"],
                "sfx": "celebration_fanfare"
            },
            "media": {
                "image_url": matched["image_url"],
                "caption": f"\"{matched['quote_english']}\"\n— {matched['author_or_character']}",
                "aspect_ratio": 1.4
            },
            "quick_facts": [
                f"📜 HINDI: {matched['quote_hindi']}",
                f"🗣️ AUTHOR: {matched['author_or_character']}",
                f"🎯 TODAY'S MISSION: {matched['kid_takeaway']}",
                f"⭐ REWARD: +2 Learning Stars awarded!"
            ],
            "actions": [
                {"id": "prev_quote", "label": "⬅️ Prev", "action": "prev_quote"},
                {"id": "next_quote", "label": "Next ➡️", "action": "next_quote"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
            ],
            "speech_hint": matched["speech"]
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return matched["speech"]

    @llm.ai_callable(description="Teach the 7 Days of the Week (Weekdays: Sunday/Ravivaar to Saturday/Shanivaar) grouped together in Hindi and English with visual calendar cards.")
    async def teach_weekdays(
        self,
        day_or_nav: Annotated[str, "Day name (Sunday..Saturday, Ravivaar..Shanivaar), 'all', 'next', or 'prev'"] = "Sunday",
    ) -> str:
        """Teaches Weekdays grouped in a bilingual Hindi + English weekly flashcard sheet."""
        logger.info(f"📅 [KidsCurriculum] teach_weekdays: day_or_nav={day_or_nav}")
        self.record_tool_invocation("teach_weekdays", {"day_or_nav": day_or_nav})
        self._ensure_game_state()

        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        days = [
            {
                "order": int(d.get("order_no") or (i + 1)),
                "english": str(d.get("name_en") or d.get("title") or ""),
                "hindi": str(d.get("name_hi") or ""),
                "roman": str(d.get("roman") or ""),
                "spelling": str(d.get("spelling") or ""),
                "emoji": str(d.get("emoji") or "📅"),
                "tip": str(d.get("tip") or ""),
            }
            for i, d in enumerate(client._weekdays)
        ]
        if not days:
            return "Weekdays hain: Sunday Ravivaar, Monday Somvaar, Tuesday Mangalvaar, Wednesday Budhvaar, Thursday Guruvaar, Friday Shukravaar, Saturday Shanivaar!"

        q = (day_or_nav or "Sunday").strip().lower()
        idx = int(self.session_data.get("weekday_idx", 0))
        if q == "next":
            idx = (idx + 1) % len(days)
        elif q == "prev":
            idx = (idx - 1) % len(days)
        elif q not in ("", "all", "week", "weekdays"):
            for i, d in enumerate(days):
                if q in str(d.get("english", "")).lower() or q in str(d.get("roman", "")).lower() or q in str(d.get("hindi", "")).lower():
                    idx = i
                    break
        self.session_data["weekday_idx"] = idx
        active = days[idx]

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append("Weekdays (Hindi & English)")
        gam_meta = self._add_star_and_check_level(1)

        spoken = (
            f"Ek hafte mein 7 din hote hain! Aaj ka day hai Day {active['order']}: "
            f"{active['english']}, Hindi mein {active['hindi']}! {active['tip']}"
        )
        sheet_payload = {
            "action": "open",
            "sheet_id": f"weekdays_group_{active['order']}",
            "component": "weekdays_card",
            "title": "7 Days of the Week • सप्ताह के 7 दिन",
            "subtitle": f"Grouped Hindi + English • {gam_meta['level_title']}",
            "badge": "WEEKDAYS 📅",
            "emoji": active.get("emoji", "📅"),
            "active_index": idx,
            "active_item": active,
            "weekdays": days,
            "steps": [f"{d['order']}. {d['english']} — {d['hindi']}" for d in days],
            "actions": [
                {"id": "prev_weekday", "label": "⬅️ Prev Day", "action": "prev_weekday"},
                {"id": "next_weekday", "label": "Next Day ➡️", "action": "next_weekday"},
                {"id": "start_clock_time", "label": "⏰ Learn Clock", "action": "start_clock_time"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"},
            ],
            "speech_hint": spoken,
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        return spoken

    @llm.ai_callable(description="Teach the 12 Months of the Year (January/जनवरी to December/दिसंबर) grouped together in both Hindi and English with seasons and day counts.")
    async def teach_months(
        self,
        month_or_nav: Annotated[str, "Month name (January..December or Hindi जनवरी..दिसंबर), 'all', 'next', or 'prev'"] = "January",
    ) -> str:
        """Teaches 12 Months grouped together in Hindi + English with seasons."""
        logger.info(f"🗓️ [KidsCurriculum] teach_months: month_or_nav={month_or_nav}")
        self.record_tool_invocation("teach_months", {"month_or_nav": month_or_nav})
        self._ensure_game_state()

        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        months = [
            {
                "order": int(m.get("order_no") or (i + 1)),
                "english": str(m.get("name_en") or m.get("title") or ""),
                "hindi": str(m.get("name_hi") or ""),
                "days": str(m.get("days_count") or "30"),
                "season": str(m.get("season") or ""),
                "emoji": str(m.get("emoji") or "🗓️"),
                "tip": str(m.get("tip") or ""),
            }
            for i, m in enumerate(client._months)
        ]
        if not months:
            return "Saal mein 12 mahine hote hain: January se December!"

        q = (month_or_nav or "January").strip().lower()
        idx = int(self.session_data.get("month_idx", 0))
        if q == "next":
            idx = (idx + 1) % len(months)
        elif q == "prev":
            idx = (idx - 1) % len(months)
        elif q not in ("", "all", "months", "year"):
            for i, m in enumerate(months):
                if q in str(m.get("english", "")).lower() or q in str(m.get("hindi", "")).lower() or q in str(m.get("season", "")).lower():
                    idx = i
                    break
        self.session_data["month_idx"] = idx
        active = months[idx]

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append("12 Months (Hindi & English)")
        gam_meta = self._add_star_and_check_level(1)

        spoken = (
            f"Ek saal mein 12 mahine hote hain! Month {active['order']}: "
            f"{active['english']}, Hindi mein {active['hindi']}! Ismein {active['days']} din hote hain. {active['tip']}"
        )
        sheet_payload = {
            "action": "open",
            "sheet_id": f"months_group_{active['order']}",
            "component": "months_card",
            "title": "12 Months of the Year • साल के 12 महीने",
            "subtitle": f"Hindi & English + Seasons • {gam_meta['level_title']}",
            "badge": "12 MONTHS 🗓️",
            "emoji": active.get("emoji", "🗓️"),
            "active_index": idx,
            "active_item": active,
            "months": months,
            "steps": [f"{m['order']}. {m['english']} ({m['hindi']}) • {m['days']}d" for m in months],
            "actions": [
                {"id": "prev_month", "label": "⬅️ Prev Month", "action": "prev_month"},
                {"id": "next_month", "label": "Next Month ➡️", "action": "next_month"},
                {"id": "teach_weekdays", "label": "📅 Weekdays", "action": "teach_weekdays"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"},
            ],
            "speech_hint": spoken,
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        return spoken

    @llm.ai_callable(description="Teach kids how to read an analog and digital Clock/Watch step-by-step: starting from Watch Concept (hands & 60 minutes), then Basic (:00 O'Clock), Medium (:30 Half / :15 Sawa / :45 Paune), to High (exact minutes & AM/PM).")
    async def teach_clock_time(
        self,
        stage_or_nav: Annotated[str, "Curriculum stage: 'concept', 'basic', 'medium', 'medium_quarter', 'high', 'next', or 'prev'"] = "concept",
    ) -> str:
        """Progressive Watch & Clock learning from Concept of hands to exact minutes + AM/PM."""
        logger.info(f"⏰ [KidsCurriculum] teach_clock_time: stage_or_nav={stage_or_nav}")
        self.record_tool_invocation("teach_clock_time", {"stage_or_nav": stage_or_nav})
        self._ensure_game_state()

        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        stages = [
            {
                "level": str(st.get("stage_level") or "concept"),
                "title": str(st.get("title") or "Watch & Time Reading"),
                "hour": int(st.get("hour") or 3),
                "minute": int(st.get("minute") or 0),
                "show_seconds": bool(st.get("show_seconds", False)),
                "rule": str(st.get("rule_hi") or st.get("rule_en") or ""),
                "speech": str(st.get("speech_script") or ""),
            }
            for st in client._clock_time
        ]
        if not stages:
            return "Ghadi mein chhoti suii hour dikhati hai aur badi suii minute dikhati hai!"

        q = (stage_or_nav or "concept").strip().lower()
        idx = int(self.session_data.get("clock_stage_idx", 0))
        if q == "next":
            idx = (idx + 1) % len(stages)
        elif q == "prev":
            idx = (idx - 1) % len(stages)
        else:
            stage_aliases = {
                "concept": 0, "watch": 0, "intro": 0, "sui": 0,
                "basic": 1, "oclock": 1, "o'clock": 1, "full": 1,
                "medium": 2, "half": 2, "sadhe": 2, "30": 2,
                "quarter": 3, "medium_quarter": 3, "sawa": 3, "paune": 3, "15": 3, "45": 3,
                "high": 4, "advanced": 4, "exact": 4, "ampm": 4, "am": 4, "pm": 4,
            }
            if q in stage_aliases:
                idx = min(stage_aliases[q], len(stages) - 1)
            else:
                for i, st in enumerate(stages):
                    if q in str(st.get("level", "")).lower() or q in str(st.get("title", "")).lower():
                        idx = i
                        break

        self.session_data["clock_stage_idx"] = idx
        stage = stages[idx]

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append("Clock & Time Reading")
        gam_meta = self._add_star_and_check_level(1)

        sheet_payload = {
            "action": "open",
            "sheet_id": f"clock_learn_{stage.get('level', idx)}",
            "component": "clock_learning",
            "title": stage.get("title", "Clock & Time Reading ⏰"),
            "subtitle": f"Stage {idx + 1} of {len(stages)} • {gam_meta['level_title']}",
            "badge": "CLOCK CONCEPT ⏰" if idx == 0 else f"STAGE {idx + 1} ⏰",
            "emoji": "⏰",
            "stage_index": idx,
            "total_stages": len(stages),
            "level": stage.get("level", "concept"),
            "hour": int(stage.get("hour", 3)),
            "minute": int(stage.get("minute", 0)),
            "show_seconds": bool(stage.get("show_seconds", False)),
            "rule": stage.get("rule", ""),
            "stages": stages,
            "actions": [
                {"id": "prev_clock_stage", "label": "⬅️ Prev Stage", "action": "prev_clock_stage"},
                {"id": "next_clock_stage", "label": "Next Stage ➡️", "action": "next_clock_stage"},
                {"id": "start_clock_puzzle", "label": "🎯 Play Clock Puzzle", "action": "start_clock_puzzle"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"},
            ],
            "speech_hint": stage.get("speech", ""),
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        return stage.get("speech", "")

    @llm.ai_callable(description="Start an interactive 'Set the Clock' puzzle where the child moves Hour and Minute hands to match the target time (Basic O'Clock, Medium Half/Quarter, or High Exact Minutes).")
    async def start_clock_puzzle(
        self,
        difficulty: Annotated[str, "Puzzle difficulty: 'basic', 'medium', or 'high'"] = "basic",
    ) -> str:
        """Starts an interactive Clock setting puzzle on the child's bottom sheet."""
        logger.info(f"🎯 [KidsCurriculum] start_clock_puzzle: difficulty={difficulty}")
        self.record_tool_invocation("start_clock_puzzle", {"difficulty": difficulty})
        self._ensure_game_state()

        diff = (difficulty or "basic").strip().lower()
        if diff == "high":
            targets = [(2, 20, "2:20"), (5, 40, "5:40"), (7, 25, "7:25"), (9, 10, "9:10")]
        elif diff == "medium":
            targets = [(3, 30, "3:30 (Saadhe Teen)"), (4, 15, "4:15 (Sawa Chaar)"), (6, 30, "6:30 (Saadhe Chhe)"), (8, 45, "8:45 (Paune Nau)")]
        else:
            diff = "basic"
            targets = [(3, 0, "3:00 (3 O'Clock)"), (5, 0, "5:00 (5 O'Clock)"), (7, 0, "7:00 (7 O'Clock)"), (9, 0, "9:00 (9 O'Clock)")]

        target_hour, target_minute, label = random.choice(targets)
        self.session_data["active_clock_puzzle"] = {
            "target_hour": target_hour,
            "target_minute": target_minute,
            "label": label,
            "difficulty": diff,
            "solved": False,
        }

        spoken = (
            f"Chalo ek Clock Puzzle khelte hain! Apni ghadi par {label} baja kar dikhao! "
            f"Hour aur Minute buttons se suii ghumao aur Check Time dabao!"
        )
        sheet_payload = {
            "action": "open",
            "sheet_id": f"clock_puzzle_{target_hour}_{target_minute}",
            "component": "clock_puzzle",
            "title": f"Set the Clock: {label}",
            "subtitle": f"Difficulty: {diff.title()} • Chhoti Hour + Badi Minute suii set karo!",
            "badge": f"CLOCK PUZZLE ({diff.upper()}) 🎯",
            "emoji": "🕰️",
            "hour": 12,
            "minute": 0,
            "target_hour": target_hour,
            "target_minute": target_minute,
            "target_label": label,
            "difficulty": diff,
            "hint": "Chhoti red suii target hour par, aur badi blue suii minute par (number × 5) set karo!",
            "actions": [
                {"id": "clock_learn_concept", "label": "📖 Concept", "action": "clock_learn_concept"},
                {"id": "clock_puzzle_new", "label": "🔄 New Time", "action": "clock_puzzle_new"},
                {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"},
            ],
            "speech_hint": spoken,
        }
        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        return spoken

    async def check_clock_puzzle_answer(self, hour: int, minute: int) -> str:
        """Evaluates child's clock hand placement from the interactive Clock Puzzle widget."""
        puzzle = self.session_data.get("active_clock_puzzle") or {}
        if not puzzle:
            return f"Aapne ghadi par {hour}:{minute:02d} set kiya! Bahut badhiya!"
        t_h = int(puzzle.get("target_hour", 3))
        t_m = int(puzzle.get("target_minute", 0))
        norm_h = 12 if (hour % 12) == 0 else (hour % 12)
        norm_th = 12 if (t_h % 12) == 0 else (t_h % 12)
        if norm_h == norm_th and int(minute) == t_m:
            puzzle["solved"] = True
            self._add_star_and_check_level(2)
            return f"Wah Champion! Bilkul sahi — aapne ghadi par {t_h}:{t_m:02d} bajaa diye! +2 stars mile! Ek naya time try karein?"
        hint_part = "Chhoti Hour suii check karo" if norm_h != norm_th else "Badi Minute suii check karo (number multiply 5)"
        return f"Abhi {norm_h}:{int(minute):02d} baja hai, humein {t_h}:{t_m:02d} bajana hai! Hint: {hint_part}."
