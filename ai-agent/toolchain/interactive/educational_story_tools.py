"""
educational_story_tools.py - Massive Interactive Educational & Multi-Scene Storytelling Toolchain.

Supports:
1. 15 Learning Card Categories (Animals, Birds, Vegetables, Fruits, Flowers, Vehicles, Appliances, Toys, Healthy vs Unhealthy Food)
   with "Seen?" vs "Eaten?" interactive questions.
2. Multi-Scene Dynamic Storytelling:
   - Each story is divided into sequential scenes.
   - Every scene has its own specific high-definition image and narration text!
   - Dynamic real-time image switching in the bottom sheet as the story progresses.
   - Stepper dots (Scene 1 of 4) and Next/Prev scene controls.
3. 100 Rhymes (Hindi Balgeet + English Nursery Rhymes) with Actions and Lyrics.
4. Smart Activity History & Anti-Repetition Engine.
"""

import json
import random
import logging
from typing import Annotated, Dict, Any, List, Optional
from livekit.agents import llm
from mcp_server.kids_content_client import KidsContentClient, _parse_json_field

logger = logging.getLogger("toolchain.interactive.educational")
LEARNING_CARDS: List[Dict[str, Any]] = []
RHYMES: List[Dict[str, Any]] = []
STORIES: List[Dict[str, Any]] = []


