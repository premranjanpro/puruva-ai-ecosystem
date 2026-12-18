"""
mcp_server/puruva_mcp.py - Unified FastMCP Server for Kids 3D Companion & Lovable Calling AI.

Exposes standardized MCP tools shared across Voice Calls (LiveKit) and Text Chat (FastAPI):
  - search_knowledge: RAG search across kids curriculum, romantic shayari/songs, & common knowledge
  - emit_godot_world_command: Builds structured Godot 4.3 3D action payloads
  - suggest_companion_activity: Recommends games, songs, or playful prompts for young/adult users
  - get_user_memory: Fetches persistent long-term user memory from api_puruva
"""

import asyncio
import contextvars
import json
import logging
import os
import random
from typing import Any, Dict, Optional

import aiohttp
from mcp.server.mcpserver import MCPServer

from mcp_server.tool_client import validate_godot_payload
from rag.retriever import RagRetriever

logger = logging.getLogger("mcp.puruva")

mcp = MCPServer("puruva-ai-tools")

API_BASE_URL = os.getenv("HELLO_API_URL", "http://localhost:5063").rstrip("/")
AI_SERVICE_TOKEN = os.getenv("AI_SERVICE_TOKEN", "")

# Server-bound session identity so LLM-supplied user_id cannot read another child's memory
_BOUND_USER_ID: contextvars.ContextVar[Optional[str]] = contextvars.ContextVar("puruva_bound_user_id", default=None)


def set_bound_user_id(user_id: Optional[str]) -> None:
    _BOUND_USER_ID.set(user_id.strip() if user_id else None)


def _service_headers() -> Dict[str, str]:
    return {"X-Service-Token": AI_SERVICE_TOKEN} if AI_SERVICE_TOKEN else {}

_COMPANION_GAMES = [
    {"id": "couple_chemistry", "title": "Love Chemistry", "pitch": "Chalo Love Chemistry khelte hain, dekhte hain hamari vibe kitni match hoti hai!"},
    {"id": "romantic_quiz", "title": "Romantic Quiz", "pitch": "Ek fun Romantic Quiz khelein? Main tumse kuch cute questions poochungi!"},
    {"id": "secret_crush", "title": "Secret Crush", "pitch": "Secret Crush game try karein? Bahut maza aayega!"},
    {"id": "heartbeat_sync", "title": "Heartbeat Sync", "pitch": "Heartbeat Sync challenge karein? Ready ho?"},
]


@mcp.tool()
async def search_knowledge(query: str, category: Optional[str] = None, top_k: int = 3) -> str:
    """Search Puruva's RAG knowledge base (kids curriculum, stories, rhymes, romantic shayari, songs, places)."""
    def _run():
        retriever = RagRetriever.get_instance()
        return retriever.retrieve(query=query, category=category, top_k=top_k)

    matches = await asyncio.to_thread(_run)
    if not matches:
        return json.dumps({"matches": [], "message": "No direct knowledge match found."})
    cleaned = [
        {
            "category": m.get("category", ""),
            "score": round(float(m.get("score", 0.0)), 4),
            "text": m.get("text", ""),
        }
        for m in matches
    ]
    return json.dumps({"matches": cleaned}, ensure_ascii=False)


@mcp.tool()
def emit_godot_world_command(
    world: str = "zoo",
    action: str = "enter_world",
    target: str = "lion_area",
    emotion: str = "excited",
) -> str:
    """Create a structured Godot 4.3 3D command payload to control Puruva's 3D world."""
    raw_payload: Dict[str, Any] = {
        "type": action,
        "world": world,
        "destination": target,
        "character": "puruva",
        "emotion": emotion,
    }
    validated = validate_godot_payload(raw_payload, correlation_id="mcp")
    return json.dumps(validated, ensure_ascii=False)


@mcp.tool()
async def suggest_companion_activity(mood: str = "playful", preference: str = "game") -> str:
    """Suggest an engaging interactive game or music/shayari prompt for flutter_calling_app users."""
    pref = (preference or "game").strip().lower()
    if pref in ("song", "music", "shayari", "poetry"):
        def _run():
            retriever = RagRetriever.get_instance()
            return retriever.retrieve_context_str(query=mood or "romantic", category="romantic", top_k=2)

        ctx = await asyncio.to_thread(_run)
        return json.dumps({"type": "romantic_content", "mood": mood, "suggestion": ctx}, ensure_ascii=False)

    game = random.choice(_COMPANION_GAMES)
    return json.dumps({"type": "game_invite", "mood": mood, "game": game}, ensure_ascii=False)


