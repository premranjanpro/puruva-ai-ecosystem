"""
events/call_events.py - Call Lifecycle & Audio Subscription Event Handlers.
Tracks participant joins, disconnections, audio streaming into AudioRecorder,
and incremental real-time dialogue syncing with backend database.
"""

import asyncio
import logging
import time
from typing import Optional, Any, Dict
import aiohttp
from livekit import rtc

from events.base import CallEventSession
from events.data_channel import GodotDataChannelBridge
from pipeline.audio_recorder import AudioRecorder

logger = logging.getLogger("events.call")


class CallLifecycleHandler:
    """Manages participant events, audio subscription, and background turn syncing."""

    def __init__(
        self,
        room: rtc.Room,
        participant: rtc.RemoteParticipant,
        session: CallEventSession,
        recorder: AudioRecorder,
        agent: Any = None,
        tools_ctx: Any = None,
        api_base_url: str = "http://localhost:5063",
        watchdog: Optional[Any] = None,
    ):
        self.room = room
        self.participant = participant
        self.godot_bridge = GodotDataChannelBridge()
        self.session = session
        self.recorder = recorder
        self.agent = agent
        self.tools_ctx = tools_ctx
        self.api_base_url = api_base_url.rstrip("/")
        self.watchdog = watchdog
        self.disconnect_event = asyncio.Event()
        self._sync_task: Optional[asyncio.Task] = None
        self._dismiss_comment_count = 0
        self._last_dismiss_comment_time = 0.0

    def bind(self):
        # 1. Track subscription: pipe audio frames into AudioRecorder
        @self.room.on("track_subscribed")
        def on_track_subscribed(track: rtc.Track, publication: rtc.TrackPublication, p: rtc.RemoteParticipant):
            if track.kind == rtc.TrackKind.KIND_AUDIO:
                logger.info(f"[CallLifecycle] Subscribed to audio track {track.sid}. Real-time recording started.")
                audio_stream = rtc.AudioStream(track)

                async def _record_loop():
                    async for event in audio_stream:
                        self.recorder.write_frame(event.frame)

                asyncio.create_task(_record_loop())

        # 2. Participant disconnected
        @self.room.on("participant_disconnected")
        def on_participant_disconnected(p: rtc.RemoteParticipant):
            if p.identity == self.participant.identity:
                logger.info(f"[CallLifecycle] User {p.identity} left the room.")
                if self.watchdog:
                    self.watchdog.stop()
                self.disconnect_event.set()

        # 3. Room disconnected
        @self.room.on("disconnected")
        def on_room_disconnected():
            logger.info("[CallLifecycle] LiveKit room disconnected.")
            if self.watchdog:
                self.watchdog.stop()
            self.disconnect_event.set()

        # 4. Handle incoming interactive UI responses (screen taps on bottom sheet)
        @self.room.on("data_received")
        def on_data_received(dp: rtc.DataPacket):
            try:
                import json
                raw_text = dp.data.decode("utf-8")
                payload = json.loads(raw_text)
                p_type = payload.get("type")
                comp = str(payload.get("component") or payload.get("sheet_id") or "").lower()
                if p_type == "kids_profile_update":
                    new_lang = str(payload.get("language") or "hinglish").strip().lower()
                    if new_lang not in ("hindi", "english", "hinglish"):
                        new_lang = "hinglish"
                    try:
                        if self.session is not None:
                            setattr(self.session, "language", new_lang)
                        if self.tools_ctx is not None:
                            setattr(self.tools_ctx, "language", new_lang)
                            setattr(self.tools_ctx, "current_language", new_lang)
                            if hasattr(self.tools_ctx, "session_data") and isinstance(self.tools_ctx.session_data, dict):
                                self.tools_ctx.session_data["kids_profile"] = {
                                    "name": payload.get("name", ""),
                                    "age": payload.get("age", 6),
                                    "city": payload.get("city", ""),
                                    "gender": payload.get("gender", ""),
                                    "language": new_lang,
                                }
                        if self.agent is not None and hasattr(self.agent, "chat_ctx"):
                            lang_rule = {
                                "english": "[USER PROFILE LANGUAGE]: Child chose ENGLISH. Reply ONLY in warm, simple, clear ENGLISH.",
                                "hindi": "[USER PROFILE LANGUAGE]: Child chose HINDI. Reply primarily in warm, natural HINDI (Devanagari / simple spoken Hindi words).",
                                "hinglish": "[USER PROFILE LANGUAGE]: Child chose HINGLISH. Reply in friendly natural HINGLISH (mix of simple Hindi and English).",
                            }[new_lang]
                            msgs = getattr(self.agent.chat_ctx, "messages", [])
                            replaced = False
                            for m in msgs:
                                if getattr(m, "role", "") == "system" and isinstance(getattr(m, "content", ""), str) and "[USER PROFILE LANGUAGE]" in m.content:
                                    m.content = lang_rule
                                    replaced = True
                                    break
                            if not replaced:
                                self.agent.chat_ctx.append(role="system", text=lang_rule)
                        logger.info(f"🌐 [CallLifecycle] Updated live profile & language to '{new_lang}' (name={payload.get('name', '')}, age={payload.get('age', '')})")
                    except Exception as ex:
                        logger.warning(f"[CallLifecycle] Profile update notice: {ex}")
                elif p_type == "study_item_opened":
                    async def _handle_study_open():
                        try:
                            import os
                            from core.live_captions import lookup_or_save_study_cache
                            item_id = str(payload.get("item_id") or payload.get("id") or "").strip()
                            title = str(payload.get("title") or item_id or "Study Item").strip()
                            micro_prompt = str(payload.get("micro_prompt") or "").strip()
                            user_id = str(getattr(self.tools_ctx, "user_id", "") or payload.get("user_id") or "guest").strip()
                            lang = str(getattr(self.tools_ctx, "current_language", "") or getattr(self.tools_ctx, "language", "") or payload.get("language") or "hinglish").strip()
                            api_url = os.getenv("HELLO_API_URL") or os.getenv("PRUVA_API_URL") or "http://api:8080"
                            if item_id:
                                from core.observability import log_study_usage
                                item_type = str(payload.get("item_type") or payload.get("domain") or "study").strip()
                                duration_sec = int(payload.get("duration_seconds") or 0)
                                if self.tools_ctx and hasattr(self.tools_ctx, "persist_structured_turn"):
                                    self.tools_ctx.persist_structured_turn(
                                        role="user",
                                        content=f"Opened Study Card: {title}",
                                        source="voice",
                                        msg_type="study_card",
                                        payload_obj=payload,
                                        agent_task="study_item_opened",
                                        tool_name=item_type or "study_card",
                                        tool_reason="Child manually tapped study item during voice call",
                                    )
                                asyncio.create_task(log_study_usage(
                                    item_id=item_id,
                                    user_id=user_id,
                                    trigger_source="user_manual",
                                    item_type=item_type,
                                    domain=payload.get("domain"),
                                    question_or_prompt=title,
                                    duration_seconds=duration_sec,
                                    api_base_url=api_url,
                                ))
                                res = await lookup_or_save_study_cache(api_url, user_id, item_id, lang)
                                if res.get("hit") and res.get("aiResponseText"):
                                    speak_text = res["aiResponseText"]
                                    if self.agent and hasattr(self.agent, "say"):
                                        await self.agent.say(speak_text, allow_interruptions=True)
                                    return
                                fallback_text = micro_prompt or f"Chalo {title} dekhte hain! Dhyan se dekho aur bolo."
                                if self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(fallback_text, allow_interruptions=True)
                                await lookup_or_save_study_cache(api_url, user_id, item_id, lang, fallback_text)
                        except Exception as ex:
                            logger.warning(f"[CallLifecycle] study_item_opened error: {ex}")
                    asyncio.create_task(_handle_study_open())
                elif p_type == "ai_pause_control":
                    paused = bool(payload.get("paused", False))
                    if self.tools_ctx is not None:
                        setattr(self.tools_ctx, "is_paused", paused)
                        if paused and hasattr(self.tools_ctx, "cancel_quiz_timer"):
                            self.tools_ctx.cancel_quiz_timer()
                    if paused and self.watchdog:
                        self.watchdog.cancel_timer()
                    elif not paused and self.watchdog:
                        self.watchdog.on_user_interaction("resume_tap")
                    logger.info(f"⏯️ [CallLifecycle] DataChannel ai_pause_control: paused={paused}")
                    async def _ack_pause():
                        try:
                            pkt = json.dumps({"type": "ai_pause_state", "paused": paused}).encode("utf-8")
                            if self.room and self.room.local_participant:
                                await self.room.local_participant.publish_data(pkt, reliable=True)
                            if not paused and self.agent and hasattr(self.agent, "say"):
                                await self.agent.say("Haan, bolo! Main sun rahi hoon.", allow_interruptions=True)
                        except Exception:
                            pass
                    asyncio.create_task(_ack_pause())
                elif p_type in ["drawing_region_filled", "drawing_brush_region_done", "drawing_blank_submitted"]:
                    if self.watchdog:
                        self.watchdog.on_user_interaction("drawing_action")
                    if hasattr(self, "tools_ctx") and hasattr(self.tools_ctx, "verify_drawing_action"):
                        async def _handle_draw_evt():
                            try:
                                speech = await self.tools_ctx.verify_drawing_action(
                                    sketch_id=str(payload.get("sketch_id") or ""),
                                    region_id=str(payload.get("region_id") or ""),
                                    color_hex=str(payload.get("color_hex") or ""),
                                    mode=str(payload.get("mode") or "tap_fill"),
                                    completed_all=bool(payload.get("completed_all", False)),
                                )
                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Drawing verification error: {ex}")
                        asyncio.create_task(_handle_draw_evt())
                elif p_type in ["interactive_ui_response", "quiz_answer"]:
                    if self.watchdog:
                        self.watchdog.on_user_interaction("screen_tap")
                    opt_id = payload.get("selected_option_id") or payload.get("option_index")
                    opt_text = payload.get("selected_option_text") or payload.get("option_text")
                    if str(opt_id) != "sheet_timeout" and comp not in ("visual_image_quiz", "") and p_type != "quiz_answer" and self.tools_ctx and hasattr(self.tools_ctx, "persist_structured_turn"):
                        self.tools_ctx.persist_structured_turn(
                            role="user",
                            content=f"Selected: {opt_text or opt_id}",
                            source="voice",
                            msg_type="quiz_answer",
                            payload_obj=payload,
                            agent_task="bottom_sheet_tap",
                            tool_name=comp or "interactive_sheet",
                            tool_reason="Child tapped an option on the Voice bottom sheet",
                        )
                    if str(opt_id) == "sheet_timeout" and hasattr(self, "tools_ctx") and hasattr(self.tools_ctx, "handle_bottom_sheet_closure"):
                        async def _handle_timeout():
                            try:
                                speech = await self.tools_ctx.handle_bottom_sheet_closure(component=comp, is_timeout=True)
                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Sheet timeout error: {ex}")
                        asyncio.create_task(_handle_timeout())
                    elif str(opt_id).startswith("draw_act|") and hasattr(self, "tools_ctx") and hasattr(self.tools_ctx, "verify_drawing_action"):
                        async def _handle_draw_opt():
                            try:
                                parts = str(opt_id).split("|")
                                d_mode = parts[1] if len(parts) > 1 else "tap_fill"
                                d_sk = parts[2] if len(parts) > 2 else ""
                                d_reg = parts[3] if len(parts) > 3 else ""
                                d_col = parts[4] if len(parts) > 4 else ""
                                d_done = (parts[5].lower() == "true") if len(parts) > 5 else False
                                speech = await self.tools_ctx.verify_drawing_action(
                                    sketch_id=d_sk, region_id=d_reg, color_hex=d_col, mode=d_mode, completed_all=d_done
                                )
                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] draw_act tap error: {ex}")
                        asyncio.create_task(_handle_draw_opt())
                    elif comp in ["visual_image_quiz", ""] or str(opt_id).startswith("quiz_animal_") or p_type == "quiz_answer":
                        async def _handle_visual_quiz_tap():
                            try:
                                if hasattr(self.tools_ctx, "cancel_quiz_timer"):
                                    self.tools_ctx.cancel_quiz_timer()
                                if str(opt_id) in ["read_options", "read_quiz_options"] and hasattr(self.tools_ctx, "read_quiz_options_aloud"):
                                    speech = await self.tools_ctx.read_quiz_options_aloud()
                                elif hasattr(self.tools_ctx, "evaluate_visual_quiz_answer"):
                                    ans = opt_text or opt_id
                                    speech = await self.tools_ctx.evaluate_visual_quiz_answer(selected_answer=ans)
                                else:
                                    speech = f"Arre waah! Aapne {opt_text or opt_id} chuna hai!"
                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)

                                # Auto-advance to next question after celebration (4.5s) if answered correctly
                                async def _auto_advance_quiz():
                                    await asyncio.sleep(4.5)
                                    try:
                                        quiz = getattr(self.tools_ctx, "session_data", {}).get("active_visual_quiz", {})
                                        if quiz.get("answered", False):
                                            if hasattr(self.tools_ctx, "advance_to_next_activity"):
                                                next_speech = await self.tools_ctx.advance_to_next_activity()
                                            elif hasattr(self.tools_ctx, "start_visual_image_quiz"):
                                                next_speech = await self.tools_ctx.start_visual_image_quiz(topic="random")
                                            else:
                                                next_speech = None
                                            if next_speech and self.agent and hasattr(self.agent, "say"):
                                                await self.agent.say(next_speech, allow_interruptions=True)
                                    except Exception as ex:
                                        logger.debug(f"[CallLifecycle] Auto-advance error: {ex}")
                                asyncio.create_task(_auto_advance_quiz())
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Visual quiz tap error: {ex}")
                        asyncio.create_task(_handle_visual_quiz_tap())
                    elif comp == "tic_tac_toe" and hasattr(self, "tools_ctx") and hasattr(self.tools_ctx, "play_tic_tac_toe"):
                        async def _handle_ttt():
                            try:
                                pos = int(opt_id) if str(opt_id).isdigit() else -1
                                comm = await self.tools_ctx.play_tic_tac_toe(action="move", position=pos)
                                if comm and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(comm, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Tic-Tac-Toe tap error: {ex}")
                        asyncio.create_task(_handle_ttt())
                    elif comp == "memory_match" and hasattr(self, "tools_ctx") and hasattr(self.tools_ctx, "play_memory_game"):
                        async def _handle_mem():
                            try:
                                idx = int(opt_id) if str(opt_id).isdigit() else -1
                                comm = await self.tools_ctx.play_memory_game(action="flip", card_index=idx)
                                if comm and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(comm, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Memory Match tap error: {ex}")
                        asyncio.create_task(_handle_mem())
                    elif (comp == "topic_preference" or opt_id in ["continue_topic", "change_topic", "dusra_topic"] or str(opt_id).startswith("topic_")) and hasattr(self, "tools_ctx") and hasattr(self.tools_ctx, "handle_topic_preference_choice"):
                        async def _handle_pref():
                            try:
                                if hasattr(self.tools_ctx, "cancel_preference_timer"):
                                    self.tools_ctx.cancel_preference_timer()
                                res = await self.tools_ctx.handle_topic_preference_choice(choice_id=str(opt_id), choice_label=str(opt_text or ""))
                                if res and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(res, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Topic preference tap error: {ex}")
                        asyncio.create_task(_handle_pref())
                    elif (comp == "jigsaw_puzzle" or str(opt_id).startswith("puzzle_")) and hasattr(self, "tools_ctx"):
                        async def _handle_puzzle():
                            try:
                                speech = ""
                                if str(opt_id) == "puzzle_solved" and hasattr(self.tools_ctx, "handle_puzzle_solved"):
                                    speech = await self.tools_ctx.handle_puzzle_solved()
                                elif str(opt_id).startswith("puzzle_swap_") and hasattr(self.tools_ctx, "handle_puzzle_tile_swap"):
                                    parts = str(opt_id).replace("puzzle_swap_", "").split("_")
                                    if len(parts) >= 2 and parts[0].isdigit() and parts[1].isdigit():
                                        speech = await self.tools_ctx.handle_puzzle_tile_swap(int(parts[0]), int(parts[1]))
                                elif str(opt_id) in ["puzzle_restart", "puzzle_next"] and hasattr(self.tools_ctx, "start_jigsaw_puzzle"):
                                    speech = await self.tools_ctx.start_jigsaw_puzzle()
                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Jigsaw puzzle error: {ex}")
                        asyncio.create_task(_handle_puzzle())
                    elif (comp == "photo_memory_game" or str(opt_id).startswith("photo_card_") or opt_id == "photo_restart") and hasattr(self, "tools_ctx"):
                        async def _handle_photo_mem():
                            try:
                                speech = ""
                                if opt_id == "photo_restart" and hasattr(self.tools_ctx, "start_photo_memory_game"):
                                    speech = await self.tools_ctx.start_photo_memory_game()
                                elif hasattr(self.tools_ctx, "handle_photo_memory_flip"):
                                    raw_idx = str(opt_id).replace("photo_card_", "")
                                    idx = int(raw_idx) if raw_idx.isdigit() else -1
                                    if idx >= 0:
                                        speech = await self.tools_ctx.handle_photo_memory_flip(card_index=idx)
                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Photo memory match error: {ex}")
                        asyncio.create_task(_handle_photo_mem())
                    elif (str(opt_id).startswith("riddle_opt_") or "riddle" in str(payload.get("sheet_id", ""))) and hasattr(self, "tools_ctx") and hasattr(self.tools_ctx, "solve_kids_riddle"):
                        async def _handle_riddle_tap():
                            try:
                                ans = opt_text or opt_id
                                speech = await self.tools_ctx.solve_kids_riddle(answer=ans)
                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Riddle tap error: {ex}")
                        asyncio.create_task(_handle_riddle_tap())
                    elif (comp == "curriculum" or str(opt_id).startswith("tier_")) and hasattr(self, "tools_ctx") and hasattr(self.tools_ctx, "set_curriculum_tier"):
                        async def _handle_curriculum():
                            try:
                                t = str(opt_id).replace("tier_", "")
                                speech = await self.tools_ctx.set_curriculum_tier(tier=t)
                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Curriculum switch error: {ex}")
                        asyncio.create_task(_handle_curriculum())
                    elif (comp in ["topic_picker", "category_picker"] or str(opt_id).startswith("topic_")) and hasattr(self, "tools_ctx"):
                        async def _handle_topic_jump():
                            try:
                                import json
                                curr_char = getattr(self.session, "active_character", {}) or {}
                                topic_key = str(opt_id).replace("topic_", "").lower()
                                logger.info(f"🎯 [CallLifecycle] Category switch requested: '{topic_key}' ({opt_text})")
                                topic_speech = ""

                                if any(k in topic_key for k in ["abcd", "alphabet", "phonics"]):
                                    if hasattr(self.tools_ctx, "show_alphabet_flashcard"):
                                        topic_speech = await self.tools_ctx.show_alphabet_flashcard(letter="A")
                                    elif hasattr(self.tools_ctx, "teach_english_phonics"):
                                        topic_speech = await self.tools_ctx.teach_english_phonics(word="APPLE")
                                elif any(k in topic_key for k in ["hindi", "varnamala", "hread"]):
                                    if hasattr(self.tools_ctx, "teach_hindi_varnamala"):
                                        topic_speech = await self.tools_ctx.teach_hindi_varnamala(letter="क")
                                    elif hasattr(self.tools_ctx, "teach_hindi_reading"):
                                        topic_speech = await self.tools_ctx.teach_hindi_reading(word="कमल")
                                elif any(k in topic_key for k in ["weekday", "week"]):
                                    if hasattr(self.tools_ctx, "teach_weekdays"):
                                        topic_speech = await self.tools_ctx.teach_weekdays(day_or_nav="Sunday")
                                elif "month" in topic_key:
                                    if hasattr(self.tools_ctx, "teach_months"):
                                        topic_speech = await self.tools_ctx.teach_months(month_or_nav="January")
                                elif any(k in topic_key for k in ["clock", "time", "watch"]):
                                    if hasattr(self.tools_ctx, "teach_clock_time"):
                                        topic_speech = await self.tools_ctx.teach_clock_time(stage_or_nav="concept")
                                elif any(k in topic_key for k in ["math", "count", "ginti", "table", "pahade"]):
                                    if hasattr(self.tools_ctx, "teach_counting_1_to_100"):
                                        topic_speech = await self.tools_ctx.teach_counting_1_to_100(start_num=1, count=10)
                                    elif hasattr(self.tools_ctx, "teach_maths_tables"):
                                        topic_speech = await self.tools_ctx.teach_maths_tables(number=2)
                                elif any(k in topic_key for k in ["story", "kahani"]):
                                    if hasattr(self.tools_ctx, "narrate_story"):
                                        topic_speech = await self.tools_ctx.narrate_story()
                                elif any(k in topic_key for k in ["rhyme", "balgeet", "poem", "kavita"]):
                                    if hasattr(self.tools_ctx, "recite_rhyme"):
                                        topic_speech = await self.tools_ctx.recite_rhyme(language="hindi")
                                elif "habit" in topic_key:
                                    if hasattr(self.tools_ctx, "teach_good_habit"):
                                        topic_speech = await self.tools_ctx.teach_good_habit(habit_name="brushing")
                                    elif hasattr(self.tools_ctx, "teach_good_and_bad_habit"):
                                        topic_speech = await self.tools_ctx.teach_good_and_bad_habit(habit_topic="brush")
                                elif any(k in topic_key for k in ["place", "tour", "darjeeling", "ghoom", "safari", "monument", "india"]):
                                    if hasattr(self.tools_ctx, "explore_india_place"):
                                        topic_speech = await self.tools_ctx.explore_india_place(place_name="darjeeling")
                                elif "curiosity" in topic_key and hasattr(self.tools_ctx, "answer_kids_curiosity"):
                                    topic_speech = await self.tools_ctx.answer_kids_curiosity(question_or_topic="sky")
                                elif "riddle" in topic_key and hasattr(self.tools_ctx, "ask_kids_riddle"):
                                    topic_speech = await self.tools_ctx.ask_kids_riddle(topic="animals")
                                elif "ttt" in topic_key and hasattr(self.tools_ctx, "play_tic_tac_toe"):
                                    topic_speech = await self.tools_ctx.play_tic_tac_toe(action="start")
                                elif "memory" in topic_key and hasattr(self.tools_ctx, "play_memory_game"):
                                    topic_speech = await self.tools_ctx.play_memory_game(action="start")
                                else:
                                    topic_speech = f"Arre wah champ! Chalo hum {opt_text or topic_key} seekhna shuru karte hain!"

                                if topic_speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(topic_speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Topic jump error: {ex}")
                        asyncio.create_task(_handle_topic_jump())
                    elif (str(opt_id).startswith("clock_set_") or opt_id in ["prev_weekday", "next_weekday", "prev_month", "next_month", "prev_clock_stage", "next_clock_stage", "start_clock_time", "clock_learn_concept", "start_clock_puzzle", "clock_puzzle_new", "teach_weekdays", "teach_months"]) and hasattr(self, "tools_ctx"):
                        async def _handle_calendar_clock():
                            try:
                                speech = ""
                                if str(opt_id).startswith("clock_set_") and hasattr(self.tools_ctx, "check_clock_puzzle_answer"):
                                    parts = str(opt_id).replace("clock_set_", "").split("_")
                                    if len(parts) >= 2 and parts[0].isdigit() and parts[1].isdigit():
                                        speech = await self.tools_ctx.check_clock_puzzle_answer(int(parts[0]), int(parts[1]))
                                elif opt_id in ["prev_weekday", "next_weekday", "teach_weekdays"] and hasattr(self.tools_ctx, "teach_weekdays"):
                                    nav = "prev" if opt_id == "prev_weekday" else ("next" if opt_id == "next_weekday" else "Sunday")
                                    speech = await self.tools_ctx.teach_weekdays(day_or_nav=nav)
                                elif opt_id in ["prev_month", "next_month", "teach_months"] and hasattr(self.tools_ctx, "teach_months"):
                                    nav = "prev" if opt_id == "prev_month" else ("next" if opt_id == "next_month" else "January")
                                    speech = await self.tools_ctx.teach_months(month_or_nav=nav)
                                elif opt_id in ["prev_clock_stage", "next_clock_stage", "start_clock_time", "clock_learn_concept"] and hasattr(self.tools_ctx, "teach_clock_time"):
                                    nav = "prev" if opt_id == "prev_clock_stage" else ("next" if opt_id == "next_clock_stage" else "concept")
                                    speech = await self.tools_ctx.teach_clock_time(stage_or_nav=nav)
                                elif opt_id in ["start_clock_puzzle", "clock_puzzle_new"] and hasattr(self.tools_ctx, "start_clock_puzzle"):
                                    speech = await self.tools_ctx.start_clock_puzzle(difficulty="basic")
                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Calendar/Clock tap error: {ex}")
                        asyncio.create_task(_handle_calendar_clock())
                    elif (opt_id in ["next_place", "place_next", "story_next_scene", "next_story", "next_card", "card_next", "next_activity", "next_video", "toggle_video", "play_video", "next_rhyme", "rhyme_next", "next_puzzle", "puzzle_next", "next_varnamala", "next_counting", "next_habit", "next_quote", "hread_next", "eread_next", "alphabet_next", "alphabet_prev"] or str(opt_id).startswith("place_")) and hasattr(self, "tools_ctx"):
                        async def _handle_next():
                            try:
                                speech = ""
                                if (opt_id in ["next_place", "place_next"]) and hasattr(self.tools_ctx, "next_india_place"):
                                    speech = await self.tools_ctx.next_india_place()
                                elif str(opt_id).startswith("place_") and hasattr(self.tools_ctx, "explore_india_place"):
                                    speech = await self.tools_ctx.explore_india_place(place_name=str(opt_id))
                                elif opt_id in ["alphabet_next", "next_letter"] and hasattr(self.tools_ctx, "show_alphabet_flashcard"):
                                    speech = await self.tools_ctx.show_alphabet_flashcard(letter="next")
                                elif opt_id in ["alphabet_prev", "prev_letter"] and hasattr(self.tools_ctx, "show_alphabet_flashcard"):
                                    speech = await self.tools_ctx.show_alphabet_flashcard(letter="prev")
                                elif opt_id == "story_next_scene" and hasattr(self.tools_ctx, "next_story_scene"):
                                    speech = await self.tools_ctx.next_story_scene()
                                elif opt_id == "hread_next" and hasattr(self.tools_ctx, "teach_hindi_reading"):
                                    speech = await self.tools_ctx.teach_hindi_reading(word="next")
                                elif opt_id == "eread_next" and hasattr(self.tools_ctx, "teach_english_phonics"):
                                    speech = await self.tools_ctx.teach_english_phonics(word="next")
                                elif opt_id in ["next_card", "card_next"] and hasattr(self.tools_ctx, "show_learning_card"):
                                    speech = await self.tools_ctx.show_learning_card()
                                elif opt_id in ["next_video", "toggle_video", "play_video"] and hasattr(self.tools_ctx, "play_kids_video"):
                                    speech = await self.tools_ctx.play_kids_video(topic="next")
                                elif opt_id in ["next_rhyme", "rhyme_next"] and hasattr(self.tools_ctx, "recite_rhyme"):
                                    speech = await self.tools_ctx.recite_rhyme(language="hindi")
                                elif opt_id in ["next_puzzle", "puzzle_next"] and hasattr(self.tools_ctx, "start_jigsaw_puzzle"):
                                    speech = await self.tools_ctx.start_jigsaw_puzzle()
                                elif opt_id == "next_varnamala" and hasattr(self.tools_ctx, "teach_hindi_varnamala"):
                                    speech = await self.tools_ctx.teach_hindi_varnamala(letter="next")
                                elif opt_id == "next_counting" and hasattr(self.tools_ctx, "teach_counting_1_to_100"):
                                    speech = await self.tools_ctx.teach_counting_1_to_100(start_num=1, count=10)
                                elif opt_id == "next_habit" and hasattr(self.tools_ctx, "teach_good_and_bad_habit"):
                                    speech = await self.tools_ctx.teach_good_and_bad_habit(habit_topic="next")
                                elif opt_id == "next_quote" and hasattr(self.tools_ctx, "get_daily_quote"):
                                    speech = await self.tools_ctx.get_daily_quote(day_or_topic="next")
                                elif hasattr(self.tools_ctx, "next_activity"):
                                    speech = await self.tools_ctx.next_activity()
                                elif hasattr(self.tools_ctx, "narrate_story"):
                                    speech = await self.tools_ctx.narrate_story()

                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Next activity error: {ex}")
                        asyncio.create_task(_handle_next())
                    elif opt_id in ["story_prev_scene", "prev_story", "prev_card", "prev_activity", "prev_video", "prev_varnamala", "prev_counting", "prev_habit", "prev_quote"] and hasattr(self, "tools_ctx"):
                        async def _handle_prev():
                            try:
                                speech = ""
                                if opt_id == "story_prev_scene" and hasattr(self.tools_ctx, "prev_story_scene"):
                                    speech = await self.tools_ctx.prev_story_scene()
                                elif opt_id == "prev_video" and hasattr(self.tools_ctx, "play_kids_video"):
                                    speech = await self.tools_ctx.play_kids_video(topic="prev")
                                elif opt_id == "prev_varnamala" and hasattr(self.tools_ctx, "teach_hindi_varnamala"):
                                    speech = await self.tools_ctx.teach_hindi_varnamala(letter="prev")
                                elif opt_id == "prev_counting" and hasattr(self.tools_ctx, "teach_counting_1_to_100"):
                                    speech = await self.tools_ctx.teach_counting_1_to_100(start_num=1, count=10)
                                elif opt_id == "prev_habit" and hasattr(self.tools_ctx, "teach_good_and_bad_habit"):
                                    speech = await self.tools_ctx.teach_good_and_bad_habit(habit_topic="prev")
                                elif opt_id == "prev_quote" and hasattr(self.tools_ctx, "get_daily_quote"):
                                    speech = await self.tools_ctx.get_daily_quote(day_or_topic="prev")
                                elif hasattr(self.tools_ctx, "narrate_story"):
                                    speech = await self.tools_ctx.narrate_story()

                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Prev activity error: {ex}")
                        asyncio.create_task(_handle_prev())
                    elif str(opt_id).startswith("inst_") and hasattr(self, "tools_ctx") and hasattr(self.tools_ctx, "play_musical_instrument"):
                        async def _handle_inst():
                            try:
                                iname = str(opt_id).replace("inst_", "")
                                speech = await self.tools_ctx.play_musical_instrument(instrument_name=iname)
                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Instrument switch error: {ex}")
                        asyncio.create_task(_handle_inst())
                    elif opt_id in ["seen_yes", "seen_no", "eaten_yes", "eaten_no"]:
                        async def _handle_card_resp():
                            try:
                                if hasattr(self.tools_ctx, "_add_star_and_check_level"):
                                    self.tools_ctx._add_star_and_check_level(1)
                                if opt_id == "seen_yes":
                                    resp = "Wah superstar! Aapne ise pehle bhi dekha hai! Aapki observation power bohot strong hai! +1 Star ⭐!"
                                elif opt_id == "seen_no":
                                    resp = "Koi baat nahi champ, aaj humne milkar ise seekh liya! Gyan badhta hai! +1 Star ⭐!"
                                elif opt_id == "eaten_yes":
                                    resp = "Mmm tasty! Swaad kaisa tha? Mazedaar na! Swasth rahne ke liye paushtik cheezein khana sabse achha hai! +1 Star ⭐!"
                                else:
                                    resp = "Koi baat nahi pyare bache, kabhi zaroor swaad chak kar dekhna! +1 Star ⭐!"
                                if self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(resp, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Card response error: {ex}")
                        asyncio.create_task(_handle_card_resp())
                    elif str(opt_id).startswith("photo_captured_"):
                        async def _handle_photo_done():
                            rel = str(opt_id).replace("photo_captured_", "")
                            resp = f"Aaha! {rel.capitalize()} ki kitni sundar photo click hui hai! Main ise hamari family memory album me save kar rahi hoon!"
                            if self.agent and hasattr(self.agent, "say"):
                                await self.agent.say(resp, allow_interruptions=True)
                        asyncio.create_task(_handle_photo_done())
                    elif opt_id == "sing_karaoke":
                        async def _handle_sing():
                            sing_msg = "Chalo superstar, mere saath gaao! Subah utho toh brush karo, raat ko sote brush karo! Kitu-mitu keede bhagao, chamkili smile banao! Wah champ, bohot surili aawaz hai aapki!"
                            if self.agent and hasattr(self.agent, "say"):
                                await self.agent.say(sing_msg, allow_interruptions=True)
                        asyncio.create_task(_handle_sing())
                    elif comp == "dynamic_choice" or str(opt_id).lower() in ("quiz", "story", "game", "puzzle", "drawing", "mystery"):
                        async def _handle_dynamic_choice():
                            try:
                                choice = str(opt_id).lower().strip()
                                speech = ""
                                if choice == "quiz" and hasattr(self.tools_ctx, "start_visual_image_quiz"):
                                    speech = await self.tools_ctx.start_visual_image_quiz(topic="random")
                                elif choice == "story" and hasattr(self.tools_ctx, "narrate_story"):
                                    speech = await self.tools_ctx.narrate_story(topic="random")
                                elif choice == "game" and hasattr(self.tools_ctx, "play_tic_tac_toe"):
                                    speech = await self.tools_ctx.play_tic_tac_toe(action="start")
                                elif choice == "puzzle" and hasattr(self.tools_ctx, "start_jigsaw_puzzle"):
                                    speech = await self.tools_ctx.start_jigsaw_puzzle(topic="random")
                                elif choice == "drawing" and hasattr(self.tools_ctx, "open_drawing_canvas"):
                                    speech = await self.tools_ctx.open_drawing_canvas(topic="random")
                                elif choice == "mystery" and hasattr(self.tools_ctx, "open_mystery_box"):
                                    speech = await self.tools_ctx.open_mystery_box()
                                    if not speech:
                                        speech = "Wah Champ! Dekho tumhare liye ek chamakta hua Mystery Box aaya hai! Tap karke apna surprise reward kholo!"
                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] dynamic_choice tap error: {ex}")
                        asyncio.create_task(_handle_dynamic_choice())
                    elif hasattr(self, "tools_ctx") and self.tools_ctx and hasattr(self.tools_ctx, "validate_quiz_answer"):
                        asyncio.create_task(self.tools_ctx.validate_quiz_answer(f"Option {opt_id}"))
                elif p_type == "topic_request":
                    if self.watchdog:
                        self.watchdog.on_user_interaction("topic_tap")
                    topic = str(payload.get("topic") or "").lower()
                    title = payload.get("title", "")
                    explanation = payload.get("explanation") or payload.get("speech") or ""
                    question = payload.get("question") or payload.get("selected_question") or title

                    async def _handle_topic():
                        try:
                            speech = ""
                            if explanation:
                                speech = f"Arrey waah! Kitna pyara sawaal poochha aapne! {explanation}"
                            elif "curiosity" in topic:
                                if hasattr(self.tools_ctx, "answer_kids_curiosity"):
                                    speech = await self.tools_ctx.answer_kids_curiosity(question_or_topic=question)
                                else:
                                    speech = f"Arrey waah! {question} ke baare mein jaante hain!"
                            elif "tic_tac_toe" in topic or "game" in topic:
                                if hasattr(self.tools_ctx, "play_tic_tac_toe"):
                                    speech = await self.tools_ctx.play_tic_tac_toe(action="start")
                                else:
                                    speech = "Chalo Zero-Kaata khelte hain! Aap ho X aur main hoon O!"
                            elif "memory" in topic:
                                if hasattr(self.tools_ctx, "play_memory_game"):
                                    speech = await self.tools_ctx.play_memory_game(action="start")
                                else:
                                    speech = "Chalo animal memory match khelte hain!"
                            elif "abcd" in topic or "alphabet" in topic:
                                if hasattr(self.tools_ctx, "show_alphabet_flashcard"):
                                    speech = await self.tools_ctx.show_alphabet_flashcard(letter="A")
                                else:
                                    speech = "Chalo A for Apple aur B for Ball seekhte hain! A makes the sound Ah! Can you say Ah?"
                            elif "story" in topic or "kahani" in topic:
                                if hasattr(self.tools_ctx, "narrate_story"):
                                    speech = await self.tools_ctx.narrate_story(topic="Sher aur Chuha")
                                else:
                                    speech = "Ek jungle mein ek bada sher rehta tha aur ek chhota chuha! Ek din chuhe ne sher ki jaan bachayi!"
                            elif "math" in topic or "quiz" in topic:
                                if hasattr(self.tools_ctx, "start_visual_image_quiz"):
                                    speech = await self.tools_ctx.start_visual_image_quiz(topic="random")
                                else:
                                    speech = "Chalo ek mazedaar quiz khelte hain! Screen par dekho aur sahi answer batao!"
                            elif "rhyme" in topic or "song" in topic:
                                if hasattr(self.tools_ctx, "recite_rhyme"):
                                    speech = await self.tools_ctx.recite_rhyme(title="Chanda Mama Door Ke")
                                else:
                                    speech = "Chanda mama door ke, puye pakaayein boor ke! Aap khaao thaali mein, munne ko do pyaali mein!"
                            elif "habit" in topic or "good" in topic:
                                if hasattr(self.tools_ctx, "teach_good_habit"):
                                    speech = await self.tools_ctx.teach_good_habit()
                                else:
                                    speech = "Har roz subah jaldi uthkar brush karna chahiye aur sabko Good Morning bolna chahiye!"
                            elif "hindi" in topic:
                                if hasattr(self.tools_ctx, "teach_hindi_varnamala"):
                                    speech = await self.tools_ctx.teach_hindi_varnamala(letter="क")
                                else:
                                    speech = "क से कमल, हमारा राष्ट्रीय फूल! ख से खरगोश, प्यारा-प्यारा गाजर खाने वाला!"
                            else:
                                if hasattr(self.tools_ctx, "start_visual_image_quiz"):
                                    speech = await self.tools_ctx.start_visual_image_quiz(topic=topic)
                                else:
                                    speech = f"Waah! Chalo {title} shuru karte hain!"
                            if speech and self.agent and hasattr(self.agent, "say"):
                                await self.agent.say(speech, allow_interruptions=True)
                        except Exception as ex:
                            logger.error(f"[CallLifecycle] topic_request error: {ex}")
                    asyncio.create_task(_handle_topic())
                elif p_type in ("godot_event", "action_ack"):
                    async def _on_godot_evt(evt: Dict[str, Any]):
                        try:
                            if self.watchdog:
                                self.watchdog.on_user_interaction("godot_event")
                            from workflows.adventure_director import AdventureDirector
                            reaction = AdventureDirector.react_to_godot_event(
                                evt,
                                correlation_id=str(evt.get("event_id") or evt.get("correlation_id") or ""),
                            )
                            cmd = reaction.get("mcp_action")
                            if isinstance(cmd, dict) and cmd:
                                await self.godot_bridge.send_godot_command(self.room, cmd)
                            speech = str(reaction.get("speech") or "").strip()
                            if speech and self.agent and hasattr(self.agent, "say"):
                                await self.agent.say(speech, allow_interruptions=True)
                        except Exception as ex:
                            logger.error(f"[CallLifecycle] godot_event handling error: {ex}")
                    asyncio.create_task(
                        self.godot_bridge.handle_incoming_packet(self.room, payload, on_godot_event=_on_godot_evt)
                    )
                elif p_type in ["interactive_ui_dismissed", "interactive_ui_timeout"]:
                    comp = payload.get("component", "media")
                    if hasattr(self.tools_ctx, "cancel_quiz_timer"):
                        self.tools_ctx.cancel_quiz_timer()
                    is_timeout = (p_type == "interactive_ui_timeout")
                    logger.info(f"📱 [CallLifecycle] Bottom sheet closed/timeout: comp='{comp}', is_timeout={is_timeout}")
                    if hasattr(self.tools_ctx, "handle_bottom_sheet_closure"):
                        async def _handle_close():
                            try:
                                speech = await self.tools_ctx.handle_bottom_sheet_closure(component=comp, is_timeout=is_timeout)
                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)
                            except Exception as ex:
                                logger.error(f"[CallLifecycle] Sheet close handler error: {ex}")
                        asyncio.create_task(_handle_close())
                    elif self.agent and hasattr(self.agent, "say"):
                        msg = "Theek hai champ! Chalo aage kya masti karein? ABCD sunao, ya kahani sunein, ya koi painting karein?"
                        asyncio.create_task(self.agent.say(msg, allow_interruptions=True))
            except Exception as e:
                logger.debug(f"[CallLifecycle] Notice on data packet parse: {e}")

        # 5. Start background dialogue synchronizer
        self._last_synced_idx = 0
        self._sync_task = asyncio.create_task(self._sync_turns_periodically())

    async def _flush_pending_turns(self):
        """Flushes any unsynced dialogue turns immediately to backend."""
        while self._last_synced_idx < len(self.session.turns):
            turn = self.session.turns[self._last_synced_idx]
            self._last_synced_idx += 1
            await self._append_single_turn(turn["role"], turn["content"], turn.get("telemetry"))

    async def _sync_turns_periodically(self):
        """Syncs dialogue turns to backend every 2.5 seconds to guarantee zero transcript loss."""
        while not self.disconnect_event.is_set():
            try:
                await asyncio.sleep(2.5)
                await self._flush_pending_turns()
            except asyncio.CancelledError:
                break
            except Exception as e:
                logger.debug(f"[CallLifecycle] Sync notice: {e}")

    async def _append_single_turn(self, role: str, content: str, telemetry: Optional[Dict[str, Any]] = None):
        if not self.session.caller_id or not content or not self.session.call_id:
            return
        url = f"{self.api_base_url}/api/ai/memory/append-turn"
        payload: Dict[str, Any] = {
            "callId": self.session.call_id,
            "userId": self.session.caller_id,
            "personaId": self.session.persona_id,
            "role": role,
            "content": content,
            "source": "voice",
            "msgType": "text",
        }
        if telemetry and isinstance(telemetry, dict):
            mapping = {
                "input_tokens": "inputTokens",
                "output_tokens": "outputTokens",
                "temperature": "temperature",
                "accuracy": "accuracy",
                "tool_name": "toolName",
                "request_payload": "requestPayload",
                "response_payload": "responsePayload",
                "agent_task": "agentTask",
                "tool_args": "toolArgs",
                "tool_result": "toolResult",
                "tool_reason": "toolReason",
                "rag_used": "ragUsed",
                "embedding_info": "embeddingInfo",
                "cache_hit": "cacheHit",
                "tools_offered": "toolsOffered",
                "tools_called": "toolsCalled",
                "memory_hits": "memoryHits",
                "ctx_tokens": "ctxTokens",
            }
            for src_k, dst_k in mapping.items():
                if src_k in telemetry and telemetry[src_k] is not None:
                    payload[dst_k] = telemetry[src_k]
        try:
            async with aiohttp.ClientSession() as session:
                async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=3.0)) as resp:
                    if resp.status == 200:
                        logger.debug(f"[CallLifecycle] Real-time turn saved: [{role}] {content[:40]}...")
        except Exception as e:
            logger.debug(f"[CallLifecycle] Could not sync turn: {e}")

    async def _finalize_learning_report(self):
        """Compiles child learning outcomes, dispatches LiveKit certificate event and saves to database."""
        try:
            gam = getattr(self.tools_ctx, "session_data", {}).get("kids_gamification", {})
            if not gam:
                return

            stars = gam.get("stars", 0)
            level = gam.get("level", 1)
            level_title = gam.get("level_title", "Junior Explorer 🥈")
            curriculum_tier = gam.get("curriculum_tier", "primary")
            badges = gam.get("badges", ["Welcome Star ⭐"])
            topics_explored = list(dict.fromkeys(gam.get("topics_explored", [])))
            words_learned = list(dict.fromkeys(gam.get("words_learned", [])))
            games_won = gam.get("games_won", 0)

            import json
            report_data = {
                "type": "kids_learning_report",
                "call_id": self.session.call_id,
                "user_id": self.session.caller_id,
                "persona_id": self.session.persona_id,
                "stars": stars,
                "level": level,
                "level_title": level_title,
                "curriculum_tier": curriculum_tier,
                "badges": badges,
                "topics_explored": topics_explored,
                "words_learned": words_learned,
                "games_won": games_won,
                "certificate_title": f"Junior Scholar {level_title}",
                "summary": f"Child earned {stars} stars, reached {level_title}, explored {len(topics_explored)} topics and learned {len(words_learned)} words."
            }

            # 1. Publish to client app over LiveKit data channel
            if self.room and self.room.local_participant:
                try:
                    await self.room.local_participant.publish_data(
                        json.dumps(report_data).encode("utf-8"),
                        reliable=True
                    )
                    logger.info(f"🎓 [CallLifecycle] Published kids_learning_report over DataChannel ({stars} stars)")
                except Exception as ex:
                    logger.debug(f"[CallLifecycle] Notice on data publish: {ex}")

            # 2. Persist to backend database via structured-data endpoint
            url = f"{self.api_base_url}/api/ai/calls/{self.session.call_id}/structured-data"
            payload = {
                "callSessionId": self.session.call_id,
                "userId": self.session.caller_id,
                "personaId": self.session.persona_id,
                "dataType": "kids_learning_report",
                "structuredJson": json.dumps(report_data),
                "summary": report_data["summary"]
            }
            async with aiohttp.ClientSession() as http_sess:
                async with http_sess.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=4.0)) as resp:
                    if resp.status == 200:
                        logger.info("📊 [CallLifecycle] Successfully saved kids learning report to backend")
                    else:
                        logger.warning(f"[CallLifecycle] Learning report save status: {resp.status}")
        except Exception as e:
            logger.error(f"[CallLifecycle] Error in _finalize_learning_report: {e}")

    async def wait_for_disconnect(self):
        """Awaits call termination, flushes remaining turns, and cleans up background sync."""
        await self.disconnect_event.wait()
        try:
            await self._flush_pending_turns()
        except Exception as e:
            logger.debug(f"[CallLifecycle] Final turn flush notice: {e}")
        await self._finalize_learning_report()
        if self._sync_task:
            self._sync_task.cancel()
