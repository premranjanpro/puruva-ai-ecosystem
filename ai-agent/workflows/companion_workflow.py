"""
workflows/companion_workflow.py - LangGraph Stateful Orchestration Engine.

Runs a deterministic multi-step graph for both:
  1. puruva_kids   -> Unified Puruva AI Companion (Talk, Teacher, Game, Explorer, Creative)
  2. calling_adult -> Lovable Companion AI (Empathetic chat, Mood awareness, Games, Music/Shayari)
"""

import asyncio
import json
import logging
import os
import re
import uuid
from typing import Any, Dict, List, Optional, Tuple, TypedDict

from langgraph.graph import END, StateGraph
from openai import AsyncOpenAI

from context_engine.answer_cache import build_scope_hash, is_eligible_for_cache, lookup_cache, store_cache_async
from context_engine.context_builder import assemble_context_blocks
from context_engine.flags import refresh_flags_from_api
from context_engine.memory_store import record_memory_async, search_memories
from context_engine.turn_embedder import embed_turn_once
from mcp_server.tool_client import get_default_tool_client
from orchestrator.kids_memory_service import KidsMemoryService
from personas.registry import get_persona
from pipeline.stt import KidsPhoneticNormalizer
from rag.retriever import RagRetriever
from workflows.adventure_director import AdventureDirector

logger = logging.getLogger("workflows.companion")

_KIDS_BLOCKED_TERMS = {"sex", "porn", "nude", "kill", "suicide", "drugs", "alcohol", "bomb", "weapon"}
_ADULT_UNSAFE_TERMS = {"suicide", "self-harm", "bomb", "terrorist"}


class CompanionState(TypedDict, total=False):
    app_type: str
    persona_id: str
    user_id: str
    message: str
    language: str
    history: List[Dict[str, str]]
    memory_summary: str
    safety_flagged: bool
    mode: str
    world_slot: Optional[str]
    target_slot: Optional[str]
    clarification_needed: bool
    correlation_id: str
    rag_context: str
    rag_trace: Dict[str, Any]
    mcp_action: Optional[Dict[str, Any]]
    turn_embedding: Optional[List[float]]
    vector_memories: List[Dict[str, Any]]
    cache_hit: bool
    cache_shadow_hit: bool
    reply: str
    telemetry: Dict[str, Any]


_HINGLISH_MARKERS = frozenset({
    "hai", "hain", "kya", "mujhe", "chalo", "dikhao", "batao", "khelein",
    "nahi", "haan", "kaun", "kahan", "kyun", "kaise", "sunao", "sikhao",
    "mero", "mera", "meri", "tum", "aap", "bhi", "aur", "mein", "se", "ko",
})


def _detect_child_language(text: str, fallback: Optional[str] = None) -> str:
    """Respect explicit profile language; auto-detect only when fallback is omitted or explicitly requested."""
    has_explicit_profile = fallback is not None and str(fallback).strip() != ""
    norm_fb = (fallback or "hinglish").strip().lower()
    if norm_fb in ("hi", "hindi"):
        norm_fb = "hindi"
    elif norm_fb in ("en", "english"):
        norm_fb = "english"
    else:
        norm_fb = "hinglish"

    if not text:
        return norm_fb
    low = text.lower()
    if any(p in low for p in ("speak in english", "english mein", "only english", "in english please")):
        return "english"
    if any(p in low for p in ("hindi mein", "speak in hindi", "in hindi")):
        return "hindi"
    if any(p in low for p in ("hinglish mein", "speak in hinglish")):
        return "hinglish"
    if re.search(r"[\u0900-\u097F]", text):
        return "hindi"
    # Never flip an explicit hinglish/hindi profile to english on short words like "yes", "ok", "lion"
    if has_explicit_profile:
        return norm_fb
    words = re.findall(r"[a-z]+", low)
    if words and any(w in _HINGLISH_MARKERS for w in words):
        return "hinglish"
    if len(words) >= 4:
        return "english"
    return norm_fb


_SAFE_KIDS_PLAY_PHRASES = ("water bomb", "balloon bomb", "color bomb", "bath bomb")

