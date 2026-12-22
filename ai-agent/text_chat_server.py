"""
text_chat_server.py - Scalable FastAPI AI Brain Service for Text Chat & RAG.

Runs alongside the LiveKit Voice Agent (default port 8090) so api_puruva's
/api/ai/text-chat routes through real LangGraph + MCP + RAG + Groq LLM.
"""

from contextlib import asynccontextmanager
import logging
import os
from typing import Any, Dict, List, Optional

from dotenv import load_dotenv
from fastapi import FastAPI
from pydantic import BaseModel, Field

from mcp_server.puruva_mcp import set_bound_user_id
from mcp_server.tool_client import get_default_tool_client
from rag.curriculum_loader import CurriculumLoader
from rag.retriever import RagRetriever
from safety.kids_guard import check_kids_input, sanitize_kids_output
from workflows.adventure_agent import AdventureAgent
from workflows.adventure_creator import (
    audit_manifest_assets,
    create_adventure_blueprint,
    load_adventure_manifest,
)
from workflows.companion_workflow import run_companion_workflow

load_dotenv()

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("text_chat_server")


def _warmup_rag_and_embedder() -> None:
    try:
        retriever = RagRetriever.get_instance()
        embedder = getattr(retriever, "embedder", None)
        if embedder is not None and hasattr(embedder, "embed_query"):
            embedder.embed_query("hello puruva")
        logger.info("Puruva AI Brain RAG + 768-d embedder warmup complete.")
    except Exception as exc:
        logger.warning(f"Background RAG warmup skipped: {exc}")


@asynccontextmanager
async def lifespan(_: FastAPI):
    import asyncio
    asyncio.create_task(asyncio.to_thread(_warmup_rag_and_embedder))
    logger.info("Puruva AI Brain Service listening (background RAG + embedder warmup started).")
    yield


app = FastAPI(title="Puruva AI Brain Service", version="2.0.0", lifespan=lifespan)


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
    selected_option_id: Optional[str] = None
    sheet_id: Optional[str] = None
    input_modality: str = "type"
    turn_id: Optional[str] = None


class RagSearchRequest(BaseModel):
    query: str
    category: Optional[str] = None
    top_k: int = 3


class RecommendActivityRequest(BaseModel):
    user_id: str = ""
    age_band: str = "6-8"
    topic_mastery: Dict[str, float] = Field(default_factory=dict)


class CreateAdventureRequest(BaseModel):
    adventure_id: str
    title: str
    age_group: str = "5-8"
    environment: str = "tropical_jungle"
    chapters: Optional[List[Dict[str, Any]]] = None


@app.get("/health")
async def health() -> Dict[str, Any]:
    tools = await get_default_tool_client().list_tools()
    retriever = RagRetriever.peek_instance()
    if retriever is None:
        return {
            "status": "ok",
            "rag_indexed": False,
            "rag_initializing": True,
            "rag_chunks": 0,
            "embedding_backend": "initializing",
            "embedding_dim": 384,
            "mcp_tools": tools,
        }
    embedder = getattr(retriever, "embedder", None)
    dense_active = getattr(embedder, "_dense_model", None) is not None
    return {
        "status": "ok",
        "rag_indexed": retriever.is_indexed,
        "rag_initializing": not retriever.is_indexed,
        "rag_chunks": retriever.store.count(),
        "embedding_backend": "dense_multilingual" if dense_active else "deterministic_local",
        "embedding_dim": getattr(embedder, "dim", 128),
        "mcp_tools": tools,
    }


from orchestrator.grounding_guard import build_quick_chips, enforce_language_reply, extract_dynamic_choice_sheet, verify_grounding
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

_study_rate_limiter = RedisRateLimiter()
_study_graph = StudyGraph(
    cache_fn=live_cache_fn,
    rag_fn=live_rag_fn,
    llm_fn=live_llm_fn,
    tool_fn=live_tool_fn,
    rate_limit_fn=_study_rate_limiter.allow,
)
_study_store = RedisStudySessionStore()


