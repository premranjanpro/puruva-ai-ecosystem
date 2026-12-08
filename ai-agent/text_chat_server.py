"""
text_chat_server.py - Scalable FastAPI AI Brain Service for Text Chat & RAG.

Runs alongside the LiveKit Voice Agent (default port 8090) so api_puruva's
/api/ai/text-chat routes through real LangGraph + MCP + RAG + Groq LLM.
"""

import logging
import os
from typing import Any, Dict, List, Optional

from dotenv import load_dotenv
from fastapi import FastAPI
from pydantic import BaseModel, Field

from rag.curriculum_loader import CurriculumLoader
from rag.retriever import RagRetriever
from workflows.companion_workflow import run_companion_workflow

load_dotenv()

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("text_chat_server")

app = FastAPI(title="Puruva AI Brain Service", version="2.0.0")


class ChatTurn(BaseModel):
    role: str
    content: str


class TextChatRequest(BaseModel):
    message: str
    persona_id: str = "persona_role_companion"
    user_id: str = ""
    app_type: str = "calling_adult"
    language: str = "hinglish"
    history: List[ChatTurn] = Field(default_factory=list)
    memory_summary: str = ""


class RagSearchRequest(BaseModel):
    query: str
    category: Optional[str] = None
    top_k: int = 3


@app.on_event("startup")
async def startup_event() -> None:
    RagRetriever.get_instance()
    logger.info("Puruva AI Brain Service initialized (RAG + LangGraph + MCP ready).")


@app.get("/health")
async def health() -> Dict[str, Any]:
    retriever = RagRetriever.get_instance()
    return {
        "status": "ok",
        "rag_indexed": retriever.is_indexed,
        "rag_chunks": retriever.store.count(),
    }


@app.post("/chat")
async def chat_endpoint(req: TextChatRequest) -> Dict[str, Any]:
    app_type = req.app_type
    if "kids" in (req.persona_id or "").lower():
        app_type = "puruva_kids"

    result = await run_companion_workflow(
        message=req.message,
        persona_id=req.persona_id,
        user_id=req.user_id,
        app_type=app_type,
        language=req.language,
        history=[{"role": t.role, "content": t.content} for t in req.history],
        memory_summary=req.memory_summary,
    )
    return {"success": True, **result}


@app.post("/rag/search")
async def rag_search(req: RagSearchRequest) -> Dict[str, Any]:
    retriever = RagRetriever.get_instance()
    matches = retriever.retrieve(query=req.query, category=req.category, top_k=req.top_k)
    return {"success": True, "matches": matches}


@app.get("/curriculum")
async def get_curriculum(age_band: Optional[str] = None, subject: Optional[str] = None, limit: int = 20) -> Dict[str, Any]:
    loader = CurriculumLoader()
    lessons = loader.get_lessons(age_band=age_band, subject=subject, limit=limit)
    return {"success": True, "count": len(lessons), "lessons": lessons}


if __name__ == "__main__":
    import uvicorn

    port = int(os.getenv("AI_TEXT_CHAT_PORT", "8090"))
    uvicorn.run("text_chat_server:app", host="0.0.0.0", port=port, reload=False)
