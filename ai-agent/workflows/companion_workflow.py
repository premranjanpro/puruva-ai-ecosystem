"""
workflows/companion_workflow.py - LangGraph Stateful Orchestration Engine.

Runs a deterministic multi-step graph for both:
  1. puruva_kids   -> Unified Puruva AI Companion (Talk, Teacher, Game, Explorer, Creative)
  2. calling_adult -> Lovable Companion AI (Empathetic chat, Mood awareness, Games, Music/Shayari)
"""

import json
import logging
import os
from typing import Any, Dict, List, Optional, TypedDict

from langgraph.graph import END, StateGraph
from openai import AsyncOpenAI

from mcp_server.puruva_mcp import emit_godot_world_command, suggest_companion_activity
from orchestrator.kids_memory_service import KidsMemoryService
from personas.registry import get_persona
from rag.retriever import RagRetriever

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
    rag_context: str
    mcp_action: Optional[Dict[str, Any]]
    reply: str


def safety_guard(state: CompanionState) -> CompanionState:
    msg_lower = (state.get("message") or "").lower()
    app_type = (state.get("app_type") or "calling_adult").lower()

    if app_type == "puruva_kids":
        if any(term in msg_lower for term in _KIDS_BLOCKED_TERMS):
            return {
                "safety_flagged": True,
                "mode": "safe_redirect",
                "reply": "Arre champ! Chalo iske bajaye hum Zoo me Sher dekhne chalein ya ek mazedaar quiz khelein?",
            }
    else:
        if any(term in msg_lower for term in _ADULT_UNSAFE_TERMS):
            return {
                "safety_flagged": True,
                "mode": "safe_redirect",
                "reply": "Main chahti hoon aap safe aur theek rahein. Agar aap mushkil waqt se guzar rahe hain to please kisi trusted friend, family member, ya helpline se baat karein.",
            }

    return {"safety_flagged": False}


def route_mode_and_intent(state: CompanionState) -> CompanionState:
    if state.get("safety_flagged"):
        return {}

    msg = (state.get("message") or "").lower()
    app_type = (state.get("app_type") or "calling_adult").lower()

    if app_type == "puruva_kids":
        if any(w in msg for w in ("zoo", "lion", "sher", "elephant", "hathi", "school", "jungle", "space", "park", "city", "hill", "world", "3d")):
            mode = "explorer"
        elif any(w in msg for w in ("game", "quiz", "puzzle", "riddle", "paheli", "khel", "tic tac", "memory")):
            mode = "game"
        elif any(w in msg for w in ("abc", "alphabet", "hindi", "varnamala", "math", "count", "ginti", "table", "science", "habit")):
            mode = "teacher"
        elif any(w in msg for w in ("story", "kahani", "rhyme", "poem", "song", "gana", "draw", "paint")):
            mode = "creative"
        else:
            mode = "talk"
    else:
        if any(w in msg for w in ("game", "khel", "chemistry", "crush", "quiz", "heartbeat")):
            mode = "game_invite"
        elif any(w in msg for w in ("song", "gana", "music", "shayari", "poetry")):
            mode = "music_shayari"
        elif any(w in msg for w in ("call", "baat", "voice", "sunao")):
            mode = "voice_call_invite"
        else:
            mode = "empathetic_chat"

    return {"mode": mode}


async def enrich_with_rag_and_mcp(state: CompanionState) -> CompanionState:
    if state.get("safety_flagged"):
        return {}

    msg = state.get("message") or ""
    app_type = (state.get("app_type") or "calling_adult").lower()
    mode = state.get("mode") or "talk"

    retriever = RagRetriever.get_instance()
    rag_category = "kids" if app_type == "puruva_kids" else ("romantic" if mode == "music_shayari" else None)
    rag_context = retriever.retrieve_context_str(query=msg, category=rag_category, top_k=2)

    mcp_action: Optional[Dict[str, Any]] = None
    if app_type == "puruva_kids":
        world_hint = None
        if mode == "explorer":
            world_hint = "park" if "park" in msg.lower() else ("city" if "city" in msg.lower() else ("hill_station" if "hill" in msg.lower() else ("school" if "school" in msg.lower() else ("jungle" if "jungle" in msg.lower() else "zoo"))))
            target = "lion_area" if any(k in msg.lower() for k in ("lion", "sher")) else "main_plaza"
            mcp_action = json.loads(emit_godot_world_command(world=world_hint, action="enter_world", target=target, emotion="excited"))
        await KidsMemoryService.update_short_term_async(
            user_id=state.get("user_id") or "",
            world=world_hint,
            last_topic=mode,
        )
    elif app_type == "calling_adult" and mode in ("game_invite", "music_shayari"):
        pref = "shayari" if mode == "music_shayari" else "game"
        mcp_action = json.loads(suggest_companion_activity(mood="playful", preference=pref))

    return {"rag_context": rag_context, "mcp_action": mcp_action}