@app.post("/chat")
async def chat_endpoint(req: TextChatRequest) -> Dict[str, Any]:
    app_type = req.app_type
    if "kids" in (req.persona_id or "").lower():
        app_type = "puruva_kids"

    set_bound_user_id(req.user_id)
    message = req.message
    if app_type == "puruva_kids":
        guard = check_kids_input(message, lang=req.language or "hinglish")
        if not guard.safe:
            logger.warning(f"[KidsGuard] Blocked input ({guard.reason}) for user={req.user_id}")
            return {
                "success": True,
                "reply": guard.safe_refusal,
                "blocked": True,
                "guard_reason": guard.reason,
                "telemetry": {
                    "agent_task": "safety_blocked",
                    "tool_name": "kids_safety_guard",
                    "tool_reason": f"Blocked before LLM by KidsGuard ({guard.reason}). Zero LLM tokens consumed.",
                    "input_tokens": 0,
                    "output_tokens": 0,
                    "rag_used": False,
                    "embedding_info": "Blocked prior to RAG/LLM",
                },
            }
        message = guard.sanitized_text

        live_settings = await fetch_voice_settings()
        try:
            from orchestrator.study_adapters import get_rate_limiter
            _rl = get_rate_limiter()
            _limit = int(live_settings.get("llmRateLimitPerMin") or 20)
            if not await _rl.allow(str(req.user_id or "kid"), max_per_min=_limit):
                return {
                    "success": True,
                    "reply": "Thoda sa break lete hain champ! 1 minute baad phir masti se baat karein?",
                    "rate_limited": True,
                    "telemetry": {
                        "agent_task": "rate_limited",
                        "tool_name": "redis_rate_limiter",
                        "tool_reason": f"Per-user LLM rate limit ({_limit}/min) hit before StudyGraph/companion_workflow.",
                        "input_tokens": 0,
                        "output_tokens": 0,
                    },
                }
        except Exception as _rl_err:
            logger.debug(f"[RateLimiter] Check skipped: {_rl_err}")

        session_key = f"{req.user_id}:{req.persona_id or 'kids'}"
        existing_study = await _study_store.load(session_key)
        has_active_study = bool(existing_study and (existing_study.get("active_topic") or existing_study.get("active_mode") in ("study_pack", "game")))
        if has_active_study or _study_graph.registry.resolve_topic(message) or req.selected_option_id:
            study_input = {
                **(existing_study or {}),
                "session_id": session_key,
                "user_id": str(req.user_id or ""),
                "channel": "text",
                "language": req.language or "hinglish",
                "turn_id": req.turn_id or "",
                "user_message": message,
                "input_modality": req.input_modality or "type",
                "selected_option_id": req.selected_option_id,
                "sheet_id": req.sheet_id,
                "cache_enabled": live_settings.get("llmCacheEnabled", True),
            }
            study_out = await _study_graph.ainvoke(study_input)
            if study_out.get("exit_study"):
                await _study_store.clear(session_key)
                saved_state = {}
            else:
                saved_state = await _study_store.save(session_key, study_out)
            reply = sanitize_kids_output(study_out.get("response_text", ""))
            return {
                "success": True,
                "reply": reply,
                "ui_action": study_out.get("ui_action"),
                "mcp_action": study_out.get("mcp_action"),
                "interactive_sheet": study_out.get("interactive_sheet"),
                "quick_chips": study_out.get("quick_chips") or build_quick_chips(study_out.get("interactive_sheet"), language=req.language),
                "grounding_ok": study_out.get("grounding_ok", True),
                "grounding_score": study_out.get("grounding_score", 1.0),
                "study_state": saved_state,
                "turn_id": req.turn_id or "",
                "telemetry": {
                    "agent_task": "study_graph",
                    "tool_name": str((study_out.get("mcp_action") or {}).get("tool") or study_out.get("pending_tool") or "none"),
                    "tool_reason": f"LangGraph StudyGraph step ({study_out.get('evaluation_result') or study_out.get('intent') or 'study_turn'})",
                    "rag_used": bool(study_out.get("rag_context")),
                    "cache_hit": bool(study_out.get("cache_hit", False)),
                    "input_tokens": 0,
                    "output_tokens": 0,
                },
            }

    result = await run_companion_workflow(
        message=message,
        persona_id=req.persona_id,
        user_id=req.user_id,
        app_type=app_type,
        language=req.language,
        history=[{"role": t.role, "content": t.content} for t in req.history],
        memory_summary=req.memory_summary,
    )
    if app_type == "puruva_kids" and isinstance(result.get("reply"), str):
        report = verify_grounding(
            reply=result["reply"],
            rag_context=str(result.get("rag_context") or ""),
            target_language=req.language or "hinglish",
        )
        enforced_reply = await enforce_language_reply(
            report.sanitized_reply,
            target_language=req.language or "hinglish",
        )
        result["reply"] = enforced_reply
        result["grounding_ok"] = report.ok
        result["grounding_score"] = report.grounded_score
        sheet = extract_dynamic_choice_sheet(
            reply=enforced_reply,
            language=req.language or "hinglish",
            turn_id=req.turn_id or "",
        )
        if sheet:
            result["interactive_sheet"] = sheet
        try:
            from orchestrator.session_evaluator import SessionEvaluator
            _eval = SessionEvaluator().evaluate_turn(user_text=message, assistant_text=enforced_reply)
            if isinstance(_eval, dict):
                result.setdefault("telemetry", {})["session_eval"] = _eval
        except Exception:
            pass
        result["turn_id"] = req.turn_id or ""
        result["quick_chips"] = build_quick_chips(sheet, active_mode=str(result.get("mode") or ""), language=req.language or "hinglish")
    return {"success": True, **result}