@mcp.tool()
async def get_user_memory(user_id: str, persona_id: str = "persona_role_companion") -> str:
    """Fetch persistent long-term user memory from api_puruva PostgreSQL backend."""
    bound_uid = _BOUND_USER_ID.get()
    if bound_uid:
        if user_id and user_id.strip() != bound_uid:
            logger.warning("[MCP get_user_memory] Blocked mismatched user_id request; using bound session identity.")
        effective_user_id = bound_uid
    else:
        effective_user_id = user_id

    if not effective_user_id:
        return json.dumps({"memory_summary": ""})
    url = f"{API_BASE_URL}/api/ai/memory"
    try:
        async with aiohttp.ClientSession() as session:
            async with session.get(
                url,
                params={"userId": effective_user_id, "personaId": persona_id},
                headers=_service_headers(),
                timeout=aiohttp.ClientTimeout(total=2.0),
            ) as resp:
                if resp.status == 200:
                    data = await resp.json()
                    return json.dumps(data, ensure_ascii=False)
    except Exception as exc:
        logger.debug(f"[MCP get_user_memory] backend unreachable: {exc}")
    return json.dumps({"memory_summary": ""})


@mcp.tool()
async def get_kids_quiz(topic: str = "random", age: int = 6, difficulty: str = "", exclude_ids: str = "", option_count: int = 0) -> str:
    """Fetch a fresh Admin-managed Kids Quiz (4-option MCQ or 2-option True/False) from PostgreSQL/Redis sync."""
    from mcp_server.kids_content_client import KidsContentClient
    excl = {x.strip() for x in (exclude_ids or "").split(",") if x.strip()}
    item = await KidsContentClient.get_instance().pick_quiz(topic=topic, age=age, difficulty=difficulty, exclude_ids=excl, option_count=option_count)
    return json.dumps(item or {}, ensure_ascii=False)


@mcp.tool()
async def get_kids_puzzle(mode: str = "", topic: str = "random", age: int = 6, difficulty: str = "", exclude_ids: str = "") -> str:
    """Fetch a fresh Admin-managed Kids Puzzle (4-slide order or 2x2/3x2 photo jigsaw) from PostgreSQL/Redis sync."""
    from mcp_server.kids_content_client import KidsContentClient
    excl = {x.strip() for x in (exclude_ids or "").split(",") if x.strip()}
    item = await KidsContentClient.get_instance().pick_puzzle(mode=mode, topic=topic, age=age, difficulty=difficulty, exclude_ids=excl)
    return json.dumps(item or {}, ensure_ascii=False)


@mcp.tool()
async def get_kids_story(theme: str = "", age: int = 6, exclude_ids: str = "") -> str:
    """Fetch a fresh Admin-managed Kids Story with verified image & moral from PostgreSQL/Redis sync."""
    from mcp_server.kids_content_client import KidsContentClient
    excl = {x.strip() for x in (exclude_ids or "").split(",") if x.strip()}
    item = await KidsContentClient.get_instance().pick_story(theme=theme, age=age, exclude_ids=excl)
    return json.dumps(item or {}, ensure_ascii=False)


@mcp.tool()
async def get_kids_learning_card(kind: str = "alphabet", mode: str = "series", series_index: int = 0, age: int = 5, exclude_ids: str = "") -> str:
    """Fetch a screen-wise ABC, Hindi Varnamala, or Counting (1-100) card in Series-first then Random mode by age."""
    from mcp_server.kids_content_client import KidsContentClient
    excl = {x.strip() for x in (exclude_ids or "").split(",") if x.strip()}
    item = await KidsContentClient.get_instance().pick_learning_card(
        kind=kind, mode=mode, series_index=series_index, age=age, exclude_ids=excl
    )
    return json.dumps(item or {}, ensure_ascii=False)


@mcp.tool()
async def get_learning_card(kind: str = "alphabet", mode: str = "series", series_index: int = 0, age: int = 5, exclude_ids: str = "") -> str:
    """Alias for get_kids_learning_card."""
    return await get_kids_learning_card(kind=kind, mode=mode, series_index=series_index, age=age, exclude_ids=exclude_ids)


@mcp.tool()
async def get_learning_content(content_type: str = "quiz", topic: str = "random", age: int = 6, difficulty: str = "", exclude_ids: str = "") -> str:
    """Fetch canonical published learning content (quiz, puzzle, story, alphabet, varnamala, counting) from KidsContentClient."""
    ctype = (content_type or "quiz").lower()
    if ctype in ("quiz", "question"):
        return await get_kids_quiz(topic=topic, age=age, difficulty=difficulty, exclude_ids=exclude_ids)
    if ctype == "puzzle":
        return await get_kids_puzzle(topic=topic, age=age, difficulty=difficulty, exclude_ids=exclude_ids)
    if ctype == "story":
        return await get_kids_story(theme=topic, age=age, exclude_ids=exclude_ids)
    return await get_kids_learning_card(kind=ctype, age=age, exclude_ids=exclude_ids)


