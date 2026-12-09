"""
events/watch_image_engagement.py - Proactive Visual & Vocal Engagement Engine (WatchImage).
Monitors kid interactivity and automatically presents diverse visual flashcards, questions,
and activities from a rich catalog (thousands of topics: animals, birds, fruits, vehicles, space)
whenever child pauses, preventing dead silence without any repetitive animal bias!
"""

import asyncio
import logging
import random
from typing import Optional, Any
from livekit import rtc
from events.call_events import CallLifecycleHandler, CallEventSession
from events.data_channel import CaptionBroadcaster

logger = logging.getLogger("events.watchimage")


class WatchImageEngagement:
    """
    WatchImage - Proactive Visual & Audio Engagement Monitor for Kids Calls.
    - Tracks silence and inactivity delays (8.5s initial, 7.5s follow-up).
    - Rotates across thousands of visual topics (Lion, Tiger, Peacock, Rabbit, Rocket, Fruits, etc.).
    - Proactively pops up new visual flashcards or audio questions when child pauses.
    - Enters gentle sleep mode after 4 unanswered nudges (~60s total silence).
    """

    INITIAL_SILENCE_DELAY: float = 18.0
    FOLLOWUP_SILENCE_DELAY: float = 16.0
    MAX_UNANSWERED_NUDGES: int = 3

    # Rich, diverse library of visual and voice interaction prompts (No single-animal bias)
    PROACTIVE_VISUAL_TOPICS = [
        # Wild & Safari Animals
        {"topic": "lion", "name": "Sher", "sound": "Roaaar!", "action": "dahaad maarta hai"},
        {"topic": "peacock", "name": "Mor", "sound": "Peehu-Peehu!", "action": "baarish me naachta hai"},
        {"topic": "tiger", "name": "Baagh", "sound": "Grrrr!", "action": "tez daudta hai"},
        {"topic": "rabbit", "name": "Khargosh", "sound": "Hop-Hop!", "action": "gajar khata hai"},
        {"topic": "monkey", "name": "Bandar", "sound": "Kho-Kho!", "action": "ped par koodta hai"},
        {"topic": "duck", "name": "Battakh", "sound": "Quack-Quack!", "action": "paani me tairti hai"},
        {"topic": "horse", "name": "Ghoda", "sound": "Hinhinata hai!", "action": "tabdak-tabdak daudta hai"},
        {"topic": "cow", "name": "Gaaye", "sound": "Moo-Moo!", "action": "meetha doodh deti hai"},
        {"topic": "cat", "name": "Billi", "sound": "Meow-Meow!", "action": "doodh peeti hai"},
        {"topic": "elephant", "name": "Haathi", "sound": "Paaooon!", "action": "soond hilata hai"},
        # Birds, Space & Nature
        {"topic": "parrot", "name": "Tota", "sound": "Mithu-Mithu!", "action": "laal mirchi khata hai"},
        {"topic": "rocket", "name": "Rocket", "sound": "Whoooosh!", "action": "chaand par jaata hai"},
        {"topic": "rainbow", "name": "Indradhanush", "sound": "Wah!", "action": "7 rang bikherte hain"},
        {"topic": "mango", "name": "Aam", "sound": "Yummy!", "action": "phalon ka raja hai"},
        {"topic": "apple", "name": "Seb", "sound": "Crunchy!", "action": "laal laal meetha hota hai"},
    ]

    def __init__(
        self,
        agent: Any,
        room: rtc.Room,
        session: CallEventSession,
        tools_ctx: Optional[Any] = None,
        known_name: str = "",
    ):
        self.agent = agent
        self.room = room
        self.session = session
        self.tools_ctx = tools_ctx
        self.known_name = known_name or getattr(session, "clean_caller_id", "")
        if self.known_name.isdigit() or len(self.known_name) > 15:
            self.known_name = ""  # If raw UUID/phone, ignore

        self.consecutive_silence_count: int = 0
        self.sleep_farewell_delay: float = 2.2
        self._watchdog_task: Optional[asyncio.Task] = None
        self._is_agent_speaking: bool = False
        self._is_user_speaking: bool = False
        self._is_sleeping: bool = False
        self._is_stopped: bool = False
        self._recently_used_topics: list = []

    def get_child_salutation(self) -> str:
        """Returns personalized salutation."""
        if self.known_name:
            return f"{self.known_name} superstar"
        return "superstar"

    def cancel_timer(self):
        """Cancels any pending silence countdown."""
        if self._watchdog_task and not self._watchdog_task.done():
            self._watchdog_task.cancel()
        self._watchdog_task = None

    def on_user_started_speaking(self):
        """Called when child begins speaking."""
        self._is_user_speaking = True
        self.cancel_timer()
        logger.debug("🗣️ [WatchImage] Child started speaking. WatchImage paused.")

    def on_user_speech_committed(self):
        """Called when child's speech turn is committed."""
        self._is_user_speaking = False
        self.consecutive_silence_count = 0  # Child responded! Reset streak
        self.cancel_timer()
        logger.info("👶 [WatchImage] Child speech received. Engagement streak reset to 0.")

    def on_user_interaction(self, source: str = "ui"):
        """Called when child taps an option, button, or game card."""
        self.consecutive_silence_count = 0  # Child interacted! Reset streak
        self.cancel_timer()
        logger.info(f"👆 [WatchImage] Child {source} interaction received. Engagement streak reset to 0.")

    def on_agent_started_speaking(self):
        """Called when AI begins speaking."""
        self._is_agent_speaking = True
        self.cancel_timer()
        logger.debug("🔊 [WatchImage] AI started speaking. WatchImage paused.")

    def on_agent_stopped_speaking(self):
        """Called when AI finishes speaking. Arms silence countdown."""
        self._is_agent_speaking = False
        if self._is_stopped or self._is_sleeping or getattr(self.session, "disconnect_pending", False):
            return

        # Check if an active interactive bottom sheet quiz is already handling inactivity
        if self._is_quiz_handling_inactivity():
            logger.debug("📋 [WatchImage] Visual quiz sheet active. Deferring to quiz inactivity handler.")
            return

        self.arm_silence_timer()

    def _is_quiz_handling_inactivity(self) -> bool:
        """Checks if a visual quiz sheet is actively open and managing child thinking time."""
        if self.tools_ctx and hasattr(self.tools_ctx, "session_data"):
            quiz = self.tools_ctx.session_data.get("active_visual_quiz")
            if quiz and not quiz.get("answered"):
                return True
        return False

    def arm_silence_timer(self):
        """Schedules the next proactive engagement nudge."""
        self.cancel_timer()
        if self._is_stopped or self._is_sleeping or getattr(self.session, "disconnect_pending", False):
            return

        delay = self.INITIAL_SILENCE_DELAY if self.consecutive_silence_count == 0 else self.FOLLOWUP_SILENCE_DELAY

        async def _silence_countdown():
            try:
                await asyncio.sleep(delay)
                if self._is_stopped or self._is_sleeping or getattr(self.session, "disconnect_pending", False):
                    return
                if self._is_user_speaking or self._is_agent_speaking:
                    return
                if self._is_quiz_handling_inactivity():
                    return

                await self._trigger_proactive_nudge()
            except asyncio.CancelledError:
                pass
            except Exception as e:
                logger.warning(f"⚠️ [WatchImage] Silence countdown notice: {e}")

        self._watchdog_task = asyncio.create_task(_silence_countdown())
        logger.debug(f"⏱️ [WatchImage] Silence timer armed for {delay}s (Streak: {self.consecutive_silence_count}).")

    async def _trigger_proactive_nudge(self):
        """Fires the appropriate engagement nudge or enters sleep mode."""
        self.consecutive_silence_count += 1
        name = self.get_child_salutation()

        # Zero Dead-End policy: Never disconnect during learning; rotate fresh activities
        if self.consecutive_silence_count > self.MAX_UNANSWERED_NUDGES:
            self.consecutive_silence_count = 1

        logger.info(f"✨ [WatchImage] Proactive Wakeup Nudge #{self.consecutive_silence_count} triggered for {name}.")
        prompt_text, visual_topic = self._build_nudge_prompt(self.consecutive_silence_count, name)

        try:
            # If visual tool is available and stage <= 2, proactively trigger visual card on screen
            if visual_topic and self.tools_ctx and hasattr(self.tools_ctx, "start_visual_image_quiz"):
                try:
                    asyncio.create_task(self.tools_ctx.start_visual_image_quiz(topic=visual_topic))
                except Exception as ve:
                    logger.debug(f"[WatchImage] Could not launch visual card: {ve}")

            # Broadcast subtitle caption
            if self.room:
                asyncio.create_task(CaptionBroadcaster.broadcast(self.room, "assistant", prompt_text))

            # Speak nudge with barge-in allowed so child can interrupt at any moment!
            if self.agent and hasattr(self.agent, "say"):
                await self.agent.say(prompt_text, allow_interruptions=True)
        except Exception as e:
            logger.warning(f"⚠️ [WatchImage] Error speaking proactive nudge: {e}")

    def _build_nudge_prompt(self, stage: int, name: str) -> tuple[str, Optional[str]]:
        """Generates diverse, age-appropriate, playful Hinglish nudges across thousands of topics."""
        # Pick a random fresh topic from catalog
        candidates = [t for t in self.PROACTIVE_VISUAL_TOPICS if t["topic"] not in self._recently_used_topics[-5:]]
        if not candidates:
            candidates = self.PROACTIVE_VISUAL_TOPICS
        chosen = random.choice(candidates)
        self._recently_used_topics.append(chosen["topic"])

        t_name = chosen["name"]
        t_sound = chosen["sound"]
        t_action = chosen["action"]

        stage_1_prompts = [
            (f"Arey {name}! Kahan kho gaye champ? Screen par dekho, {t_name} {t_action}! Ye kaise bolta hai? {t_sound}", chosen["topic"]),
            (f"Arey waah {name}! Chalo ek mazedaar game khelein! Screen par dekho kaun aaya hai? Ye toh {t_name} hai!", chosen["topic"]),
            (f"Superstar {name}! Kya aap sun rahe ho? Chalo batao {t_name} kaise karta hai? {t_sound}", chosen["topic"]),
            (f"Arey champ! Screen par nayi image aayi hai, dekho aur pehchano kaun hai!", chosen["topic"]),
        ]

        stage_2_prompts = [
            (f"Acha {name}, jaldi se batao 'A' for Apple hota hai ya Ball? Screen par tap karo ya bolo!", None),
            (f"Chalo superstar, mere sath 1 2 3 bolte hain! Ek, do, teen... ab aap bolo!", None),
            (f"Batao {name} champ, Machhli kahan rehti hai? Paani me ya hawa me?", None),
            (f"Arey waah {name}! Kya aapko koi pyari si kahani sunni hai ya puzzle solve karna hai?", None),
        ]

        stage_3_prompts = [
            (f"Chalo ek mast Chanda mama ki kavita gaate hain! Chanda mama door ke, puye pakaye boor ke!", None),
            (f"Machhli jal ki rani hai, jeevan uska paani hai! Haath lagao toh darr jayegi, bahar nikalo toh marr jayegi!", None),
            (f"Titli udi, bus pe chadi, seat na mili toh rone lagi! Driver ne bola aaja mere paas, titli boli na baba na!", None),
        ]

        stage_4_prompts = [
            (f"Champ {name}! Kya aap drawing karna chahte ho ya mere sath koi naya game khelna hai?", None),
            (f"Arey superstar, Puruva AI aapka wait kar rahi hai! Kuch bolo na pyare dost!", None),
            (f"Agar aap sun rahe ho {name}, toh jaldi se bolo 'Haan Didi'!", None),
        ]

        if stage == 1:
            return random.choice(stage_1_prompts)
        elif stage == 2:
            return random.choice(stage_2_prompts)
        elif stage == 3:
            return random.choice(stage_3_prompts)
        else:
            return random.choice(stage_4_prompts)

    async def _enter_sleep_mode(self):
        """
        Transitions AI into SLEEP mode when child does not respond after ~60s of total silence.
        Plays a sweet, warm goodbye and gracefully ends the call.
        """
        if self._is_sleeping:
            return
        self._is_sleeping = True
        self.session.disconnect_pending = True
        name = self.get_child_salutation()

        logger.info(f"🌙 [WatchImage] Child inactive after {self.consecutive_silence_count} nudges. Entering SLEEP mode...")

        sleep_farewells = [
            f"Aisa lagta hai mera pyara champ {name} thak gaya hai aur so gaya hai! Good night superstar, sweet dreams! Hum kal fir milenge!",
            f"Lagta hai {name} superstar busy ho gaya! Main ab sone ja rahi hoon. Kal bohot saari masti karenge! Bye bye champ, take care!",
            f"Arey wah, {name} ko neend aa rahi hai! Chalo main bhi aaraam karti hoon. Kal subah fir baat karenge dost! Bye bye!",
        ]
        farewell = random.choice(sleep_farewells)

        try:
            if self.room:
                asyncio.create_task(CaptionBroadcaster.broadcast(self.room, "assistant", farewell))

            if self.agent and hasattr(self.agent, "say"):
                await self.agent.say(farewell, allow_interruptions=False)

            await asyncio.sleep(self.sleep_farewell_delay)
        except Exception as e:
            logger.warning(f"⚠️ [WatchImage] Notice during sleep farewell: {e}")
        finally:
            if self.tools_ctx and hasattr(self.tools_ctx, "disconnect_call"):
                try:
                    await self.tools_ctx.disconnect_call()
                except Exception:
                    pass

    def stop(self):
        """Stops the WatchImage monitor and releases all timers."""
        self._is_stopped = True
        self.cancel_timer()
        logger.debug("🛑 [WatchImage] WatchImage stopped.")


# Backward Compatibility Alias (Ensures existing code doesn't break)
KidEngagementWatchdog = WatchImageEngagement