@app.post("/rag/search")
async def rag_search(req: RagSearchRequest) -> Dict[str, Any]:
    import asyncio
    retriever = await asyncio.to_thread(RagRetriever.get_instance)
    matches = await asyncio.to_thread(
        retriever.retrieve, query=req.query, category=req.category, top_k=req.top_k
    )
    return {"success": True, "matches": matches}


@app.post("/embed")
async def embed_text(payload: Dict[str, Any]) -> Dict[str, Any]:
    from fastapi import HTTPException
    text = str(payload.get("text") or "").strip()
    if not text:
        raise HTTPException(status_code=400, detail="text is required")
    is_query = bool(payload.get("is_query", False))
    model_name = os.getenv("EMBEDDING_MODEL", "intfloat/multilingual-e5-base")
    from sentence_transformers import SentenceTransformer
    global _EMBED_MODEL
    if "_EMBED_MODEL" not in globals() or _EMBED_MODEL is None:
        _EMBED_MODEL = SentenceTransformer(model_name)
    prefix = "query: " if is_query else "passage: "
    vec = _EMBED_MODEL.encode(f"{prefix}{text}", normalize_embeddings=True).tolist()
    return {"success": True, "embedding": vec, "dim": len(vec), "model": model_name}


@app.get("/curriculum")
async def get_curriculum(age_band: Optional[str] = None, subject: Optional[str] = None, limit: int = 20) -> Dict[str, Any]:
    loader = CurriculumLoader()
    lessons = loader.get_lessons(age_band=age_band, subject=subject, limit=limit)
    return {"success": True, "count": len(lessons), "lessons": lessons}


