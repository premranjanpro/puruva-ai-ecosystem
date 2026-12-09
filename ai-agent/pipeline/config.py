"""
pipeline/config.py - Ultra-Low Latency & Natural Turn-Taking Voice Pipeline Configuration.
Calibrated specifically for mobile phone microphones, Indian English, Hindi, and Hinglish.
"""

import os
from pathlib import Path
from dataclasses import dataclass

# Base agent directory: d:\CabBooking\Antigravity\WorkSpaceCallPlan\ai-agent
AI_AGENT_DIR = Path(__file__).resolve().parent.parent
RECORDINGS_DIR = str(AI_AGENT_DIR / "recordings")
os.makedirs(RECORDINGS_DIR, exist_ok=True)

# =============================================================================
# 1. Silero VAD (Voice Activity Detection) Calibration for Kids & Soft Voices
# =============================================================================
# =============================================================================
# 1. Silero VAD (Voice Activity Detection) Calibration for Kids & Soft Voices
# =============================================================================
# 0.25 threshold tuned for soft, high-pitched children's voices (anti-hallucination filter handles noise)
VAD_ACTIVATION_THRESHOLD = float(os.getenv("VAD_ACTIVATION_THRESHOLD", "0.25"))
# 0.08s (80ms) captures short kids syllables & single letters ('A', 'B', 'क', 'Haan')
VAD_MIN_SPEECH_DURATION = float(os.getenv("VAD_MIN_SPEECH_DURATION", "0.08"))
# 400ms prefix padding preserves soft initial consonants in children's speech
VAD_PREFIX_PADDING = float(os.getenv("VAD_PREFIX_PADDING", "0.40"))
# 0.35s silence duration detects end of speech snappily without awkward delay
VAD_MIN_SILENCE_DURATION = float(os.getenv("VAD_MIN_SILENCE_DURATION", "0.35"))

# =============================================================================
# 2. Turn-Taking & Endpointing Delays (Low-Latency Smooth Turn Transition)
# =============================================================================
# 0.25s min / 0.60s max endpointing gives ultra-snappy replies
ENDPOINTING_MIN_DELAY = float(os.getenv("ENDPOINTING_MIN_DELAY", "0.25"))
ENDPOINTING_MAX_DELAY = float(os.getenv("ENDPOINTING_MAX_DELAY", "0.60"))

# =============================================================================
# 3. Barge-In / Interruption Handling
# =============================================================================
# 0.22s minimum speech duration lets kids interrupt smoothly while filtering brief clicks
BARGE_IN_SPEECH_DURATION = float(os.getenv("BARGE_IN_SPEECH_DURATION", "0.22"))
# Require at least 1 recognized word before interrupting AI speech playout
BARGE_IN_MIN_WORDS = int(os.getenv("BARGE_IN_MIN_WORDS", "1"))
ALLOW_INTERRUPTIONS = True

# =============================================================================
# 4. LLM & Token Budget Constraints (Hierarchical Long-Call Window)
# =============================================================================
LLM_MAX_TOKENS = int(os.getenv("LLM_MAX_TOKENS", "100"))
PREEMPTIVE_SYNTHESIS = True
MAX_NESTED_FNC_CALLS = 2
MAX_TURNS_BEFORE_PRUNING = 8   # Trigger rolling summary early to stay well under Groq TPM limits
RETAIN_RECENT_TURNS = 6        # Keep latest 6 messages verbatim (~55% fewer tokens per turn)

# =============================================================================
# 5. Whisper STT Kids Language Guidance Prompt (Keep ultra-short to prevent Whisper prompt-echo!)
# =============================================================================
STT_LANGUAGE_PROMPT = "Namaste Puruva."


@dataclass
class CallingPipelineConfig:
    """Enterprise calling pipeline configuration parameters."""

    vad_threshold: float = VAD_ACTIVATION_THRESHOLD
    vad_min_speech_duration: float = VAD_MIN_SPEECH_DURATION
    vad_prefix_padding: float = VAD_PREFIX_PADDING
    vad_min_silence_duration: float = VAD_MIN_SILENCE_DURATION

    vad_min_endpointing_delay: float = ENDPOINTING_MIN_DELAY
    vad_max_endpointing_delay: float = ENDPOINTING_MAX_DELAY

    interrupt_speech_duration: float = BARGE_IN_SPEECH_DURATION
    interrupt_min_words: int = BARGE_IN_MIN_WORDS
    allow_interruptions: bool = ALLOW_INTERRUPTIONS

    llm_max_tokens: int = LLM_MAX_TOKENS
    preemptive_synthesis: bool = PREEMPTIVE_SYNTHESIS
    max_nested_fnc_calls: int = MAX_NESTED_FNC_CALLS

    stt_prompt: str = STT_LANGUAGE_PROMPT
    recordings_dir: str = RECORDINGS_DIR


pipeline_config = CallingPipelineConfig()