async def generate_reply(state: CompanionState) -> CompanionState:
    if state.get("safety_flagged") and state.get("reply"):
        return {}

    persona_id = state.get("persona_id") or "persona_role_companion"
    persona = get_persona(persona_id)
    language = state.get("language") or "hinglish"
    mode = state.get("mode") or "talk"
    rag_context = state.get("rag_context") or ""
    memory_summary = state.get("memory_summary") or ""
    if state.get("app_type") == "puruva_kids" and state.get("user_id"):
        memory_summary = await KidsMemoryService.build_memory_context(
            user_id=state.get("user_id") or "",
            base_memory_summary=memory_summary,
        )
    mcp_action = state.get("mcp_action")

    system_parts = [
        persona.get_system_prompt(language=language),
        f"CURRENT WORKFLOW MODE: {mode}.",
        "Keep responses warm, natural, conversational (2-4 concise sentences), and interactive.",
    ]
    if memory_summary:
        system_parts.append(f"USER LONG-TERM MEMORY:\n{memory_summary}")
    if rag_context:
        system_parts.append(f"RELEVANT KNOWLEDGE (RAG):\n{rag_context}")
    if mcp_action:
        system_parts.append(f"SUGGESTED INTERACTIVE ACTION (MCP):\n{json.dumps(mcp_action, ensure_ascii=False)}")

    messages: List[Dict[str, str]] = [{"role": "system", "content": "\n\n".join(system_parts)}]
    for turn in (state.get("history") or [])[-8:]:
        role = turn.get("role", "user")
        content = turn.get("content", "")
        if role in ("user", "assistant") and content:
            messages.append({"role": role, "content": content})
    messages.append({"role": "user", "content": state.get("message") or ""})

    groq_key = os.getenv("GROQ_API_KEY", "").strip()
    model = os.getenv("GROQ_MODEL", "llama-3.3-70b-versatile")

    if groq_key and not groq_key.startswith("gsk_your"):
        try:
            client = AsyncOpenAI(api_key=groq_key, base_url="https://api.groq.com/openai/v1")
            completion = await client.chat.completions.create(
                model=model,
                messages=messages,
                temperature=persona.temperature,
                max_tokens=220,
            )
            reply = (completion.choices[0].message.content or "").strip()
            if reply:
                return {"reply": reply}
        except Exception as exc:
            logger.warning(f"[Workflow LLM] Groq call failed, using grounded fallback: {exc}")

    # Grounded deterministic fallback if API key is missing/offline
    if state.get("app_type") == "puruva_kids":
        if mcp_action and mcp_action.get("world"):
            return {"reply": f"Yay! Chalo {mcp_action['world']} chalte hain! Puruva tumhare saath ready hai — batao wahan sabse pehle kya dekhna hai?"}
        if rag_context:
            snippet = rag_context.splitlines()[0].split(":", 1)[-1].strip()
            return {"reply": f"Waah champ! Dekho maine kya dhoonda: {snippet[:160]} — kya tum ispar ek chhota sa quiz khelna chahoge?"}
        return {"reply": "Yaaay! Main hoon aapki Puruva! Aaj hum Zoo ghoomein, kahani sunein, ya ek fun quiz khelein?"}

    if mcp_action and mcp_action.get("type") == "game_invite":
        game = mcp_action.get("game", {})
        return {"reply": game.get("pitch", "Chalo ek fun game khelte hain! Kya kehte ho?")}
    return {"reply": f"Hey! Main {persona.name} hoon, tumhari baat sun rahi hoon. Batao aaj kaisa mood hai — kuch fun game khelein ya voice call par baat karein?"}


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
        "safety_flagged": bool(result.get("safety_flagged", False)),
    }
