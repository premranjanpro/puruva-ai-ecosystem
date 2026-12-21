"""
agent.py - Real-Time Multi-Persona AI Voice Agent (Enterprise Modular Architecture).
Orchestrates Silero VAD, Streaming STT, Groq LPU LLM, Neural TTS, Dynamic Toolchains, and WebRTC Events.
"""

import asyncio
import sys

# Ensure UTF-8 output encoding on Windows consoles to prevent charmap errors with Hindi text
if sys.platform == "win32":
    import io
    if hasattr(sys.stdout, "buffer"):
        try:
            sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8', errors='replace')
        except Exception:
            pass
    if hasattr(sys.stderr, "buffer"):
        try:
            sys.stderr = io.TextIOWrapper(sys.stderr.buffer, encoding='utf-8', errors='replace')
        except Exception:
            pass

# Ensure event loop exists on Python 3.12+ in spawned worker processes
try:
    asyncio.get_event_loop()
except RuntimeError:
    asyncio.set_event_loop(asyncio.new_event_loop())

import json
import logging
import os
import random
import time
import aiohttp
from dotenv import load_dotenv

from livekit.agents import (
    AutoSubscribe,
    JobContext,
    JobProcess,
    WorkerOptions,
    cli,
    llm,
)

from personas.registry import get_persona, get_tts_voice, DEFAULT_PERSONA_ID
from pipeline import (
    CallingPipelineConfig,
    SileroVADProvider,
    AudioRecorder,
    VoicePipelineBuilder,
)
from toolchain import ToolRegistry
from orchestrator import LlmOrchestrator, MemoryManager, StructuredExtractor
from orchestrator.session_context import create_session, close_session, get_session
from orchestrator.latency_tracker import LatencyTracker
from personas.persona_compiler import PersonaCompiler
from events import CallEventSession, CaptionBroadcaster, EventDispatcher

from logger import get_agent_logger, get_call_logger

# ── Puruva Skill Layer ────────────────────────────────────────────────────────
# Lazy-imported to avoid slowing down non-kids call startup
try:
    from skills.registry import SkillRouter
    from agent.context_manager import ContextManager, PuruvaContext
    _SKILL_LAYER_AVAILABLE = True
except ImportError:
    _SKILL_LAYER_AVAILABLE = False
    SkillRouter = None
    ContextManager = None
    PuruvaContext = None
# ─────────────────────────────────────────────────────────────────────────────

logger = get_agent_logger()

HELLO_API_URL = os.getenv("HELLO_API_URL", "http://localhost:5063")
RECORDINGS_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "recordings")
os.makedirs(RECORDINGS_DIR, exist_ok=True)


def prewarm(proc: JobProcess):
    """Preload Silero VAD model into memory for zero cold-start delay."""
    logger.info("Prewarming Silero VAD model with tuned voice thresholds...")
    proc.userdata["vad"] = SileroVADProvider.create()
    logger.info("Silero VAD model prewarmed successfully.")


def extract_metadata(room_metadata: str, participant_metadata: str = None) -> dict:
    """Parse JSON metadata from Room or Participant."""
    meta = {}
    for raw in [participant_metadata, room_metadata]:
        if raw and raw.strip():
            try:
                parsed = json.loads(raw)
                if isinstance(parsed, dict):
                    meta.update(parsed)
            except Exception as e:
                logger.warning(f"Failed to parse metadata: {e}")
    return meta


async def fetch_persona_config(persona_id: str) -> dict:
    """Fetch live persona prompt, custom questions and settings from hello_api."""
    if not persona_id:
        return {}
    clean_id = persona_id if persona_id.startswith("persona_role_") else f"persona_role_{persona_id}"
    url = f"{HELLO_API_URL}/api/ai/personas/{clean_id}/config"
    try:
        async with aiohttp.ClientSession() as session:
            async with session.get(url, timeout=aiohttp.ClientTimeout(total=2.0)) as resp:
                if resp.status == 200:
                    return await resp.json()
    except Exception as e:
        logger.debug(f"Could not fetch dynamic persona config for {persona_id}: {e}")
    return {}


async def fetch_user_memory(user_id: str, persona_id: str) -> dict:
    """Fetch previous conversation memory & context from hello_api."""
    if not user_id or not persona_id:
        return {"hasHistory": False, "memorySummary": "", "recentTurns": []}

    url = f"{HELLO_API_URL}/api/ai/memory?userId={user_id}&personaId={persona_id}"
    try:
        async with aiohttp.ClientSession() as session:
            async with session.get(url, timeout=aiohttp.ClientTimeout(total=3.0)) as resp:
                if resp.status == 200:
                    data = await resp.json()
                    logger.info(f"[hello_api] Memory loaded: hasHistory={data.get('hasHistory')}")
                    return data
    except Exception as e:
        logger.warning(f"[hello_api] Could not fetch memory: {e}")

    return {"hasHistory": False, "memorySummary": "", "recentTurns": []}


def build_dynamic_kids_greeting(
    char_id: str,
    language: str,
    child_name: str,
    memory_data: dict,
) -> tuple[str, str]:
    """Generates natural, diverse opening greetings for kids calls.
    - If first time ever call: delivers full character introduction.
    - If repeat call (same day / previous calls exist): randomly rotates between
      Time of Day greeting, warm casual welcome, direct fun question/riddle,
      asking child's interest, or quick friendly hello. Never sounds repetitive!
    """
    import random
    from datetime import datetime, timezone, timedelta

    c_name = child_name.strip() if child_name else "superstar"
    total_prev_calls = memory_data.get("totalCalls", 0) if isinstance(memory_data, dict) else 0
    has_history = memory_data.get("hasHistory", False) if isinstance(memory_data, dict) else False

    # Indian Standard Time (IST UTC+5:30)
    ist = timezone(timedelta(hours=5, minutes=30))
    now_ist = datetime.now(ist)
    hour = now_ist.hour
    if 5 <= hour < 12:
        time_greeting = "Good morning"
        time_phrase = "aaj subah"
    elif 12 <= hour < 17:
        time_greeting = "Good afternoon"
        time_phrase = "aaj dopahar"
    elif 17 <= hour < 22:
        time_greeting = "Good evening"
        time_phrase = "aaj shaam"
    else:
        time_greeting = "Hello"
        time_phrase = "aaj"

    # 1. Name resolution (never force repetitive "superstar" or "champ")
    has_real_name = bool(child_name and child_name.strip() and child_name.strip().lower() not in {"superstar", "champ", "guest", "user", "kid", "child"})
    name_call = child_name.strip() if has_real_name else ""
    lang = (language or "hinglish").strip().lower()

    if lang in ("english", "en", "en-in", "en-us"):
        if total_prev_calls == 0 and not has_history:
            en_first = [
                f"Hello {name_call}! I am Puruva! Would you like to listen to a story or play a quiz?" if name_call else "Hello! I am Puruva! Would you like to listen to a story or play a quiz?",
                f"{time_greeting} {name_call}! Ready to learn something fun today?" if name_call else f"{time_greeting}! Ready to learn something fun today?",
            ]
            return random.choice(en_first), f"kids_first_welcome_en_{char_id}"
        en_opts = [
            (f"Hi {name_call}! Shall we play a quiz or listen to a story?" if name_call else "Hi! Shall we play a quiz or listen to a story?", "quick_choice_en"),
            (f"{time_greeting} {name_call}! What shall we play today?" if name_call else f"{time_greeting}! What shall we play today?", "time_short_en"),
        ]
        chosen_text, chosen_style = random.choice(en_opts)
        return chosen_text, f"kids_{chosen_style}_{char_id}"

    if lang in ("hindi", "hi", "hi-in"):
        if total_prev_calls == 0 and not has_history:
            hi_first = [
                f"नमस्ते {name_call}! मैं पुरुवा हूँ! कहानी सुनें या क्विज़ खेलें?" if name_call else "नमस्ते! मैं पुरुवा हूँ! कहानी सुनें या क्विज़ खेलें?",
            ]
            return random.choice(hi_first), f"kids_first_welcome_hi_{char_id}"
        hi_opts = [
            (f"नमस्ते {name_call}! आज कहानी सुनें या क्विज़ खेलें?" if name_call else "नमस्ते! आज कहानी सुनें या क्विज़ खेलें?", "quick_choice_hi"),
            (f"अरे {name_call}, स्वागत है! आज क्या मस्ती करें?" if name_call else "स्वागत है! आज क्या मस्ती करें?", "warm_short_hi"),
        ]
        chosen_text, chosen_style = random.choice(hi_opts)
        return chosen_text, f"kids_{chosen_style}_{char_id}"

    if total_prev_calls == 0 and not has_history:
        first_opts = (
            [
                f"Hello {name_call}! Main Puruva hoon! Bolo aaj kya karein?",
                f"Hi {name_call}! Main aapki dost Puruva! Kahani sunein ya quiz khelein?",
                f"{time_greeting} {name_call}! Ready ho kuch naya seekhne ke liye?",
            ]
            if name_call
            else [
                "Hello! Main Puruva hoon! Bolo aaj kya karein?",
                "Hi! Main aapki dost Puruva! Kahani sunein ya khel khelein?",
                f"{time_greeting}! Ready ho masti aur learning ke liye?",
            ]
        )
        return random.choice(first_opts), f"kids_first_welcome_{char_id}"

    if name_call:
        options = [
            (f"Hello {name_call}!", "ultra_short_hello"),
            (f"Hi {name_call}! Aaj kya khelein?", "short_ask"),
            (f"{time_greeting} {name_call}! Ready ho?", "time_short"),
            (f"Hey {name_call}! Kahani sunein ya quiz khelein?", "quick_choice"),
            (f"Namaste {name_call}! Bolo, aaj kya masti karein?", "warm_short"),
            (f"Arey {name_call}, wapas aa gaye! Bolo kya karna hai?", "casual_return"),
        ]
    else:
        options = [
            ("Hello!", "ultra_short_hello"),
            (f"{time_greeting}! Aaj kya khelein?", "time_short"),
            ("Hi! Kahani sunein ya quiz khelein?", "quick_choice"),
            ("Namaste! Bolo, aaj kya masti karein?", "warm_short"),
        ]

    chosen_text, chosen_style = random.choice(options)
    return chosen_text, f"kids_{chosen_style}_{char_id}"


