"""kids_visual_quiz_games.py - Character switching, rewards, painting canvas, visual image quiz, and topic rotation."""

import os
import json
import logging
import random
import asyncio
import time
from typing import Annotated, Dict, Any, List, Optional
from livekit.agents import llm
from .kids_games_data import (
    CURIOSITY_BANK,
    RIDDLES_BANK,
    GOOD_HABITS,
    ROLEPLAY_MISSIONS,
    KIDS_VIDEOS,
    HINDI_VARNAMALA,
    VARNAMALA_LETTERS,
    COUNTING_1_TO_100,
    GOOD_AND_BAD_HABITS,
    DAILY_QUOTES_365,
    MUSICAL_DATASET,
    HINDI_READING_WORDS,
    ENGLISH_READING_WORDS,
    PRIMARY_CLASS2_VOCABULARY,
    JIGSAW_PUZZLES,
    PHOTO_MEMORY_ITEMS,
    TOPIC_ROTATION_CATALOG,
)

logger = logging.getLogger("toolchain.interactive.kids_games")


class KidsVisualQuizGamesMixin:
    """Character switching, rewards, painting canvas, visual image quiz, and topic rotation."""

    @llm.ai_callable(description="Switches the active on-screen AI character when the child asks to talk to Puruva, Kairi, or Tray (e.g. 'Mujhe Puruva se baat karni hai', 'Kairi ko bulao', 'Tray bhaiya se baat karni hai').")
    async def switch_active_character(
        self,
        character_name: Annotated[str, "The name of the character to summon: 'puruva' (Puruva AI - Sweet Teacher & Mentor), 'kairi' (Masti Champ / Gamer), 'tray' (Science Explorer)"] = "puruva"
    ) -> str:
        """Dynamically switches active character, emits character_info packet to Flutter, and returns personalized switch greeting."""
        from personas.kids_characters import get_character, get_switch_greeting
        self._ensure_game_state()

        cname_clean = character_name.strip().lower()
        if "kairi" in cname_clean:
            char_id = "kairi"
        elif "tray" in cname_clean:
            char_id = "tray"
        else:
            char_id = "puruva"

        new_char = get_character(char_id)
        if hasattr(self, "session") and self.session:
            self.session.active_character = new_char

        # Broadcast character update to Flutter LiveKit room
        if hasattr(self, "room") and self.room and self.room.local_participant:
            char_pkt = {
                "type": "character_info",
                "character_id": new_char["id"],
                "name": new_char["name"],
                "display_name": new_char["display_name"],
                "title": new_char["title"],
                "avatar_url": new_char["avatar_url"],
                "avatar_asset": new_char.get("avatar_asset", ""),
                "avatar_data_path": new_char.get("avatar_data_path", ""),
                "character_type": new_char.get("character_type", ""),
                "theme_color": new_char["theme_color"],
                "pitch": new_char["pitch"],
                "rate": new_char["rate"],
                "role_badge": new_char["role_badge"],
            }
            try:
                await self.room.local_participant.publish_data(
                    json.dumps(char_pkt).encode("utf-8"),
                    reliable=True
                )
            except Exception as e:
                logger.warning(f"Error publishing character switch packet: {e}")

        caller_name = ""
        if hasattr(self, "caller_name") and self.caller_name:
            caller_name = self.caller_name
        elif hasattr(self, "session_data") and "user_name" in self.session_data:
            caller_name = self.session_data.get("user_name", "")

        return get_switch_greeting(char_id, caller_name)

    @llm.ai_callable(description="Reward the child with stars and trigger glowing star jar fly animation with colorful confetti on the phone screen.")
    async def award_stars_and_celebrate(
        self,
        star_count: Annotated[int, "Number of stars to award, usually 1 to 3"] = 1,
        reason: Annotated[str, "Reason for reward, e.g. 'sahi jawab', 'good habit', 'story completed'"] = "sahi jawab"
    ) -> str:
        """Explicit tool to reward stars and trigger live celebrations on child's screen."""
        self.record_tool_invocation("award_stars_and_celebrate", {"star_count": star_count, "reason": reason})
        self._ensure_game_state()
        count = max(1, min(5, star_count))
        res = self._add_star_and_check_level(bonus=count, reason=reason)
        return (
            f"Hooray! Congratulations champ! Aapko milte hain {count} chamakte hue Stars ⭐! "
            f"Aapke paas ab total {res['stars']} stars hain! Level: {res['level_title']}!"
        )

    @llm.ai_callable(description="Set the character's emotional face reaction on screen: 'curious' (head tilt when asking question), 'happy' (rosy blush & smile), 'celebrating' (joyous bounce), or 'neutral'.")
    async def set_character_emotion(
        self,
        emotion: Annotated[str, "'curious', 'happy', 'celebrating', 'neutral'"] = "happy"
    ) -> str:
        """Sets character's emotional reaction and broadcasts to Flutter avatar."""
        self.record_tool_invocation("set_character_emotion", {"emotion": emotion})
        clean = (emotion or "happy").lower().strip()
        if hasattr(self, "room") and self.room and self.room.local_participant:
            try:
                pkt = {
                    "type": "character_emotion",
                    "emotion": clean
                }
                await self.room.local_participant.publish_data(
                    json.dumps(pkt).encode("utf-8"),
                    reliable=True
                )
            except Exception as e:
                logger.debug(f"Failed to publish character_emotion: {e}")
        return f"Character emotion set to {clean}."

    @llm.ai_callable(
        description="Open interactive Drawing & Coloring Studio for kids with 100+ Admin sketches (House, Car, Tiger, Flower, Rocket, Blank Free Draw). Supports Tap Bucket Fill, Finger Brush Paint, Mixed AI Mission, and Blank Canvas with voice-guided color challenges and stars!"
    )
    async def open_painting_canvas(
        self,
        topic: Annotated[str, "Drawing topic: 'house', 'car', 'tiger', 'flower', 'rocket', 'free_draw', 'random'"] = "house",
        outline_guide: Annotated[str, "Interaction mode: 'auto_rotate', 'tap_fill', 'brush_trace', 'step_by_step_mixed', 'blank_free_draw'"] = "auto_rotate",
    ) -> str:
        """Opens the 4-mode interactive Drawing Studio populated dynamically from PostgreSQL sketches & regions."""
        self.record_tool_invocation("open_painting_canvas", {"topic": topic, "outline_guide": outline_guide})
        self._ensure_game_state()
        from mcp_server.kids_content_client import KidsContentClient
        client = KidsContentClient.get_instance()
        await client.ensure_synced()

        clean_topic = (topic or "house").strip().lower()
        want_mode = (outline_guide or "auto_rotate").strip().lower()
        if want_mode not in ("auto_rotate", "tap_fill", "brush_trace", "step_by_step_mixed", "blank_free_draw"):
            want_mode = "auto_rotate"
        if clean_topic in ("free_draw", "blank", "blank canvas", "khud drawing"):
            want_mode = "blank_free_draw"

        seen_draws = set(self.session_data.setdefault("shown_drawing_ids", []))
        sketch = await client.pick_drawing_sketch(topic=clean_topic, mode=want_mode, exclude_ids=seen_draws)
        if sketch and sketch.get("id"):
            self.session_data["shown_drawing_ids"].append(sketch["id"])

        mode = want_mode
        if mode == "auto_rotate":
            modes_cycle = ["tap_fill", "brush_trace", "step_by_step_mixed", "blank_free_draw"]
            rot_idx = int(self.session_data.get("drawing_mode_idx", 0))
            mode = modes_cycle[rot_idx % len(modes_cycle)]
            self.session_data["drawing_mode_idx"] = rot_idx + 1

        regions = list((sketch or {}).get("regions") or [])
        sketch_id = str((sketch or {}).get("id") or f"draw_{clean_topic}")
        title_str = str((sketch or {}).get("title_en") or clean_topic.capitalize())
        title_hi = str((sketch or {}).get("title_hi") or "")
        if title_hi:
            title_str = f"{title_str} ({title_hi})"

        first_prompt = (
            "Apni pasand ka kuch mast draw karo! Brushes aur Stamps try karo!"
            if mode == "blank_free_draw" or not regions
            else str(regions[0].get("ai_prompt") or f"Chalo {regions[0].get('label_en', 'Part 1')} mein {regions[0].get('color_name', 'Red')} color fill karo!")
        )

        self.session_data["active_drawing_session"] = {
            "sketch_id": sketch_id,
            "title": title_str,
            "mode": mode,
            "regions": regions,
            "active_step_index": 0,
            "completed_regions": [],
        }

        sheet_payload = {
            "action": "open",
            "sheet_id": f"drawing_{sketch_id}_{mode}",
            "component": "drawing_studio",
            "title": f"🎨 {title_str}",
            "subtitle": first_prompt,
            "topic": clean_topic,
            "sketch_id": sketch_id,
            "svg_url": str((sketch or {}).get("svg_url") or ""),
            "view_box": str((sketch or {}).get("view_box") or "0 0 300 300"),
            "mode": mode,
            "regions": regions,
            "active_step_index": 0,
            "colors": ["#EF4444", "#3B82F6", "#10B981", "#F59E0B", "#8B5CF6", "#EC4899", "#92400E", "#38BDF8", "#111827", "#FFFFFF"],
            "default_color": "#EF4444",
            "stroke_width": 8.0,
            "auto_dismiss_seconds": 0,
            "actions": [
                {"id": "drawing_mode_fill", "label": "🪣 Fill Color", "action": "drawing_mode_fill"},
                {"id": "drawing_mode_brush", "label": "🖌️ Brush", "action": "drawing_mode_brush"},
                {"id": "drawing_mode_blank", "label": "📝 Blank", "action": "drawing_mode_blank"},
                {"id": "drawing_next_sketch", "label": "Next Sketch ➡️", "action": "drawing_next_sketch"},
            ],
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        return f"Drawing Studio khul gaya hai! {first_prompt}"

    async def verify_drawing_action(
        self,
        sketch_id: str = "",
        region_id: str = "",
        color_hex: str = "",
        mode: str = "tap_fill",
        completed_all: bool = False,
    ) -> str:
        """Instant zero-latency handler for child's Tap-Fill / Brush / Blank Canvas drawing actions."""
        self._ensure_game_state()
        sess = self.session_data.get("active_drawing_session") or {}
        regions = list(sess.get("regions") or [])
        completed = list(sess.get("completed_regions") or [])
        if region_id and region_id not in completed:
            completed.append(region_id)
        sess["completed_regions"] = completed

        res = self._add_star_and_check_level(bonus=2 if completed_all else 1, reason=f"drawing_{sketch_id}_{region_id}")
        next_idx = int(sess.get("active_step_index", 0)) + 1

        if mode == "blank_free_draw" or completed_all or next_idx >= len(regions):
            return (
                f"WAAAH ARTIST CHAMP! 🎨 Bilkul shaandaar colors bhare hain! "
                f"Aapke total stars ho gaye {res['stars']}! Agla sketch try karein ya khud kuch draw karein?"
            )

        sess["active_step_index"] = next_idx
        nxt = regions[next_idx]
        nxt_prompt = str(nxt.get("ai_prompt") or f"Ab {nxt.get('label_en', 'next part')} mein {nxt.get('color_name', 'blue')} color bharo!")
        return f"Shabash! Bilkul sahi color bhara! +1 ⭐! {nxt_prompt}"

    @llm.ai_callable(
        description="Analyze and praise the child's completed drawing on the painting canvas. Gives warm praise on colors, shapes, and awards celebration stars."
    )
    async def analyze_child_drawing(
        self,
        topic: Annotated[str, "Topic drawn, e.g. 'house', 'tree', 'cat'"] = "house",
        quality_feedback: Annotated[str, "Encouraging comment e.g. 'bahut sundar', 'shandar colors'"] = "bahut sundar"
    ) -> str:
        """Analyzes drawing and triggers star celebrations."""
        self.record_tool_invocation("analyze_child_drawing", {"topic": topic, "quality_feedback": quality_feedback})
        self._ensure_game_state()
        res = self._add_star_and_check_level(bonus=2, reason=f"drawing_{topic}")

        praise_templates = {
            "house": "Arey waah champ! Kitna pyara ghar draw kiya hai! Chhat aur darwaza bilkul perfect hai! Ye mile aapko 2 Golden Stars ⭐⭐!",
            "tree": "Superstar! Ped ke patte aur daaliyan kitni sundar lag rahi hain! 2 Golden Stars aapke hue ⭐⭐!",
            "sun": "Wah! Itna chamakta aur pyara sooraj banaya hai aapne! Kamra roshan ho gaya! ⭐⭐",
            "cat": "Meow meow! Billi ke kaan aur poochh kitni cute banayi hai! Kamaal kar diya! ⭐⭐",
        }
        speech = praise_templates.get(topic.lower(), f"Arey waah! {topic.capitalize()} kitna shandar draw kiya hai aapne! Ye mile aapko 2 Golden Stars ⭐⭐!")
        return f"{speech} Aapke total stars: {res['stars']}!"

    @llm.ai_callable(
        description="Show photo, image, picture, or start 'Pehchano Kaun?' animal quiz on child screen in bottom sheet. MUST CALL this tool whenever child asks to see an animal or photo (e.g. 'photo dikhao', 'hathi dekhna hai', 'sher dikhao', 'tasveer dikhao', 'billi dikhao', 'photo open karo'), or when playing visual guessing games."
    )
    async def start_visual_image_quiz(
        self,
        topic: Annotated[str, "Topic or animal, e.g. 'elephant', 'lion', 'tiger', 'dog', 'cat', 'horse', 'cow', 'monkey', 'rabbit', 'peacock', 'duck', 'apple', 'mango'"] = "random",
        question: Annotated[str, "Quiz question in Hinglish, e.g. 'Ye kiska photo hai?'"] = "",
        options: Annotated[List[str], "List of 3 options, e.g. ['Haathi (Elephant)', 'Sher (Lion)', 'Bhalu (Bear)']"] = None,
        correct_answer: Annotated[str, "Correct option string"] = ""
    ) -> str:
        """Displays a visual image quiz card with interactive buttons and starts inactivity prompt timer."""
        self.record_tool_invocation("start_visual_image_quiz", {"topic": topic, "question": question})
        self._ensure_game_state()

        # Visual quiz library hydrated from API / safe in-memory defaults
        library = {
            "elephant": {
                "image_url": "https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600",
                "question": "Ye kiska photo hai? Badi si soond aur bade bade kaan!",
                "options": ["Haathi (Elephant)", "Ghoda (Horse)", "Sher (Lion)"],
                "correct": "Haathi (Elephant)",
                "clue": "Iski lambi si soond hoti hai aur ye sabse bada janwar hai!",
                "fact": "Haathi apni soond se 8 se 9 liter paani ek baar me pee sakta hai!"
            },
            "lion": {
                "image_url": "https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600",
                "question": "Ye kiska photo hai? Jungle ka raja jo tez dahaad maarta hai!",
                "options": ["Sher (Lion)", "Billi (Cat)", "Kutta (Dog)"],
                "correct": "Sher (Lion)",
                "clue": "Ye jungle ka raja hai aur iski gardan par lambe baal hote hain!",
                "fact": "Sher ki dahaad 8 kilometer door tak sunai deti hai!"
            },
            "tiger": {
                "image_url": "https://images.unsplash.com/photo-1561731216-c3a4d99437d5?w=600",
                "question": "Ye kaun sa janwar hai? Peeli aur kaali dhaariyon wala hamara rashtriya pashu!",
                "options": ["Baagh (Tiger)", "Cheetah", "Billi (Cat)"],
                "correct": "Baagh (Tiger)",
                "clue": "Iske shareer par kaali stripes hoti hain aur ye bohot tej daudta hai!",
                "fact": "Baagh hamara National Animal hai aur paani me tairna bohot pasand karta hai!"
            },
            "dog": {
                "image_url": "https://images.unsplash.com/photo-1543466835-00a7907e9de1?w=600",
                "question": "Ye kaun sa wafadaar janwar hai? Wuff-wuff karta hai aur pooch hilata hai!",
                "options": ["Kutta (Dog)", "Billi (Cat)", "Khargosh (Rabbit)"],
                "correct": "Kutta (Dog)",
                "clue": "Ye hamare ghar ki rakhwali karta hai aur wuff-wuff bhaunkta hai!",
                "fact": "Dogs ki sunne aur soonghne ki shakti insano se 40 guna zyada hoti hai!"
            },
            "cat": {
                "image_url": "https://images.unsplash.com/photo-1514888286974-6c03e2ca1dba?w=600",
                "question": "Ye kaun sa pyara janwar hai? Meow-meow karti hai aur doodh peeti hai!",
                "options": ["Billi (Cat)", "Kutta (Dog)", "Ch चूहा (Mouse)"],
                "correct": "Billi (Cat)",
                "clue": "Ye chuhe pakadti hai aur meow meow karti hai!",
                "fact": "Billiyan andhere me bhi bilkul saaf dekh sakti hain!"
            },
            "horse": {
                "image_url": "https://images.unsplash.com/photo-1534447677768-be436bb09401?w=600",
                "question": "Ye kaun sa janwar hai? Tabdak-tabdak daudta hai aur hinhinata hai!",
                "options": ["Ghoda (Horse)", "Oonth (Camel)", "Haathi (Elephant)"],
                "correct": "Ghoda (Horse)",
                "clue": "Is par baithkar sawari karte hain aur ye khade hokar bhi so sakta hai!",
                "fact": "Ghoda khade-khade so sakta hai aur bohot tez daudta hai!"
            },
            "cow": {
                "image_url": "https://images.unsplash.com/photo-1546445317-29f4545e9d53?w=600",
                "question": "Ye kaun sa janwar hai? Humein meetha doodh deti hai aur Moo-moo karti hai!",
                "options": ["Gaaye (Cow)", "Bakri (Goat)", "Bhains (Buffalo)"],
                "correct": "Gaaye (Cow)",
                "clue": "Gaumata humein swasth doodh deti hai aur ghaas khati hai!",
                "fact": "Gaaye din bhar me lagbhag 40 kilogram ghaas aur chaara kha sakti hai!"
            },
            "monkey": {
                "image_url": "https://images.unsplash.com/photo-1540573133985-87b6da6d54a9?w=600",
                "question": "Ye kaun sa natkhat janwar hai? Pedon par koodta hai aur kela khana pasand karta hai!",
                "options": ["Bandar (Monkey)", "Bhalu (Bear)", "Khargosh (Rabbit)"],
                "correct": "Bandar (Monkey)",
                "clue": "Ye ek ped se doosre ped par chhalang lagata hai aur kela chheel kar khata hai!",
                "fact": "Bandar insano ki tarah kela chheel kar hi khate hain!"
            },
            "rabbit": {
                "image_url": "https://images.unsplash.com/photo-1585110396000-c9ffd4e4b308?w=600",
                "question": "Ye kaun sa pyara janwar hai? Safed naram gulgula jo laal gajar khata hai!",
                "options": ["Khargosh (Rabbit)", "Billi (Cat)", "Chuha (Rat)"],
                "correct": "Khargosh (Rabbit)",
                "clue": "Iske lambe lambe kaan hote hain aur ye phudak-phudak kar chalta hai!",
                "fact": "Khargosh jab khush hota hai to hawa me koodta hai, jise 'Binky' bolte hain!"
            },
            "peacock": {
                "image_url": "https://images.unsplash.com/photo-1536514498073-50e69d39c6cf?w=600",
                "question": "Ye kaun sa sundar pakshi hai? Baarish mein rang-birange pankh failakar naachta hai!",
                "options": ["Mor (Peacock)", "Totta (Parrot)", "Kabootar (Pigeon)"],
                "correct": "Mor (Peacock)",
                "clue": "Hamara National Bird jiske pankh par sundar chaand jaise nishaan hote hain!",
                "fact": "Mor ke pankh dhoop aur roshni me rang badalte huye dikhayi dete hain!"
            },
            "duck": {
                "image_url": "https://images.unsplash.com/photo-1516467508483-a7212febe31a?w=600",
                "question": "Ye kaun sa pakshi hai? Paani mein tairta hai aur Quack-quack karta hai!",
                "options": ["Battakh (Duck)", "Hans (Swan)", "Murga (Rooster)"],
                "correct": "Battakh (Duck)",
                "clue": "Iske panje jhillidar hote hain jo paani me tairne me madad karte hain!",
                "fact": "Battakh ke pankh waterproof hote hain, paani me bhi geele nahi hote!"
            },
            "apple": {
                "image_url": "https://images.unsplash.com/photo-1560806887-1e4cd0b6cbd6?w=600",
                "question": "Ye kaun sa phal hai? Laal rang ka meetha aur swasthavardhak!",
                "options": ["Seb (Apple)", "Kela (Banana)", "Aam (Mango)"],
                "correct": "Seb (Apple)",
                "clue": "An apple a day keeps the doctor away! Laal rang ka hota hai!",
                "fact": "Seb paani me tair sakta hai kyunki usme 25 percent hawa hoti hai!"
            },
            "mango": {
                "image_url": "https://images.unsplash.com/photo-1553279768-865429fa0078?w=600",
                "question": "Ye kaun sa phal hai? Phalon ka raja, peela aur meetha rasbhara!",
                "options": ["Aam (Mango)", "Santra (Orange)", "Seb (Apple)"],
                "correct": "Aam (Mango)",
                "clue": "Garmiyo me milne wala sabka favorite phalon ka raja!",
                "fact": "Aam Bharat ka Rashtriya Phal (National Fruit) hai!"
            },
        }

        TOPIC_SYNONYMS = {
            "sher": "lion",
            "lion": "lion",
            "singh": "lion",
            "hathi": "elephant",
            "haathi": "elephant",
            "elephant": "elephant",
            "baagh": "tiger",
            "bagh": "tiger",
            "tiger": "tiger",
            "kutta": "dog",
            "dog": "dog",
            "billi": "cat",
            "cat": "cat",
            "ghoda": "horse",
            "horse": "horse",
            "gaaye": "cow",
            "gai": "cow",
            "cow": "cow",
            "bandar": "monkey",
            "monkey": "monkey",
            "khargosh": "rabbit",
            "rabbit": "rabbit",
            "mor": "peacock",
            "peacock": "peacock",
            "battakh": "duck",
            "batakh": "duck",
            "duck": "duck",
            "seb": "apple",
            "apple": "apple",
            "aam": "mango",
            "mango": "mango",
        }

        raw_topic = (topic or "").lower().strip()
        # 0. Adaptive Learning Orchestrator: 5-question pattern rotation + Easy->Medium->Hard ladder
        from orchestrator.adaptive_learning_orchestrator import AdaptiveLearningOrchestrator
        adaptive = AdaptiveLearningOrchestrator(
            self.session_data,
            user_id=str(getattr(self, "user_id", "") or self.session_data.get("user_id", "")),
            call_id=str(getattr(self, "call_id", "") or self.session_data.get("call_id", "")),
        )
        active_pattern = adaptive.current_pattern
        active_diff = adaptive.difficulty
        accepted_answers: List[str] = []

        # If child asked generically ("random"/"any") and pattern rotated to slide_puzzle, launch 4-slide puzzle!
        if raw_topic in ("", "random", "any", "quiz") and active_pattern == "slide_puzzle":
            adaptive.state["pattern_index"] = (int(adaptive.state.get("pattern_index", 0)) + 1) % 5
            return await self.start_jigsaw_puzzle(topic="slide")

        admin_quiz = None
        if raw_topic in ("", "random", "any", "quiz") and active_pattern == "quick_math":
            admin_quiz = adaptive.build_quick_math_question()
            accepted_answers = list(admin_quiz.get("accepted") or [])
        elif raw_topic in ("", "random", "any", "quiz") and active_pattern == "varnamala":
            admin_quiz = adaptive.build_varnamala_question()
            accepted_answers = list(admin_quiz.get("accepted") or [])
        else:
            # 1. Admin-Synced Catalog First (50+ live Admin Quizzes via KidsContentClient / MCP, matched by adaptive difficulty)
            try:
                from mcp_server.kids_content_client import KidsContentClient
                seen_admin = set(self.session_data.setdefault("shown_admin_quiz_ids", []))
                admin_quiz = await KidsContentClient.get_instance().pick_quiz(
                    topic=raw_topic, difficulty=active_diff, exclude_ids=seen_admin
                )
                if admin_quiz and admin_quiz.get("options"):
                    self.session_data["shown_admin_quiz_ids"].append(admin_quiz["id"])
            except Exception:
                admin_quiz = None

        if admin_quiz and admin_quiz.get("options"):
            clean_topic = admin_quiz["id"]
            data = admin_quiz
            raw_opts = list(data["options"])
            final_options = raw_opts
            option_images = list(data.get("option_images") or [])
        else:
            # Fallback to local library if API is unreachable
            if not raw_topic or raw_topic in ["random", "any", "animal", "photo", "janwar", "chitra", "khel"]:
                shown = self.session_data.setdefault("shown_quiz_topics", [])
                available = [k for k in library.keys() if k not in shown[-5:]]
                clean_topic = random.choice(available if available else list(library.keys()))
                shown.append(clean_topic)
            else:
                clean_topic = TOPIC_SYNONYMS.get(raw_topic, raw_topic)
                if clean_topic not in library:
                    clean_topic = random.choice(list(library.keys()))
            data = library[clean_topic]
            raw_opts = list(data["options"])
            random.shuffle(raw_opts)
            final_options = raw_opts
            option_images = []

        # Track 5-question topic streak
        if "topic_streak_state" not in self.session_data:
            self.session_data["topic_streak_state"] = {
                "current_activity": "visual_quiz",
                "activity_index": 0,
                "question_count": 0,
                "target_streak": 5,
            }
        st = self.session_data["topic_streak_state"]
        st["current_activity"] = "visual_quiz"
        st["question_count"] += 1
        q_count = st["question_count"]
        target = st.get("target_streak", 5)

        base_q = data["question"]
        final_question = f"Sawaal {q_count} of {target}: {base_q}"
        final_correct = data["correct"]
        final_img = data["image_url"]
        clue = data.get("clue", "Isko dhyan se dekho!")
        fact = data.get("fact", "Ye bohot hi anokha aur pyara hai!")

        # Ensure quiz_tracking state is initialized (GAP 4 fix: prevents reset-to-elephant bug)
        if "quiz_tracking" not in self.session_data:
            self.session_data["quiz_tracking"] = {
                "unanswered_streak": 0,
                "total_questions": 0,
                "current_animal_index": 0
            }

        # Save active quiz state
        self.session_data["active_visual_quiz"] = {
            "topic": clean_topic,
            "pattern": active_pattern,
            "difficulty": active_diff,
            "question": final_question,
            "options": final_options,
            "correct_answer": final_correct,
            "accepted_answers": accepted_answers,
            "clue": clue,
            "fact": fact,
            "answered": False,
            "created_at": time.time(),
        }

        sheet_payload = {
            "action": "open",
            "sheet_id": f"visual_quiz_{clean_topic}",
            "component": "visual_image_quiz",
            "title": "Pehchano Kaun?",
            "subtitle": final_question,
            "badge": "PHOTO QUIZ",
            "question": final_question,
            "image_url": final_img,
            "options": final_options,
            "option_images": option_images,
            "correct_answer": final_correct,
            "topic": clean_topic,
            "auto_dismiss_seconds": 0,
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        # Cancel any previous watchdog and launch a new child-inactivity watchdog
        self._start_quiz_inactivity_watchdog(final_options, final_correct, clue)

        return random.choice([
            f"Dekho screen par! {final_question}",
            f"Ye dekho! {final_question}",
            f"Naya sawaal! {final_question}",
            f"Batao toh — {final_question}",
            f"Chalo dekhein! {final_question}",
        ])

    def cancel_quiz_timer(self):
        """Cancels the inactivity hint timer when the child speaks or clicks."""
        task = getattr(self, "_quiz_inactivity_task", None)
        if task and not task.done():
            task.cancel()
            setattr(self, "_quiz_inactivity_task", None)

    def _start_quiz_inactivity_watchdog(self, options: List[str], correct_answer: str, clue: str):
        """Monitors child interaction. If child delays 5-6s, reads options aloud for younger kids."""
        self.cancel_quiz_timer()

        async def _watchdog():
            try:
                # First wait: 6 seconds of thinking time
                await asyncio.sleep(6.0)
                quiz = self.session_data.get("active_visual_quiz")
                if not quiz or quiz.get("answered"):
                    return

                # Gently pause instead of auto-closing the screen while child is thinking or AI is talking
                opt_str = ", ".join(str(o) for o in options) if options else "screen par diye gaye options"
                prompt_speech = random.choice([
                    f"Soch rahe ho? Options hain: {opt_str}.",
                    f"Ek chhota hint — screen par {opt_str} hain.",
                    f"Aaram se dekho, {opt_str} me se sahi wala chuno!",
                ])

                agent = getattr(self, "agent", None)
                if getattr(self, "is_paused", False):
                    return
                if agent and hasattr(agent, "say"):
                    await agent.say(prompt_speech, allow_interruptions=True)

                # Optional second gentle clue after 10s — keep sheet open persistently!
                await asyncio.sleep(10.0)
                quiz = self.session_data.get("active_visual_quiz")
                if not quiz or quiz.get("answered"):
                    return

                logger.info("⏳ [VisualQuiz] Still thinking. Providing gentle clue (keeping sheet open)...")
                clue_speech = f"Ek hint: {clue}"
                if agent and hasattr(agent, "say"):
                    await agent.say(clue_speech, allow_interruptions=True)

            except asyncio.CancelledError:
                pass
            except Exception as ex:
                logger.warning(f"[VisualQuiz] Watchdog error: {ex}")

        task = asyncio.create_task(_watchdog())
        setattr(self, "_quiz_inactivity_task", task)

    @llm.ai_callable(
        description="Reads the current visual quiz options out loud for younger kids who cannot read yet."
    )
    async def read_quiz_options_aloud(self) -> str:
        """Reads out all options from the active visual quiz."""
        quiz = self.session_data.get("active_visual_quiz", {})
        options = quiz.get("options", [])
        if not options:
            return "Screen par jo photo hai usko dhyan se dekho champ aur batao kiska chitra hai!"
        opt_str = f"Pehla hai {options[0]}, doosra hai {options[1]}, aur teesra hai {options[2]}"
        return f"Dekho superstar, screen par 3 options hain: {opt_str}! Aapko kaun sa sahi lagta hai?"

    @llm.ai_callable(
        description="Evaluates whether the child's spoken or tapped answer for the visual quiz is correct or incorrect, awards stars, and returns cheerful voice feedback."
    )
    async def evaluate_visual_quiz_answer(
        self,
        selected_answer: Annotated[str, "The animal or option chosen by child, e.g. 'Haathi', 'Elephant', 'Sher', 'Dog'"]
    ) -> str:
        """Validates quiz answer, awards 10 stars on success, or gives a gentle clue on mistake."""
        self._ensure_game_state()
        self.cancel_quiz_timer()

        quiz = self.session_data.get("active_visual_quiz", {})
        correct_full = quiz.get("correct_answer", "Haathi (Elephant)")
        clue = quiz.get("clue", "Isko dhyan se dekho!")
        fact = quiz.get("fact", "Ye bohot pyara aur anokha janwar hai!")

        user_ans = (selected_answer or "").strip().lower()
        corr_low = correct_full.lower()

        # Fuzzy matching tokens for both English and Hindi
        # e.g. "haathi (elephant)" -> tokens: ["haathi", "hathi", "elephant"]
        tokens = [t.strip("(),.!?") for t in corr_low.replace("(", " ").replace(")", " ").split() if len(t) > 2]
        if "haathi" in corr_low:
            tokens.extend(["hathi", "hati"])
        if "kutta" in corr_low:
            tokens.extend(["dog", "doggy", "puppy"])
        if "billi" in corr_low:
            tokens.extend(["cat", "kitty", "kitten"])
        if "sher" in corr_low:
            tokens.extend(["lion", "singh"])
        if "baagh" in corr_low:
            tokens.extend(["bagh", "tiger"])
        if "ghoda" in corr_low:
            tokens.extend(["horse", "ghode"])
        if "gaaye" in corr_low:
            tokens.extend(["gai", "cow"])
        if "bandar" in corr_low:
            tokens.extend(["monkey", "makad"])
        if "khargosh" in corr_low:
            tokens.extend(["rabbit", "bunny"])
        if "mor" in corr_low:
            tokens.extend(["peacock"])
        if "battakh" in corr_low:
            tokens.extend(["duck", "batakh"])
        if "seb" in corr_low:
            tokens.extend(["apple"])
        if "aam" in corr_low:
            tokens.extend(["mango"])

        extra_accepted = [str(x).lower() for x in (quiz.get("accepted_answers") or []) if x]
        is_correct = (
            any(tok in user_ans for tok in tokens)
            or any(tok in user_ans or (len(user_ans) > 1 and user_ans in tok) for tok in extra_accepted)
            or (user_ans in corr_low and len(user_ans) > 0)
            or (corr_low in user_ans)
        )

        # Record answer silently in PostgreSQL + update adaptive difficulty (Easy -> Medium -> Hard) & 5-Q pattern rotation
        try:
            from orchestrator.adaptive_learning_orchestrator import AdaptiveLearningOrchestrator
            adaptive = AdaptiveLearningOrchestrator(
                self.session_data,
                user_id=str(getattr(self, "user_id", "") or self.session_data.get("user_id", "")),
                call_id=str(getattr(self, "call_id", "") or self.session_data.get("call_id", "")),
            )
            adaptive.evaluate_answer(
                question_id=str(quiz.get("topic", "quiz")),
                pattern=str(quiz.get("pattern", "find_image")),
                child_answer=selected_answer,
                correct_answer=correct_full,
                accepted_list=tokens + extra_accepted,
                input_mode="voice_or_tap",
            )
        except Exception:
            pass

        if hasattr(self, "persist_structured_turn"):
            self.persist_structured_turn(
                role="user",
                content=f"Quiz Answer: {selected_answer}",
                source="voice",
                msg_type="quiz_answer",
                payload_obj={
                    "topic": quiz.get("topic", "quiz"),
                    "question": quiz.get("question", ""),
                    "selected_option_text": selected_answer,
                    "correct_answer": correct_full,
                    "is_correct": bool(is_correct),
                    "stars_earned": 10 if is_correct else 0,
                },
                stars_delta=10 if is_correct else 0,
                agent_task="visual_quiz_evaluation",
                tool_name="evaluate_visual_quiz_answer",
                tool_reason="Evaluated child's visual quiz answer during voice call",
            )

        if is_correct:
            quiz["answered"] = True
            self._add_star_and_check_level(bonus=10, reason="visual_quiz_correct")

            # Broadcast success update to Flutter bottom sheet
            if hasattr(self, "room") and self.room and self.room.local_participant:
                try:
                    update_pkt = {
                        "type": "interactive_sheet_update",
                        "component": "visual_image_quiz",
                        "status": "correct",
                        "selected_option": selected_answer,
                        "correct_answer": correct_full,
                    }
                    asyncio.create_task(self.room.local_participant.publish_data(
                        json.dumps(update_pkt).encode("utf-8"),
                        reliable=True
                    ))
                except Exception:
                    pass

            if "quiz_tracking" not in self.session_data:
                self.session_data["quiz_tracking"] = {"unanswered_streak": 0, "total_questions": 0, "current_animal_index": 0}
            qt = self.session_data["quiz_tracking"]
            qt["unanswered_streak"] = 0
            qt["total_questions"] += 1

            if qt["total_questions"] >= 10:
                qt["total_questions"] = 0
                return (
                    f"WAAAH SUPERSTAR! 🎉 Bilkul sahi - ye {correct_full} hi hai! 🌟 "
                    f"Aapko milte hain 10 Golden Stars! Humne 10 sawal poore seekh liye! "
                    f"Chalo ab topic change karte hain aur mast drawing banate hain! Banao ek pyara sa flower ya house!"
                )

            return (
                f"Yaaay! Shabash superstar! Bilkul sahi pehchana - ye {correct_full} hi hai! 🌟 "
                f"Aapko milte hain 10 Golden Stars! {fact} Chalo ab agla janwar dekhein ya drawing karein?"
            )
        else:
            # Gentle encouragement: never scold
            clean_wrong = selected_answer.split("(")[0].strip()
            return (
                f"Arey thoda aur socho champ! Ye {clean_wrong} nahi hai. "
                f"Ek clue: {clue} Ek baar aur koshish karo, screen par tap karo ya bolo!"
            )

    async def handle_bottom_sheet_closure(self, component: str = "", is_timeout: bool = False) -> str:
        """Called whenever any interactive bottom sheet closes or times out.
        Maintains continuous kid engagement: asks topic preference or auto-rotates topics!
        """
        self.cancel_quiz_timer()
        self.cancel_preference_timer()
        self._ensure_game_state()

        # 1. Topic Preference sheet closure
        if component == "topic_preference":
            if is_timeout:
                logger.info("⏱️ [TopicPreference] 10s timeout on preference sheet. Auto-switching to next topic!")
                return await self.switch_to_next_topic()
            return "Theek hai champ! Aap jo bolenge, wahi mazedaar activity karenge!"

        # 2. Visual quiz tracking
        if "quiz_tracking" not in self.session_data:
            self.session_data["quiz_tracking"] = {
                "unanswered_streak": 0,
                "total_questions": 0,
                "current_animal_index": 0
            }
        qt = self.session_data["quiz_tracking"]

        if component == "visual_image_quiz":
            if is_timeout:
                qt["unanswered_streak"] += 1
                qt["total_questions"] += 1
                logger.info(f"⏱️ [QuizTracking] Timeout detected. Streak: {qt['unanswered_streak']}/5, Total: {qt['total_questions']}/10")

                # If 5 unanswered or 10 total -> ask topic preference
                if qt["unanswered_streak"] >= 5 or qt["total_questions"] >= 10:
                    qt["unanswered_streak"] = 0
                    qt["total_questions"] = 0
                    return await self.ask_topic_preference(current_topic="quiz")

                # Otherwise advance to next animal
                animals = ["elephant", "lion", "tiger", "dog", "cat", "horse", "cow", "monkey", "rabbit", "peacock", "duck", "apple", "mango"]
                qt["current_animal_index"] = (qt["current_animal_index"] + 1) % len(animals)
                next_animal = animals[qt["current_animal_index"]]
                await self.start_visual_image_quiz(topic=next_animal)
                return f"Koi baat nahi champ! Chalo agla pyara sa janwar dekhte hain! Screen par dekho aur pehchano kaun!"

        # 3. For any other activity sheet closed or timed out: ask topic preference!
        rot = self.session_data.get("topic_rotation", {})
        if not rot.get("pending_preference", False):
            curr_act = component or rot.get("last_activity", "activity")
            return await self.ask_topic_preference(current_topic=curr_act)

        return "Theek hai champ! Chalo aage kya masti karein? Aap bolo ya button tap karo!"

    # ──────────────────────────────────────────────────────────────────────────
    # TOPIC PREFERENCE & CONTINUOUS ENGAGEMENT ROTATION
    # ──────────────────────────────────────────────────────────────────────────

    @llm.ai_callable(
        description="Ask child whether they want to continue the current topic or switch to a different fun topic (puzzle, story, quiz, game, paint, tour, memory). Mandatory between activities or when child pauses!"
    )
    async def ask_topic_preference(
        self,
        current_topic: Annotated[str, "Current topic name, e.g. 'animal quiz', 'puzzle', 'story', 'drawing'"] = "",
        suggest_next: Annotated[str, "Next suggested topic, e.g. 'jigsaw puzzle', 'kahani', 'memory game', 'painting'"] = ""
    ) -> str:
        """Opens dynamic topic preference sheet with 2 big choice buttons and a 10s auto-switch watchdog."""
        self._ensure_game_state()
        rot = self.session_data["topic_rotation"]
        rot["pending_preference"] = True

        # Determine current topic info
        curr_id = current_topic.lower().strip() or rot.get("last_activity", "visual_quiz")
        curr_item = next((t for t in TOPIC_ROTATION_CATALOG if t["id"] == curr_id or curr_id in t["id"]), TOPIC_ROTATION_CATALOG[0])

        # Determine next suggested topic
        curr_idx = next((i for i, t in enumerate(TOPIC_ROTATION_CATALOG) if t["id"] == curr_item["id"]), 0)
        next_idx = (curr_idx + 1) % len(TOPIC_ROTATION_CATALOG)
        next_item = TOPIC_ROTATION_CATALOG[next_idx]

        spoken = (
            f"Superstar! Kya aapko {curr_item['title']} hi continue karna hai, "
            f"ya hum naya topic {next_item['title']} shuru karein? "
            f"Screen par button dabaiye ya bolkar bataiye!"
        )

        sheet_payload = {
            "type": "interactive_sheet",
            "action": "open",
            "sheet_id": "topic_preference_choice",
            "component": "topic_preference",
            "title": "Aage Kya Masti Karein? 🚀",
            "subtitle": f"{curr_item['title']} continue karein ya {next_item['title']} try karein?",
            "badge": "CHOOSE ACTIVITY 🌟",
            "auto_dismiss_seconds": 0,  # Persistent until child selects or speaks
            "speech_hint": spoken,
            "current_topic": {
                "id": curr_item["id"],
                "title": curr_item["title"],
                "icon": curr_item["icon"],
            },
            "suggested_topic": {
                "id": next_item["id"],
                "title": next_item["title"],
                "icon": next_item["icon"],
            },
            "actions": [
                {
                    "id": "continue_topic",
                    "label": f"✅ Continue {curr_item['icon']}",
                    "action": "continue_topic"
                },
                {
                    "id": "change_topic",
                    "label": f"🚀 Naya Topic: {next_item['title']} {next_item['icon']}",
                    "action": "change_topic"
                }
            ],
            "topics": TOPIC_ROTATION_CATALOG
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)

        # Arm 10s inactivity watchdog: if child remains silent, auto-switch to next topic!
        self._start_preference_inactivity_watchdog(next_item["id"], next_item["title"])

        return spoken

    def _start_preference_inactivity_watchdog(self, next_topic_id: str, next_topic_title: str):
        """Starts 10-second timer to auto-change topic if child gives no voice/tap response."""
        self.cancel_preference_timer()

        async def _auto_advance_timer():
            try:
                await asyncio.sleep(10.0)
                if not self.session_data.get("topic_rotation", {}).get("pending_preference", False):
                    return
                logger.info(f"⏱️ [TopicPreference] 10s silence! Auto-transitioning to next topic '{next_topic_title}'")
                await self.switch_to_next_topic(next_topic_id)
            except asyncio.CancelledError:
                pass
            except Exception as e:
                logger.warning(f"⚠️ [TopicPreference] Auto-switch notice: {e}")

        self._preference_timer_task = asyncio.create_task(_auto_advance_timer())

    def cancel_preference_timer(self):
        """Cancels pending topic preference inactivity timer."""
        if hasattr(self, "_preference_timer_task") and self._preference_timer_task and not self._preference_timer_task.done():
            self._preference_timer_task.cancel()
        self._preference_timer_task = None

    async def handle_topic_preference_choice(self, choice_id: str, choice_label: str = "") -> str:
        """Handles child choice from topic preference sheet (either screen tap or voice recognition)."""
        self.cancel_preference_timer()
        self._ensure_game_state()
        rot = self.session_data["topic_rotation"]
        rot["pending_preference"] = False

        cid = choice_id.lower().strip()

        # Option A: Continue current topic
        if cid in ["continue_topic", "continue", "isi_ko_continue", "same", "yahi"]:
            curr_act = rot.get("last_activity", "visual_quiz")
            logger.info(f"🔁 [TopicPreference] Child chose to CONTINUE current topic '{curr_act}'")
            speech = ""
            if curr_act == "visual_quiz" and hasattr(self, "start_visual_image_quiz"):
                speech = await self.start_visual_image_quiz()
            elif curr_act == "jigsaw_puzzle" and hasattr(self, "start_jigsaw_puzzle"):
                speech = await self.start_jigsaw_puzzle()
            elif curr_act == "photo_memory" and hasattr(self, "start_photo_memory_game"):
                speech = await self.start_photo_memory_game()
            elif curr_act == "story" and hasattr(self, "narrate_story"):
                speech = await self.narrate_story()
            elif curr_act == "painting" and hasattr(self, "open_painting_canvas"):
                speech = await self.open_painting_canvas(topic="house")
            elif curr_act == "alphabet" and hasattr(self, "show_alphabet_flashcard"):
                speech = await self.show_alphabet_flashcard(letter="next")
            elif curr_act == "riddle" and hasattr(self, "ask_kids_riddle"):
                speech = await self.ask_kids_riddle(topic="animals")
            elif curr_act == "rhyme" and hasattr(self, "recite_rhyme"):
                speech = await self.recite_rhyme(language="hindi")
            elif curr_act == "places_tour" and hasattr(self, "next_india_place"):
                speech = await self.next_india_place()
            elif curr_act == "maths_tables" and hasattr(self, "teach_maths_tables"):
                speech = await self.teach_maths_tables(number=3)
            elif curr_act == "good_habit" and hasattr(self, "teach_good_and_bad_habit"):
                speech = await self.teach_good_and_bad_habit(habit_topic="next")
            else:
                speech = await self.start_visual_image_quiz()

            full_msg = f"Shabash champ! Chalo isi ko aur aage badhate hain! {speech}"
            if self.agent and hasattr(self.agent, "say"):
                await self.agent.say(full_msg, allow_interruptions=True)
            return full_msg

        # Option B: Switch to next topic in rotation
        if cid in ["change_topic", "dusra_topic", "dusra", "change", "next"]:
            logger.info("🚀 [TopicPreference] Child chose to SWITCH topic")
            return await self.switch_to_next_topic()

        # Option C: Direct jump to specific topic
        target_topic = cid.replace("topic_", "").strip()
        logger.info(f"🎯 [TopicPreference] Child picked specific topic '{target_topic}'")
        return await self.switch_to_next_topic(topic_id=target_topic)

    async def switch_to_next_topic(self, topic_id: str = "") -> str:
        """Transitions AI agent and child to the next activity in rotation."""
        self.cancel_preference_timer()
        self._ensure_game_state()
        rot = self.session_data["topic_rotation"]
        rot["pending_preference"] = False

        if topic_id:
            clean_id = topic_id.replace("topic_", "").strip().lower()
            idx = next((i for i, t in enumerate(TOPIC_ROTATION_CATALOG) if t["id"] == clean_id or clean_id in t["id"]), -1)
            if idx != -1:
                rot["current_index"] = idx
            else:
                rot["current_index"] = (rot["current_index"] + 1) % len(TOPIC_ROTATION_CATALOG)
        else:
            rot["current_index"] = (rot["current_index"] + 1) % len(TOPIC_ROTATION_CATALOG)

        next_item = TOPIC_ROTATION_CATALOG[rot["current_index"]]
        rot["last_activity"] = next_item["id"]
        tool_name = next_item["tool"]

        logger.info(f"🎪 [TopicRotation] Switching to #{rot['current_index']+1}: '{next_item['title']}' ({tool_name})")

        speech = ""
        if tool_name == "start_visual_image_quiz" and hasattr(self, "start_visual_image_quiz"):
            speech = await self.start_visual_image_quiz()
        elif tool_name == "start_jigsaw_puzzle" and hasattr(self, "start_jigsaw_puzzle"):
            speech = await self.start_jigsaw_puzzle()
        elif tool_name == "start_photo_memory_game" and hasattr(self, "start_photo_memory_game"):
            speech = await self.start_photo_memory_game()
        elif tool_name == "narrate_story" and hasattr(self, "narrate_story"):
            speech = await self.narrate_story()
        elif tool_name == "open_painting_canvas" and hasattr(self, "open_painting_canvas"):
            speech = await self.open_painting_canvas(topic="house")
        elif tool_name == "show_alphabet_flashcard" and hasattr(self, "show_alphabet_flashcard"):
            speech = await self.show_alphabet_flashcard(letter="A")
        elif tool_name == "ask_kids_riddle" and hasattr(self, "ask_kids_riddle"):
            speech = await self.ask_kids_riddle(topic="animals")
        elif tool_name == "recite_rhyme" and hasattr(self, "recite_rhyme"):
            speech = await self.recite_rhyme(language="hindi")
        elif tool_name == "explore_india_place" and hasattr(self, "explore_india_place"):
            speech = await self.explore_india_place(place_name="darjeeling")
        elif tool_name == "teach_maths_tables" and hasattr(self, "teach_maths_tables"):
            speech = await self.teach_maths_tables(number=2)
        elif tool_name == "teach_good_and_bad_habit" and hasattr(self, "teach_good_and_bad_habit"):
            speech = await self.teach_good_and_bad_habit(habit_topic="brush")
        else:
            speech = await self.start_visual_image_quiz()

        full_speech = f"Waah champ! Chalo ab hum {next_item['title']} shuru karte hain! {speech}"
        if self.agent and hasattr(self.agent, "say"):
            await self.agent.say(full_speech, allow_interruptions=True)
        return full_speech

    async def advance_to_next_activity(self) -> str:
        """
        Advances to the next question in the current topic streak (5 questions).
        When the 5-question streak is completed, congratulates the child and transitions
        to the next interactive activity in rotation:
        - Visual Image Quiz (5 questions streak)
        - Painting Canvas (open_painting_canvas)
        - Tic-Tac-Toe Game (play_tic_tac_toe)
        - Good & Bad Habits (teach_good_and_bad_habit)
        - Moral Story (narrate_story)
        - Hindi Varnamala (teach_hindi_varnamala)
        - English Phonics & Flashcard (show_alphabet_flashcard)
        - Maths Tables & Counting (teach_maths_tables)
        """
        self._ensure_game_state()
        st = self.session_data.setdefault("topic_streak_state", {
            "current_activity": "visual_quiz",
            "activity_index": 0,
            "question_count": 0,
            "target_streak": 5,
        })
        curr_act = st.get("current_activity", "visual_quiz")
        curr_count = st.get("question_count", 0)
        target = st.get("target_streak", 5)

        logger.info(f"🔄 [ActivityRotation] advance_to_next_activity called. Current: '{curr_act}', count: {curr_count}/{target}")

        if curr_act == "visual_quiz" and curr_count < target:
            # Continue the 5-question quiz streak
            return await self.start_visual_image_quiz(topic="random")

        # Streak complete! Reset count and rotate to next activity
        st["question_count"] = 0
        activities = [
            "painting",
            "tic_tac_toe",
            "good_habit",
            "story",
            "hindi_varnamala",
            "english_phonics",
            "maths_tables",
            "visual_quiz",
        ]
        curr_idx = st.get("activity_index", 0)
        next_idx = (curr_idx + 1) % len(activities)
        st["activity_index"] = next_idx
        next_act = activities[next_idx]
        st["current_activity"] = next_act

        logger.info(f"🎉 [ActivityRotation] Topic streak finished! Rotating to next activity: '{next_act}'")

        if next_act == "painting" and hasattr(self, "open_painting_canvas"):
            speech = await self.open_painting_canvas(topic="flower")
            return f"WAAAH SUPERSTAR! 🎉 Humne 5 sawal poore kar liye! 🌟 Chalo ab mast drawing banate hain! {speech}"
        elif next_act == "tic_tac_toe" and hasattr(self, "play_tic_tac_toe"):
            speech = await self.play_tic_tac_toe(action="start")
            return f"WAAAH SUPERSTAR! 🎉 5 sawal poore ho gaye! Ab Zero-Kaata game khelne ka time hai! {speech}"
        elif next_act == "good_habit" and hasattr(self, "teach_good_and_bad_habit"):
            speech = await self.teach_good_and_bad_habit(habit_topic="brush")
            return f"Superstar! 🎉 Chalo ab ek mast superhero habit seekhein! {speech}"
        elif next_act == "story" and hasattr(self, "narrate_story"):
            speech = await self.narrate_story()
            return f"Shabash champ! 🎉 Chalo ab ek pyari si kahani sunte hain! {speech}"
        elif next_act == "hindi_varnamala" and hasattr(self, "teach_hindi_varnamala"):
            speech = await self.teach_hindi_varnamala(letter="next")
            return f"Arey waah! 🎉 Chalo ab Hindi Varnamala seekhein! {speech}"
        elif next_act == "english_phonics" and hasattr(self, "show_alphabet_flashcard"):
            speech = await self.show_alphabet_flashcard(letter="next")
            return f"Superstar! 🎉 Chalo ab ABCD aur Phonics seekhte hain! {speech}"
        elif next_act == "maths_tables" and hasattr(self, "teach_maths_tables"):
            speech = await self.teach_maths_tables(number=2)
            return f"Arey waah! 🎉 Chalo ab Maths aur 2 ka pahada seekhein! {speech}"
        else:
            st["current_activity"] = "visual_quiz"
            st["question_count"] = 0
            speech = await self.start_visual_image_quiz(topic="random")
            return f"Chalo ab naye 5 sawalon ka mast quiz shuru karte hain! {speech}"