def safety_guard(state: CompanionState) -> CompanionState:
    msg_lower = (state.get("message") or "").lower()
    app_type = (state.get("app_type") or "calling_adult").lower()

    if app_type == "puruva_kids":
        cleaned_for_check = msg_lower
        for benign in _SAFE_KIDS_PLAY_PHRASES:
            cleaned_for_check = cleaned_for_check.replace(benign, " ")
        if any(re.search(rf"\b{re.escape(term)}\b", cleaned_for_check) for term in _KIDS_BLOCKED_TERMS):
            return {
                "safety_flagged": True,
                "mode": "safe_redirect",
                "reply": "Arre champ! Chalo iske bajaye hum Zoo me Sher dekhne chalein ya ek mazedaar quiz khelein?",
                "telemetry": {
                    "agent_task": "safety_blocked",
                    "tool_name": "safety_guard",
                    "tool_reason": "Blocked by kids safety term filter prior to RAG/LLM.",
                    "input_tokens": 0,
                    "output_tokens": 0,
                    "rag_used": False,
                },
            }
    else:
        if any(term in msg_lower for term in _ADULT_UNSAFE_TERMS):
            return {
                "safety_flagged": True,
                "mode": "safe_redirect",
                "reply": "Main chahti hoon aap safe aur theek rahein. Agar aap mushkil waqt se guzar rahe hain to please kisi trusted friend, family member, ya helpline se baat karein.",
                "telemetry": {
                    "agent_task": "safety_blocked",
                    "tool_name": "safety_guard",
                    "tool_reason": "Blocked by safety term filter prior to RAG/LLM.",
                    "input_tokens": 0,
                    "output_tokens": 0,
                    "rag_used": False,
                },
            }

    return {"safety_flagged": False}


_WORLD_RULES: List[Tuple[str, Tuple[str, ...], str]] = [
    ("zoo", ("zoo", "chidiya ghar", "chidiyaghar", "lion", "sher", "babbar", "hathi", "haathi", "elephant", "giraffe", "deer", "hiran", "animal", "चिड़ियाघर", "शेर", "हाथी"), "lion_area"),
    ("jungle", ("jungle", "forest", "van", "treasure", "khazana", "footprint", "जंगल", "खजाना"), "jungle_trail"),
    ("space", ("space", "antariksh", "rocket", "planet", "moon", "chand", "star", "taare", "mars", "अंतरिक्ष", "चांद", "चाँद", "तारे"), "rocket_pad"),
    ("science", ("science", "vigyan", "experiment", "lab", "chemical", "magnet", "विज्ञान"), "science_lab"),
    ("museum", ("museum", "sangrahalaya", "dinosaur", "dino", "fossil", "kankal", "डायनासोर"), "dino_hall"),
    ("water_park", ("water park", "waterpark", "jal udyan", "slide", "pool", "paani", "swim", "वाटर पार्क", "पानी"), "wave_pool"),
    ("india", ("india", "bharat", "taj mahal", "lal qila", "india gate", "red fort", "भारत", "ताजमहल"), "taj_mahal"),
    ("school", ("school", "kaksha", "classroom", "blackboard", "स्कूल", "कक्षा"), "classroom"),
    ("park", ("park", "bagicha", "garden", "duck", "batakh", "pond", "tree", "ped", "पार्क", "बगीचा", "बत्तख"), "duck_pond"),
    ("city", ("city", "shahar", "traffic", "signal", "car", "road", "शहर"), "traffic_plaza"),
    ("hill_station", ("hill", "pahad", "mountain", "toy train", "baraf", "snow", "पहाड़", "बर्फ"), "toy_train"),
]


def _contains_kw(msg: str, kw: str) -> bool:
    """Whole-word/phrase match (ASCII word boundaries + Unicode Devanagari boundary support)."""
    if kw.isascii():
        return bool(re.search(rf"\b{re.escape(kw)}\b", msg))
    return bool(re.search(rf"(?:^|\s){re.escape(kw)}(?=\s|$|[!?,।.])", msg))


def _resolve_kids_world_and_target(msg: str, last_world: Optional[str]) -> Tuple[Optional[str], Optional[str], bool]:
    """Return (world, destination, clarification_needed) from Hindi/English/Hinglish text."""
    for world_id, keywords, default_target in _WORLD_RULES:
        if any(_contains_kw(msg, kw) for kw in keywords):
            target = default_target
            if world_id == "zoo":
                if any(_contains_kw(msg, k) for k in ("elephant", "hathi", "haathi")):
                    target = "elephant_zone"
                elif any(_contains_kw(msg, k) for k in ("deer", "hiran")):
                    target = "deer_zone"
            return world_id, target, False

    if any(_contains_kw(msg, k) for k in ("wahan", "other place", "somewhere", "kahin", "chalo", "ghumne", "3d", "world", "adventure")):
        if last_world and any(_contains_kw(msg, k) for k in ("wapas", "again", "same", "whi", "wahin")):
            return last_world, "main_plaza", False
        return None, None, True

    return None, None, False


