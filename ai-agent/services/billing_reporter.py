"""
services/billing_reporter.py - Reports per-call AI, Groq Whisper STT, and TTS usage
to api_puruva (/api/billing/usage) for ledger tracking and quota deduction.
"""

import logging
import os
import time
from typing import Optional
import httpx

logger = logging.getLogger("services.billing_reporter")

API_BASE_URL = (os.getenv("API_PURUVA_URL") or os.getenv("HELLO_API_URL") or "http://api:8080").rstrip("/")
_HTTP_CLIENT: Optional[httpx.AsyncClient] = None


def get_http_client() -> httpx.AsyncClient:
    global _HTTP_CLIENT
    if _HTTP_CLIENT is None or _HTTP_CLIENT.is_closed:
        _HTTP_CLIENT = httpx.AsyncClient(
            timeout=5.0,
            limits=httpx.Limits(max_keepalive_connections=10, max_connections=20),
        )
    return _HTTP_CLIENT


class CallUsageTracker:
    def __init__(self, user_id: str, call_id: Optional[str] = None, persona_id: Optional[str] = None, tts_engine: str = "edge"):
        self.user_id = user_id
        self.call_id = call_id
        self.persona_id = persona_id
        self.tts_engine = tts_engine
        self.started_at = time.monotonic()
        self.stt_audio_seconds = 0.0
        self.tts_characters = 0
        self.llm_input_tokens = 0
        self.llm_output_tokens = 0

    def add_stt_audio(self, seconds: float):
        if seconds > 0:
            self.stt_audio_seconds += seconds

    def add_tts_chars(self, text: str):
        if text:
            self.tts_characters += len(text)

    def add_llm_tokens(self, input_tokens: int = 0, output_tokens: int = 0):
        self.llm_input_tokens += max(0, input_tokens)
        self.llm_output_tokens += max(0, output_tokens)

    def estimate_cost_inr(self) -> float:
        # Rough blended INR estimates: Groq Whisper ~$0.04/hr (~₹0.0009/sec), Edge TTS ₹0, Sarvam ~₹0.001/char
        stt_cost = self.stt_audio_seconds * 0.0009
        tts_cost = 0.0 if self.tts_engine == "edge" else (self.tts_characters * 0.001)
        llm_cost = ((self.llm_input_tokens + self.llm_output_tokens) / 1000.0) * 0.015
        return round(stt_cost + tts_cost + llm_cost, 4)

    async def flush(self, billed_amount: float = 0.0) -> bool:
        if "kids" in str(self.persona_id or "").lower():
            logger.debug(f"[BillingReporter] Skipping wallet billing flush for free kids persona={self.persona_id}")
            return True
        duration_seconds = max(1, int(time.monotonic() - self.started_at))
        payload = {
            "callId": self.call_id,
            "userId": self.user_id,
            "personaId": self.persona_id,
            "durationSeconds": duration_seconds,
            "billedAmount": billed_amount,
            "sttAudioSeconds": round(self.stt_audio_seconds, 2),
            "ttsCharacters": self.tts_characters,
            "ttsEngine": self.tts_engine,
            "llmInputTokens": self.llm_input_tokens,
            "llmOutputTokens": self.llm_output_tokens,
            "estimatedProviderCost": self.estimate_cost_inr(),
        }
        try:
            client = get_http_client()
            resp = await client.post(f"{API_BASE_URL}/api/billing/usage", json=payload)
            resp.raise_for_status()
            logger.info(f"[BillingReporter] Flushed usage for user={self.user_id}: {duration_seconds}s, stt={self.stt_audio_seconds:.1f}s, tts={self.tts_characters} chars")
            return True
        except Exception as exc:
            logger.warning(f"[BillingReporter] Failed to flush usage: {exc}")
            return False

    async def start_periodic_tick(self, on_exhausted, interval_seconds: int = 30):
        if "kids" in str(self.persona_id or "").lower():
            return
        import asyncio
        while True:
            await asyncio.sleep(interval_seconds)
            try:
                client = get_http_client()
                resp = await client.post(
                    f"{API_BASE_URL}/api/billing/tick",
                    json={"userId": self.user_id, "elapsedSeconds": interval_seconds},
                )
                if resp.status_code == 200:
                    data = resp.json()
                    if data.get("shouldDisconnect"):
                        logger.warning(f"[BillingReporter] Mid-call cutoff triggered: {data.get('reason')}")
                        await on_exhausted(data.get("reason", "QUOTA_EXHAUSTED"))
                        return
            except Exception as exc:
                logger.debug(f"[BillingReporter] Tick error: {exc}")