@app.post("/curriculum/recommend")
async def recommend_next_activity(req: RecommendActivityRequest) -> Dict[str, Any]:
    """Recommend next lesson & world based on lowest demonstrated topic mastery."""
    subjects = ["english_phonics", "hindi_varnamala", "maths", "science", "animals"]
    world_by_subject = {
        "english_phonics": "school",
        "hindi_varnamala": "school",
        "maths": "school",
        "science": "science",
        "animals": "zoo",
    }
    scored = sorted(subjects, key=lambda s: float(req.topic_mastery.get(s, 0.0)))
    target_subject = scored[0]
    loader = CurriculumLoader()
    lessons = loader.get_lessons(age_band=req.age_band, subject=target_subject, limit=3)
    if not lessons:
        lessons = loader.get_lessons(age_band=req.age_band, limit=3)
    return {
        "success": True,
        "recommended_subject": target_subject,
        "recommended_world": world_by_subject.get(target_subject, "school"),
        "mastery_score": float(req.topic_mastery.get(target_subject, 0.0)),
        "lessons": lessons,
    }


@app.get("/adventure/{adventure_id}/manifest")
async def get_adventure_manifest(adventure_id: str) -> Dict[str, Any]:
    manifest = load_adventure_manifest(adventure_id)
    if manifest is None:
        return {"success": False, "error": f"Manifest not found for {adventure_id}"}
    return {
        "success": True,
        "manifest": manifest.model_dump(),
        "asset_audit": audit_manifest_assets(manifest),
    }


@app.post("/adventure/create")
async def create_adventure(req: CreateAdventureRequest) -> Dict[str, Any]:
    manifest = create_adventure_blueprint(
        adventure_id=req.adventure_id,
        title=req.title,
        age_group=req.age_group,
        environment=req.environment,
        chapters=req.chapters,
    )
    return {
        "success": True,
        "manifest": manifest.model_dump(),
        "asset_audit": audit_manifest_assets(manifest),
    }


@app.post("/adventure/turn")
async def adventure_turn(payload: Dict[str, Any]) -> Dict[str, Any]:
    return await AdventureAgent.handle_turn(payload)


class TtsRequest(BaseModel):
    text: str
    voice: str = "en-IN-NeerjaNeural"
    rate: str = "+0%"


from collections import OrderedDict
_TTS_CACHE: "OrderedDict[tuple[str, str, str], bytes]" = OrderedDict()
_TTS_CACHE_MAX = 150


@app.post("/tts")
async def synthesize_tts(req: TtsRequest):
    import asyncio
    from fastapi import Response
    import edge_tts

    text = (req.text or "").strip()
    if not text:
        return Response(content=b"", media_type="audio/mpeg", status_code=400)

    voice = (req.voice or "en-IN-NeerjaNeural").strip()
    rate = (req.rate or "+0%").strip()
    cache_key = (text, voice, rate)
    cached = _TTS_CACHE.get(cache_key)
    if cached:
        _TTS_CACHE.move_to_end(cache_key)
        return Response(content=cached, media_type="audio/mpeg")

    async def _synth() -> bytes:
        communicate = edge_tts.Communicate(text, voice, rate=rate)
        chunks = []
        async for chunk in communicate.stream():
            if chunk.get("type") == "audio":
                chunks.append(chunk["data"])
        return b"".join(chunks)

    try:
        audio_bytes = await asyncio.wait_for(_synth(), timeout=18.0)
    except asyncio.TimeoutError:
        return Response(content=b"", media_type="audio/mpeg", status_code=504)
    except Exception:
        return Response(content=b"", media_type="audio/mpeg", status_code=502)

    if audio_bytes:
        _TTS_CACHE[cache_key] = audio_bytes
        if len(_TTS_CACHE) > _TTS_CACHE_MAX:
            _TTS_CACHE.popitem(last=False)
    return Response(content=audio_bytes, media_type="audio/mpeg")


@app.post("/rag/evaluate")
async def run_rag_evaluation() -> Dict[str, Any]:
    from rag.retriever import RagRetriever
    from rag.evaluator import evaluate_rag

    retriever = RagRetriever.get_instance()
    return evaluate_rag(retriever, top_k=3)


if __name__ == "__main__":
    import uvicorn

    port = int(os.getenv("AI_TEXT_CHAT_PORT", "8090"))
    uvicorn.run("text_chat_server:app", host="0.0.0.0", port=port, reload=False)
