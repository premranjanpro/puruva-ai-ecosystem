"""
orchestrator/study_graph.py - v2 Decoupled, Multi-Node LangGraph StateGraph for Voice & Text AI.

Nodes:
  1. safety_and_modality -> enforces kids safety + input_mode (speak_only / type_only / click_only / any)
  2. cache_lookup        -> fast cache hit (0 LLM tokens)
  3. intent_and_rag      -> 768-d RAG + routes to dedicated material nodes:
                            game_master | story_narrator | drawing_coach | mystery_box | study_step | teacher_llm
  4. mcp_tool_executor   -> fires structured MCP/app tools (award_stars, open_drawing_canvas, open_game, etc.)
  5. teacher_persona_llm -> warm, non-irritating kids-teacher response + continuation
"""

import inspect
import random
import re
from typing import Any, Awaitable, Callable, Dict, List, Optional, TypedDict
from langgraph.graph import END, START, StateGraph

from orchestrator.activity_handlers import ActivityHandlerRegistry
from orchestrator.grounding_guard import build_quick_chips, enforce_language_reply, extract_dynamic_choice_sheet, verify_grounding
from orchestrator.study_packs import StudyPackRegistry


class StudyAgentState(TypedDict, total=False):
    session_id: str
    user_id: str
    channel: str  # "voice" | "text"
    language: str  # "hinglish" | "hindi" | "english"
    turn_id: str
    user_message: str

    # Input modality & sheet selection
    input_modality: str  # "speak" | "type" | "click"
    required_input_mode: str  # "any" | "speak_only" | "type_only" | "click_only"
    selected_option_id: Optional[str]
    sheet_id: Optional[str]

    # Study & Game progression state
    active_topic: Optional[str]
    active_mode: str  # "study_pack" | "game" | "story" | "drawing" | "mystery_box" | "casual_roleplay" | "general_qa"
    game_event: Optional[str]  # "shi_chal" | "interesting" | "easy_loss"
    current_group_index: int
    item_index_in_group: int
    target_group_size: int  # adaptive: 2..10
    retry_count: int
    consecutive_correct: int
    consecutive_wrong: int
    awaiting_topic_choice: bool
    exit_study: bool

    # Pipeline internals
    safety_ok: bool
    modality_ok: bool
    cache_hit: bool
    intent: str
    roleplay_mode: Optional[str]
    rag_context: str
    evaluation_result: str
    pending_tool: Optional[str]
    tool_payload: Optional[Dict[str, Any]]
    mcp_action: Optional[Dict[str, Any]]
    interactive_sheet: Optional[Dict[str, Any]]
    quick_chips: List[Dict[str, str]]
    grounding_ok: bool
    grounding_score: float
    cache_enabled: bool
    response_text: str
    ui_action: Optional[str]


CacheLookupFn = Callable[[str, Optional[str]], Awaitable[Optional[str]]]
RagRetrieverFn = Callable[[str, Optional[str]], Awaitable[str]]
LlmGeneratorFn = Callable[[str, str, str], Awaitable[str]]
ToolExecutorFn = Callable[[str, Dict[str, Any]], Awaitable[None]]
RateLimitFn = Callable[[str], Awaitable[bool]]