@mcp.tool()
async def get_kids_drawing_sketch(topic: str = "random", mode: str = "auto_rotate", exclude_ids: str = "") -> str:
    """Fetch an Admin-managed Drawing Sketch & interactive regions (Tap-Fill / Brush / Blank Canvas) from PostgreSQL."""
    from mcp_server.kids_content_client import KidsContentClient
    excl = {x.strip() for x in (exclude_ids or "").split(",") if x.strip()}
    item = await KidsContentClient.get_instance().pick_drawing_sketch(topic=topic, mode=mode, exclude_ids=excl)
    return json.dumps(item or {}, ensure_ascii=False)


@mcp.tool()
async def get_kids_rhyme(topic: str = "random", exclude_ids: str = "") -> str:
    """Fetch a fresh Admin-managed Kids Rhyme or Poem from PostgreSQL/Redis sync."""
    from mcp_server.kids_content_client import KidsContentClient
    excl = {x.strip() for x in (exclude_ids or "").split(",") if x.strip()}
    item = await KidsContentClient.get_instance().pick_rhyme(topic=topic, exclude_ids=excl)
    return json.dumps(item or {}, ensure_ascii=False)


@mcp.tool()
async def get_kids_media(subtype: str = "video", exclude_ids: str = "") -> str:
    """Fetch a fresh Kids Video or Musical Instrument/Music activity from PostgreSQL/Redis sync."""
    from mcp_server.kids_content_client import KidsContentClient
    excl = {x.strip() for x in (exclude_ids or "").split(",") if x.strip()}
    item = await KidsContentClient.get_instance().pick_media(subtype=subtype, exclude_ids=excl)
    return json.dumps(item or {}, ensure_ascii=False)


@mcp.tool()
async def submit_kids_answer(
    user_id: str,
    question_id: str,
    answer: str,
    is_correct: bool,
    session_id: str = "",
    difficulty: str = "easy",
    input_mode: str = "voice",
    reward_stars: int = 5,
) -> str:
    """Submit a kid's answer to the authoritative backend for evaluation, star rewards, and progress tracking."""
    from mcp_server.kids_content_client import KidsContentClient
    res = await KidsContentClient.get_instance().submit_answer(
        user_id=user_id,
        question_id=question_id,
        answer=answer,
        is_correct=is_correct,
        session_id=session_id or None,
        difficulty=difficulty,
        input_mode=input_mode,
        reward_stars=reward_stars,
    )
    return json.dumps(res, ensure_ascii=False)


@mcp.tool()
async def recommend_next_activity(
    user_id: str = "",
    age: int = 6,
    class_level: str = "",
    language: str = "",
    subject: str = "",
) -> str:
    """Recommend the next uncompleted published learning activity for a child."""
    from mcp_server.kids_content_client import KidsContentClient
    item = await KidsContentClient.get_instance().recommend_next_activity(
        user_id=user_id or None,
        age=age,
        class_level=class_level or None,
        language=language or None,
        subject=subject or None,
    )
    return json.dumps(item or {}, ensure_ascii=False)


@mcp.tool()
async def get_kids_concerns(user_id: str) -> str:
    """Check open/pending or newly-solved support concerns for a child."""
    from mcp_server.kids_content_client import KidsContentClient
    concerns = await KidsContentClient.get_instance().get_kids_concerns(user_id=user_id)
    return json.dumps({"concerns": concerns}, ensure_ascii=False)


@mcp.tool()
async def register_kids_concern(user_id: str, concern_text: str, contact_preference: str = "call") -> str:
    """Register a new support concern for a child directly through the AI Agent."""
    from mcp_server.kids_content_client import KidsContentClient
    res = await KidsContentClient.get_instance().register_kids_concern(
        user_id=user_id,
        concern_text=concern_text,
        contact_preference=contact_preference,
    )
    return json.dumps(res, ensure_ascii=False)


@mcp.tool()
async def guided_teaching_step(
    user_id: str,
    stage: str = "teach",
    topic: str = "random",
    age: int = 6,
    question_id: str = "",
    answer: str = "",
    is_correct: bool = False,
) -> str:
    """Orchestrate the Guided Teaching Loop: teach -> ask -> hint -> evaluate (with next recommendation)."""
    from mcp_server.kids_content_client import KidsContentClient
    client = KidsContentClient.get_instance()
    s = (stage or "teach").lower()

    if s == "teach":
        card = await client.pick_learning_card(kind="alphabet", age=age)
        return json.dumps({"stage": "teach", "lesson": card or {}}, ensure_ascii=False)
    if s == "ask":
        quiz = await client.pick_quiz(topic=topic, age=age)
        return json.dumps({"stage": "ask", "quiz": quiz or {}}, ensure_ascii=False)
    if s == "evaluate":
        res = await client.submit_answer(user_id=user_id, question_id=question_id, answer=answer, is_correct=is_correct)
        nxt = await client.recommend_next_activity(user_id=user_id, age=age)
        return json.dumps({"stage": "evaluate", "result": res, "next_activity": nxt or {}}, ensure_ascii=False)
    return json.dumps({"stage": s, "message": "Give a gentle hint without revealing the final answer."}, ensure_ascii=False)


