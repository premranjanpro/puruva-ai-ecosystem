import asyncio
import json
import logging
import os
import traceback


async def _post_json(url: str, payload: dict) -> None:
    try:
        import aiohttp
        async with aiohttp.ClientSession() as session:
            async with session.post(url, json=payload, timeout=aiohttp.ClientTimeout(total=3)) as resp:
                await resp.read()
    except Exception:
        pass


class SystemLogHandler(logging.Handler):
    """Non-blocking logging handler that forwards WARNING+ logs to /api/admin/system-logs."""

    def __init__(self, service_name: str = "ai_voice_agent", api_base_url: str | None = None):
        super().__init__(level=logging.WARNING)
        self.service_name = service_name
        self.api_base_url = (api_base_url or os.getenv("HELLO_API_URL") or os.getenv("PRUVA_API_URL") or "http://api:8080").rstrip("/")

    def emit(self, record: logging.LogRecord) -> None:
        try:
            loop = asyncio.get_running_loop()
        except RuntimeError:
            return
        stack = None
        if record.exc_info:
            stack = "".join(traceback.format_exception(*record.exc_info))
        payload = {
            "service": self.service_name,
            "level": record.levelname,
            "message": self.format(record)[:2000],
            "stackTrace": stack[:4000] if stack else None,
            "callSessionId": getattr(record, "call_session_id", None),
            "metadataJson": json.dumps({"logger": record.name, "lineno": record.lineno}),
        }
        loop.create_task(_post_json(f"{self.api_base_url}/api/admin/system-logs", payload))


async def post_session_evaluation(
    call_session_id: str,
    overall_score: int,
    stt_score: int,
    tool_sync_score: int,
    latency_p95_ms: int = 0,
    mismatch_count: int = 0,
    notes: dict | None = None,
    api_base_url: str | None = None,
) -> None:
    """Persist session evaluation metrics to /api/admin/evaluations."""
    base = (api_base_url or os.getenv("HELLO_API_URL") or os.getenv("PRUVA_API_URL") or "http://api:8080").rstrip("/")
    payload = {
        "callSessionId": call_session_id,
        "overallScore": max(0, min(100, int(overall_score))),
        "sttScore": max(0, min(100, int(stt_score))),
        "toolSyncScore": max(0, min(100, int(tool_sync_score))),
        "latencyP95Ms": max(0, int(latency_p95_ms)),
        "mismatchCount": max(0, int(mismatch_count)),
        "notesJson": json.dumps(notes or {}),
    }
    await _post_json(f"{base}/api/admin/evaluations", payload)


async def log_study_usage(
    item_id: str,
    user_id: str,
    trigger_source: str = "user_manual",
    item_type: str = "study",
    domain: str | None = None,
    question_or_prompt: str | None = None,
    duration_seconds: int = 0,
    call_session_id: str | None = None,
    api_base_url: str | None = None,
) -> None:
    """Persist study material usage event to /api/kids/study-usage."""
    if not item_id or not user_id:
        return
    base = (api_base_url or os.getenv("HELLO_API_URL") or os.getenv("PRUVA_API_URL") or "http://api:8080").rstrip("/")
    payload = {
        "itemId": str(item_id),
        "itemType": str(item_type or "study"),
        "domain": domain,
        "userId": str(user_id),
        "triggerSource": trigger_source,
        "questionOrPrompt": question_or_prompt,
        "durationSeconds": max(0, int(duration_seconds)),
        "callSessionId": call_session_id,
    }
    await _post_json(f"{base}/api/kids/study-usage", payload)


async def fetch_voice_settings(api_base_url: str | None = None) -> dict:
    """Fetch AI voice & turn-detection settings from /api/admin/voice-settings."""
    defaults = {
        "turnDetectorEnabled": True,
        "ttsSpeed": 1.0,
        "minEndpointingDelay": 0.8,
        "vadThreshold": 0.28,
        "minInterruptionDuration": 0.25,
        "allowInterruptions": True,
    }
    base = (api_base_url or os.getenv("HELLO_API_URL") or os.getenv("PRUVA_API_URL") or "http://api:8080").rstrip("/")
    try:
        import aiohttp
        async with aiohttp.ClientSession() as session:
            async with session.get(f"{base}/api/admin/voice-settings", timeout=aiohttp.ClientTimeout(total=3)) as resp:
                if resp.status == 200:
                    data = await resp.json()
                    if isinstance(data, dict):
                        defaults.update(data)
    except Exception:
        pass
    return defaults
