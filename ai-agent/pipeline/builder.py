"""
pipeline/builder.py - High-Performance VoicePipelineAgent Builder.
Configures calibrated Silero VAD, Streaming STT, Orchestrated LLM, and Neural TTS
with ultra-responsive turn-taking, fast barge-in, and zero choppy lag.
"""

import logging
from typing import Optional, Any
from livekit.agents.pipeline import VoicePipelineAgent
from livekit.agents import llm

from pipeline.config import CallingPipelineConfig
from pipeline.vad import SileroVADProvider
from pipeline.stt import SttProvider
from pipeline.tts.factory import TtsFactory

logger = logging.getLogger("pipeline.builder")


class VoicePipelineBuilder:
    """Builder for instantiating an enterprise-grade LiveKit VoicePipelineAgent."""

    @staticmethod
    def build(
        llm_instance: llm.LLM,
        chat_ctx: llm.ChatContext,
        fnc_ctx: Optional[llm.FunctionContext] = None,
        tts_provider: Optional[str] = None,
        voice: Optional[str] = None,
        pitch: Optional[str] = None,
        rate: Optional[str] = None,
        language: str = "hinglish",
        gender: str = "female",
        config: Optional[CallingPipelineConfig] = None,
        before_llm_cb: Optional[Any] = None,
        turn_detector_enabled: bool = False,
    ) -> VoicePipelineAgent:
        cfg = config or CallingPipelineConfig()

        vad = SileroVADProvider.create(config=cfg)
        stt = SttProvider.create(language=language, vad=vad)
        tts = TtsFactory.create(
            provider=tts_provider,
            voice=voice,
            pitch=pitch,
            rate=rate,
            language=language,
            gender=gender,
        )

        logger.info(
            f"[VoicePipelineBuilder] Building pipeline: "
            f"VAD(thresh={cfg.vad_threshold}, endpt={cfg.vad_min_endpointing_delay}s), "
            f"BargeIn(interr_dur={cfg.interrupt_speech_duration}s), "
            f"TTS(voice={voice or 'default'})"
        )

        kwargs: dict = dict(
            vad=vad,
            stt=stt,
            llm=llm_instance,
            tts=tts,
            chat_ctx=chat_ctx,
            fnc_ctx=fnc_ctx,
            allow_interruptions=cfg.allow_interruptions,
            min_endpointing_delay=cfg.vad_min_endpointing_delay,
            max_endpointing_delay=cfg.vad_max_endpointing_delay,
            interrupt_speech_duration=cfg.interrupt_speech_duration,
            interrupt_min_words=cfg.interrupt_min_words,
            preemptive_synthesis=cfg.preemptive_synthesis,
            max_nested_fnc_calls=cfg.max_nested_fnc_calls,
        )
        if before_llm_cb is not None:
            kwargs["before_llm_cb"] = before_llm_cb
        if turn_detector_enabled:
            try:
                from livekit.plugins import turn_detector
                kwargs["turn_detector"] = turn_detector.EOUModel()
                logger.info("[VoicePipelineBuilder] LiveKit Semantic Turn Detector (EOUModel) enabled.")
            except Exception as td_err:
                logger.warning(f"[VoicePipelineBuilder] Turn detector unavailable, using VAD endpointing: {td_err}")

        agent = VoicePipelineAgent(**kwargs)

        return agent