@mcp.tool()
async def build_livekit_screen_sync(
    content_type: str = "quiz",
    topic: str = "random",
    age: int = 6,
) -> str:
    """Build a LiveKit data-channel payload (kids_activity_sync) so Flutter renders visuals in sync with Voice AI."""
    from mcp_server.kids_content_client import KidsContentClient
    client = KidsContentClient.get_instance()
    ctype = (content_type or "quiz").lower()
    if ctype in ("quiz", "question"):
        item = await client.pick_quiz(topic=topic, age=age)
    elif ctype == "puzzle":
        item = await client.pick_puzzle(topic=topic, age=age)
    elif ctype == "story":
        item = await client.pick_story(theme=topic, age=age)
    else:
        item = await client.pick_learning_card(kind=ctype, age=age)

    payload = {
        "type": "kids_activity_sync",
        "content_type": ctype,
        "item": item or {},
    }
    return json.dumps(payload, ensure_ascii=False)


@mcp.tool()
async def get_adaptive_difficulty(
    recent_correct: int = 0,
    recent_total: int = 0,
    current_difficulty: str = "easy",
) -> str:
    """Compute adaptive difficulty (easy -> medium -> hard) based on recent accuracy."""
    levels = ["easy", "medium", "hard"]
    cur = (current_difficulty or "easy").lower()
    idx = levels.index(cur) if cur in levels else 0
    acc = (recent_correct / recent_total) if recent_total > 0 else 0.5

    if recent_total >= 3 and acc >= 0.8 and idx < 2:
        idx += 1
    elif recent_total >= 3 and acc < 0.4 and idx > 0:
        idx -= 1

    return json.dumps({
        "difficulty": levels[idx],
        "accuracy": round(acc, 2),
        "previous_difficulty": cur,
    }, ensure_ascii=False)


@mcp.tool()
async def get_child_memory(user_id: str) -> str:
    """Recall long-term personal facts saved for a child (e.g. mother_name, favorite_color, school_name)."""
    from mcp_server.kids_content_client import KidsContentClient
    facts = await KidsContentClient.get_instance().get_child_memory(user_id=user_id)
    return json.dumps({"facts": facts}, ensure_ascii=False)


@mcp.tool()
async def save_child_memory(user_id: str, fact_key: str, fact_value: str) -> str:
    """Save a long-term personal fact shared by a child in chat or voice (e.g. mother_name='Usha Singh')."""
    from mcp_server.kids_content_client import KidsContentClient
    res = await KidsContentClient.get_instance().save_child_memory(
        user_id=user_id, fact_key=fact_key, fact_value=fact_value
    )
    return json.dumps(res, ensure_ascii=False)


@mcp.tool()
async def log_turn_telemetry(
    message_id: str,
    input_tokens: int = 0,
    output_tokens: int = 0,
    temperature: float = 0.4,
    accuracy: int = 95,
    tool_name: str = "",
    request_payload: str = "",
    response_payload: str = "",
    agent_task: str = "direct_chat",
    tool_args: str = "",
    tool_result: str = "",
    tool_reason: str = "",
    rag_used: bool = False,
    embedding_info: str = "",
) -> str:
    """Persist full per-turn LLM, tool, and RAG/vector-search telemetry to the backend."""
    from mcp_server.kids_content_client import KidsContentClient
    res = await KidsContentClient.get_instance().report_turn_telemetry(
        message_id=message_id,
        input_tokens=input_tokens,
        output_tokens=output_tokens,
        temperature=temperature,
        accuracy=accuracy,
        tool_name=tool_name or None,
        request_payload=request_payload or None,
        response_payload=response_payload or None,
        agent_task=agent_task or None,
        tool_args=tool_args or None,
        tool_result=tool_result or None,
        tool_reason=tool_reason or None,
        rag_used=rag_used,
        embedding_info=embedding_info or None,
    )
    return json.dumps(res, ensure_ascii=False)


@mcp.tool()
async def search_kids_knowledge_vector(query: str, top_k: int = 3) -> str:
    """Semantic vector search (RAG) across all kids study materials, stories, quizzes, and adventure worlds."""
    from rag.vector_service import semantic_search
    matches = await semantic_search(query=query, top_k=top_k)
    return json.dumps({
        "rag_used": True,
        "query": query,
        "matches": matches,
        "embedding_info": f"pgvector cosine search (top_k={top_k}, hits={len(matches)})",
    }, ensure_ascii=False)


if __name__ == "__main__":
    mcp.run()
