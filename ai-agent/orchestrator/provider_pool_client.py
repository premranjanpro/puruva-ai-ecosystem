"""
orchestrator/provider_pool_client.py - Resolves Admin-configured LLM/TTS/STT keys & models
with Default + Sort Order Failover OR Random Load-Balancing, and logs exact session model attribution.
"""

import logging
import os
import random
from typing import Any, Dict, List

import aiohttp

logger = logging.getLogger("orchestrator.provider_pool")
API_BASE_URL = os.getenv("HELLO_API_URL", "http://api:8080").rstrip("/")
AI_SERVICE_TOKEN = os.getenv("AI_SERVICE_TOKEN", "")


def _service_headers() -> Dict[str, str]:
    return {"X-Service-Token": AI_SERVICE_TOKEN} if AI_SERVICE_TOKEN else {}


class ProviderPoolClient:
    """Fetches active LLM/TTS/STT provider pool from Admin API and logs session model attribution."""

    @staticmethod
    async def resolve_pool(service_type: str) -> List[Dict[str, Any]]:
        try:
            async with aiohttp.ClientSession() as session:
                async with session.get(
                    f"{API_BASE_URL}/api/ai/providers/resolve",
                    params={"service_type": service_type},
                    headers=_service_headers(),
                    timeout=aiohttp.ClientTimeout(total=3.0),
                ) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        items = list(data.get("providers") or [])
                        if any(it.get("routing_mode") == "random" for it in items) and len(items) > 1:
                            random.shuffle(items)
                        return items
        except Exception as exc:
            logger.debug(f"[ProviderPool] resolve({service_type}) fallback: {exc}")
        return []

    @staticmethod
    async def log_session_models(
        call_id: str,
        user_id: str,
        llm_provider: str,
        llm_model: str,
        tts_provider: str,
        stt_provider: str,
    ) -> None:
        try:
            async with aiohttp.ClientSession() as session:
                await session.post(
                    f"{API_BASE_URL}/api/ai/sessions/model-log",
                    json={
                        "callId": call_id,
                        "userId": user_id,
                        "llmProvider": llm_provider,
                        "llmModel": llm_model,
                        "ttsProvider": tts_provider,
                        "sttProvider": stt_provider,
                    },
                    timeout=aiohttp.ClientTimeout(total=3.0),
                )
        except Exception as exc:
            logger.debug(f"[ProviderPool] log_session_models skipped: {exc}")