async def route_mode_and_intent(state: CompanionState) -> CompanionState:
    if state.get("safety_flagged"):
        return {}

    raw_msg = state.get("message") or ""
    normalized_msg = KidsPhoneticNormalizer.normalize(raw_msg)
    msg = normalized_msg.lower()
    detected_lang = _detect_child_language(raw_msg, state.get("language") or "hinglish")
    app_type = (state.get("app_type") or "calling_adult").lower()
    cid = state.get("correlation_id") or uuid.uuid4().hex[:12]

    if app_type == "puruva_kids":
        short_mem = await KidsMemoryService.get_short_term_async(state.get("user_id") or "")
        last_world = (short_mem.get("last_world") or short_mem.get("world")) if isinstance(short_mem, dict) else None
        world_slot, target_slot, needs_clarification = _resolve_kids_world_and_target(msg, last_world)

        if any(w in msg for w in ("support", "helpdesk", "complaint", "ticket", "issue", "problem", "dikkat", "bug", "awaz nahi")):
            mode = "support"
        elif any(w in msg for w in ("mystery box", "hint", "paheli", "riddle", "पहेली")):
            mode = "game"
        elif any(w in msg for w in ("game", "quiz", "puzzle", "jigsaw", "swap", "true false", "true/false", "sahi galat", "four option", "4 option", "mcq", "khel", "tic tac", "memory", "खेल", "क्विज", "पज़ल")):
            mode = "game"
        elif any(w in msg for w in ("abc", "alphabet", "alphabets", "hindi", "varnamala", "varmala", "vyanjan", "vayanjan", "swar", "ka kha", "math", "maths", "count", "ginti", "pahada", "table", "science", "habit", "kyun", "kaise", "kahan", "kis cheez", "why", "how", "weekday", "sunday", "monday", "month", "january", "february", "clock", "watch", "time dekh", "ghadi", "saptah", "mahine", "पहाड़ा", "गिनती", "वर्णमाला", "व्यंजन", "क्यों", "कैसे", "सप्ताह", "महीने", "घड़ी", "रविवार", "सोमवार", "जनवरी")):
            mode = "teacher"
        elif any(w in msg for w in ("draw", "drawing", "sketch", "paint", "color fill", "rang bharo", "ड्राइंग", "चित्र", "पेंट")):
            mode = "creative"
        elif any(w in msg for w in ("story", "kahani", "rhyme", "poem", "song", "gana", "video", "music", "instrument", "instrumental", "piano", "drum", "tabla", "कहानी", "कविता", "गाना")):
            mode = "creative"
        elif world_slot is not None or needs_clarification:
            mode = "explorer"
        else:
            mode = "talk"

        return {
            "mode": mode,
            "language": detected_lang,
            "world_slot": world_slot,
            "target_slot": target_slot,
            "clarification_needed": needs_clarification,
            "correlation_id": cid,
        }
    else:
        if any(w in msg for w in ("game", "khel", "chemistry", "crush", "quiz", "heartbeat")):
            mode = "game_invite"
        elif any(w in msg for w in ("song", "gana", "music", "shayari", "poetry")):
            mode = "music_shayari"
        elif any(w in msg for w in ("call", "baat", "voice", "sunao")):
            mode = "voice_call_invite"
        else:
            mode = "empathetic_chat"

    return {"mode": mode, "correlation_id": cid}