async def save_structured_data(call_id: str, user_id: str, persona_id: str, structured_obj: dict):
    """Sends structured JSON output to hello_api for storage in PostgreSQL."""
    if not call_id or not structured_obj:
        return
    url = f"{HELLO_API_URL}/api/ai/calls/{call_id}/structured-data"

    if "dataType" in structured_obj and "structuredJson" in structured_obj:
        data_type = structured_obj["dataType"]
        safe_json = structured_obj["structuredJson"]
        summary = structured_obj.get("summary", "")
    else:
        data_type = structured_obj.get("type", "general")
        summary = (
            structured_obj.get("screening_notes")
            or structured_obj.get("summary")
            or structured_obj.get("passenger_notes")
            or structured_obj.get("takeaways")
            or ""
        )
        safe_json = json.dumps(structured_obj)

    payload = {
        "callSessionId": call_id,
        "userId": user_id,
        "personaId": persona_id,
        "dataType": data_type,
        "structuredJson": safe_json,
        "summary": summary,
    }
    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=4.0)) as resp:
                if resp.status == 200:
                    logger.info(f"[hello_api] Structured data saved for call {call_id} ({data_type})")
    except Exception as e:
        logger.error(f"[hello_api] Failed to save structured data: {e}")


async def save_user_memory(
    call_id: str,
    user_id: str,
    persona_id: str,
    turns: list,
    orchestrator: LlmOrchestrator,
    opening_style: str = "default",
    tools_ctx=None,
    caller_name: str = ""
):
    """Saves final conversation summary, closing intent topic, remembered caller/child name, and structured payloads to hello_api."""
    if not user_id:
        return

    # Extract name from conversation turns if not provided or if placeholder
    if not caller_name or caller_name.lower() in ["contact", "user", "admin", "null", "none", "unknown"]:
        try:
            extracted = await orchestrator.extract_caller_name(turns)
            if extracted:
                caller_name = extracted
                logger.info(f"✨ [Memory] Spoken caller name '{caller_name}' extracted from conversation turns.")
        except Exception as e:
            logger.warning(f"Failed to extract caller name from turns: {e}")

    summary = await orchestrator.extract_compact_memory(turns)
    last_topic, last_user_statement = await orchestrator.extract_closing_intent_and_topic(turns)
    url = f"{HELLO_API_URL}/api/ai/memory/save"
    payload = {
        "callId": call_id,
        "userId": user_id,
        "personaId": persona_id,
        "userName": caller_name,
        "childName": caller_name,
        "turns": turns,
        "memorySummary": summary,
        "lastTopic": last_topic,
        "lastUserStatement": last_user_statement,
        "lastOpeningStyle": opening_style,
    }
    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=4.0)) as resp:
                if resp.status == 200:
                    logger.info(f"[hello_api] Conversation memory (Name: '{caller_name}', Topic: '{last_topic}') updated.")
    except Exception as e:
        logger.error(f"[hello_api] Failed to save conversation memory: {e}")

    # Automatically extract & persist any family members mentioned during the call
    try:
        from orchestrator.family_memory_manager import FamilyMemoryManager
        fam_mgr = FamilyMemoryManager(api_base_url=HELLO_API_URL)
        saved_fams = await fam_mgr.extract_and_save_family_members(turns, user_id)
        if saved_fams:
            logger.info(f"👨‍👩‍👧 [Memory] Extracted and persisted {len(saved_fams)} family members for user {user_id}")
    except Exception as e:
        logger.warning(f"[Memory] Failed to extract family members: {e}")

    # Structured data extraction (from in-memory session or LLM extraction)
    structured_payload = None
    if tools_ctx and hasattr(tools_ctx, "get_final_structured_payload"):
        structured_payload = tools_ctx.get_final_structured_payload(persona_id)

    if not structured_payload:
        extractor = StructuredExtractor(api_key=orchestrator.api_key)
        structured_payload = await extractor.extract_call_summary(turns, persona_role=persona_id)

    if structured_payload:
        await save_structured_data(call_id, user_id, persona_id, structured_payload)

    # Automatic Post-Call Accuracy Rating & Self-Training Feedback Loop
    try:
        from orchestrator.session_evaluator import SessionEvaluator
        tool_hist = (getattr(tools_ctx, "session_data", None) or {}).get("tool_history", [])
        await SessionEvaluator.evaluate_and_save(
            api_base_url=HELLO_API_URL,
            call_id=call_id,
            user_id=user_id,
            messages=turns,
            tool_history=tool_hist,
        )
    except Exception as _eval_err:
        logger.debug(f"[SessionEvaluator] Skipped: {_eval_err}")


async def save_task_call_evaluation(
    response_id: str,
    task_id: str,
    persona_id: str,
    task_code: str,
    task_title: str,
    phone_number: str,
    user_name: str,
    turns: list,
    duration_seconds: int,
    orchestrator: LlmOrchestrator,
    task_info: dict = None
):
    """Evaluates the conversation against task criteria, scores 0-100%, and logs to hello_api."""
    if not task_info:
        task_info = {}

    extractor = StructuredExtractor(api_key=orchestrator.api_key)
    eval_result = await extractor.evaluate_persona_task_match(turns, persona_id, task_info)

    # Format dialogue turns for storage
    formatted_dialogue = [
        {"role": "ai" if t.get("role") in ["assistant", "ai"] else "user", "message": t.get("content", ""), "timestamp": t.get("timestamp", "")}
        for t in turns
    ]

    structured_telemetry = eval_result.get("structured_payload", {})
    if "salary_evaluation" in eval_result:
        structured_telemetry["salary_evaluation"] = eval_result["salary_evaluation"]
    if "experience_evaluation" in eval_result:
        structured_telemetry["experience_evaluation"] = eval_result["experience_evaluation"]
    if "options_matched" in eval_result:
        structured_telemetry["options_matched"] = eval_result["options_matched"]

    payload = {
        "responseId": response_id if response_id else None,
        "taskId": task_id if task_id else None,
        "personaId": persona_id,
        "taskCode": task_code,
        "taskTitle": task_title,
        "phoneNumber": phone_number,
        "userName": user_name,
        "matchScore": eval_result.get("match_score", 75),
        "qualificationStatus": eval_result.get("qualification_status", "Potential Match"),
        "summary": eval_result.get("summary", ""),
        "answers": eval_result.get("answers", []),
        "dialogue": formatted_dialogue,
        "structuredJson": structured_telemetry,
        "durationSeconds": duration_seconds
    }

    url = f"{HELLO_API_URL}/api/admin/persona/task/user"
    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=5.0)) as resp:
                if resp.status == 200:
                    logger.info(f"[hello_api] Task call response & match score ({payload['matchScore']}%) saved successfully.")
    except Exception as e:
        logger.error(f"[hello_api] Failed to save task call response: {e}")


async def report_call_end(
    call_id: str,
    duration_seconds: int,
    recording_file: str,
    orchestrator: LlmOrchestrator,
    latency_telemetry: dict = None,
):
    """Notifies hello_api that the call has ended with duration, recording, and optional latency telemetry."""
    if not call_id:
        return
    url = f"{HELLO_API_URL}/api/ai/calls/{call_id}/end"
    base_telemetry = {
        "stt_engine": "whisper-large-v3-turbo",
        "tts_engine": "neural-cached",
        "sample_rate": 24000,
    }
    if latency_telemetry:
        base_telemetry.update(latency_telemetry)
    payload = {
        "durationSeconds": duration_seconds,
        "recordingFile": recording_file,
        "llmProvider": orchestrator.active_provider,
        "llmModel": orchestrator.active_model,
        "latencyTelemetry": json.dumps(base_telemetry),
    }
    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=4.0)) as resp:
                if resp.status == 200:
                    logger.info(f"[hello_api] Call {call_id} duration logged successfully.")
    except Exception as e:
        logger.error(f"[hello_api] Failed to report call end: {e}")



# ── Godot Event Listener ──────────────────────────────────────────────────────
# Started as a background task for kids sessions only.
# Listens for POST /api/godot-event on a per-call ephemeral port.
# Flutter discovers the port via the initial character_info broadcast packet.

import aiohttp.web as _aiohttp_web

