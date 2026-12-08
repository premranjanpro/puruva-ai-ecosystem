"""
mcp_server/puruva_mcp.py - Unified FastMCP Server for Kids 3D Companion & Lovable Calling AI.

Exposes standardized MCP tools shared across Voice Calls (LiveKit) and Text Chat (FastAPI):
  - search_knowledge: RAG search across kids curriculum, romantic shayari/songs, & common knowledge
  - emit_godot_world_command: Builds structured Godot 4.3 3D action payloads
  - suggest_companion_activity: Recommends games, songs, or playful prompts for young/adult users
  - get_user_memory: Fetches persistent long-term user memory from api_puruva
"""

import json
import logging
import os
import random
from typing import Any, Dict, Optional

import aiohttp
from mcp.server.mcpserver import MCPServer

from rag.retriever import RagRetriever

logger = logging.getLogger("mcp.puruva")

mcp = MCPServer("puruva-ai-tools")

API_BASE_URL = os.getenv("HELLO_API_URL", "http://localhost:5063").rstrip("/")

_COMPANION_GAMES = [
    {"id": "couple_chemistry", "title": "Love Chemistry", "pitch": "Chalo Love Chemistry khelte hain, dekhte hain hamari vibe kitni match hoti hai!"},
    {"id": "romantic_quiz", "title": "Romantic Quiz", "pitch": "Ek fun Romantic Quiz khelein? Main tumse kuch cute questions poochungi!"},
    {"id": "secret_crush", "title": "Secret Crush", "pitch": "Secret Crush game try karein? Bahut maza aayega!"},
    {"id": "heartbeat_sync", "title": "Heartbeat Sync", "pitch": "Heartbeat Sync challenge karein? Ready ho?"},
]


@mcp.tool()
def search_knowledge(query: str, category: Optional[str] = None, top_k: int = 3) -> str:
    """Search Puruva's RAG knowledge base (kids curriculum, stories, rhymes, romantic shayari, songs, places)."""
    retriever = RagRetriever.get_instance()
    matches = retriever.retrieve(query=query, category=category, top_k=top_k)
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
    payload: Dict[str, Any] = {
        "type": action,
        "world": world,
        "destination": target,
        "character": "puruva",
        "emotion": emotion,
    }
    return json.dumps(payload, ensure_ascii=False)


@mcp.tool()
def suggest_companion_activity(mood: str = "playful", preference: str = "game") -> str:
    """Suggest an engaging interactive game or music/shayari prompt for flutter_calling_app users."""
    pref = (preference or "game").strip().lower()
    if pref in ("song", "music", "shayari", "poetry"):
        retriever = RagRetriever.get_instance()
        ctx = retriever.retrieve_context_str(query=mood or "romantic", category="romantic", top_k=2)
        return json.dumps({"type": "romantic_content", "mood": mood, "suggestion": ctx}, ensure_ascii=False)

    game = random.choice(_COMPANION_GAMES)
    return json.dumps({"type": "game_invite", "mood": mood, "game": game}, ensure_ascii=False)


@mcp.tool()
async def get_user_memory(user_id: str, persona_id: str = "persona_role_companion") -> str:
    """Fetch persistent long-term user memory from api_puruva PostgreSQL backend."""
    if not user_id:
        return json.dumps({"memory_summary": ""})
    url = f"{API_BASE_URL}/api/ai/memory"
    try:
        async with aiohttp.ClientSession() as session:
            async with session.get(
                url,
                params={"userId": user_id, "personaId": persona_id},
                timeout=aiohttp.ClientTimeout(total=2.0),
            ) as resp:
                if resp.status == 200:
                    data = await resp.json()
                    return json.dumps(data, ensure_ascii=False)
    except Exception as exc:
        logger.debug(f"[MCP get_user_memory] backend unreachable: {exc}")
    return json.dumps({"memory_summary": ""})


if __name__ == "__main__":
    mcp.run()