class EducationalStoryToolsMixin:
    """Multimodal educational content, rhymes, and interactive multi-scene story narration toolchain."""

    def _ensure_history_state(self):
        if not hasattr(self, "session_data"):
            self.session_data = {}
        if "activity_history" not in self.session_data:
            self.session_data["activity_history"] = {
                "seen_ids": [],
                "last_type": "story",
                "favorites": []
            }
        if "current_story" not in self.session_data:
            self.session_data["current_story"] = {
                "story_id": "",
                "scene_idx": 0,
                "total_scenes": 1,
                "story_data": {}
            }
        if "kids_gamification" not in self.session_data:
            self.session_data["kids_gamification"] = {
                "stars": 0,
                "level": 1,
                "level_title": "Junior Explorer 🥈",
                "curriculum_tier": "primary",
                "topics_explored": [],
                "words_learned": []
            }

    @llm.ai_callable(description="Show an interactive learning card across 15 categories (pet_animal, wild_animal, bird, snake, vegetable, fruit, flower, vehicle, home_appliances, toys, food_item, chocolate, chips, healthy_food, unhealthy_food) with 'Seen?' or 'Eaten?' questions, habitat facts, and taste description.")
    async def show_learning_card(
        self,
        item_name: Annotated[str, "Name of item (e.g. 'Lion', 'Mor', 'Gajar', 'Aam', 'Train', 'Fridge', 'Teddy', 'Almonds')"] = "",
        category: Annotated[str, "Category: 'pet_animal', 'wild_animal', 'bird', 'snake', 'vegetable', 'fruit', 'flower', 'vehicle', 'home_appliances', 'toys', 'food_item', 'chocolate', 'chips', 'healthy_food', 'unhealthy_food', or 'any'"] = "any",
    ) -> str:
        logger.info(f"🎨 [EduTool] show_learning_card: item='{item_name}', cat='{category}'")
        self.record_tool_invocation("show_learning_card", {"item": item_name, "category": category})
        self._ensure_history_state()

        clean_item = item_name.lower().strip()
        clean_cat = category.lower().strip()

        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        cards_pool = [
            {**_parse_json_field(c.get("config_json"), {}), "id": c.get("id"), "english_name": c.get("title")}
            for c in client._flashcards
        ] or LEARNING_CARDS
        if not cards_pool:
            return "Chalo aaj kuch naya seekhte hain — Lion, Mango, ya Train ke baare mein poochho!"

        matched = None
        if clean_item:
            for card in cards_pool:
                if clean_item in str(card.get("english_name", "")).lower() or clean_item in str(card.get("hindi_name", "")).lower():
                    matched = card
                    break

        if not matched:
            pool = [c for c in cards_pool if clean_cat in ["any", "", "all"] or clean_cat in str(c.get("category", "")).lower()]
            if not pool:
                pool = cards_pool
            seen = self.session_data["activity_history"]["seen_ids"]
            available = [c for c in pool if c.get("id") not in seen]
            matched = random.choice(available if available else pool)

        self.session_data["activity_history"]["seen_ids"].append(matched.get("id", ""))
        self.session_data["activity_history"]["last_type"] = "card"

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Card: {matched.get('english_name', '')}")
        gam["stars"] = gam.get("stars", 0) + 1

        q_type = matched.get("question_type", "seen")
        yes_label = "Haan Khaya Hai! 😋" if q_type == "eaten" else "Haan Dekha Hai! 👀"
        no_label = "Nahi Khaya 🧐" if q_type == "eaten" else "Nahi Dekha 🧐"

        sheet_payload = {
            "action": "open",
            "sheet_id": f"card_{matched.get('id', '')}",
            "component": "learning_card_interactive",
            "title": f"{matched.get('english_name', '')} • {matched.get('hindi_name', '')}",
            "subtitle": f"Category: {matched.get('category', '').replace('_', ' ').capitalize()}",
            "badge": "LEARNING CARD",
            "bgm_track": "playful_tinkle",
            "auto_dismiss_seconds": 25,
            "media": {
                "image_url": matched.get("image_url", ""),
                "caption": matched.get("fun_fact", ""),
                "aspect_ratio": 1.4
            },
            "learning_card": {
                "id": matched.get("id", ""),
                "category": matched.get("category", ""),
                "english_name": matched.get("english_name", ""),
                "hindi_name": matched.get("hindi_name", ""),
                "question_type": q_type,
                "interactive_question": matched.get("interactive_question", f"Kya tumne {matched.get('english_name', '')} dekha hai?"),
                "where_found": matched.get("where_found", ""),
                "taste_or_health": matched.get("taste_or_health", ""),
                "sound": matched.get("sound", ""),
                "fun_fact": matched.get("fun_fact", "")
            },
            "gamification": {
                "stars": gam.get("stars", 1),
                "level": gam.get("level", 1),
                "level_title": gam.get("level_title", "Junior Explorer 🥈"),
                "sfx": "celebration_fanfare"
            },
            "interactive_input": {
                "type": "action_bar",
                "actions": [
                    {"id": f"{q_type}_yes", "label": yes_label, "action": f"{q_type}_yes"},
                    {"id": f"{q_type}_no", "label": no_label, "action": f"{q_type}_no"},
                    {"id": "next_card", "label": "Agla Card ➡️", "action": "next_card"},
                    {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
                ]
            },
            "speech_hint": matched.get("speech", "")
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        speech_text = matched.get("speech", f"Ye dekhiye screen par {matched.get('english_name')}! {matched.get('interactive_question')}")
        try:
            import os
            from core.live_captions import lookup_or_save_study_cache
            item_id = str(matched.get("id") or matched.get("english_name") or "").strip()
            user_id = str(getattr(self, "user_id", "") or self.session_data.get("user_id") or "guest").strip()
            lang = str(getattr(self, "current_language", "") or getattr(self, "language", "") or "hinglish").strip()
            api_url = os.getenv("HELLO_API_URL") or os.getenv("PRUVA_API_URL") or "http://api:8080"
            if item_id:
                import asyncio
                from core.observability import log_study_usage
                asyncio.create_task(log_study_usage(
                    item_id=item_id,
                    user_id=user_id,
                    trigger_source="user_voice" if item_name else "ai_suggested",
                    item_type="learning_card",
                    domain=str(matched.get("category") or ""),
                    question_or_prompt=item_name or matched.get("english_name"),
                    api_base_url=api_url,
                ))
                res = await lookup_or_save_study_cache(api_url, user_id, item_id, lang)
                if res.get("hit") and res.get("aiResponseText"):
                    return res["aiResponseText"]
                await lookup_or_save_study_cache(api_url, user_id, item_id, lang, speech_text)
        except Exception as ex:
            logger.warning(f"[EduTool] study_cache notice: {ex}")
        return speech_text

    @llm.ai_callable(description="Narrate a rich moral story (Panchatantra, Akbar Birbal, Jataka Tales) with dynamic scene-by-scene image switching. Call whenever the child asks for a story, kahani, katha, or tale.")
    async def narrate_story(
        self,
        story_name: Annotated[str, "Name of the story, e.g. 'Pyaasa Kauwa', 'Kharghosh Aur Kachhua', 'Sher Aur Chuha', 'Birbal Ki Khichdi'"] = "",
        category: Annotated[str, "Category: 'Panchatantra', 'Aesop Fables', 'Jataka Tales', 'Historical & Wisdom', or 'any'"] = "any",
        scene_number: Annotated[int, "Specific scene number (default 1)"] = 1,
    ) -> str:
        logger.info(f"📖 [EduTool] narrate_story: name='{story_name}', cat='{category}', scene={scene_number}")
        self.record_tool_invocation("narrate_story", {"story_name": story_name, "category": category, "scene_number": scene_number})
        self._ensure_history_state()

        clean_name = story_name.lower().strip()
        clean_cat = category.lower().strip()

        matched = None
        # 1. Admin-Synced Story Catalog First (50+ live Admin Stories via KidsContentClient / MCP)
        try:
            from mcp_server.kids_content_client import KidsContentClient
            seen_admin_st = set(self.session_data.setdefault("shown_admin_story_ids", []))
            admin_st = await KidsContentClient.get_instance().pick_story(theme=clean_name, exclude_ids=seen_admin_st)
            if admin_st and admin_st.get("text"):
                try:
                    import os, asyncio
                    from core.observability import log_study_usage
                    asyncio.create_task(log_study_usage(
                        item_id=str(admin_st.get("id") or ""),
                        user_id=str(getattr(self, "user_id", "") or self.session_data.get("user_id") or "guest"),
                        trigger_source="user_voice" if story_name else "ai_suggested",
                        item_type="story",
                        domain="stories",
                        question_or_prompt=story_name or admin_st.get("title"),
                        api_base_url=os.getenv("HELLO_API_URL") or os.getenv("PRUVA_API_URL") or "http://api:8080",
                    ))
                except Exception:
                    pass
                self.session_data["shown_admin_story_ids"].append(admin_st["id"])
                raw_screens = admin_st.get("screens") or []
                mapped_scenes = [
                    {
                        "scene_num": int(sc.get("screen") or (i + 1)),
                        "title": str(sc.get("title") or f"Scene {i + 1}"),
                        "text": str(sc.get("text") or ""),
                        "image_url": str(sc.get("image_url") or admin_st.get("image_url", "")),
                        "motion": str(sc.get("motion") or "zoom_in"),
                        "is_moral": bool(sc.get("is_moral", False)),
                        "speech": str(sc.get("text") or ""),
                    }
                    for i, sc in enumerate(raw_screens)
                ]
                matched = {
                    "id": admin_st["id"],
                    "title": admin_st["title"],
                    "hindi_title": admin_st["title"],
                    "category": "Admin Story",
                    "moral": admin_st.get("moral", ""),
                    "image_url": admin_st.get("image_url", ""),
                    "scenes": mapped_scenes,
                    "paragraphs": [admin_st["text"]],
                }
        except Exception:
            matched = None

        if not matched:
            return "Ek jungle mein ek pyara sher aur nanha chuha rehte the — chalo milkar aage ki kahani banate hain!"

        self.session_data["activity_history"]["seen_ids"].append(matched.get("id", ""))
        self.session_data["activity_history"]["last_type"] = "story"

        scenes = matched.get("scenes", [])
        if not scenes:
            # Fallback legacy paragraphs to scenes
            paras = matched.get("paragraphs", ["Ek pyari si kahani."])
            scenes = [
                {
                    "scene_num": i + 1,
                    "title": f"Scene {i + 1}",
                    "text": p,
                    "image_url": matched.get("image_url", "https://images.unsplash.com/photo-1544816155-12df9643f363?w=800&q=80"),
                    "speech": p
                }
                for i, p in enumerate(paras)
            ]

        total_scenes = len(scenes)
        target_idx = max(0, min(scene_number - 1, total_scenes - 1))
        current_scene = scenes[target_idx]

        # Save active story state for next_story_scene / prev_story_scene
        self.session_data["current_story"] = {
            "story_id": matched.get("id", "story_1"),
            "scene_idx": target_idx,
            "total_scenes": total_scenes,
            "story_data": matched,
            "scenes": scenes
        }

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Story: {matched.get('title', '')}")
        gam["stars"] = gam.get("stars", 0) + 1

        sheet_payload = {
            "action": "open",
            "sheet_id": f"story_{matched.get('id')}_s{current_scene.get('scene_num', target_idx + 1)}",
            "component": "story_scene",
            "title": f"📖 {matched.get('title', '')}",
            "subtitle": f"Scene {target_idx + 1} of {total_scenes} • {current_scene.get('title', '')}",
            "badge": f"SCENE {target_idx + 1}/{total_scenes}",
            "bgm_track": "story_calm",
            "auto_dismiss_seconds": 90,
            "media": {
                "image_url": current_scene.get("image_url", matched.get("image_url", "")),
                "caption": f"Seekh: {matched.get('moral', '')}",
                "aspect_ratio": 1.5
            },
            "story": {
                "story_id": matched.get("id"),
                "title": matched.get("title"),
                "moral": matched.get("moral"),
                "screens": scenes,
            },
            "story_scene": {
                "story_id": matched.get("id"),
                "title": matched.get("title"),
                "story_title": matched.get("title"),
                "moral": matched.get("moral"),
                "scene_num": target_idx + 1,
                "current_scene_num": target_idx + 1,
                "total_scenes": total_scenes,
                "scene_title": current_scene.get("title", f"Scene {target_idx + 1}"),
                "text": current_scene.get("text", ""),
                "image_url": current_scene.get("image_url", ""),
                "motion": current_scene.get("motion", "zoom_in"),
                "is_moral": bool(current_scene.get("is_moral", target_idx == total_scenes - 1)),
                "screens": scenes,
                "karaoke_enabled": True,
                "words_per_minute": 115
            },
            "gamification": {
                "stars": gam.get("stars", 1),
                "level": gam.get("level", 1),
                "level_title": gam.get("level_title", "Junior Explorer 🥈")
            },
            "interactive_input": {
                "type": "action_bar",
                "actions": [
                    {"id": "story_prev_scene", "label": "⬅️ Piche", "action": "story_prev_scene"},
                    {"id": "story_next_scene", "label": "Aage ➡️", "action": "story_next_scene"},
                    {"id": "next_story", "label": "Nayi Kahani 🔄", "action": "next_story"},
                    {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
                ]
            },
            "speech_hint": current_scene.get("speech", current_scene.get("text", ""))
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        # Auto-advance remaining cinematic scenes (2..10, ending with Moral) as AI finishes each scene!
        if target_idx == 0 and total_scenes > 1 and getattr(self, "agent", None) is not None:
            story_id_snap = matched.get("id")
            async def _play_remaining_scenes():
                import asyncio
                await asyncio.sleep(5.5)
                for next_i in range(1, total_scenes):
                    cur_st = self.session_data.get("current_story", {})
                    if cur_st.get("story_id") != story_id_snap:
                        return
                    sc = scenes[next_i]
                    cur_st["scene_idx"] = next_i
                    upd = {
                        "action": "update",
                        "sheet_id": f"story_{story_id_snap}_s{next_i + 1}",
                        "component": "story_scene",
                        "title": f"📖 {matched.get('title', '')}",
                        "subtitle": f"Scene {next_i + 1} of {total_scenes} • {sc.get('title', '')}",
                        "badge": f"SCENE {next_i + 1}/{total_scenes}",
                        "media": {"image_url": sc.get("image_url", ""), "caption": f"Seekh: {matched.get('moral', '')}"},
                        "story_scene": {
                            "story_id": story_id_snap,
                            "title": matched.get("title"),
                            "moral": matched.get("moral"),
                            "scene_num": next_i + 1,
                            "total_scenes": total_scenes,
                            "scene_title": sc.get("title", f"Scene {next_i + 1}"),
                            "text": sc.get("text", ""),
                            "image_url": sc.get("image_url", ""),
                            "motion": sc.get("motion", "zoom_in"),
                            "is_moral": bool(sc.get("is_moral", next_i == total_scenes - 1)),
                            "screens": scenes,
                        },
                    }
                    if hasattr(self, "emit_interactive_sheet"):
                        await self.emit_interactive_sheet(upd)
                    spoken_line = sc.get("speech") or sc.get("text") or ""
                    if spoken_line and getattr(self, "agent", None) and hasattr(self.agent, "say"):
                        await self.agent.say(spoken_line, allow_interruptions=True)
                    await asyncio.sleep(0.8)
            import asyncio
            asyncio.create_task(_play_remaining_scenes())

        intro = f"Chalo, main aapko kahani sunati hoon: '{matched.get('title')}'! Dekhiye screen par pehla scene! " if target_idx == 0 else ""
        narration = current_scene.get('speech', current_scene.get('text', ''))
        return f"{intro}{narration}\n(Instruction: Read this story narration out loud to the child with joyful expression now!)"

    async def next_story_scene(self) -> str:
        logger.info("⏭️ [EduTool] next_story_scene")
        self.record_tool_invocation("next_story_scene", {})
        self._ensure_history_state()

        curr = self.session_data.get("current_story", {})
        scenes = curr.get("scenes", [])
        if not scenes:
            return await self.narrate_story()

        idx = curr.get("scene_idx", 0) + 1
        total = curr.get("total_scenes", len(scenes))
        story_data = curr.get("story_data", {})

        if idx >= total:
            # Reached end of story, celebrate moral and bonus stars!
            gam = self.session_data["kids_gamification"]
            gam["stars"] = gam.get("stars", 0) + 3
            moral = story_data.get("moral", "Achhe bano aur sabki madad karo.")
            return (
                f"Kahani yahan poori hoti hai! Kaisi lagi kahani? "
                f"Is kahani se hame seekh milti hai: {moral}! "
                f"Aapne bohot dhyaan se kahani suni, isliye aapko milte hain 3 Bonus Stars ⭐⭐⭐! "
                f"Kya aap ek aur nayi kahani sunna chahenge?"
            )

        curr["scene_idx"] = idx
        return await self.narrate_story(story_name=story_data.get("title", ""), scene_number=idx + 1)

    async def prev_story_scene(self) -> str:
        logger.info("⏮️ [EduTool] prev_story_scene")
        self.record_tool_invocation("prev_story_scene", {})
        self._ensure_history_state()

        curr = self.session_data.get("current_story", {})
        scenes = curr.get("scenes", [])
        if not scenes:
            return await self.narrate_story()

        idx = max(0, curr.get("scene_idx", 0) - 1)
        story_data = curr.get("story_data", {})
        curr["scene_idx"] = idx
        return await self.narrate_story(story_name=story_data.get("title", ""), scene_number=idx + 1)

    @llm.ai_callable(description="Recite a melodious nursery rhyme with colorful illustrations, lyrics, and karaoke. Call whenever the child asks for a poem, rhyme, kavita, or balgeet.")
    async def recite_rhyme(
        self,
        rhyme_name: Annotated[str, "Name of rhyme, e.g. 'Chanda Mama', 'Twinkle Twinkle', 'Machhli Jal Ki Rani', 'Titli Udi'"] = "",
        language: Annotated[str, "Language: 'hindi', 'english', or 'any'"] = "hindi",
    ) -> str:
        logger.info(f"🎶 [EduTool] recite_rhyme: name='{rhyme_name}', lang='{language}'")
        self.record_tool_invocation("recite_rhyme", {"rhyme_name": rhyme_name, "language": language})
        self._ensure_history_state()

        clean_name = rhyme_name.lower().strip()
        clean_lang = language.lower().strip()

        client = KidsContentClient.get_instance()
        await client.ensure_synced()
        rhymes_pool = [
            {
                "id": r.get("id"),
                "title": r.get("title", ""),
                "language": r.get("language_tag", "hindi"),
                "lyrics": _parse_json_field(r.get("lyrics_lines_json"), []),
                "speech": r.get("tune_hint", ""),
                "image_url": "",
            }
            for r in client._rhymes
        ] or RHYMES
        if not rhymes_pool:
            return "Twinkle twinkle little star, how I wonder what you are!"

        matched = None
        if clean_name:
            for r in rhymes_pool:
                if clean_name in str(r.get("title", "")).lower():
                    matched = r
                    break

        if not matched:
            pool = [r for r in rhymes_pool if clean_lang in ["any", "", "all"] or str(r.get("language", "")).lower() == clean_lang]
            if not pool:
                pool = rhymes_pool
            seen = self.session_data["activity_history"]["seen_ids"]
            available = [r for r in pool if r.get("id") not in seen]
            matched = random.choice(available if available else pool)

        self.session_data["activity_history"]["seen_ids"].append(matched.get("id", ""))
        self.session_data["activity_history"]["last_type"] = "rhyme"

        gam = self.session_data["kids_gamification"]
        gam["topics_explored"].append(f"Rhyme: {matched.get('title', '')}")
        gam["stars"] = gam.get("stars", 0) + 1

        sheet_payload = {
            "action": "open",
            "sheet_id": f"rhyme_{matched.get('id')}",
            "component": "news",
            "title": f"🎶 {matched.get('title')}",
            "subtitle": f"Language: {matched.get('language', 'Hindi').capitalize()} Rhyme",
            "badge": "NURSERY RHYME",
            "bgm_track": "playful_tinkle",
            "auto_dismiss_seconds": 35,
            "media": {
                "image_url": matched.get("image_url", ""),
                "caption": matched.get("title", ""),
                "aspect_ratio": 1.4
            },
            "quick_facts": [
                f"Lyrics: {matched.get('lyrics', '')}",
                "Gao mere sath milkar!"
            ],
            "gamification": {
                "stars": gam.get("stars", 1),
                "level": gam.get("level", 1),
                "level_title": gam.get("level_title", "Junior Explorer 🥈")
            },
            "interactive_input": {
                "type": "action_bar",
                "actions": [
                    {"id": "next_rhyme", "label": "Next Rhyme 🎶", "action": "next_rhyme"},
                    {"id": "sing_again", "label": "Sing Again 🔁", "action": "sing_again"},
                    {"id": "show_topics", "label": "🎒 Topics", "action": "show_topics"}
                ]
            },
            "speech_hint": matched.get("speech", "")
        }

        if hasattr(self, "emit_interactive_sheet"):
            await self.emit_interactive_sheet(sheet_payload)
        elif hasattr(self, "_emit_sheet_payload"):
            await self._emit_sheet_payload(sheet_payload)

        return matched.get("speech", f"Aao gaate hain: {matched.get('title')}!")

    async def next_activity(
        self,
        preferred_type: Annotated[str, "Preference: 'story', 'rhyme', 'card'"] = "random",
    ) -> str:
        logger.info(f"⏭️ [EduTool] next_activity: preferred='{preferred_type}'")
        self.record_tool_invocation("next_activity", {"type": preferred_type})
        self._ensure_history_state()

        p_type = preferred_type.lower().strip()
        if p_type in ["random", "", "all"]:
            last_type = self.session_data["activity_history"].get("last_type", "story")
            types = ["story", "rhyme", "card"]
            remaining = [t for t in types if t != last_type]
            p_type = random.choice(remaining)

        if any(w in p_type for w in ["rhyme", "poem", "geet", "sing"]):
            return await self.recite_rhyme(language="hindi")
        elif any(w in p_type for w in ["card", "animal", "phal", "fruit", "veg"]):
            return await self.show_learning_card()
        else:
            return await self.narrate_story()