async def _run_godot_event_listener(
    call_id: str,
    agent,
    skill_router,
    puruva_ctx,
    ctx_manager,
    tools_ctx,
):
    """
    Lightweight per-session HTTP server: receives Godot events from Flutter,
    routes to the active skill, and applies the SkillResponse back via agent.say()
    and Flutter data channel.

    Lifecycle: starts when kids call begins, shuts down when call ends.
    Binds to 127.0.0.1 on a random available port (never exposed to internet).
    Port is broadcast to Flutter via room.local_participant.publish_data().
    """
    import socket

    # Find a free port
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        port = s.getsockname()[1]

    app = _aiohttp_web.Application()

    async def handle_godot_event(request: _aiohttp_web.Request):
        try:
            event = await request.json()
        except Exception:
            return _aiohttp_web.json_response({"error": "invalid json"}, status=400)

        try:
            # Handle Godot execution acknowledgement first so we never fake success
            if event.get("event") == "action_ack":
                cid = event.get("correlation_id", "")
                status = event.get("status", "")
                reason = event.get("reason", "")
                logger.info(f"[GodotActionAck] cid={cid} action={event.get('action')} status={status} reason={reason}")
                if status != "ok":
                    return _aiohttp_web.json_response({"status": "ack_error", "correlation_id": cid, "reason": reason})
                return _aiohttp_web.json_response({"status": "ack_ok", "correlation_id": cid})

            # 1. Update PuruvaContext from the incoming Godot event
            ctx_manager.update_from_godot_event(event, puruva_ctx)

            # 2. Build a context dict for the skill
            context = {
                "active_skill":           puruva_ctx.active_skill,
                "current_world":          puruva_ctx.current_world,
                "current_scene":          puruva_ctx.current_scene,
                "current_object":         puruva_ctx.current_object,
                "current_puzzle":         puruva_ctx.current_puzzle,
                "inventory":              puruva_ctx.inventory,
                "completed_objectives":   puruva_ctx.completed_objectives,
                "hint_level":             puruva_ctx.hint_level,
                "is_godot_active":        puruva_ctx.is_godot_active,
                "curriculum_tier":        puruva_ctx.curriculum_tier,
                "child_name":             puruva_ctx.child_name,
                "child_age":              puruva_ctx.child_age,
                "streak_count":           puruva_ctx.streak_count,
                "adventure_progress":     puruva_ctx.adventure_progress,
            }

            # 3. Route to active skill and call handle_godot_event()
            active_skill_id = puruva_ctx.active_skill or "jungle"
            skill = skill_router.get_skill(active_skill_id) or skill_router.route("jungle", context)
            response = await skill.handle_godot_event(event, context, tools_ctx)

            if response:
                await _apply_skill_response(response, agent, tools_ctx, puruva_ctx)
                return _aiohttp_web.json_response({
                    "speech": response.speech,
                    "emotion": response.emotion,
                    "action": response.action,
                    "reward": response.reward,
                })

            return _aiohttp_web.json_response({"status": "no_response"})

        except Exception as e:
            logger.warning(f"[GodotEventListener] Error handling event: {e}")
            return _aiohttp_web.json_response({"error": str(e)}, status=500)

    async def handle_intent(request: _aiohttp_web.Request):
        """
        POST /api/intent — child voice utterance detected by Flutter STT,
        routes through SkillRouter outside of the LiveKit pipeline.
        Used for adventure-mode input when Godot world is fullscreen.
        """
        try:
            body = await request.json()
            text = body.get("text", "")
            intent = body.get("intent", "")
        except Exception:
            return _aiohttp_web.json_response({"error": "invalid json"}, status=400)

        if not text and not intent:
            return _aiohttp_web.json_response({"error": "text or intent required"}, status=400)

        try:
            context = {
                "active_skill":     puruva_ctx.active_skill,
                "current_world":    puruva_ctx.current_world,
                "current_puzzle":   puruva_ctx.current_puzzle,
                "inventory":        puruva_ctx.inventory,
                "hint_level":       puruva_ctx.hint_level,
                "is_godot_active":  puruva_ctx.is_godot_active,
                "curriculum_tier":  puruva_ctx.curriculum_tier,
                "child_name":       puruva_ctx.child_name,
                "streak_count":     puruva_ctx.streak_count,
            }

            # Use IntentClassifier if available
            if not intent:
                try:
                    from agent.intent_classifier import IntentClassifier
                    classifier = IntentClassifier()
                    intent = classifier.classify(text, context).intent
                except Exception:
                    intent = puruva_ctx.active_skill or "education"

            skill = skill_router.route(intent, context)

            # Transition active skill if needed
            if skill.definition.id != puruva_ctx.active_skill:
                ctx_manager.set_active_skill(puruva_ctx, skill.definition.id)
                response = await skill.start(context, tools_ctx)
            else:
                response = await skill.handle_input(text, context, tools_ctx)

            ctx_manager.add_exchange(puruva_ctx, "user", text)
            if response:
                ctx_manager.add_exchange(puruva_ctx, "puruva", response.speech)
                await _apply_skill_response(response, agent, tools_ctx, puruva_ctx)
                return _aiohttp_web.json_response({
                    "speech": response.speech,
                    "emotion": response.emotion,
                    "action": response.action,
                })

            # Unified LangGraph StudyGraph for adaptive study turns (Alphabets, Varnamala, Maths, Tables)
            from orchestrator.study_adapters import (
                RedisRateLimiter,
                RedisStudySessionStore,
                fetch_voice_settings,
                live_cache_fn,
                live_llm_fn,
                live_rag_fn,
                live_tool_fn,
            )
            from orchestrator.study_graph import StudyGraph
            if not hasattr(handle_intent, "_study_graph"):
                _rl = RedisRateLimiter()
                handle_intent._study_graph = StudyGraph(  # type: ignore[attr-defined]
                    cache_fn=live_cache_fn,
                    rag_fn=live_rag_fn,
                    llm_fn=live_llm_fn,
                    tool_fn=live_tool_fn,
                    rate_limit_fn=_rl.allow,
                )
                handle_intent._study_store = RedisStudySessionStore()  # type: ignore[attr-defined]
            _sg: StudyGraph = handle_intent._study_graph  # type: ignore[attr-defined]
            _store: RedisStudySessionStore = handle_intent._study_store  # type: ignore[attr-defined]
            _uid = str(getattr(puruva_ctx, "user_id", "") or "voice_user")
            _session_key = f"{_uid}:persona_role_kids_learning"
            _existing = await _store.load(_session_key)
            _has_active = bool(_existing and (_existing.get("active_topic") or _existing.get("active_mode") in ("study_pack", "game")))
            if _has_active or _sg.registry.resolve_topic(text):
                _live_cfg = await fetch_voice_settings()
                _lang_now = str(getattr(tools_ctx, "current_language", None) or getattr(tools_ctx, "language", "hinglish") or "hinglish")
                _study_out = await _sg.ainvoke({
                    **(_existing or {}),
                    "session_id": _session_key,
                    "user_id": _uid,
                    "channel": "voice",
                    "language": _lang_now,
                    "user_message": text,
                    "cache_enabled": _live_cfg.get("llmCacheEnabled", True),
                })
                if _study_out.get("exit_study"):
                    await _store.clear(_session_key)
                    _saved = {}
                else:
                    _saved = await _store.save(_session_key, _study_out)
                if _study_out.get("interactive_sheet") and tools_ctx:
                    try:
                        await tools_ctx.publish_data(_study_out["interactive_sheet"])
                    except Exception:
                        pass
                if _study_out.get("mcp_action") and tools_ctx:
                    try:
                        await tools_ctx.publish_data(_study_out["mcp_action"])
                    except Exception:
                        pass
                return _aiohttp_web.json_response({
                    "status": "ok",
                    "speech": _study_out.get("response_text", ""),
                    "ui_action": _study_out.get("ui_action"),
                    "mcp_action": _study_out.get("mcp_action"),
                    "interactive_sheet": _study_out.get("interactive_sheet"),
                    "study_state": _saved,
                })

            # Fallback to unified LangGraph + MCP workflow so voice and text stay consistent
            from workflows.companion_workflow import run_companion_workflow
            wf_res = await run_companion_workflow(
                message=text,
                persona_id="persona_role_kids_learning",
                user_id=str(getattr(puruva_ctx, "user_id", "") or ""),
                app_type="puruva_kids",
            )
            if wf_res.get("mcp_action") and tools_ctx:
                try:
                    await tools_ctx.publish_data(wf_res["mcp_action"])
                except Exception:
                    pass
            return _aiohttp_web.json_response({
                "status": "ok",
                "speech": wf_res.get("reply", ""),
                "mcp_action": wf_res.get("mcp_action"),
                "correlation_id": wf_res.get("correlation_id", ""),
            })

        except Exception as e:
            logger.warning(f"[GodotEventListener] Intent error: {e}")
            return _aiohttp_web.json_response({"error": str(e)}, status=500)

    async def handle_health(request: _aiohttp_web.Request):
        return _aiohttp_web.json_response({
            "status": "ok",
            "call_id": call_id,
            "active_skill": puruva_ctx.active_skill,
            "current_world": puruva_ctx.current_world,
        })

    app.router.add_post("/api/godot-event", handle_godot_event)
    app.router.add_post("/api/intent", handle_intent)
    app.router.add_get("/health", handle_health)

    runner = _aiohttp_web.AppRunner(app)
    await runner.setup()
    site = _aiohttp_web.TCPSite(runner, "127.0.0.1", port)

    try:
        await site.start()
        logger.info(f"[GodotEventListener] Listening on port {port} for call {call_id}")

        # Broadcast the port to Flutter via room data channel
        # Flutter reads this from the room data event and configures its HTTP client
        try:
            if agent and hasattr(agent, "_room") and agent._room:
                port_pkt = json.dumps({
                    "type": "godot_event_port",
                    "call_id": call_id,
                    "port": port,
                }).encode("utf-8")
                asyncio.create_task(
                    agent._room.local_participant.publish_data(port_pkt, reliable=True)
                )
        except Exception as e:
            logger.debug(f"[GodotEventListener] Could not broadcast port: {e}")

        # Keep server running until the call ends (outer task gets cancelled)
        while True:
            await asyncio.sleep(60)

    except asyncio.CancelledError:
        logger.info(f"[GodotEventListener] Shutting down for call {call_id}")
    finally:
        await runner.cleanup()