class StudyGraph:
    """Unified v2 LangGraph orchestrator shared by Voice (agent.py) and Text (text_chat_server.py)."""

    def __init__(
        self,
        registry: Optional[StudyPackRegistry] = None,
        cache_fn: Optional[CacheLookupFn] = None,
        rag_fn: Optional[RagRetrieverFn] = None,
        llm_fn: Optional[LlmGeneratorFn] = None,
        tool_fn: Optional[ToolExecutorFn] = None,
        rate_limit_fn: Optional[RateLimitFn] = None,
    ):
        self.registry = registry or StudyPackRegistry()
        self.cache_fn = cache_fn or _default_cache_fn
        self.rag_fn = rag_fn or _default_rag_fn
        self.llm_fn = llm_fn or _default_llm_fn
        self.tool_fn = tool_fn or _default_tool_fn
        self.rate_limit_fn = rate_limit_fn or _default_rate_limit_fn
        self._graph = self._build_graph()

    def _build_graph(self):
        builder = StateGraph(StudyAgentState)

        builder.add_node("safety_and_modality", self._safety_and_modality_node)
        builder.add_node("safe_redirect", self._safe_redirect_node)
        builder.add_node("modality_nudge", self._modality_nudge_node)
        builder.add_node("rate_limit_nudge", self._rate_limit_nudge_node)
        builder.add_node("cache_lookup", self._cache_lookup_node)
        builder.add_node("intent_and_rag", self._intent_and_rag_node)

        # Dedicated material & mode nodes
        builder.add_node("topic_selector", self._topic_selector_node)
        builder.add_node("game_master", self._game_master_node)
        builder.add_node("story_narrator", self._story_narrator_node)
        builder.add_node("drawing_coach", self._drawing_coach_node)
        builder.add_node("mystery_box", self._mystery_box_node)
        builder.add_node("study_step", self._study_step_node)

        # Tool & LLM finalizers + Grounding & Dynamic Sheet Guard
        builder.add_node("exit_study_node", self._exit_study_node)
        builder.add_node("mcp_tool_executor", self._mcp_tool_executor_node)
        builder.add_node("teacher_persona_llm", self._teacher_persona_llm_node)
        builder.add_node("grounding_guard", self._grounding_guard_node)

        builder.add_edge(START, "safety_and_modality")
        builder.add_conditional_edges(
            "safety_and_modality",
            self._route_after_safety,
            {
                "unsafe": "safe_redirect",
                "wrong_modality": "modality_nudge",
                "ok": "cache_lookup",
            },
        )
        builder.add_edge("safe_redirect", END)
        builder.add_edge("modality_nudge", END)
        builder.add_edge("rate_limit_nudge", END)

        builder.add_conditional_edges(
            "cache_lookup",
            lambda s: "hit" if s.get("cache_hit") else "miss",
            {"hit": "grounding_guard", "miss": "intent_and_rag"},
        )

        builder.add_conditional_edges(
            "intent_and_rag",
            lambda s: s.get("intent", "general_qa"),
            {
                "exit_study": "exit_study_node",
                "topic_switch": "topic_selector",
                "continue_next_group": "topic_selector",
                "game": "game_master",
                "story": "story_narrator",
                "drawing": "drawing_coach",
                "mystery_box": "mystery_box",
                "study_turn": "study_step",
                "casual_roleplay": "teacher_persona_llm",
                "general_qa": "teacher_persona_llm",
            },
        )

        for node_name in ("exit_study_node", "topic_selector", "game_master", "story_narrator", "drawing_coach", "mystery_box", "study_step"):
            builder.add_edge(node_name, "mcp_tool_executor")

        builder.add_edge("mcp_tool_executor", "teacher_persona_llm")
        builder.add_edge("teacher_persona_llm", "grounding_guard")
        builder.add_edge("grounding_guard", END)

        return builder.compile()

    async def ainvoke(self, state: StudyAgentState) -> StudyAgentState:
        return await self._graph.ainvoke(state)

    async def _safety_and_modality_node(self, state: StudyAgentState) -> Dict[str, Any]:
        msg = (state.get("user_message") or "").strip()
        try:
            from safety.kids_guard import check_kids_input
            guard = check_kids_input(msg, lang=state.get("language") or "hinglish")
            if not guard.safe:
                return {"safety_ok": False, "modality_ok": True, "response_text": guard.safe_refusal}
        except Exception:
            low = msg.lower()
            if any(t in low for t in ("kill", "weapon", "violence", "adult", "nsfw")):
                return {"safety_ok": False, "modality_ok": True}

        req_mode = state.get("required_input_mode", "any")
        actual = state.get("input_modality") or ("speak" if state.get("channel") == "voice" else "type")
        if req_mode == "speak_only" and actual != "speak":
            return {"safety_ok": True, "modality_ok": False}
        if req_mode == "type_only" and actual != "type":
            return {"safety_ok": True, "modality_ok": False}
        if req_mode == "click_only" and actual != "click":
            return {"safety_ok": True, "modality_ok": False}

        return {"safety_ok": True, "modality_ok": True}

    @staticmethod
    def _route_after_safety(state: StudyAgentState) -> str:
        if not state.get("safety_ok", True):
            return "unsafe"
        if not state.get("modality_ok", True):
            return "wrong_modality"
        return "ok"

    @staticmethod
    async def _safe_redirect_node(state: StudyAgentState) -> Dict[str, Any]:
        return {
            "response_text": "Chalo kuch accha aur mazedar padhte hain! Alphabets, Varnamala, Maths ya Story mein se kya karein?",
            "ui_action": None,
        }

    @staticmethod
    async def _rate_limit_nudge_node(state: StudyAgentState) -> Dict[str, Any]:
        messages = [
            "Thoda saans lete hain champ! Ek glass paani pi lo, phir kuch seconds mein aage badhte hain!",
            "Waah, tum to super fast ho! Chalo 10 second ka chhota sa stretch break lein, phir naya sawal!",
            "Puruva thoda soch rahi hai! Tab tak apna favorite color socho, abhi wapas shuru karte hain!",
            "Super speed! Thoda ruk kar phir try karo — tab tak main naya mazedar puzzle dhoondhti hoon!",
        ]
        return {"response_text": random.choice(messages), "ui_action": "rate_limit_nudge"}

    @staticmethod
    async def _modality_nudge_node(state: StudyAgentState) -> Dict[str, Any]:
        req = state.get("required_input_mode", "any")
        nudges = {
            "speak_only": "Is step ke liye mic par bol kar jawab do!",
            "type_only": "Is step ke liye chat mein likh kar jawab do!",
            "click_only": "Screen par diye gaye option par click karo!",
        }
        return {"response_text": nudges.get(req, "Chalo phir se try karte hain!"), "ui_action": "modality_nudge"}

    async def _cache_lookup_node(self, state: StudyAgentState) -> Dict[str, Any]:
        if state.get("cache_enabled") is False:
            return {"cache_hit": False}
        if state.get("active_topic") or state.get("active_mode") in ("game", "story", "drawing", "mystery_box"):
            return {"cache_hit": False}
        cached = await self.cache_fn(state.get("user_message", ""), state.get("active_topic"))
        if cached:
            return {"cache_hit": True, "response_text": cached}
        return {"cache_hit": False}

    async def _intent_and_rag_node(self, state: StudyAgentState) -> Dict[str, Any]:
        msg = (state.get("user_message") or "").strip()
        low = msg.lower()
        sel = (state.get("selected_option_id") or "").strip().lower()

        # 1. Explicit exit / break out of active study session (fixes 1-hour Redis trap!)
        exit_phrases = (
            "band karo", "stop study", "kuch aur", "change topic", "naya topic",
            "dusra topic", "doosra topic", "helpdesk", "go home",
        )
        exit_word_re = re.compile(r"\b(stop|exit|home|menu|support|zoo|jungle|bye)\b", re.IGNORECASE)
        if sel == "change_topic" or any(t in low for t in exit_phrases) or exit_word_re.search(low):
            return {
                "intent": "exit_study",
                "active_topic": None,
                "active_mode": "general_qa",
                "awaiting_topic_choice": False,
                "exit_study": True,
                "rag_context": "",
            }

        # 2. Direct interactive bottom-sheet option resolution (tap or voice)
        if sel == "continue_topic" and state.get("active_topic"):
            return {"intent": "continue_next_group", "exit_study": False, "rag_context": ""}
        if sel in ("story", "drawing", "mystery_box", "game"):
            return {"intent": sel, "active_mode": sel, "active_topic": None, "exit_study": False, "rag_context": ""}
        if sel in ("alphabets", "varnamala", "maths", "vyanjan", "swar", "table"):
            resolved = self.registry.resolve_topic(sel) or sel
            return {"intent": "topic_switch", "active_topic": resolved, "active_mode": "study_pack", "exit_study": False, "rag_context": ""}

        matched_topic = self.registry.resolve_topic(msg)
        if matched_topic and matched_topic != state.get("active_topic"):
            return {"intent": "topic_switch", "active_topic": matched_topic, "active_mode": "study_pack", "exit_study": False, "rag_context": ""}

        if state.get("awaiting_topic_choice") and any(w in low for w in ("aage", "continue", "next", "haan", "yes", "more")):
            return {"intent": "continue_next_group", "exit_study": False, "rag_context": ""}

        if any(w in low for w in ("story", "kahani")):
            return {"intent": "story", "active_mode": "story", "active_topic": None, "exit_study": False, "rag_context": ""}
        if any(w in low for w in ("draw", "drawing", "chitra")):
            return {"intent": "drawing", "active_mode": "drawing", "active_topic": None, "exit_study": False, "rag_context": ""}
        if any(w in low for w in ("mystery box", "surprise box", "gift")):
            return {"intent": "mystery_box", "active_mode": "mystery_box", "active_topic": None, "exit_study": False, "rag_context": ""}
        if state.get("active_mode") == "game" or any(w in low for w in ("game", "khel", "shi chal", "haar")):
            return {"intent": "game", "active_mode": "game", "exit_study": False, "rag_context": ""}

        if state.get("active_topic"):
            return {"intent": "study_turn", "active_mode": "study_pack", "exit_study": False, "rag_context": ""}

        if any(w in low for w in ("school", "teacher", "class", "homework")):
            return {"intent": "casual_roleplay", "roleplay_mode": "school_chat", "exit_study": False, "rag_context": ""}
        if any(w in low for w in ("park", "swing", "jhoola", "slide")):
            return {"intent": "casual_roleplay", "roleplay_mode": "park_chat", "exit_study": False, "rag_context": ""}

        ctx = await self.rag_fn(msg, state.get("active_topic"))
        return {"intent": "general_qa", "active_mode": "general_qa", "exit_study": False, "rag_context": ctx}

    @staticmethod
    async def _exit_study_node(state: StudyAgentState) -> Dict[str, Any]:
        lang = (state.get("language") or "hinglish").strip().lower()
        if lang in ("english", "en", "en-in", "en-us"):
            reply = "No problem champ! Would you like to listen to a story, play a game, solve a puzzle, or draw something?"
        elif lang in ("hindi", "hi", "hi-in"):
            reply = "कोई बात नहीं चैंप! बताओ अब कहानी सुनें, गेम खेलें, पहेली सुलझाएँ या ड्राइंग करें?"
        else:
            reply = "Koi baat nahi champ! Bolo ab kahani sunein, game khelein, puzzle solve karein ya drawing karein?"
        return {
            "active_topic": None,
            "active_mode": "general_qa",
            "awaiting_topic_choice": False,
            "exit_study": True,
            "ui_action": "dynamic_choice",
            "response_text": reply,
        }

    async def _topic_selector_node(self, state: StudyAgentState) -> Dict[str, Any]:
        topic_id = state.get("active_topic") or "alphabets"
        pack = self.registry.get(topic_id)
        if not pack or not pack.items:
            return {"active_topic": None, "response_text": "Kaunsa topic padhna chahoge? Alphabets, Vyanjan, Swar, Maths ya Table?"}

        is_continue = state.get("intent") == "continue_next_group"
        group_idx = (state.get("current_group_index", 0) + 1) if is_continue else 0
        target_size = max(pack.min_group_size, min(pack.max_group_size, state.get("target_group_size") or pack.default_group_size))
        first_item = pack.items[(group_idx * target_size) % len(pack.items)]
        return {
            "active_topic": pack.topic_id,
            "current_group_index": group_idx,
            "item_index_in_group": 0,
            "target_group_size": target_size,
            "retry_count": 0,
            "awaiting_topic_choice": False,
            "evaluation_result": "none",
            "pending_tool": "show_study_card",
            "tool_payload": {"topic": pack.topic_id, "prompt": first_item.prompt},
            "response_text": f"Chalo {pack.title} shuru karte hain! {first_item.prompt}",
            "ui_action": "study_card",
        }

    @staticmethod
    async def _game_master_node(state: StudyAgentState) -> Dict[str, Any]:
        ev = state.get("game_event") or ""
        low = (state.get("user_message") or "").lower()
        if ev == "shi_chal" or "shi chal" in low or "win" in low:
            return {
                "pending_tool": "award_stars",
                "tool_payload": {"stars": 3},
                "ui_action": "celebrate",
                "response_text": "Waah! Kya zabardast chal chali! +3 Stars! Chalo agla move dekhte hain!",
            }
        if ev == "easy_loss" or "haar" in low or "lost" in low:
            return {
                "ui_action": "encourage",
                "response_text": "Koi baat nahi champ! Har champion seekh kar hi jeetta hai. Chalo ek aur try karte hain!",
            }
        return {
            "pending_tool": "open_game",
            "tool_payload": {"mode": "interactive"},
            "ui_action": "game_card",
            "response_text": "Game bahut interesting ho raha hai! Apna next move bolo ya click karo!",
        }

    @staticmethod
    async def _story_narrator_node(state: StudyAgentState) -> Dict[str, Any]:
        return {
            "pending_tool": "show_story_card",
            "tool_payload": {"mode": "karaoke_story"},
            "ui_action": "story_card",
            "response_text": "Chalo ek pyari si kahani sunte hain! Ek baar ek sher aur ek chhota chuha the...",
        }

    @staticmethod
    async def _drawing_coach_node(state: StudyAgentState) -> Dict[str, Any]:
        return {
            "pending_tool": "open_drawing_canvas",
            "tool_payload": {"brush": "rainbow"},
            "ui_action": "open_drawing_canvas",
            "response_text": "Drawing canvas khul gaya hai! Chalo ek sundar sa Suraj ya Ghar banate hain!",
        }

    @staticmethod
    async def _mystery_box_node(state: StudyAgentState) -> Dict[str, Any]:
        return {
            "pending_tool": "open_mystery_box",
            "tool_payload": {"stars": 5},
            "ui_action": "mystery_box",
            "response_text": "Tap karke apna Mystery Box kholo — dekhte hain aaj kya surprise milta hai!",
        }

    async def _study_step_node(self, state: StudyAgentState) -> Dict[str, Any]:
        topic_id = state.get("active_topic")
        pack = self.registry.get(topic_id or "")
        if not pack or not pack.items:
            return {"evaluation_result": "none"}

        group_idx = state.get("current_group_index", 0)
        item_in_group = state.get("item_index_in_group", 0)
        target_size = state.get("target_group_size") or pack.default_group_size
        retry_count = state.get("retry_count", 0)
        consec_ok = state.get("consecutive_correct", 0)
        consec_wrong = state.get("consecutive_wrong", 0)

        current_item = pack.items[(group_idx * target_size + item_in_group) % len(pack.items)]
        msg_low = (state.get("user_message") or "").lower().strip()
        if msg_low in ("yes", "yeah", "yep", "haan", "han", "ok", "okay", "ready", "ji", "sure"):
            return {
                "evaluation_result": "ready_nudge",
                "retry_count": retry_count,
                "consecutive_correct": consec_ok,
                "consecutive_wrong": consec_wrong,
                "awaiting_topic_choice": False,
                "ui_action": "study_card",
                "response_text": f"Shabash, ready ho? Chalo try karo: {current_item.prompt}",
            }
        is_correct, _ = ActivityHandlerRegistry.evaluate(current_item.activity_type, msg_low, current_item.expected_keywords)

        if is_correct:
            consec_ok += 1
            next_in_group = item_in_group + 1
            if consec_ok >= 3 and target_size < pack.max_group_size:
                target_size = min(pack.max_group_size, target_size + 2)
            if next_in_group >= target_size:
                return {
                    "evaluation_result": "group_complete",
                    "item_index_in_group": next_in_group,
                    "target_group_size": target_size,
                    "retry_count": 0,
                    "consecutive_correct": consec_ok,
                    "consecutive_wrong": 0,
                    "awaiting_topic_choice": True,
                    "pending_tool": "award_stars",
                    "tool_payload": {"stars": 5},
                    "ui_action": "celebrate",
                    "response_text": f"Shabash! Tumne {next_in_group} items poore kar liye! Ab aage padhein ya naya topic?",
                }
            next_item = pack.items[(group_idx * target_size + next_in_group) % len(pack.items)]
            return {
                "evaluation_result": "correct",
                "item_index_in_group": next_in_group,
                "target_group_size": target_size,
                "retry_count": 0,
                "consecutive_correct": consec_ok,
                "consecutive_wrong": 0,
                "awaiting_topic_choice": False,
                "pending_tool": "award_stars",
                "tool_payload": {"stars": 2},
                "ui_action": "celebrate",
                "response_text": f"Shabash! Sahi jawab! {next_item.prompt}",
            }

        consec_wrong += 1
        retry_count += 1
        if consec_wrong >= 2 and target_size > pack.min_group_size:
            target_size = max(pack.min_group_size, item_in_group + 1)
        if retry_count < 2:
            return {
                "evaluation_result": "wrong_retry",
                "retry_count": retry_count,
                "target_group_size": target_size,
                "consecutive_correct": 0,
                "consecutive_wrong": consec_wrong,
                "ui_action": "hint",
                "response_text": f"Koi baat nahi! Ek hint: {current_item.hint} Phir se try karo!",
            }
        next_in_group = item_in_group + 1
        next_item = pack.items[(group_idx * target_size + next_in_group) % len(pack.items)]
        return {
            "evaluation_result": "wrong_advance",
            "item_index_in_group": next_in_group,
            "target_group_size": target_size,
            "retry_count": 0,
            "consecutive_correct": 0,
            "consecutive_wrong": consec_wrong,
            "ui_action": None,
            "response_text": f"Iska jawab hai: {current_item.explanation} Chalo agla dekhte hain: {next_item.prompt}",
        }

    async def _mcp_tool_executor_node(self, state: StudyAgentState) -> Dict[str, Any]:
        tool_name = state.get("pending_tool")
        if tool_name:
            payload = state.get("tool_payload") or {}
            await self.tool_fn(tool_name, payload)
            return {"pending_tool": None, "mcp_action": {"tool": tool_name, "payload": payload}}
        return {"pending_tool": None, "mcp_action": None}

    async def _teacher_persona_llm_node(self, state: StudyAgentState) -> Dict[str, Any]:
        if state.get("response_text"):
            return {}
        allowed = await self.rate_limit_fn(state.get("user_id") or "anon")
        if not allowed:
            return await self._rate_limit_nudge_node(state)
        channel = state.get("channel", "text")
        language = state.get("language") or "hinglish"
        rag_ctx = state.get("rag_context", "")
        msg = state.get("user_message", "")
        prompt_msg = f"[{state.get('roleplay_mode') or 'simple_chat'}] {msg}" if state.get("intent") == "casual_roleplay" else msg

        sig = inspect.signature(self.llm_fn)
        if len(sig.parameters) >= 4:
            reply = await self.llm_fn(prompt_msg, rag_ctx, channel, language)  # type: ignore[call-arg]
        else:
            reply = await self.llm_fn(prompt_msg, rag_ctx, channel)

        out: Dict[str, Any] = {"response_text": reply}
        if state.get("intent") == "casual_roleplay":
            out["ui_action"] = state.get("roleplay_mode") or "simple_chat"
        return out

    async def _grounding_guard_node(self, state: StudyAgentState) -> Dict[str, Any]:
        reply = state.get("response_text") or ""
        rag_ctx = state.get("rag_context") or ""
        language = state.get("language") or "hinglish"
        report = verify_grounding(reply=reply, rag_context=rag_ctx, target_language=language)
        final_reply = await enforce_language_reply(report.sanitized_reply, target_language=language)
        sheet = extract_dynamic_choice_sheet(
            reply=final_reply,
            language=language,
            turn_id=state.get("turn_id") or "",
            input_mode=state.get("required_input_mode") or "any",
            existing_sheet=state.get("interactive_sheet"),
        )
        chips = build_quick_chips(
            interactive_sheet=sheet,
            active_mode=state.get("active_mode") or "",
            language=language,
        )
        return {
            "response_text": final_reply,
            "grounding_ok": report.ok,
            "grounding_score": report.grounded_score,
            "interactive_sheet": sheet,
            "quick_chips": chips,
        }


async def _default_cache_fn(query: str, topic: Optional[str]) -> Optional[str]:
    return None


async def _default_rag_fn(query: str, topic: Optional[str]) -> str:
    return ""


async def _default_llm_fn(query: str, rag_context: str, channel: str) -> str:
    if rag_context:
        return rag_context
    return "Main aapki madad ke liye tayyar hoon! Bolo kya seekhna chahoge?"


async def _default_tool_fn(tool_name: str, payload: Dict[str, Any]) -> None:
    return None


async def _default_rate_limit_fn(user_id: str) -> bool:
    return True