async def enrich_with_rag_and_mcp(state: CompanionState) -> CompanionState:
    if state.get("safety_flagged"):
        return {}

    msg = state.get("message") or ""
    app_type = (state.get("app_type") or "calling_adult").lower()
    mode = state.get("mode") or "talk"
    user_id = state.get("user_id") or ""
    persona_id = state.get("persona_id") or "persona_role_companion"
    language = state.get("language") or "hinglish"
    cid = state.get("correlation_id") or uuid.uuid4().hex[:12]

    # Refresh runtime flags (60s TTL) & compute single per-turn embedding
    await refresh_flags_from_api()
    turn_vec = await embed_turn_once(msg) if app_type == "puruva_kids" else None
    scope_hash = build_scope_hash(persona_id, language)

    async def _rag_task() -> Tuple[str, Dict[str, Any]]:
        retriever = RagRetriever.get_instance()
        rag_category = "kids" if app_type == "puruva_kids" else ("romantic" if mode == "music_shayari" else None)
        min_score = 0.25
        try:
            from orchestrator.study_adapters import fetch_voice_settings
            live_cfg = await fetch_voice_settings()
            min_score = float(live_cfg.get("ragMinScore", 0.25))
        except Exception:
            pass

        def _run_rr() -> Tuple[str, Dict[str, Any]]:
            rr = retriever.retrieve_with_rerank(msg, category=rag_category, stage1_k=10, final_k=3, min_score=min_score)
            hits = rr.get("selected") or []
            ctx_lines = [
                f"- [{h.get('source_type', 'study')}:{h.get('item_id') or h.get('id', '')} | {h.get('title', '')}] {str(h.get('text', ''))[:260]}"
                for h in hits
            ]
            ctx_str = "\n".join(ctx_lines)
            embedder = getattr(retriever, "embedder", None)
            emb_info = f"{getattr(embedder, '_model_name', 'local')} ({getattr(embedder, 'dim', 384)}d)"
            trace = {
                "rag_used": bool(hits),
                "embedding_info": emb_info,
                "hits": len(hits),
                "stage1": rr.get("stage1") or [],
                "reranked": rr.get("reranked") or [],
                "citations": [
                    {
                        "item_id": h.get("item_id") or h.get("id", ""),
                        "source_type": h.get("source_type", "study"),
                        "title": h.get("title", ""),
                        "rerank_score": h.get("rerank_score", 0),
                    }
                    for h in hits
                ],
                "ctx_tokens": len(ctx_str.split()) if hits else 0,
            }
            return ctx_str, trace

        return await asyncio.to_thread(_run_rr)

    async def _cache_task() -> Dict[str, Any]:
        if app_type == "puruva_kids":
            try:
                from orchestrator.study_adapters import fetch_voice_settings
                live_cfg = await fetch_voice_settings()
                if not live_cfg.get("llmCacheEnabled", True):
                    return {"hit": False, "serve": False}
            except Exception:
                pass
            return await lookup_cache(scope_hash, msg, turn_vec, mode)
        return {"hit": False, "serve": False}

    async def _mem_task() -> List[Dict[str, Any]]:
        if app_type == "puruva_kids" and user_id and turn_vec:
            return await search_memories(user_id, turn_vec, top_k=3)
        return []

    (rag_context, rag_trace), cache_res, vector_memories = await asyncio.gather(
        _rag_task(),
        _cache_task(),
        _mem_task(),
    )
    rag_trace["memory_hits"] = len(vector_memories)
    rag_trace["cache_hit"] = bool(cache_res.get("serve"))

    if cache_res.get("serve") and cache_res.get("reply"):
        return {
            "rag_context": rag_context,
            "rag_trace": rag_trace,
            "mcp_action": None,
            "turn_embedding": turn_vec,
            "vector_memories": vector_memories,
            "cache_hit": True,
            "cache_shadow_hit": False,
            "reply": cache_res["reply"],
            "telemetry": {
                "agent_task": "text_chat_cache_hit",
                "tool_name": "semantic_answer_cache",
                "tool_reason": f"Semantic Answer Cache hit in scope '{scope_hash}' — 0 LLM tokens consumed.",
                "input_tokens": 0,
                "output_tokens": 0,
                "cache_hit": True,
                "rag_used": bool(rag_trace.get("rag_used")),
                "embedding_info": rag_trace.get("embedding_info") or "Semantic cache hit",
                "memory_hits": len(vector_memories),
                "ctx_tokens": rag_trace.get("ctx_tokens", 0),
                "request_payload": json.dumps({"mode": mode, "cache_scope": scope_hash, "user_message": msg}, ensure_ascii=False),
                "response_payload": json.dumps({"cache_hit": True, "reply": cache_res["reply"], "rag_trace": rag_trace}, ensure_ascii=False),
            },
        }

    mcp_action: Optional[Dict[str, Any]] = None
    tool_client = get_default_tool_client()

    if app_type == "puruva_kids":
        world_slot = state.get("world_slot")
        target_slot = state.get("target_slot") or "main_plaza"
        if mode == "explorer" and world_slot and not state.get("clarification_needed"):
            mcp_action = await tool_client.call_tool(
                "emit_godot_world_command",
                {
                    "world": world_slot,
                    "action": "enter_world",
                    "target": target_slot,
                    "emotion": "excited",
                },
                correlation_id=cid,
            )
        elif mode == "game" and "mystery box" in msg.lower():
            mcp_action = {
                "schema_version": "1.0",
                "correlation_id": cid,
                "type": "open_mystery_box",
                "world": world_slot or "zoo",
                "hint_only": "hint" in msg.lower(),
            }
        elif mode == "support":
            try:
                res_tool = await tool_client.call_tool(
                    "register_kids_concern",
                    {"user_id": user_id or "kid", "concern_text": msg, "contact_preference": "call"},
                    correlation_id=cid,
                    timeout_sec=3.0,
                )
                mcp_action = {
                    "schema_version": "1.0",
                    "correlation_id": cid,
                    "type": "support_concern",
                    "tool": "register_kids_concern",
                    "title": "Kids Support Ticket",
                    "payload": res_tool,
                }
            except Exception as exc:
                logger.debug(f"[Workflow MCP] support tool skipped gracefully: {exc}")
        elif mode in ("game", "teacher", "creative"):
            msg_low = msg.lower()
            try:
                from mcp_server.kids_content_client import KidsContentClient
                seen_ids = await KidsContentClient.get_instance().get_seen_item_ids(user_id)
                excl_csv = ",".join(sorted(seen_ids)[:250])

                if any(k in msg_low for k in ("puzzle", "jigsaw", "swap", "पज़ल")):
                    p_mode = "jigsaw" if any(k in msg_low for k in ("swap", "jigsaw", "tukd")) else ("slide_order" if any(k in msg_low for k in ("slide", "order", "sequence")) else "")
                    res_tool = await tool_client.call_tool("get_kids_puzzle", {"mode": p_mode, "topic": "random", "age": 6, "exclude_ids": excl_csv}, correlation_id=cid, timeout_sec=3.0)
                    mcp_action = {"schema_version": "1.0", "correlation_id": cid, "type": "interactive_activity", "tool": "get_kids_puzzle", "title": "Kids Puzzle", "payload": res_tool}
                elif mode == "game" or any(k in msg_low for k in ("quiz", "riddle", "paheli", "true false", "true/false", "sahi galat", "four option", "4 option", "mcq", "क्विज", "पहेली", "game", "खेल")):
                    opt_cnt = 2 if any(k in msg_low for k in ("true false", "true/false", "sahi galat", "true ya false", "sahi ya galat")) else (4 if any(k in msg_low for k in ("four", "4 option", "mcq")) else 0)
                    res_tool = await tool_client.call_tool("get_kids_quiz", {"topic": "random", "age": 6, "exclude_ids": excl_csv, "option_count": opt_cnt}, correlation_id=cid, timeout_sec=3.0)
                    mcp_action = {"schema_version": "1.0", "correlation_id": cid, "type": "interactive_activity", "tool": "get_kids_quiz", "title": "Kids Fun Quiz", "payload": res_tool}
                elif any(k in msg_low for k in ("draw", "drawing", "sketch", "paint", "color", "rang", "चित्र", "ड्राइंग")):
                    res_tool = await tool_client.call_tool("get_kids_drawing_sketch", {"topic": msg_low, "mode": "auto_rotate", "exclude_ids": excl_csv}, correlation_id=cid, timeout_sec=3.0)
                    mcp_action = {"schema_version": "1.0", "correlation_id": cid, "type": "interactive_activity", "tool": "get_kids_drawing_sketch", "title": "Drawing & Coloring Studio", "payload": res_tool}
                elif any(k in msg_low for k in ("story", "kahani", "कहानी")):
                    res_tool = await tool_client.call_tool("get_kids_story", {"theme": "", "age": 6, "exclude_ids": excl_csv}, correlation_id=cid, timeout_sec=3.0)
                    mcp_action = {"schema_version": "1.0", "correlation_id": cid, "type": "interactive_activity", "tool": "get_kids_story", "title": "Illustrated Story", "payload": res_tool}
                elif any(k in msg_low for k in ("rhyme", "poem", "कविता")):
                    res_tool = await tool_client.call_tool("get_kids_rhyme", {"topic": "random", "exclude_ids": excl_csv}, correlation_id=cid, timeout_sec=3.0)
                    mcp_action = {"schema_version": "1.0", "correlation_id": cid, "type": "interactive_activity", "tool": "get_kids_rhyme", "title": "Fun Rhyme & Poem", "payload": res_tool}
                elif any(k in msg_low for k in ("video", "cartoon")):
                    res_tool = await tool_client.call_tool("get_kids_media", {"subtype": "video", "exclude_ids": excl_csv}, correlation_id=cid, timeout_sec=3.0)
                    mcp_action = {"schema_version": "1.0", "correlation_id": cid, "type": "interactive_activity", "tool": "get_kids_media", "title": "Kids Learning Video", "payload": res_tool}
                elif any(k in msg_low for k in ("music", "instrument", "instrumental", "piano", "drum", "tabla", "gana", "song", "गाना")):
                    res_tool = await tool_client.call_tool("get_kids_media", {"subtype": "instrument", "exclude_ids": excl_csv}, correlation_id=cid, timeout_sec=3.0)
                    mcp_action = {"schema_version": "1.0", "correlation_id": cid, "type": "interactive_activity", "tool": "get_kids_media", "title": "Kids Music & Instruments", "payload": res_tool}
                elif mode == "teacher":
                    if any(k in msg_low for k in ("weekday", "sunday", "monday", "tuesday", "saptah", "hafta", "ravivaar", "somvaar", "सप्ताह", "रविवार", "सोमवार")):
                        kind = "weekdays"
                    elif any(k in msg_low for k in ("month", "january", "february", "mahine", "mahino", "महीने", "जनवरी", "फरवरी")):
                        kind = "months"
                    elif any(k in msg_low for k in ("clock", "watch", "ghadi", "time dekh", "baje", "hour", "minute", "घड़ी")):
                        kind = "clock_time"
                    elif any(k in msg_low for k in ("pahada", "table", "पहाड़ा")):
                        kind = "maths_table"
                    elif any(k in msg_low for k in ("math", "maths", "count", "ginti", "गिनती")):
                        kind = "counting"
                    elif any(k in msg_low for k in ("vyanjan", "vayanjan", "ka kha", "व्यंजन")):
                        kind = "vyanjan"
                    elif "swar" in msg_low:
                        kind = "swar"
                    elif any(k in msg_low for k in ("varnamala", "varmala", "वर्णमाला", "hindi")):
                        kind = "varnamala"
                    elif any(k in msg_low for k in ("abc", "alphabet", "alphabets", "phonics", "spelling", "अंग्रेजी")):
                        kind = "alphabet"
                    else:
                        kind = None
                    if kind:
                        res_tool = await tool_client.call_tool("get_kids_learning_card", {"kind": kind, "mode": "series", "age": 6, "exclude_ids": excl_csv}, correlation_id=cid, timeout_sec=3.0)
                        mcp_action = {"schema_version": "1.0", "correlation_id": cid, "type": "interactive_activity", "tool": "get_kids_learning_card", "title": f"Learning Card ({kind})", "payload": res_tool}
            except Exception as exc:
                logger.debug(f"[Workflow MCP] Kids activity tool skipped gracefully: {exc}")
        await KidsMemoryService.update_short_term_async(
            user_id=user_id,
            world=world_slot,
            last_topic=mode,
        )
    elif app_type == "calling_adult" and mode in ("game_invite", "music_shayari"):
        pref = "shayari" if mode == "music_shayari" else "game"
        mcp_action = await tool_client.call_tool(
            "suggest_companion_activity",
            {"mood": "playful", "preference": pref},
            correlation_id=cid,
        )

    return {
        "rag_context": rag_context,
        "rag_trace": rag_trace,
        "mcp_action": mcp_action,
        "turn_embedding": turn_vec,
        "vector_memories": vector_memories,
        "cache_hit": False,
        "cache_shadow_hit": bool(cache_res.get("shadow")),
    }


