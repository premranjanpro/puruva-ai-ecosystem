"""
events/speech_events.py - Speech Committed Handlers for User and Agent.
Manages real-time transcription history, hierarchical long-conversation memory,
fact/entity preservation, and graceful call disconnection upon goodbye completion.
"""

import asyncio
import logging
import re
import aiohttp
from typing import Optional, Any, List, Dict
from livekit.agents import llm
from livekit import rtc

from events.base import CallEventSession
from events.data_channel import CaptionBroadcaster

logger = logging.getLogger("events.speech")

VERBATIM_MESSAGE_WINDOW = 20  # Keep latest 20 messages verbatim for deep contextual continuity


class SpeechEventHandler:
    """Attaches speech lifecycle event listeners to VoicePipelineAgent with hierarchical long-conversation memory."""

    def __init__(
        self,
        agent: Any,
        room: rtc.Room,
        session: CallEventSession,
        tools_ctx: Optional[Any] = None,
        api_base_url: str = "http://localhost:5063",
        watch_image: Optional[Any] = None,
    ):
        self.agent = agent
        self.room = room
        self.session = session
        self.tools_ctx = tools_ctx
        self.api_base_url = api_base_url.rstrip("/")
        self.watch_image = watch_image
        self._rolling_summary_points: List[str] = []
        self._extracted_facts: Dict[str, str] = {}
        self._turn_count: int = 0
        self._last_checkpoint_turn: int = 0
        self._disconnect_scheduled: bool = False

    def bind(self):
        explicit_disconnect_re = re.compile(
            r'\b(call\s*disconnect|disconnect\s*call|call\s*cut|call\s*end|'
            r'phone\s*rakh|call\s*kaat|hang\s*up|(?:call|phone)\s*band\s*kar\s*do|(?:call|phone)\s*kaat\s*do)\b',
            re.IGNORECASE
        )
        disconnect_regex = re.compile(
            r'(?:^|\s)(call\s*disconnect|disconnect\s*call|disconnect|call\s*cut|call\s*end|'
            r'phone\s*rakh|call\s*kaat|hang\s*up|(?:call|phone)\s*band\s*kar\s*do|(?:call|phone)\s*kaat\s*do|'
            r'alvida|bye[\s\-]*bye(?:\s*didi|\s*call)?|bye+|ta[\s\-]*ta|good[\s\-]*bye|chal\s*bye|ok\s*bye|see\s*you|'
            r'बाय[\s\-]*बाय|अलविदा|फ़ोन\s*रख|कॉल\s*काट)(?=\s|$|[!?,।.])',
            re.IGNORECASE
        )
        def _is_disconnect_intent(text_val: str) -> bool:
            if explicit_disconnect_re.search(text_val):
                return True
            if len((text_val or "").split()) <= 5 and disconnect_regex.search(text_val):
                return True
            return False

        def _schedule_room_disconnect(delay_sec: float = 1.6):
            if self._disconnect_scheduled:
                return
            self._disconnect_scheduled = True

            async def _delayed_disconnect():
                await asyncio.sleep(delay_sec)
                try:
                    import json
                    payload = json.dumps({"type": "call_ended", "reason": "user_requested_disconnect"}).encode('utf-8')
                    if self.room and self.room.local_participant:
                        await self.room.local_participant.publish_data(payload, reliable=True)
                        logger.info("[SpeechEventHandler] Published 'call_ended' to LiveKit data channel.")
                except Exception as ex:
                    logger.warning(f"[SpeechEventHandler] Data broadcast notice: {ex}")

                try:
                    await self.room.disconnect()
                    logger.info("[SpeechEventHandler] LiveKit room disconnected gracefully.")
                except Exception as e:
                    logger.warning(f"[SpeechEventHandler] Room disconnect notice: {e}")

            asyncio.create_task(_delayed_disconnect())

        @self.agent.on("user_started_speaking")
        def on_user_start():
            logger.info("🗣️ Caller started speaking...")
            if self.watch_image:
                self.watch_image.on_user_started_speaking()

        @self.agent.on("user_stopped_speaking")
        def on_user_stop():
            logger.info("🤫 Caller stopped speaking, transcribing with Groq...")

        @self.agent.on("agent_started_speaking")
        def on_agent_start():
            logger.info("🔊 AI agent started speaking...")
            if self.watch_image:
                self.watch_image.on_agent_started_speaking()

        @self.agent.on("agent_stopped_speaking")
        def on_agent_stop():
            logger.info("👂 AI agent finished speaking, actively listening for caller...")
            if self.watch_image:
                self.watch_image.on_agent_stopped_speaking()

        @self.agent.on("error")
        def on_agent_error(err):
            logger.error(f"❌ VoicePipeline error event: {err}")

        @self.agent.on("user_speech_committed")
        def on_user_speech(msg: llm.ChatMessage):
            if self.watch_image:
                self.watch_image.on_user_speech_committed()
            text = msg.content if isinstance(msg.content, str) else str(msg.content)
            clean_text = text.strip()
            if clean_text and not clean_text.startswith("PAST USER MEMORY"):
                # Voice KidsGuard safety filter BEFORE routing or LLM
                try:
                    from safety.kids_guard import check_kids_input
                    _guard = check_kids_input(clean_text)
                    if not _guard.safe:
                        logger.warning(f"🛡️ [SpeechEvents] KidsGuard blocked voice input ({_guard.reason})")
                        if self.tools_ctx is not None:
                            import time as _t
                            setattr(self.tools_ctx, "_suppress_llm_until", _t.time() + 5.0)
                        if self.agent and hasattr(self.agent, "say"):
                            asyncio.create_task(self.agent.say(_guard.safe_refusal, allow_interruptions=True))
                        return
                    clean_text = _guard.sanitized_text
                except Exception:
                    pass

                # Broadcast user speech IMMEDIATELY to phone UI so words appear without delay
                asyncio.create_task(CaptionBroadcaster.broadcast(self.room, "user", clean_text))
                self.session.append_turn(
                    "user",
                    clean_text,
                    telemetry={
                        "agent_task": "user_utterance",
                        "tool_name": "none",
                        "tool_reason": "Child voice transcript captured by STT.",
                        "input_tokens": 0,
                        "output_tokens": 0,
                        "rag_used": False,
                    },
                )
                self._extract_key_facts(clean_text)

                if self.tools_ctx and hasattr(self.tools_ctx, "cancel_quiz_timer"):
                    self.tools_ctx.cancel_quiz_timer()

                user_clean = clean_text.lower().strip()

                # Immediate Goodbye / Disconnect detection (explicit command OR <=5-word farewell)
                if _is_disconnect_intent(clean_text):
                    logger.info(f"🛑 [SpeechEventHandler] Disconnect intent detected from caller: '{clean_text}'")
                    self.session.disconnect_pending = True
                    if self.tools_ctx is not None:
                        import time as _t
                        self.tools_ctx.disconnect_pending = True
                        setattr(self.tools_ctx, "_suppress_llm_until", _t.time() + 10.0)
                    async def _say_bye_and_end():
                        try:
                            lang = str(getattr(self.session, "language", "hinglish") or "hinglish").lower()
                            bye_line = (
                                "Goodbye! Have a wonderful day, see you soon!"
                                if lang == "english"
                                else ("बाय-बाय! अपना ख्याल रखना, फिर मिलेंगे!" if lang == "hindi" else "Bye bye! Apna khayal rakhna, phir milenge!")
                            )
                            if self.agent and hasattr(self.agent, "say"):
                                await self.agent.say(bye_line, allow_interruptions=False)
                        except Exception:
                            pass
                        _schedule_room_disconnect(1.2)
                    asyncio.create_task(_say_bye_and_end())
                    return

                # Ignore fast-path activity dispatch while AI is paused (Roman + Devanagari)
                is_paused = bool(self.tools_ctx and getattr(self.tools_ctx, "is_paused", False))
                wake_resume_hit = bool(re.search(r"(?:^|\s)(hey\s*puruva|hey\s*purva|puruva|purva|continue|proceed|ok|okay|start|lets\s*go|chalo|resume|पुरुवा|चलो|शुरू\s*करो|हाँ)(?=\s|$)", user_clean))
                if is_paused and not wake_resume_hit:
                    logger.debug(f"⏸️ [SpeechEvents] Ignored while AI paused: '{clean_text}'")
                    return
                if re.search(r"(?:^|\s)(pause|ruk\s*jao|ruko|mute|stop|stopp|chup|रुको|रुक\s*जाओ|चुप)(?=\s|$)", user_clean) and len(user_clean.split()) <= 5:
                    return

                activity_dispatched = False

                def _mark_fast_path():
                    if self.tools_ctx is not None:
                        import time as _t
                        setattr(self.tools_ctx, "_suppress_llm_until", _t.time() + 1.8)
                        setattr(self.tools_ctx, "_suppress_llm_text", user_clean)

                async def _run_fast_tool(tool_name: str, coro):
                    try:
                        res = await coro
                        if res and self.agent and hasattr(self.agent, "say"):
                            if hasattr(self.session, "set_pending_telemetry"):
                                self.session.set_pending_telemetry({
                                    "agent_task": "fast_path_tool",
                                    "tool_name": tool_name,
                                    "tool_reason": f"Fast-path voice command executed '{tool_name}' directly (0 LLM tokens).",
                                    "input_tokens": 0,
                                    "output_tokens": 0,
                                })
                            await self.agent.say(res, allow_interruptions=True)
                        elif self.agent and hasattr(self.agent, "say"):
                            await self.agent.say("Chalo champ! Bolo hum kahani sunein ya quiz khelein?", allow_interruptions=True)
                    except Exception as ex:
                        logger.warning(f"⚠️ [SpeechEvents] Fast-path tool '{tool_name}' error: {ex}")
                        if self.tools_ctx is not None:
                            setattr(self.tools_ctx, "_suppress_llm_until", 0.0)
                        if self.agent and hasattr(self.agent, "say"):
                            await self.agent.say("Arey waah! Chalo ek pyara quiz ya kahani shuru karte hain!", allow_interruptions=True)

                # 0. DB Keyword Route Fast-Path (< 1ms O(1) lookup from kids_keyword_route — Zero Hardcoding!)
                kw_route = None
                try:
                    from mcp_server.kids_content_client import KidsContentClient
                    kw_client = KidsContentClient.get_instance()
                    if not kw_client._keyword_routes:
                        asyncio.create_task(kw_client.ensure_synced())
                    kw_route = kw_client.match_keyword_route(clean_text)
                except Exception:
                    kw_route = None

                if kw_route and self.tools_ctx is not None:
                    rtype = str(kw_route.get("target_type") or "").lower()
                    tid = str(kw_route.get("target_item_id") or "")
                    kw_str = str(kw_route.get("keyword") or clean_text)
                    logger.info(f"🔑 [SpeechEvents] DB KeywordRoute hit: '{kw_str}' -> {rtype} ({tid})")
                    if rtype == "drawing_sketch" and hasattr(self.tools_ctx, "open_painting_canvas"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("open_painting_canvas", self.tools_ctx.open_painting_canvas(topic=tid or kw_str, outline_guide="auto_rotate")))
                    elif rtype == "quiz" and hasattr(self.tools_ctx, "start_visual_image_quiz"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("start_visual_image_quiz", self.tools_ctx.start_visual_image_quiz(topic=kw_str)))
                    elif rtype == "story" and hasattr(self.tools_ctx, "narrate_story"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("narrate_story", self.tools_ctx.narrate_story(story_name=kw_str)))
                    elif rtype == "clock_lesson" and hasattr(self.tools_ctx, "teach_clock_time"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("teach_clock_time", self.tools_ctx.teach_clock_time(stage_or_nav="concept")))
                    elif rtype == "calendar":
                        if "wd_" in tid and hasattr(self.tools_ctx, "teach_weekdays"):
                            activity_dispatched = True
                            _mark_fast_path()
                            asyncio.create_task(_run_fast_tool("teach_weekdays", self.tools_ctx.teach_weekdays(day_or_nav=kw_str)))
                        elif "mo_" in tid and hasattr(self.tools_ctx, "teach_months"):
                            activity_dispatched = True
                            _mark_fast_path()
                            asyncio.create_task(_run_fast_tool("teach_months", self.tools_ctx.teach_months(month_or_nav=kw_str)))
                    elif rtype == "habit" and hasattr(self.tools_ctx, "teach_good_and_bad_habit"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("teach_good_and_bad_habit", self.tools_ctx.teach_good_and_bad_habit(habit_topic=kw_str)))

                if not activity_dispatched:
                    if any(w in user_clean for w in ["story", "kahani", "kissa", "कहानी"]) and hasattr(self.tools_ctx, "narrate_story"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("narrate_story", self.tools_ctx.narrate_story(story_name=clean_text)))
                    elif any(w in user_clean for w in ["clock", "ghadi", "time dekhna", "घड़ी"]) and hasattr(self.tools_ctx, "teach_clock_time"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("teach_clock_time", self.tools_ctx.teach_clock_time(stage_or_nav="concept")))
                    elif any(w in user_clean for w in ["maths", "pahada", "table", "पहाड़ा"]) and hasattr(self.tools_ctx, "teach_maths_tables"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("teach_maths_tables", self.tools_ctx.teach_maths_tables(number=2)))
                    elif any(w in user_clean for w in ["abcd", "a b c d", "alphabet", "a for apple", "एबीसीडी"]) and hasattr(self.tools_ctx, "teach_alphabet_card"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("teach_alphabet_card", self.tools_ctx.teach_alphabet_card(letter="A")))
                    elif any(w in user_clean for w in ["123", "1 2 3", "counting", "ginti", "गिनती"]) and hasattr(self.tools_ctx, "teach_counting_card"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("teach_counting_card", self.tools_ctx.teach_counting_card(number=1)))
                    elif any(w in user_clean for w in ["varnamala", "varn mala", "var mala", "swar", "vyanjan", "वर्णमाला"]) and hasattr(self.tools_ctx, "teach_hindi_varnamala"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("teach_hindi_varnamala", self.tools_ctx.teach_hindi_varnamala(letter="अ")))
                    elif any(w in user_clean for w in ["support number", "contact number", "admin contact", "helpdesk", "support details"]) and hasattr(self.tools_ctx, "show_support_contact_sheet"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("show_support_contact_sheet", self.tools_ctx.show_support_contact_sheet()))
                    elif any(w in user_clean for w in ["terms and condition", "terms & condition", "terms condition"]) and hasattr(self.tools_ctx, "show_terms_and_conditions"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("show_terms_and_conditions", self.tools_ctx.show_terms_and_conditions()))
                    elif any(w in user_clean for w in ["privacy policy", "privacy"]) and hasattr(self.tools_ctx, "show_privacy_policy"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("show_privacy_policy", self.tools_ctx.show_privacy_policy()))
                    elif any(w in user_clean for w in ["friend list", "my friends", "dost ki list"]) and hasattr(self.tools_ctx, "show_friend_list"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("show_friend_list", self.tools_ctx.show_friend_list()))
                    elif any(w in user_clean for w in ["game list", "games list", "show me game"]) and hasattr(self.tools_ctx, "show_game_list"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("show_game_list", self.tools_ctx.show_game_list()))
                    elif any(w in user_clean for w in ["drawing list", "show me drawing", "sketch list"]) and hasattr(self.tools_ctx, "show_drawing_list"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("show_drawing_list", self.tools_ctx.show_drawing_list()))
                    elif any(w in user_clean for w in ["last drawing", "my drawing"]) and hasattr(self.tools_ctx, "show_my_last_drawing"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("show_my_last_drawing", self.tools_ctx.show_my_last_drawing()))
                    elif any(w in user_clean for w in ["today uses", "today usage"]) and hasattr(self.tools_ctx, "show_usage_summary"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("show_usage_summary", self.tools_ctx.show_usage_summary(period="today")))
                    elif any(w in user_clean for w in ["week uses", "week usage"]) and hasattr(self.tools_ctx, "show_usage_summary"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("show_usage_summary", self.tools_ctx.show_usage_summary(period="week")))
                    elif any(w in user_clean for w in ["month uses", "month usage"]) and hasattr(self.tools_ctx, "show_usage_summary"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("show_usage_summary", self.tools_ctx.show_usage_summary(period="month")))
                    elif any(w in user_clean for w in ["day wise", "daywise"]) and hasattr(self.tools_ctx, "show_usage_summary"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("show_usage_summary", self.tools_ctx.show_usage_summary(period="day_wise")))
                    elif any(w in user_clean for w in ["total uses", "total usage", "my uses", "my usage"]) and hasattr(self.tools_ctx, "show_usage_summary"):
                        activity_dispatched = True
                        _mark_fast_path()
                        asyncio.create_task(_run_fast_tool("show_usage_summary", self.tools_ctx.show_usage_summary(period="total")))

                # Voice Intent Dispatch: Friend Audio/Video Call
                if not activity_dispatched and any(w in user_clean for w in ["friend ko call", "dost ko call", "call my friend", "dost se baat", "friends call", "friend call"]):
                    activity_dispatched = True
                    _mark_fast_path()
                    logger.info("📞 [SpeechEvents] Voice triggered Friend Call!")
                    async def _launch_friend_call():
                        import json as _json
                        pkt = _json.dumps({
                            "type": "open_friend_call",
                            "mode": "audio_video",
                            "spoken_text": clean_text,
                        }).encode("utf-8")
                        if self.room and self.room.local_participant:
                            await self.room.local_participant.publish_data(pkt, reliable=True)
                        if self.agent and hasattr(self.agent, "say"):
                            await self.agent.say("Chalo tumhare dost ko call milate hain!", allow_interruptions=True)
                    asyncio.create_task(_launch_friend_call())
                # Voice Intent Dispatch: Directly launch requested activity
                elif any(w in user_clean for w in ["game khelna", "game khelo", "tic tac toe", "zero kaata", "zero kata", "khelna hai", "mujhe game"]):
                    if hasattr(self.tools_ctx, "play_tic_tac_toe"):
                        activity_dispatched = True
                        _mark_fast_path()
                        logger.info("🎮 [SpeechEvents] Voice triggered Kids Game!")
                        import random as _rnd
                        choice = _rnd.choice(["tic_tac_toe", "memory"])
                        if choice == "memory" and hasattr(self.tools_ctx, "start_photo_memory_game"):
                            asyncio.create_task(_run_fast_tool("start_photo_memory_game", self.tools_ctx.start_photo_memory_game(category="animals", num_pairs=3)))
                        else:
                            asyncio.create_task(_run_fast_tool("play_tic_tac_toe", self.tools_ctx.play_tic_tac_toe(action="start")))
                elif any(w in user_clean for w in ["drawing", "painting", "paint karna", "draw karna", "chitrakala", "color fill", "sketch"]):
                    if hasattr(self.tools_ctx, "open_painting_canvas"):
                        activity_dispatched = True
                        _mark_fast_path()
                        logger.info("🎨 [SpeechEvents] Voice triggered Drawing Studio!")
                        asyncio.create_task(_run_fast_tool("open_painting_canvas", self.tools_ctx.open_painting_canvas(topic=clean_text or "house", outline_guide="auto_rotate")))
                elif any(w in user_clean for w in ["good habit", "bad habit", "acchi aadat"]):
                    if hasattr(self.tools_ctx, "teach_good_and_bad_habit"):
                        activity_dispatched = True
                        _mark_fast_path()
                        logger.info("🌟 [SpeechEvents] Voice triggered Good Habits!")
                        asyncio.create_task(_run_fast_tool("teach_good_and_bad_habit", self.tools_ctx.teach_good_and_bad_habit(habit_topic="brush")))
                elif any(w in user_clean for w in ["kahani sunao", "story sunao", "kissa sunao", "story dikhao", "kahani dikhao"]):
                    if hasattr(self.tools_ctx, "narrate_story"):
                        activity_dispatched = True
                        _mark_fast_path()
                        logger.info("📖 [SpeechEvents] Voice triggered Story narration!")
                        asyncio.create_task(_run_fast_tool("narrate_story", self.tools_ctx.narrate_story()))
                elif any(w in user_clean for w in ["hindi sikhao", "varnamala", "swar vyanjan"]):
                    if hasattr(self.tools_ctx, "teach_hindi_varnamala"):
                        activity_dispatched = True
                        _mark_fast_path()
                        logger.info("🔤 [SpeechEvents] Voice triggered Hindi Varnamala!")
                        asyncio.create_task(_run_fast_tool("teach_hindi_varnamala", self.tools_ctx.teach_hindi_varnamala(letter="next")))
                elif any(w in user_clean for w in ["english sikhao", "phonics", "a for apple"]):
                    if hasattr(self.tools_ctx, "show_alphabet_flashcard"):
                        activity_dispatched = True
                        _mark_fast_path()
                        logger.info("🔡 [SpeechEvents] Voice triggered English Alphabet!")
                        asyncio.create_task(_run_fast_tool("show_alphabet_flashcard", self.tools_ctx.show_alphabet_flashcard(letter="next")))
                elif any(w in user_clean for w in ["jigsaw puzzle", "slide puzzle", "puzzle khelo", "puzzle khelna", "puzzle lagao", "puzzle"]):
                    if hasattr(self.tools_ctx, "start_jigsaw_puzzle"):
                        activity_dispatched = True
                        _mark_fast_path()
                        logger.info("🧩 [SpeechEvents] Fast-path voice triggered Puzzle!")
                        asyncio.create_task(_run_fast_tool("start_jigsaw_puzzle", self.tools_ctx.start_jigsaw_puzzle(topic="random")))
                elif any(w in user_clean for w in ["quiz question", "quiz khelo", "sawaal poocho", "question poocho", "photo dikhao", "janwar pehchano", "image dikhao"]):
                    if hasattr(self.tools_ctx, "start_visual_image_quiz"):
                        activity_dispatched = True
                        _mark_fast_path()
                        logger.info("❓ [SpeechEvents] Fast-path voice triggered Visual Quiz!")
                        asyncio.create_task(_run_fast_tool("start_visual_image_quiz", self.tools_ctx.start_visual_image_quiz(topic=clean_text)))
                elif any(w in user_clean for w in ["memory game", "photo memory", "card match"]):
                    if hasattr(self.tools_ctx, "start_photo_memory_game"):
                        activity_dispatched = True
                        _mark_fast_path()
                        logger.info("🃏 [SpeechEvents] Fast-path voice triggered Photo Memory!")
                        asyncio.create_task(_run_fast_tool("start_photo_memory_game", self.tools_ctx.start_photo_memory_game(category="animals")))
                elif any(w in user_clean for w in ["clock puzzle", "time puzzle", "ghadi puzzle", "ghadi set", "time set"]):
                    if hasattr(self.tools_ctx, "start_clock_puzzle"):
                        activity_dispatched = True
                        _mark_fast_path()
                        logger.info("🎯 [SpeechEvents] Voice triggered Clock Puzzle!")
                        asyncio.create_task(_run_fast_tool("start_clock_puzzle", self.tools_ctx.start_clock_puzzle(difficulty="basic")))
                elif any(w in user_clean for w in ["ghadi", "time dekhna", "watch dekhna", "watch concept", "read clock", "clock", "kitne baje", "baje hai", "घड़ी", "टाइम"]):
                    if hasattr(self.tools_ctx, "teach_clock_time"):
                        activity_dispatched = True
                        _mark_fast_path()
                        stage = "high" if any(k in user_clean for k in ["high", "exact", "minute", "am pm"]) else ("medium" if any(k in user_clean for k in ["half", "sadhe", "quarter", "sawa", "paune", "medium"]) else ("basic" if "basic" in user_clean else "concept"))
                        logger.info(f"⏰ [SpeechEvents] Voice triggered Clock Learning ({stage})!")
                        asyncio.create_task(_run_fast_tool("teach_clock_time", self.tools_ctx.teach_clock_time(stage_or_nav=stage)))
                elif any(w in user_clean for w in ["weekday", "weekdays", "sunday monday", "hafte ke din", "saptah", "din ke naam", "ravivaar", "somvaar", "सप्ताह"]):
                    if hasattr(self.tools_ctx, "teach_weekdays"):
                        activity_dispatched = True
                        _mark_fast_path()
                        logger.info("📅 [SpeechEvents] Voice triggered Weekdays!")
                        asyncio.create_task(_run_fast_tool("teach_weekdays", self.tools_ctx.teach_weekdays(day_or_nav="Sunday")))
                elif any(w in user_clean for w in ["months", "month name", "january february", "mahine", "mahino ke naam", "saal ke mahine", "महीने"]):
                    if hasattr(self.tools_ctx, "teach_months"):
                        activity_dispatched = True
                        _mark_fast_path()
                        logger.info("🗓️ [SpeechEvents] Voice triggered Months!")
                        asyncio.create_task(_run_fast_tool("teach_months", self.tools_ctx.teach_months(month_or_nav="January")))
                elif any(w in user_clean for w in ["pahada", "pahade", "maths sikhao", "ginti"]):
                    if hasattr(self.tools_ctx, "teach_maths_tables"):
                        activity_dispatched = True
                        _mark_fast_path()
                        logger.info("🔢 [SpeechEvents] Voice triggered Maths Tables!")
                        asyncio.create_task(_run_fast_tool("teach_maths_tables", self.tools_ctx.teach_maths_tables(number=2)))

                # Auto-evaluate visual quiz if child answered by voice and activity wasn't triggered
                quiz = getattr(self.tools_ctx, "session_data", {}).get("active_visual_quiz", {})
                if not activity_dispatched and quiz and not quiz.get("answered", False) and hasattr(self.tools_ctx, "evaluate_visual_quiz_answer"):
                    corr = str(quiz.get("correct_answer", "")).lower()
                    opts = quiz.get("options", [])

                    matched_ans = None
                    corr_tokens = [t.strip("(),.!?") for t in corr.replace("(", " ").replace(")", " ").split() if len(t) > 2]
                    if any(tok in user_clean for tok in corr_tokens) or (corr in user_clean) or (user_clean in corr and len(user_clean) > 2):
                        matched_ans = quiz.get("correct_answer")
                    else:
                        for opt_raw in opts:
                            opt_toks = [t.strip("(),.!?") for t in str(opt_raw).lower().replace("(", " ").replace(")", " ").split() if len(t) > 2]
                            if any(tok in user_clean for tok in opt_toks) or (str(opt_raw).lower() in user_clean):
                                matched_ans = opt_raw
                                break

                    # Also check position indicators like "pehla", "dusra", "teesra", "a", "b", "c"
                    if not matched_ans and len(opts) > 0:
                        if any(w in user_clean for w in ["pehla", "first", "option a", "a number", "1 number", "ek number"]) or user_clean == "a":
                            matched_ans = opts[0]
                        elif len(opts) > 1 and (any(w in user_clean for w in ["dusra", "doosra", "second", "option b", "b number", "2 number", "do number"]) or user_clean == "b"):
                            matched_ans = opts[1]
                        elif len(opts) > 2 and (any(w in user_clean for w in ["teesra", "tisra", "third", "option c", "c number", "3 number", "teen number"]) or user_clean == "c"):
                            matched_ans = opts[2]
                        elif len(opts) > 3 and (any(w in user_clean for w in ["chautha", "fourth", "option d", "d number", "4 number", "char number"]) or user_clean == "d"):
                            matched_ans = opts[3]

                    if matched_ans:
                        _mark_fast_path()
                        logger.info(f"🎯 [SpeechEvents] Auto-detected voice quiz answer from child: '{matched_ans}' (spoken: '{clean_text}')")
                        async def _evaluate_voice_quiz(ans):
                            try:
                                speech = await self.tools_ctx.evaluate_visual_quiz_answer(selected_answer=ans)
                                if speech and self.agent and hasattr(self.agent, "say"):
                                    await self.agent.say(speech, allow_interruptions=True)

                                if quiz.get("answered", False):
                                    async def _auto_next():
                                        await asyncio.sleep(4.5)
                                        if hasattr(self.tools_ctx, "advance_to_next_activity"):
                                            next_s = await self.tools_ctx.advance_to_next_activity()
                                        elif hasattr(self.tools_ctx, "start_visual_image_quiz"):
                                            next_s = await self.tools_ctx.start_visual_image_quiz(topic="random")
                                        else:
                                            next_s = None
                                        if next_s and self.agent and hasattr(self.agent, "say"):
                                            await self.agent.say(next_s, allow_interruptions=True)
                                    asyncio.create_task(_auto_next())
                            except Exception as ex:
                                logger.error(f"[SpeechEvents] Voice quiz evaluation error: {ex}")
                        asyncio.create_task(_evaluate_voice_quiz(matched_ans))

                # Disconnect Intent Guard (only trigger if disconnect actually scheduled)
                if _is_disconnect_intent(clean_text):
                    self.session.disconnect_pending = True
                    if self.tools_ctx:
                        self.tools_ctx.disconnect_pending = True

        @self.agent.on("agent_speech_committed")
        def on_agent_speech(msg: llm.ChatMessage):
            text = msg.content if isinstance(msg.content, str) else str(msg.content)
            clean_text = text.strip()
            if clean_text and not clean_text.startswith("PAST USER MEMORY"):
                turn_tel = None
                if hasattr(self.session, "consume_pending_telemetry"):
                    turn_tel = self.session.consume_pending_telemetry()
                if not turn_tel:
                    llm_ref = getattr(self.session, "_llm_ref", None)
                    if llm_ref is not None and getattr(llm_ref, "_last_turn_telemetry", None):
                        turn_tel = llm_ref._last_turn_telemetry
                        llm_ref._last_turn_telemetry = None
                if not turn_tel:
                    turn_tel = {
                        "agent_task": "direct_tts",
                        "tool_name": "none",
                        "tool_reason": "Spoken directly via TTS without an LLM prompt.",
                        "input_tokens": 0,
                        "output_tokens": 0,
                        "rag_used": False,
                    }
                # Merge real RAG trace captured in before_llm_cb so rag_used is never stale False
                if self.tools_ctx is not None:
                    rag_tr = getattr(self.tools_ctx, "_last_rag_trace", None)
                    if isinstance(rag_tr, dict):
                        turn_tel["rag_used"] = bool(rag_tr.get("rag_used", turn_tel.get("rag_used", False)))
                        if rag_tr.get("embedding_info"):
                            turn_tel["embedding_info"] = rag_tr["embedding_info"]
                        if rag_tr.get("memory_hits") is not None:
                            turn_tel["memory_hits"] = rag_tr["memory_hits"]
                        if rag_tr.get("ctx_tokens"):
                            turn_tel["ctx_tokens"] = max(int(turn_tel.get("ctx_tokens") or 0), int(rag_tr["ctx_tokens"]))
                        setattr(self.tools_ctx, "_last_rag_trace", None)

                # Grounding & safety verification on committed voice reply (voice/text parity)
                lang_now = str(
                    getattr(self.tools_ctx, "current_language", None)
                    or getattr(self.tools_ctx, "language", None)
                    or getattr(self.session, "language", "hinglish")
                )
                try:
                    from orchestrator.grounding_guard import verify_grounding
                    _vrep = verify_grounding(clean_text, target_language=lang_now)
                    clean_text = _vrep.sanitized_reply
                    turn_tel["accuracy"] = int(round(_vrep.grounded_score * 100))
                except Exception:
                    pass

                self.session.append_turn("assistant", clean_text, telemetry=turn_tel)
                self._turn_count += 1
                if self.tools_ctx and hasattr(self.tools_ctx, "session_data"):
                    self.tools_ctx.session_data["last_assistant_text"] = clean_text

                # Universal AI Dynamic Bottom Sheet over LiveKit Voice DataChannel:
                # When Puruva asks a multi-option choice question, show clickable emoji cards!
                try:
                    import json as _json
                    import time as _t
                    from orchestrator.grounding_guard import extract_dynamic_choice_sheet
                    last_sheet_ts = float(getattr(self.tools_ctx, "_last_sheet_ts", 0.0) or 0.0) if self.tools_ctx else 0.0
                    if (_t.time() - last_sheet_ts) > 2.5:
                        dyn_sheet = extract_dynamic_choice_sheet(clean_text, language=lang_now)
                        if dyn_sheet and self.room and self.room.local_participant:
                            if self.tools_ctx is not None:
                                setattr(self.tools_ctx, "_last_sheet_ts", _t.time())
                            asyncio.create_task(
                                self.room.local_participant.publish_data(
                                    _json.dumps(dyn_sheet, ensure_ascii=False).encode("utf-8"),
                                    reliable=True,
                                )
                            )
                except Exception as _sheet_err:
                    logger.debug(f"[SpeechEvents] Dynamic choice sheet broadcast skipped: {_sheet_err}")

                # Also detect if assistant announced farewell or call disconnect
                if disconnect_regex.search(clean_text) and self.session.disconnect_pending:
                    logger.info(f"🛑 [SpeechEventHandler] Assistant farewell completed: '{clean_text}'")

            asyncio.create_task(CaptionBroadcaster.broadcast(self.room, "assistant", clean_text))

            # 1. Hierarchical Context Management: Preserves full dialogue history for long calls
            self._prune_and_summarize_context()

            # 2. Periodic In-Call Memory Checkpoint (Every 5 turns)
            if (self._turn_count - self._last_checkpoint_turn) >= 5:
                self._last_checkpoint_turn = self._turn_count
                asyncio.create_task(self._checkpoint_in_call_memory())

            # 3. Trigger Graceful Disconnect if flagged by Tool, User Intent, or Farewell
            tool_disconnect = False
            if self.tools_ctx:
                tool_disconnect = getattr(self.tools_ctx, "disconnect_pending", False) or getattr(getattr(self.tools_ctx, "session", None), "disconnect_pending", False)

            if self.session.disconnect_pending or tool_disconnect:
                logger.info("[SpeechEventHandler] Goodbye completed. Executing graceful room disconnect in 1.2s...")
                _schedule_room_disconnect(1.2)

    def _extract_key_facts(self, user_text: str):
        """Lightweight in-flight entity and fact tracker to prevent memory loss in long calls."""
        text_lower = user_text.lower()

        # Name extraction (only extract once if not already discovered)
        if "caller_name" not in self._extracted_facts:
            name_match = re.search(r'(?:mera naam|my name is|i am|this is)\s+([A-Za-z]+)', text_lower)
            if name_match:
                extracted_name = name_match.group(1).capitalize()
                stopwords = ["ek", "kya", "toh", "haan", "calling", "speaking", "the", "a", "an", "aur", "main"]
                if extracted_name.lower() not in stopwords:
                    self._extracted_facts["caller_name"] = extracted_name

        # Location / City extraction (keep primary location)
        if "location" not in self._extracted_facts:
            city_match = re.search(r'\b(noida|delhi|mumbai|bangalore|bengaluru|pune|hyderabad|kolkata|chennai|gurgaon|jaipur|lucknow|ahmedabad)\b', text_lower)
            if city_match:
                self._extracted_facts["location"] = city_match.group(1).capitalize()

        # Budget / Price extraction
        if "budget" not in self._extracted_facts:
            budget_match = re.search(r'(?:budget|cost|fee|kharcha)\s*(?:hai|is|around|lagbhag|of|me)?\s*[:=]?\s*(?:rs\.?|inr)?\s*(\d+[\d,]*)', text_lower)
            if not budget_match:
                budget_match = re.search(r'(\d+[\d,]*)\s*(?:rupaye|rs\.?|inr|hazaar|k|lakh)', text_lower)
            if budget_match:
                self._extracted_facts["budget"] = budget_match.group(1).strip()

    def _prune_and_summarize_context(self):
        """
        Hierarchical Long-Call Context Window.
        Maintains the latest 20 dialogue messages verbatim,
        and compresses older turns into high-fidelity topic bullet points and entity facts.
        Enables 30+ minute long calls without token overflow or memory wipeout.
        """
        try:
            msgs = self.agent.chat_ctx.messages
            chat_msgs = [m for m in msgs if m.role in ["user", "assistant"]]

            if len(chat_msgs) > VERBATIM_MESSAGE_WINDOW:
                # Old turns that are moving outside the verbatim window
                to_prune = chat_msgs[:-VERBATIM_MESSAGE_WINDOW]
                for m in to_prune:
                    content = m.content if isinstance(m.content, str) else str(m.content)
                    content = content.strip()
                    if content and len(content) > 3:
                        prefix = "Caller" if m.role == "user" else "AI"
                        # Keep full meaningful sentence up to 220 chars (no destructive 90-char chopping)
                        clean_line = content[:220].strip()
                        compact_note = f"{prefix}: {clean_line}"
                        if compact_note not in self._rolling_summary_points:
                            self._rolling_summary_points.append(compact_note)

                # Cap rolling summary to latest 12 key points
                if len(self._rolling_summary_points) > 12:
                    self._rolling_summary_points = self._rolling_summary_points[-12:]

                # Extract base system prompt
                system_msgs = [m for m in msgs if m.role == "system" and not str(m.content).startswith("[LONG-CALL PERSISTENT CONTEXT")]
                primary_system = system_msgs[0] if system_msgs else None

                # Build updated message list
                updated_messages = []
                if primary_system:
                    updated_messages.append(primary_system)

                # Inject persistent entity facts + ongoing conversation memory
                context_sections = []
                if self._extracted_facts:
                    facts_str = ", ".join(f"{k}: {v}" for k, v in self._extracted_facts.items())
                    context_sections.append(f"• KEY CALLER FACTS: {facts_str}")

                if self._rolling_summary_points:
                    points_str = "\n".join(f"• {p}" for p in self._rolling_summary_points)
                    context_sections.append(f"• EARLIER DISCUSSION HIGHLIGHTS:\n{points_str}")

                if context_sections:
                    summary_text = (
                        "[LONG-CALL PERSISTENT CONTEXT & PREVIOUS DISCUSSION HIGHLIGHTS]:\n"
                        + "\n\n".join(context_sections)
                        + "\nINSTRUCTION: Maintain full continuity with these earlier facts throughout the call."
                    )
                    updated_messages.append(llm.ChatMessage(role="system", content=summary_text))

                # Append the latest 20 dialogue messages verbatim, ensuring no dangling tool_calls without responses
                for m in chat_msgs[-VERBATIM_MESSAGE_WINDOW:]:
                    c = getattr(m, "content", "")
                    c_str = c if isinstance(c, str) else str(c or "")
                    if getattr(m, "role", "") == "assistant" and getattr(m, "tool_calls", None):
                        updated_messages.append(llm.ChatMessage(role="assistant", content=c_str))
                    else:
                        updated_messages.append(m)

                # Rebuild chat context in place
                self.agent.chat_ctx.messages.clear()
                self.agent.chat_ctx.messages.extend(updated_messages)
                logger.debug(
                    f"[SpeechEventHandler] Hierarchical context updated: "
                    f"{len(self._extracted_facts)} facts, {len(self._rolling_summary_points)} summary notes, "
                    f"and {len(chat_msgs[-VERBATIM_MESSAGE_WINDOW:])} verbatim turns retained."
                )
        except Exception as e:
            logger.warning(f"[SpeechEventHandler] Error updating long-call context: {e}")

    async def _checkpoint_in_call_memory(self):
        """Silently checkpoints conversation memory to backend API to prevent data loss on network drops."""
        if not self.session.call_id or not self.session.caller_id:
            return

        try:
            url = f"{self.api_base_url}/api/ai/memory/save"
            turns_payload = [
                {"role": t["role"], "content": t["content"]}
                for t in self.session.turns[-16:]
            ]
            summary_memo = " | ".join(self._rolling_summary_points[-6:]) if self._rolling_summary_points else "Active multi-turn conversation."
            payload = {
                "callId": self.session.call_id,
                "userId": self.session.clean_caller_id,
                "personaId": self.session.persona_id,
                "turns": turns_payload,
                "memorySummary": f"[In-Call Checkpoint]: {summary_memo}",
            }
            async with aiohttp.ClientSession() as http_sess:
                async with http_sess.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=2.5)) as resp:
                    if resp.status == 200:
                        logger.info(f"[SpeechEventHandler] In-call memory check-pointed at turn {self._turn_count}.")
        except Exception as e:
            logger.debug(f"[SpeechEventHandler] In-call checkpoint notice: {e}")