async def _apply_skill_response(response, agent, tools_ctx, puruva_ctx):
    """
    Applies a SkillResponse:
    1. Speaks the speech text via agent.say()
    2. Sends the action dict to Flutter via room data channel (Godot bridge)
    3. Awards stars via TTS celebration if reward present
    """
    try:
        if response.speech:
            asyncio.create_task(agent.say(response.speech, allow_interruptions=True))

        if response.action and agent and hasattr(agent, "_room") and agent._room:
            action_pkt = json.dumps({
                "type": "godot_action",
                "action": response.action,
            }).encode("utf-8")
            asyncio.create_task(
                agent._room.local_participant.publish_data(action_pkt, reliable=True)
            )

        if response.reward and tools_ctx:
            stars = response.reward.get("stars", 0)
            reason = response.reward.get("reason", "activity")
            if stars > 0 and hasattr(tools_ctx, "award_stars_and_celebrate"):
                asyncio.create_task(
                    tools_ctx.award_stars_and_celebrate(star_count=stars, reason=reason)
                )
    except Exception as e:
        logger.warning(f"[SkillResponse] Apply failed (non-fatal): {e}")

# ── End Godot Event Listener ──────────────────────────────────────────────────


async def entrypoint(ctx: JobContext):
    """LiveKit worker job entry point for handling incoming AI voice call."""
    logger.info(f"Connecting to LiveKit Room: {ctx.room.name}")
    await ctx.connect(auto_subscribe=AutoSubscribe.AUDIO_ONLY)

    participant = await ctx.wait_for_participant()
    logger.info(f"User joined call: {participant.identity}")

    # Extract user metadata
    meta = extract_metadata(ctx.room.metadata, participant.metadata)
    call_id = meta.get("call_id") or ctx.room.name.replace("ai_call_", "")
    caller_id = meta.get("caller_id") or participant.identity
    clean_caller_id = caller_id.replace("admin_", "") if caller_id else ""
    persona_id = meta.get("persona") or meta.get("persona_id", DEFAULT_PERSONA_ID)
    language = meta.get("language", "hinglish")
    gender = meta.get("gender", "female")

    call_trace = get_call_logger(call_id)
    call_trace.log_session_start(clean_caller_id, persona_id, language, gender)

    task_id = meta.get("taskId")
    task_code = meta.get("taskCode")
    task_title = meta.get("taskTitle")
    target_phone = meta.get("phone", "")
    target_user_name = meta.get("userName", "Contact")
    response_id = meta.get("responseId")

    persona = get_persona(persona_id)
    system_prompt = persona.get_system_prompt(language)
    tts_voice = get_tts_voice(language, gender)
    greeting_text = persona.get_greeting(language)
    used_opening_style = "default"  # Initialize here; updated below when greeting is resolved

    # Start latency tracker for this session
    latency_tracker = LatencyTracker(session_id=call_id)
    latency_tracker.mark("session_start")

    # Initialize LLM Orchestrator
    orchestrator = LlmOrchestrator()

    # If it's a specific Persona Task call, load task requirements & questions
    task_info = {}
    if task_id:
        try:
            async with aiohttp.ClientSession() as session:
                async with session.get(f"{HELLO_API_URL}/api/admin/persona/tasks/{task_id}", timeout=aiohttp.ClientTimeout(total=2.5)) as resp:
                    if resp.status == 200:
                        task_info = await resp.json()
        except Exception as e:
            logger.warning(f"Could not load task details for {task_id}: {e}")

    if task_info:
        task_prompt = task_info.get("system_prompt") or ""
        raw_questions = task_info.get("questions") or []
        parsed_q = json.loads(raw_questions) if isinstance(raw_questions, str) else raw_questions
        task_info["questions"] = parsed_q
        q_items = []
        for idx, q in enumerate(parsed_q):
            if not q.get("question"):
                continue
            q_type = q.get("type", "text").upper()
            w = q.get("weight", 25)
            q_str = f"- Q{idx+1} [{q_type}]: {q.get('question')} (Weight: {w}%"
            opts = q.get("options")
            if opts:
                q_str += f", Options: {json.dumps(opts)}"
            if q.get("min") is not None:
                q_str += f", Range: {q.get('min')}-{q.get('max')} {q.get('unit', '')}"
            q_str += ")"
            q_items.append(q_str)
        q_lines = "\n".join(q_items)

        attributes = task_info.get("attributes") or []
        if isinstance(attributes, str):
            try:
                attributes = json.loads(attributes)
            except:
                attributes = []

        # Fallback to legacy fields if attributes array is empty
        if not attributes:
            sal = task_info.get("salary_range")
            if sal and (sal.get("min") or sal.get("max")):
                attributes.append({"name": "Budget / Compensation", "type": "range", **sal})
            exp = task_info.get("experience_range")
            if exp and (exp.get("min") or exp.get("max")):
                attributes.append({"name": "Experience / Volume", "type": "range", **exp})
            for opt in (task_info.get("criteria_options") or []):
                attributes.append({"name": opt.get("category", "Option"), "type": "options", "options": opt.get("options", []), "preferred": opt.get("preferred", "")})

        attr_lines = []
        for a in attributes:
            a_name = a.get("name") or a.get("id") or "Attribute"
            a_type = a.get("type", "range")
            if a_type == "range" or ("min" in a and "max" in a):
                attr_lines.append(f"- {a_name}: {a.get('min', 0)} to {a.get('max', 0)} {a.get('unit', '')}")
            elif a_type in ("options", "choice"):
                opts = a.get("options", [])
                pref = f" (Preferred: {a.get('preferred')})" if a.get("preferred") else ""
                attr_lines.append(f"- {a_name}: {json.dumps(opts)}{pref}")
            elif a_type == "number":
                attr_lines.append(f"- {a_name}: Min {a.get('min', 0)} {a.get('unit', '')}")
            elif a_type == "boolean":
                attr_lines.append(f"- {a_name}: Yes/No verification")
            else:
                attr_lines.append(f"- {a_name}: {a.get('value', 'As specified')}")
        attr_str = "\n".join(attr_lines) if attr_lines else "None specified"

        system_prompt += (
            f"\n\nOUTBOUND CALL SUB-TASK: '{task_info.get('title')}'\n"
            f"Guidance: {task_prompt}\n"
            f"TARGET CRITERIA & CUSTOM ATTRIBUTES TO ASSESS:\n{attr_str}\n"
            f"EVALUATION QUESTIONS TO SYSTEMATICALLY ASK & ASSESS:\n{q_lines}\n"
            "INSTRUCTION: Ask questions naturally and conversationally. Verify all target criteria/attributes against what the user states, and capture their exact details."
        )

    # Dynamic TTS Engine & Pitch/Rate
    tts_provider = meta.get("tts_provider") or os.getenv("DEFAULT_TTS_PROVIDER", "edge")
    active_pitch = meta.get("pitch") or getattr(persona, "pitch", "+0Hz")
    active_rate = meta.get("rate") or getattr(persona, "rate", "+18%")

    # Determine if this is a kids persona (covers both kids_learning and kids_game)
    is_kids = "kids" in str(persona.id).lower() or "learning" in str(persona.id).lower()

    # Dedicated Animated AI Characters for Kids (Puruva, Kairi, Tray)
    # Always starts with Puruva. Normal user-to-user calling is 100% unaffected.
    active_character = None
    if is_kids:
        from personas.kids_characters import get_initial_character
        active_character = get_initial_character()
        active_pitch = active_character.get("pitch", "+16Hz")
        active_rate = active_character.get("rate", "+18%")
        logger.info(f"\U0001f467 [KidsCharacter] Activated character: '{active_character['name']}' ({active_character['role_badge']})")

    # Dynamic Persona Config from Database (live script & question editing)
    _admin_guidance = ""  # Admin persona-level instructions (Q2: appended, never replaces)
    dynamic_cfg = await fetch_persona_config(persona_id)
    if dynamic_cfg:
        if dynamic_cfg.get("systemPrompt"):
            if is_kids:
                # Q2: Admin systemPrompt for kids = persona-level guidance.
                # APPEND to canonical persona — never replace. Replacing would wipe
                # all 10 behavioral sections (safety, tools, output rules, etc.).
                _admin_guidance = dynamic_cfg["systemPrompt"]
                logger.info(f"[KidsPersona] Admin systemPrompt APPENDED to canonical persona ({len(_admin_guidance)} chars).")
            else:
                # Non-kids: admin override is respected as full replacement.
                system_prompt = dynamic_cfg["systemPrompt"]
        if dynamic_cfg.get("greetingText"):
            greeting_text = dynamic_cfg["greetingText"]
        if dynamic_cfg.get("ttsEngine"):
            tts_provider = dynamic_cfg["ttsEngine"]
        if dynamic_cfg.get("ttsVoice"):
            tts_voice = dynamic_cfg["ttsVoice"]

        # Inject custom questions (applies to non-kids personas primarily)
        custom_questions_raw = dynamic_cfg.get("customQuestions")
        if custom_questions_raw and not is_kids:
            try:
                questions_list = json.loads(custom_questions_raw) if isinstance(custom_questions_raw, str) else custom_questions_raw
                if questions_list and isinstance(questions_list, list):
                    q_lines_custom = "\n".join([f"- {q.get('label', q.get('id', 'Question'))}: {q.get('question', q.get('label', ''))}" for q in questions_list])
                    system_prompt += (
                        f"\n\nCRITICAL CONVERSATION GOALS & MANDATORY QUESTIONS TO ASK:\n"
                        f"During this call, your role is to systematically collect answers for the following requirements:\n"
                        f"{q_lines_custom}\n"
                        f"Ask these naturally, listen to the user, and acknowledge their responses."
                    )
            except Exception as e:
                logger.warning(f"Error parsing custom questions: {e}")

    if is_kids:
        system_prompt += (
            "\n\nSTRICT VISUAL & TOOL ROUTING RULES (NEVER VIOLATE):\n"
            "1. Call AT MOST ONE visual/bottom-sheet tool per turn. NEVER chain multiple visual tools in one turn.\n"
            "2. Only describe the exact item returned by the tool you called — never talk about a different animal/object.\n"
            "3. When the child asks for 'support', 'customer support', or 'admin support', IMMEDIATELY call `show_support_contact_sheet` (do NOT refuse phone numbers).\n"
            "4. When the child asks for 'report', 'mera report', 'mera reports', 'last 7 days reports', or 'my weekly reports', IMMEDIATELY call the report/progress tool without asking 'kya main dikhaun?'.\n"
            "5. When the child asks for 'star', 'stars', or 'rewards', IMMEDIATELY call the rewards/stars tool.\n"
            "6. When the child asks about a place or landmark (e.g. 'taj mahal kahan hai', 'taj mahal dikhao') or says '<item> ka image dikhao', call `show_learning_card(item_name=...)` (NEVER open a puzzle or quiz).\n"
            "7. Once a game/puzzle/quiz ends or the child closes the bottom sheet, STOP talking about that game immediately and move on."
        )

    latency_tracker.mark("persona_load")

    # Fetch Caller Long-Term Memory
    memory_data = await fetch_user_memory(clean_caller_id, persona.id)
    latency_tracker.mark("memory_load")

    # Name-Aware Memory Resolution
    known_name = (
        meta.get("userName")
        or meta.get("user_name")
        or memory_data.get("userName")
        or memory_data.get("childName")
        or ""
    ).strip()
    if known_name.lower() in ["contact", "user", "admin", "null", "none", "unknown"]:
        known_name = ""

    # ── NON-KIDS: inject memory summary and name into single system_prompt ──
    if not is_kids:
        if memory_data.get("hasHistory") and memory_data.get("memorySummary"):
            summary = memory_data["memorySummary"]
            total_prev_calls = memory_data.get("totalCalls", 1)
            system_prompt += (
                f"\n\nPAST USER MEMORY & PREVIOUS CALL CONTEXT:\n"
                f"You have spoken with this user {total_prev_calls} time(s) before.\n"
                f"Key things remembered from past conversations: {summary}\n\n"
                "INSTRUCTION FOR CONTINUITY: Greet the user warmly acknowledging your past conversations."
            )
        if known_name:
            system_prompt += (
                f"\n\n[USER IDENTITY & CALLER NAME]:\n"
                f"The caller's name is '{known_name}'. You already know and remember their name!\n"
                f"- ALWAYS address them warmly by name.\n"
                f"- NEVER ask what their name is, because you already remember them.\n"
            )

    logger.info(f"\U0001f464 Resolved Known Name: '{known_name}' (Is Kids: {is_kids})")

    logger.info("==================================================")
    logger.info(f"📞 Call ID         : {call_id}")
    logger.info(f"👤 Caller ID       : {caller_id} (Clean: {clean_caller_id})")
    logger.info(f"🤖 Active Persona  : {persona.name} ({persona.id})")
    logger.info(f"🧠 Has Memory      : {memory_data.get('hasHistory', False)}")
    logger.info(f"🌐 Active Language : {language}")
    logger.info(f"🎙️ TTS Provider    : {tts_provider.upper()} ({tts_voice})")
    logger.info(f"🔥 LLM Model       : {orchestrator.active_model}")
    logger.info("==================================================")

    # Setup Audio Recording
    recording_filename = f"{call_id}.wav"
    recording_filepath = os.path.join(RECORDINGS_DIR, recording_filename)
    recorder = AudioRecorder(recording_filepath, sample_rate=24000)
    recorder.start()

    # Build ChatContext — two-message structure for kids, single message for others
    initial_chat_ctx = llm.ChatContext()
    from orchestrator.family_memory_manager import FamilyMemoryManager
    family_members = memory_data.get("familyMembers", [])
    family_context = FamilyMemoryManager.format_family_prompt_context(family_members)

    if is_kids and active_character:
        # ── KIDS PERSONA: PersonaCompiler path ──────────────────────────────────────
        # MSG 1: Full canonical persona (STABLE — identical across all turns → Groq caches it)
        character_id = active_character.get("id", "puruva")
        static_prefix = PersonaCompiler.build_static_prefix(
            character_id=character_id,
            language=language,
            admin_extra_guidance=_admin_guidance,  # appended, never replaces
        )
        initial_chat_ctx.append(role="system", text=static_prefix)

        # MSG 2: Compact dynamic context (child name, memory, activity — changes per session)
        memory_summary = memory_data.get("memorySummary", "")
        total_prev_calls = memory_data.get("totalCalls", 0)
        days_since = memory_data.get("daysSinceLastCall")
        dynamic_ctx = PersonaCompiler.build_dynamic_context(
            child_name=known_name,
            memory_summary=memory_summary,
            days_since_last_call=days_since,
            family_context=family_context if family_context else "",
        )
        if dynamic_ctx:
            initial_chat_ctx.append(role="system", text=dynamic_ctx)

        # Register session in in-memory cache (compile-once, reuse-all-turns)
        create_session(
            session_id=call_id,
            persona_id=persona.id,
            character_id=character_id,
            language=language,
            static_prefix=static_prefix,
            persona_version=PersonaCompiler.get_persona_version(),
            child_name=known_name,
            memory_summary=memory_summary,
            days_since_last_call=days_since,
            family_context=family_context if family_context else "",
        )
        logger.info(
            f"[PersonaCompiler] Kids persona built | character='{character_id}' "
            f"static={len(static_prefix)} chars | dynamic={len(dynamic_ctx)} chars"
        )
    else:
        # ── NON-KIDS PERSONA: existing single-message approach ───────────────────────
        # Enforce feminine grammar for female voice personas (non-kids only;
        # kids persona already has grammar rules in PersonaCompiler static prefix)
        is_female = (
            (str(gender).lower() == "female") or
            any(w in str(tts_voice).lower() for w in ["swara", "zira", "female", "radha", "priya"])
        )
        if is_female and "karti hoon" not in system_prompt:
            system_prompt += (
                "\n\n[CRITICAL MANDATORY FEMININE GRAMMAR RULE]:\n"
                "Your voice is strictly FEMALE. In Hindi and Hinglish, you MUST speak using exclusively FEMININE first-person verb forms:\n"
                "- ALWAYS say: 'main karti hoon', 'main bolti hoon', 'main sunati hoon', 'main bataungi / batati hoon', 'main khelungi / khelti hoon'.\n"
                "- NEVER use masculine verbs ('karta', 'bolta', 'raha hoon', 'karunga')!"
            )
        if is_kids:
            system_prompt += (
                "\n\n[ANTI-REPETITION & FRESH VARIETY RULE]:\n"
                "- NEVER repeat the same praise word or nickname twice in a row (avoid overusing 'superstar', 'shabash', 'great', 'good', 'congrats', 'excellent').\n"
                "- Rotate fresh, natural encouragement every turn (e.g., 'Wah!', 'Bilkul sahi!', 'Kamaal kar diya!', 'Nice!', 'Awesome!', 'Brilliant!', 'Ek dum correct!', 'Maza aa gaya!', 'Spot on!', 'Superb!').\n"
                "- Vary how you suggest activities too — don't repeat the same 'game khele ya quiz ya story' sentence."
            )
        initial_chat_ctx.append(role="system", text=system_prompt)
        if family_context:
            initial_chat_ctx.append(role="system", text=family_context)

    latency_tracker.mark("prompt_build")

    # Inject recent conversation turns from last session (both kids and non-kids)
    recent_turns = memory_data.get("recentTurns", [])
    if recent_turns:
        for turn in recent_turns[-2:]:
            r, c = turn.get("role"), turn.get("content")
            if r in ["user", "assistant"] and c:
                initial_chat_ctx.append(role=r, text=c)


    # Create Dynamic Toolchain (10 Common + Persona-Specific Tools)
    tools_ctx = ToolRegistry.create_context(
        persona_id=persona.id,
        call_session_id=call_id,
        user_id=clean_caller_id,
        api_base_url=HELLO_API_URL,
        room=ctx.room,
        language=language,
    )

    # ── Puruva Skill Layer (Kids only) ────────────────────────────────────────
    skill_router = None
    ctx_manager = None
    puruva_ctx = None

    if is_kids and _SKILL_LAYER_AVAILABLE:
        try:
            skill_router = SkillRouter()
            ctx_manager = ContextManager()
            puruva_ctx = PuruvaContext(
                child_name=known_name,
                child_age=int(memory_data.get("childAge", 7)),
                language=language,
                curriculum_tier=memory_data.get("curriculumTier", "primary"),
                adventure_progress=memory_data.get("adventure_progress", {}),
            )
            # Restore last session state if available
            session_data = getattr(tools_ctx, "session_data", {})
            ctx_manager.load_from_session_data(puruva_ctx, session_data)
            logger.info(
                f"[SkillLayer] Initialized | child='{known_name}' "
                f"tier='{puruva_ctx.curriculum_tier}' "
                f"adventures={list(puruva_ctx.adventure_progress.keys())}"
            )
        except Exception as e:
            logger.warning(f"[SkillLayer] Init failed (non-fatal): {e}")
            skill_router = None
            puruva_ctx = None
    # ─────────────────────────────────────────────────────────────────────────

    # Build VoicePipelineAgent with native Pause/Resume + "Hey Puruva" wake guard + fast-path dedup
    llm_instance = orchestrator.get_livekit_llm(temperature=persona.temperature)

    def _broadcast_pause_state(paused: bool):
        if ctx.room and ctx.room.local_participant:
            try:
                pkt = json.dumps({"type": "ai_pause_state", "paused": paused}).encode("utf-8")
                asyncio.create_task(ctx.room.local_participant.publish_data(pkt, reliable=True))
            except Exception:
                pass

    def _before_llm_cb(agent_ref, chat_ctx_copy):
        import re as _re
        import time as _time
        if not tools_ctx:
            return llm_instance.chat(chat_ctx=chat_ctx_copy, fnc_ctx=getattr(agent_ref, "fnc_ctx", None))

        # Check last user message
        last_user_text = ""
        for _m in reversed(getattr(chat_ctx_copy, "messages", [])):
            if getattr(_m, "role", "") == "user":
                c = getattr(_m, "content", "")
                last_user_text = (c if isinstance(c, str) else str(c or "")).strip()
                break
        low = _re.sub(r"[!?,.;:\"'()\[\]{}\-]+", " ", last_user_text.lower()).strip()
        low = _re.sub(r"\s+", " ", low)

        # 1. Voice Pause / Stop / Mute commands (Roman + Hindi Devanagari)
        pause_re = _re.compile(r"(?:^|\s)(pause|ruk\s*jao|ruko|mute|stop|stopp|chup|shant\s*ho\s*jao|रुको|रुक\s*जाओ|चुप|शांत\s*हो\s*जाओ|स्टॉप|पॉज़)(?=\s|$)")
        wake_re = _re.compile(r"(?:^|\s)(hey\s*puruva|hey\s*purva|hi\s*puruva|hi\s*purva|hello\s*puruva|puruva|purva|हे\s*पुरुवा|नमस्ते\s*पुरुवा|सुनो\s*पुरुवा|पुरुवा|पुर्वा)(?=\s|$)")
        resume_re = _re.compile(r"(?:^|\s)(continue|proceed|ok|okay|start|lets\s*go|let\s*s\s*go|chalo|shuru\s*karo|aage\s*badho|resume|चलो|शुरू\s*करो|आगे\s*बढ़ो|ओके|हाँ|हां)(?=\s|$)")

        if is_kids and pause_re.search(low) and len(low.split()) <= 5:
            was_paused = getattr(tools_ctx, "is_paused", False)
            setattr(tools_ctx, "is_paused", True)
            if hasattr(tools_ctx, "cancel_quiz_timer"):
                tools_ctx.cancel_quiz_timer()
            _broadcast_pause_state(True)
            logger.info(f"⏸️ [VoiceControl] Paused by voice: '{last_user_text}'")
            if not was_paused:
                session.set_pending_telemetry({
                    "agent_task": "voice_control",
                    "tool_name": "none",
                    "tool_reason": "Voice pause acknowledgement (Direct TTS, 0 LLM tokens).",
                    "input_tokens": 0,
                    "output_tokens": 0,
                })
                asyncio.create_task(agent_ref.say("Theek hai, main ruk gayi! Jab bolna ho, Hey Puruva ya Chalo kehna.", allow_interruptions=True))
            return False

        # 2. If currently paused -> resume cleanly on wake/resume word, otherwise gentle cooldown reminder (no dead silence)
        if is_kids and getattr(tools_ctx, "is_paused", False):
            has_wake = bool(wake_re.search(low) or resume_re.search(low))
            if not has_wake:
                last_rem = getattr(tools_ctx, "_pause_reminder_ts", 0.0)
                if (_time.time() - last_rem) > 20.0 and len(low) >= 3:
                    setattr(tools_ctx, "_pause_reminder_ts", _time.time())
                    session.set_pending_telemetry({
                        "agent_task": "voice_control",
                        "tool_name": "none",
                        "tool_reason": "Gentle pause reminder after speech while paused (Direct TTS, 0 LLM tokens).",
                        "input_tokens": 0,
                        "output_tokens": 0,
                    })
                    asyncio.create_task(agent_ref.say("Main abhi paused hoon champ! Baat karne ke liye 'Chalo' ya 'Hey Puruva' bolo.", allow_interruptions=True))
                logger.debug(f"⏸️ [VoiceControl] Ignored while paused: '{last_user_text}'")
                return False
            setattr(tools_ctx, "is_paused", False)
            _broadcast_pause_state(False)
            logger.info(f"▶️ [VoiceControl] Resumed by voice: '{last_user_text}'")
            # Strip wake words to see if child also gave a command in the same breath
            rem = wake_re.sub(" ", low)
            rem = resume_re.sub(" ", rem).strip()
            if len(rem) < 3:
                session.set_pending_telemetry({
                    "agent_task": "voice_control",
                    "tool_name": "none",
                    "tool_reason": "Voice resume acknowledgement (Direct TTS, 0 LLM tokens).",
                    "input_tokens": 0,
                    "output_tokens": 0,
                })
                asyncio.create_task(agent_ref.say("Haan, main sun rahi hoon! Bolo kya karein?", allow_interruptions=True))
                return False

        # 3. Standalone "Hey Puruva" wake word when active
        if is_kids and wake_re.fullmatch(low):
            session.set_pending_telemetry({
                "agent_task": "voice_control",
                "tool_name": "none",
                "tool_reason": "Wake-word response (Direct TTS, 0 LLM tokens).",
                "input_tokens": 0,
                "output_tokens": 0,
            })
            asyncio.create_task(agent_ref.say("Haan, bolo! Main sun rahi hoon.", allow_interruptions=True))
            return False

        # 4. Suppress duplicate LLM turn only for the exact utterance handled by fast-path SpeechEventHandler
        if _time.time() < getattr(tools_ctx, "_suppress_llm_until", 0.0):
            sup_txt = getattr(tools_ctx, "_suppress_llm_text", "")
            if not sup_txt or sup_txt == last_user_text.lower().strip():
                logger.debug(f"⚡ [FastPath] Skipped duplicate LLM call for fast-path turn: '{last_user_text}'")
                return False

        # 4b. Pre-LLM Kids Safety Guard + Rate Limiter (parity with Text Chat & StudyGraph)
        if is_kids and last_user_text:
            try:
                from safety.kids_guard import check_kids_input
                _lang_hint = getattr(puruva_ctx, "language", "hinglish") if puruva_ctx is not None else "hinglish"
                _guard = check_kids_input(last_user_text, lang=_lang_hint)
                if not _guard.safe:
                    logger.warning(f"🛡️ [VoiceSafety] Blocked before LLM ({_guard.reason}): '{last_user_text}'")
                    session.set_pending_telemetry({
                        "agent_task": "safety_guard",
                        "tool_name": "none",
                        "tool_reason": f"Blocked unsafe voice input ({_guard.reason})",
                        "input_tokens": 0,
                        "output_tokens": 0,
                    })
                    asyncio.create_task(agent_ref.say(_guard.safe_refusal, allow_interruptions=True))
                    return False
            except Exception as _guard_err:
                logger.debug(f"⚠️ [VoiceSafety] Guard check skipped: {_guard_err}")

            try:
                from orchestrator.study_adapters import _SETTINGS_CACHE as _rl_cfg_cache
                import time as _rl_time
                _rl_limit = int((_rl_cfg_cache.get("data") or {}).get("llmRateLimitPerMin", 20) or 20)
                _rl_uid = str(getattr(tools_ctx, "user_id", "") or getattr(puruva_ctx, "user_id", "") or "voice_kid")
                _now_m = _rl_time.monotonic()
                _hits = [t for t in getattr(tools_ctx, "_voice_llm_hits", []) if _now_m - t < 60.0]
                if len(_hits) >= _rl_limit:
                    logger.warning(f"⏱️ [VoiceRateLimit] Limit ({_rl_limit}/min) hit for user={_rl_uid}")
                    session.set_pending_telemetry({
                        "agent_task": "rate_limited",
                        "tool_name": "voice_rate_limiter",
                        "tool_reason": f"Voice LLM rate limit ({_rl_limit}/min) hit.",
                        "input_tokens": 0,
                        "output_tokens": 0,
                    })
                    asyncio.create_task(agent_ref.say("Thoda sa break lete hain champ! Kuch seconds baad phir baat karein?", allow_interruptions=True))
                    return False
                _hits.append(_now_m)
                setattr(tools_ctx, "_voice_llm_hits", _hits)
            except Exception as _rl_err:
                logger.debug(f"⚠️ [VoiceRateLimit] Check skipped: {_rl_err}")

        # 5. Dynamic Context + Per-Turn Skill & Tool Selection
        active_skill = ""
        has_active_puzzle = False
        if is_kids and puruva_ctx is not None and ctx_manager is not None:
            try:
                from agent.intent_classifier import IntentClassifier
                cls_res = IntentClassifier().classify(last_user_text, {
                    "active_skill": puruva_ctx.active_skill,
                    "current_object": puruva_ctx.current_object,
                    "current_world": puruva_ctx.current_world,
                })
                active_skill = cls_res.intent
                has_active_puzzle = bool(puruva_ctx.current_puzzle)

                # Two-Stage Vector Search (Stage 1) + Hybrid Reranking (Stage 2)
                try:
                    from rag.retriever import RagRetriever
                    from orchestrator.study_adapters import _SETTINGS_CACHE as _live_cfg_cache
                    _rag_min = float((_live_cfg_cache.get("data") or {}).get("ragMinScore", 0.25))
                    retriever = RagRetriever.get_instance()
                    rr = retriever.retrieve_with_rerank(last_user_text, category="kids", stage1_k=10, final_k=3, min_score=_rag_min)
                    rag_hits = rr.get("selected") or []
                    if rag_hits:
                        stype = str(rag_hits[0].get("source_type") or "")
                        skill_map = {
                            "quiz": "quiz", "drawing_sketch": "drawing", "story": "story",
                            "curiosity": "science", "place": "geography", "habit": "habit",
                            "alphabet": "english", "varnamala": "hindi", "counting": "math",
                            "maths_table": "math", "clock_time": "math", "rhyme": "song",
                        }
                        if (not active_skill or active_skill == "general") and stype in skill_map:
                            active_skill = skill_map[stype]
                        vec_lines = [
                            f"- [{h.get('source_type', 'study')}:{h.get('item_id') or h.get('id', '')} | {h.get('title', '')} | rerank={h.get('rerank_score', 0)}] {str(h.get('text', ''))[:200]}"
                            for h in rag_hits[:2]
                        ]
                        vec_msg = "=== VECTOR KNOWLEDGE ===\n" + "\n".join(vec_lines)
                        setattr(tools_ctx, "_last_rag_context", "\n".join(vec_lines))
                        msgs = getattr(chat_ctx_copy, "messages", [])
                        sys_idx = sum(1 for m in msgs if getattr(m, "role", "") == "system")
                        from livekit.agents import llm as _lk_llm
                        msgs.insert(sys_idx, _lk_llm.ChatMessage(role="system", content=vec_msg))
                    if tools_ctx is not None:
                        setattr(tools_ctx, "_last_rag_trace", {
                            "rag_used": bool(rag_hits),
                            "embedding_info": f"{getattr(retriever.embedder, '_model_name', 'local')} ({getattr(retriever.embedder, 'dim', 384)}d)",
                            "hits": len(rag_hits),
                            "stage1": rr.get("stage1") or [],
                            "reranked": rr.get("reranked") or [],
                            "citations": [
                                {
                                    "item_id": h.get("item_id") or h.get("id", ""),
                                    "source_type": h.get("source_type", "study"),
                                    "title": h.get("title", ""),
                                    "rerank_score": h.get("rerank_score", 0),
                                }
                                for h in rag_hits[:2]
                            ],
                            "memory_hits": len(getattr(puruva_ctx, "memories", []) or []),
                            "ctx_tokens": len(vec_msg.split()) if rag_hits else 0,
                            "cache_hit": False,
                        })
                except Exception as _rag_err:
                    logger.debug(f"[VectorToolSelect] RAG skip: {_rag_err}")

                session_state_str = ctx_manager.build_llm_context(puruva_ctx)
                if session_state_str and session_state_str != "No active context.":
                    state_msg = f"=== SESSION STATE ===\n{session_state_str}"
                    msgs = getattr(chat_ctx_copy, "messages", [])
                    replaced = False
                    for idx, m in enumerate(msgs):
                        if getattr(m, "role", "") == "system" and str(getattr(m, "content", "")).startswith("=== SESSION STATE ==="):
                            m.content = state_msg
                            replaced = True
                            break
                    if not replaced and hasattr(chat_ctx_copy, "append"):
                        # Insert right after system prompt(s)
                        sys_idx = sum(1 for m in msgs if getattr(m, "role", "") == "system")
                        from livekit.agents import llm as _lk_llm
                        msgs.insert(sys_idx, _lk_llm.ChatMessage(role="system", content=state_msg))
            except Exception as _ctx_err:
                logger.debug(f"[ContextEngine] Dynamic state injection skipped: {_ctx_err}")

        return llm_instance.chat(
            chat_ctx=chat_ctx_copy,
            fnc_ctx=getattr(agent_ref, "fnc_ctx", None),
            active_skill=active_skill,
            has_active_puzzle=has_active_puzzle,
        )

    # Attach non-blocking centralized error/warning log sink once
    try:
        from core.observability import SystemLogHandler, fetch_voice_settings
        root_lg = logging.getLogger()
        if not any(isinstance(h, SystemLogHandler) for h in root_lg.handlers):
            root_lg.addHandler(SystemLogHandler(service_name="ai_voice_agent", api_base_url=HELLO_API_URL))
        _voice_cfg = await fetch_voice_settings(HELLO_API_URL)
    except Exception as _obs_err:
        logger.debug(f"[Observability] Voice settings/log sink skipped: {_obs_err}")
        _voice_cfg = {}

    from pipeline.config import CallingPipelineConfig
    _pipe_cfg = CallingPipelineConfig(
        vad_threshold=float(_voice_cfg.get("vadThreshold", 0.28) or 0.28),
        vad_min_speech_duration=float(_voice_cfg.get("minSpeechDuration", 0.10) or 0.10),
        vad_min_endpointing_delay=float(_voice_cfg.get("minEndpointingDelay", 0.80) or 0.80),
        interrupt_speech_duration=float(_voice_cfg.get("minInterruptionDuration", 0.25) or 0.25),
        allow_interruptions=bool(_voice_cfg.get("allowInterruptions", True)),
    )
    _tts_speed = float(_voice_cfg.get("ttsSpeed", 1.0) or 1.0)
    if abs(_tts_speed - 1.0) >= 0.01:
        _pct = int(round((_tts_speed - 1.0) * 100))
        active_rate = f"{'+' if _pct >= 0 else ''}{_pct}%"
    _turn_det_on = bool(_voice_cfg.get("turnDetectorEnabled", False))

    agent = VoicePipelineBuilder.build(
        llm_instance=llm_instance,
        chat_ctx=initial_chat_ctx,
        fnc_ctx=tools_ctx,
        tts_provider=tts_provider,
        voice=tts_voice,
        pitch=active_pitch,
        rate=active_rate,
        language=language,
        gender=gender,
        config=_pipe_cfg,
        before_llm_cb=_before_llm_cb,
        turn_detector_enabled=_turn_det_on,
    )

    # Publish live_caption packets immediately on user & AI speech events
    try:
        from core.live_captions import build_live_caption_payload
        def _emit_live_caption(speaker: str, msg_obj, is_final: bool = True):
            txt = getattr(msg_obj, "content", None) if not isinstance(msg_obj, str) else msg_obj
            if isinstance(txt, list):
                txt = " ".join(str(x) for x in txt if x)
            txt_s = str(txt or "").strip()
            if txt_s and ctx.room and ctx.room.local_participant:
                pkt = build_live_caption_payload(speaker, txt_s, is_final=is_final)
                asyncio.create_task(ctx.room.local_participant.publish_data(pkt, reliable=False))
        agent.on("user_speech_committed", lambda m: _emit_live_caption("user", m, True))
        agent.on("agent_speech_committed", lambda m: _emit_live_caption("ai", m, True))
    except Exception as _cap_err:
        logger.debug(f"[LiveCaptions] Hook skipped: {_cap_err}")

    # Log exact LLM / TTS / STT model attribution for this session in Admin
    try:
        from orchestrator.provider_pool_client import ProviderPoolClient
        _active_llm_model = getattr(getattr(llm_instance, "_opts", None), "model", None) or os.getenv("GROQ_CHAT_MODEL", "qwen/qwen3.8-27b")
        _pool_client = ProviderPoolClient(HELLO_API_URL)
        asyncio.create_task(
            _pool_client.log_session_models(
                call_id=call_id,
                user_id=clean_caller_id,
                llm_provider="groq",
                llm_model=str(_active_llm_model),
                tts_provider=str(tts_provider or "edge_tts"),
                stt_provider="groq_whisper",
                selection_mode="priority_failover",
            )
        )
    except Exception as _pool_err:
        logger.debug(f"[ProviderPool] Session model log skipped: {_pool_err}")

    # Attach active agent instance & persona_id to tools_ctx for background timers/watchdogs/sync
    if tools_ctx:
        setattr(tools_ctx, "agent", agent)
        setattr(tools_ctx, "persona_id", persona.id)

    # Initialize Call Session State
    session = CallEventSession(
        call_id=call_id,
        caller_id=caller_id,
        clean_caller_id=clean_caller_id,
        persona_id=persona.id,
        language=language,
        gender=gender,
        recording_file=recording_filename,
        active_character=active_character,
        known_name=known_name,
    )

    # Bind Events via EventDispatcher
    lifecycle_handler = EventDispatcher.bind(
        agent=agent,
        room=ctx.room,
        participant=participant,
        session=session,
        recorder=recorder,
        tools_ctx=tools_ctx,
        api_base_url=HELLO_API_URL,
    )

    # Start Voice Agent
    agent.start(ctx.room, participant)
    logger.info("VoicePipelineAgent started.")

    # ── Godot Event Listener (Kids sessions only) ──────────────────────────
    # Starts a lightweight aiohttp mini-server on a per-call port so Flutter
    # can POST Godot events to /api/godot-event and have them routed to the
    # active skill without going through LiveKit data channels.
    #
    # Flutter GodotBridgeService → POST http://localhost:{port}/api/godot-event
    # → SkillRouter.route() → JungleSkill.handle_godot_event() → SkillResponse
    # → agent.say(speech) + bridge.sendAction(action)
    #
    # This is additive: all existing behavior is untouched.
    if is_kids and skill_router and puruva_ctx and ctx_manager:
        asyncio.create_task(
            _run_godot_event_listener(
                call_id=call_id,
                agent=agent,
                skill_router=skill_router,
                puruva_ctx=puruva_ctx,
                ctx_manager=ctx_manager,
                tools_ctx=tools_ctx,
            )
        )
    # ─────────────────────────────────────────────────────────────────────────

    # Broadcast initial character info packet for Kids Learning Persona
    if active_character and ctx.room and ctx.room.local_participant:
        try:
            char_pkt = {
                "type": "character_info",
                "character_id": active_character["id"],
                "name": active_character["name"],
                "display_name": active_character["display_name"],
                "title": active_character["title"],
                "avatar_url": active_character["avatar_url"],
                "avatar_asset": active_character.get("avatar_asset", ""),
                "avatar_data_path": active_character.get("avatar_data_path", ""),
                "character_type": active_character.get("character_type", ""),
                "theme_color": active_character["theme_color"],
                "pitch": active_character["pitch"],
                "rate": active_character["rate"],
                "role_badge": active_character["role_badge"],
            }
            asyncio.create_task(ctx.room.local_participant.publish_data(
                json.dumps(char_pkt).encode("utf-8"),
                reliable=True
            ))
            logger.info(f"👧 [KidsCharacter] Broadcast initial character packet for {active_character['name']}")
        except Exception as e:
            logger.warning(f"Failed to broadcast initial character info: {e}")

    # Give WebRTC audio channel 1.8s to fully establish audio track subscription and unmute phone speaker
    await asyncio.sleep(1.8)

    # Speak Opening Greeting Immediately (Guaranteed delivery without mic transient false-interruptions)
    if is_kids and active_character:
        char_id = active_character.get("id", "puruva")
        # Generate dynamic contextual greeting (Time of day, questions, casual welcome for repeat calls)
        greeting_text, used_opening_style = build_dynamic_kids_greeting(
            char_id=char_id,
            language=language,
            child_name=known_name,
            memory_data=memory_data,
        )
    elif known_name:
        greeting_text = f"Namaste {known_name} ji! {greeting_text}"
        used_opening_style = "named_welcome"

    latency_tracker.mark("tts_first_audio")
    logger.info(f"🔊 [Agent] Speaking greeting (Name: '{known_name}'): '{greeting_text}'")
    session._llm_ref = llm_instance
    session.set_pending_telemetry({
        "agent_task": "local_greeting",
        "tool_name": "none",
        "tool_reason": f"Local template greeting ({used_opening_style}) spoken directly via TTS — 0 LLM tokens.",
        "input_tokens": 0,
        "output_tokens": 0,
        "rag_used": False,
        "embedding_info": "No LLM or RAG lookup needed for opening greeting",
        "response_payload": json.dumps({
            "agent_task": "local_greeting",
            "opening_style": used_opening_style,
            "spoken_text": greeting_text,
            "llm_called": False,
        }, ensure_ascii=False),
    })
    # Allow child to interrupt naturally once WebRTC audio is settled
    await agent.say(greeting_text, allow_interruptions=True)
    latency_tracker.mark("first_audio_to_child")
    latency_tracker.mark("total_response")
    latency_tracker.log_report()
    asyncio.create_task(CaptionBroadcaster.broadcast(ctx.room, "assistant", greeting_text))

    from services.billing_reporter import CallUsageTracker
    usage_tracker = CallUsageTracker(
        user_id=str(getattr(session, "caller_user_id", "") or ctx.room.name),
        call_id=getattr(session, "call_id", None),
        persona_id=getattr(session, "persona_id", None),
    )

    async def _on_billing_exhausted(reason: str):
        logger.warning(f"[Billing] Disconnecting call due to {reason}")
        await ctx.room.disconnect()

    tick_task = asyncio.create_task(usage_tracker.start_periodic_tick(_on_billing_exhausted, interval_seconds=30))

    # Await Call End
    try:
        await lifecycle_handler.wait_for_disconnect()
    finally:
        tick_task.cancel()
        recorder.stop_and_save()
        call_trace.log_session_end(session.duration_seconds)
        await usage_tracker.flush()
        logger.info(f"Call finished. Duration: {session.duration_seconds}s.")

        # Final Conversation Turns
        final_turns = session.turns if session.turns else [
            {"role": msg.role, "content": msg.content if isinstance(msg.content, str) else str(msg.content)}
            for msg in agent.chat_ctx.messages if msg.role in ["user", "assistant"]
        ]

        # Post-Call Memory & Structured Intelligence Wrap-up (Persist remembered name)
        await save_user_memory(
            call_id,
            clean_caller_id,
            persona.id,
            final_turns,
            orchestrator,
            opening_style=used_opening_style,
            tools_ctx=tools_ctx,
            caller_name=known_name
        )


        # Dispatch Parent Learning & Engagement Report for Kids Calls
        if "kids" in persona.id or (tools_ctx and hasattr(tools_ctx, "session_data") and "kids_gamification" in getattr(tools_ctx, "session_data", {})):
            try:
                from datetime import datetime
                gam = getattr(tools_ctx, "session_data", {}).get("kids_gamification", {})
                words = gam.get("words_learned", [])
                topics = gam.get("topics_explored", [])
                stars = gam.get("stars", 0)
                tier = gam.get("curriculum_tier", "primary")
                dur_sec = session.duration_seconds
                mins = dur_sec // 60
                secs = dur_sec % 60
                dur_fmt = f"{mins}m {secs}s" if mins > 0 else f"{secs}s"

                if words:
                    parent_tip = f"Aapka bacha aaj {', '.join(words[:4])} shabd bohot achhe se seekh raha tha! Raat ko sone se pehle unse ye shabd dohrane ko kahein."
                elif any("habit" in t.lower() for t in topics):
                    parent_tip = "Aapka bacha aaj swasth aadaton (Good Habits) ke baare me seekh raha tha! Kal subah unhe brush karne par shabashi dein."
                elif any("story" in t.lower() for t in topics):
                    parent_tip = "Aapke bache ne aaj seekh dene wali kahani bohot dhyan se suni! Unse poochhein ki kahani ka sabse achha hissa kaun sa tha."
                else:
                    parent_tip = "Aapka bacha active aur curious tha! Roz thodi der aisi learning activities karne se bache ka aatmavishwas badhta hai."

                rep_payload = {
                    "call_id": call_id,
                    "caller_id": clean_caller_id,
                    "duration_seconds": dur_sec,
                    "duration_formatted": dur_fmt,
                    "curriculum_tier": tier,
                    "stars_earned": stars,
                    "words_learned": words,
                    "topics_explored": list(dict.fromkeys(topics)),
                    "parent_tip": parent_tip,
                    "created_at": datetime.now().isoformat()
                }
                async with aiohttp.ClientSession() as cl:
                    await cl.post(f"{HELLO_API_URL}/api/ai/calls/{call_id}/learning-report", json=rep_payload, timeout=5)
                logger.info(f"📊 [ParentReport] Dispatched report for call {call_id}: {dur_fmt}, {stars} stars, {len(words)} words")
            except Exception as ex:
                logger.debug(f"[ParentReport] Learning report send error: {ex}")


        if task_id or response_id:
            await save_task_call_evaluation(
                response_id=response_id,
                task_id=task_id,
                persona_id=persona.id,
                task_code=task_code or task_info.get("task_code", ""),
                task_title=task_title or task_info.get("title", ""),
                phone_number=target_phone,
                user_name=target_user_name,
                turns=final_turns,
                duration_seconds=session.duration_seconds,
                orchestrator=orchestrator,
                task_info=task_info
            )

        # Close kids session context cache (free memory)
        if is_kids:
            close_session(call_id)
            # Persist Puruva context into session_data for next session restore
            if puruva_ctx and ctx_manager and tools_ctx:
                try:
                    sd = getattr(tools_ctx, "session_data", {})
                    ctx_manager.save_to_session_data(puruva_ctx, sd)
                    logger.info(f"[SkillLayer] PuruvaContext persisted for {clean_caller_id}")
                except Exception as e:
                    logger.warning(f"[SkillLayer] Context save failed (non-fatal): {e}")

        await report_call_end(
            call_id,
            session.duration_seconds,
            recording_filename,
            orchestrator,
            latency_telemetry=latency_tracker.as_telemetry(),
        )


if __name__ == "__main__":
    cli.run_app(
        WorkerOptions(
            entrypoint_fnc=entrypoint,
            prewarm_fnc=prewarm,
            initialize_process_timeout=60.0,
            num_idle_processes=1,
        )
    )