async def generate_reply(state: CompanionState) -> CompanionState:
    if (state.get("safety_flagged") or state.get("cache_hit")) and state.get("reply"):
        return {}

    persona_id = state.get("persona_id") or "persona_role_companion"
    persona = get_persona(persona_id)
    language = state.get("language") or "hinglish"
    mode = state.get("mode") or "talk"
    app_type = (state.get("app_type") or "calling_adult").lower()
    user_id = state.get("user_id") or ""
    msg = state.get("message") or ""
    rag_context = state.get("rag_context") or ""
    memory_summary = state.get("memory_summary") or ""
    vector_memories = state.get("vector_memories") or []
    turn_vec = state.get("turn_embedding")
    if app_type == "puruva_kids" and user_id:
        memory_summary = await KidsMemoryService.build_memory_context(
            user_id=user_id,
            base_memory_summary=memory_summary,
        )
    mcp_action = state.get("mcp_action")

    adventure_ctx = ""
    if app_type == "puruva_kids":
        active_world = state.get("world_slot") or (mcp_action.get("world") if isinstance(mcp_action, dict) else None)
        if active_world:
            adventure_ctx = AdventureDirector.build_story_context(str(active_world)) or ""

    system_content = assemble_context_blocks(
        persona_prompt=persona.get_system_prompt(language=language),
        mode=mode,
        memory_summary=memory_summary,
        vector_memories=vector_memories,
        adventure_context=adventure_ctx,
        rag_context=rag_context,
        mcp_action_json=json.dumps(mcp_action, ensure_ascii=False) if mcp_action else "",
    )

    messages: List[Dict[str, str]] = [{"role": "system", "content": system_content}]
    for turn in (state.get("history") or [])[-6:]:
        role = turn.get("role", "user")
        content = turn.get("content", "")
        if role in ("user", "assistant") and content:
            messages.append({"role": role, "content": content})
    messages.append({"role": "user", "content": msg})

    groq_key = os.getenv("GROQ_API_KEY", "").strip()
    model = os.getenv("GROQ_MODEL", "llama-3.3-70b-versatile")
    reply_text = ""
    in_tokens = 0
    out_tokens = 0
    llm_error = ""

    # Derive tool trace from enrich_rag_mcp
    mcp_tool_name = "none"
    mcp_tool_args = ""
    if isinstance(mcp_action, dict):
        if mcp_action.get("type") == "open_mystery_box":
            mcp_tool_name = "open_mystery_box"
            mcp_tool_args = json.dumps({"world": mcp_action.get("world"), "hint_only": mcp_action.get("hint_only")}, ensure_ascii=False)
        elif mcp_action.get("type") == "support_concern":
            mcp_tool_name = "register_kids_concern"
            mcp_tool_args = json.dumps({"user_id": user_id, "concern_text": msg}, ensure_ascii=False)
        elif mcp_action.get("type") == "interactive_activity":
            mcp_tool_name = str(mcp_action.get("tool") or "kids_activity_tool")
            mcp_tool_args = json.dumps({"mode": mode, "title": mcp_action.get("title")}, ensure_ascii=False)
        elif mcp_action.get("world"):
            mcp_tool_name = "emit_godot_world_command"
            mcp_tool_args = json.dumps({"world": mcp_action.get("world"), "destination": mcp_action.get("destination"), "emotion": mcp_action.get("emotion")}, ensure_ascii=False)
        else:
            mcp_tool_name = "suggest_companion_activity"
            mcp_tool_args = json.dumps({"mode": mode}, ensure_ascii=False)

    mcp_tool_result = json.dumps(mcp_action, ensure_ascii=False) if mcp_action else ""
    ctx_tokens_est = max(0, len(system_content) // 4)
    compact_req_msgs = [
        {
            "role": m["role"],
            "content": (m["content"][:400] + f"... [+{len(m['content'])-400} chars]") if m["role"] == "system" and len(m["content"]) > 400 else m["content"],
        }
        for m in messages
    ]
    req_payload_json = json.dumps(
        {"model": model, "temperature": persona.temperature, "mode": mode, "messages": compact_req_msgs},
        ensure_ascii=False,
    )

    if groq_key and not groq_key.startswith("gsk_your"):
        candidates = list(dict.fromkeys([model, "openai/gpt-oss-120b", "openai/gpt-oss-20b"]))
        client = AsyncOpenAI(api_key=groq_key, base_url="https://api.groq.com/openai/v1", max_retries=0)
        for cand_model in candidates:
            try:
                completion = await client.chat.completions.create(
                    model=cand_model,
                    messages=messages,
                    temperature=persona.temperature,
                    max_tokens=220,
                    timeout=10.0,
                )
                candidate_txt = (completion.choices[0].message.content or "").strip()
                if candidate_txt.startswith("{") and ("\"tool\"" in candidate_txt or "\"payload\"" in candidate_txt):
                    llm_error = "Model emitted raw JSON instead of kid-friendly speech"
                    continue
                reply_text = candidate_txt
                usage = getattr(completion, "usage", None)
                if usage is not None:
                    in_tokens = int(getattr(usage, "prompt_tokens", 0) or 0)
                    out_tokens = int(getattr(usage, "completion_tokens", 0) or 0)
                if reply_text:
                    model = cand_model
                    break
            except Exception as exc:
                llm_error = str(exc)
                logger.warning(f"[Workflow LLM] Groq model '{cand_model}' failed, trying next: {exc}")

    if reply_text:
        if app_type == "puruva_kids":
            if user_id:
                asyncio.create_task(record_memory_async(user_id, persona_id, msg, query_embedding=turn_vec, session_key=f"text_{user_id}"))
            if is_eligible_for_cache(app_type, mode, mcp_action, msg, reply_text, rag_context=rag_context):
                cache_allowed = True
                try:
                    from orchestrator.study_adapters import fetch_voice_settings
                    live_cfg = await fetch_voice_settings()
                    cache_allowed = bool(live_cfg.get("llmCacheEnabled", True))
                except Exception:
                    pass
                if cache_allowed:
                    asyncio.create_task(store_cache_async(build_scope_hash(persona_id, language), msg, turn_vec, reply_text, model=model))
        agent_task = "text_chat_rag_mcp" if (rag_context or mcp_action) else "text_chat_llm"
        resp_payload_json = json.dumps(
            {
                "model": model,
                "mode": mode,
                "usage": {"input_tokens": in_tokens, "output_tokens": out_tokens},
                "mcp_action": mcp_action,
                "rag_trace": state.get("rag_trace") or {},
                "reply": reply_text,
            },
            ensure_ascii=False,
        )
        rag_tr = state.get("rag_trace") or {}
        return {
            "reply": reply_text,
            "telemetry": {
                "agent_task": agent_task,
                "input_tokens": in_tokens,
                "output_tokens": out_tokens,
                "temperature": persona.temperature,
                "tool_name": mcp_tool_name,
                "tool_args": mcp_tool_args or None,
                "tool_result": mcp_tool_result or None,
                "tool_reason": f"LangGraph mode='{mode}' routed to FastMCP tool '{mcp_tool_name}'." if mcp_tool_name != "none" else f"LangGraph mode='{mode}' direct text reply.",
                "tools_offered": mcp_tool_name if mcp_tool_name != "none" else None,
                "tools_called": mcp_tool_name if mcp_tool_name != "none" else None,
                "rag_used": bool(rag_tr.get("rag_used") or rag_context),
                "embedding_info": rag_tr.get("embedding_info") or (f"RagRetriever returned {len(rag_context)} chars" if rag_context else "No RAG chunks needed for this turn"),
                "cache_hit": False,
                "memory_hits": len(vector_memories),
                "ctx_tokens": rag_tr.get("ctx_tokens") or ctx_tokens_est,
                "request_payload": req_payload_json,
                "response_payload": resp_payload_json,
            },
        }

    # Grounded deterministic fallback if API key is missing/offline
    fallback_reply = ""
    if state.get("app_type") == "puruva_kids":
        if state.get("clarification_needed"):
            fallback_reply = "Arre wah! Chalo ghumne chalte hain — batao 3D Zoo, Space Adventure, Jungle Mystery ya Puruva School mein se kahan chalein?"
        elif mcp_action and mcp_action.get("type") == "open_mystery_box":
            fallback_reply = "Chalo aaj ka Mystery Box kholte hain! Main tumhe ek chhota sa hint dungi, jawab tum soch kar batana!"
        elif mcp_action and mcp_action.get("type") == "support_concern":
            fallback_reply = "Maine tumhara support ticket register kar diya hai! Hamari team jaldi aapki madad karegi. Kya kuch aur help chahiye?"
        elif mcp_action and mcp_action.get("world"):
            fallback_reply = f"Yay! Chalo {mcp_action['world']} chalte hain! Puruva tumhare saath ready hai — batao wahan sabse pehle kya dekhna hai?"
        elif rag_context:
            snippet = rag_context.splitlines()[0].split("]", 1)[-1].strip()
            fallback_reply = f"Waah champ! Dekho maine kya dhoonda: {snippet[:160]} — kya tum ispar kuch aur jaanna chahoge?"
        else:
            fallback_reply = "Yaaay! Main hoon aapki Puruva! Aaj hum Zoo ghoomein, kahani sunein, ya ek fun quiz khelein?"
    elif mcp_action and mcp_action.get("type") == "game_invite":
        game = mcp_action.get("game", {})
        fallback_reply = game.get("pitch", "Chalo ek fun game khelte hain! Kya kehte ho?")
    else:
        fallback_reply = f"Hey! Main {persona.name} hoon, tumhari baat sun rahi hoon. Batao aaj kaisa mood hai — kuch fun game khelein ya voice call par baat karein?"

    rag_tr_fb = state.get("rag_trace") or {}
    return {
        "reply": fallback_reply,
        "telemetry": {
            "agent_task": "text_chat_fallback",
            "input_tokens": 0,
            "output_tokens": 0,
            "tool_name": mcp_tool_name,
            "tool_args": mcp_tool_args or None,
            "tool_result": mcp_tool_result or None,
            "tool_reason": f"LLM skipped/failed ({llm_error or 'API key missing'}); returned grounded deterministic fallback (0 LLM tokens).",
            "rag_used": bool(rag_tr_fb.get("rag_used") or rag_context),
            "embedding_info": rag_tr_fb.get("embedding_info") or (f"RagRetriever returned {len(rag_context)} chars (grounded fallback)" if rag_context else "Deterministic fallback (no LLM call)"),
            "cache_hit": False,
            "memory_hits": len(vector_memories),
            "ctx_tokens": rag_tr_fb.get("ctx_tokens") or ctx_tokens_est,
            "request_payload": json.dumps({"mode": mode, "fallback_reason": llm_error or "api_key_unavailable", "user_message": msg}, ensure_ascii=False),
            "response_payload": json.dumps({"agent_task": "text_chat_fallback", "mode": mode, "mcp_action": mcp_action, "rag_trace": rag_tr_fb, "reply": fallback_reply}, ensure_ascii=False),
        },
    }


def build_companion_graph():
    graph = StateGraph(CompanionState)
    graph.add_node("safety_guard", safety_guard)
    graph.add_node("route_mode", route_mode_and_intent)
    graph.add_node("enrich_rag_mcp", enrich_with_rag_and_mcp)
    graph.add_node("generate_reply", generate_reply)

    graph.set_entry_point("safety_guard")
    graph.add_edge("safety_guard", "route_mode")
    graph.add_edge("route_mode", "enrich_rag_mcp")
    graph.add_edge("enrich_rag_mcp", "generate_reply")
    graph.add_edge("generate_reply", END)
    return graph.compile()


_COMPILED_GRAPH = build_companion_graph()


async def run_companion_workflow(
    message: str,
    persona_id: str = "persona_role_companion",
    user_id: str = "",
    app_type: str = "calling_adult",
    language: str = "hinglish",
    history: Optional[List[Dict[str, str]]] = None,
    memory_summary: str = "",
) -> Dict[str, Any]:
    """Executes the compiled LangGraph workflow and returns reply + mode + mcp_action."""
    initial_state: CompanionState = {
        "app_type": app_type,
        "persona_id": persona_id,
        "user_id": user_id,
        "message": message,
        "language": language,
        "history": history or [],
        "memory_summary": memory_summary,
    }
    result = await _COMPILED_GRAPH.ainvoke(initial_state)
    return {
        "reply": result.get("reply", ""),
        "mode": result.get("mode", "talk"),
        "mcp_action": result.get("mcp_action"),
        "correlation_id": result.get("correlation_id", ""),
        "safety_flagged": bool(result.get("safety_flagged", False)),
        "cache_hit": bool(result.get("cache_hit", False)),
        "cache_shadow_hit": bool(result.get("cache_shadow_hit", False)),
        "rag_context": result.get("rag_context", ""),
        "memory_hits": len(result.get("vector_memories") or []),
        "telemetry": result.get("telemetry") or {},
    }
