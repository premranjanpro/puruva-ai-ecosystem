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
# 0.28 threshold sensitive to children's soft, high-pitched vocal cords
VAD_ACTIVATION_THRESHOLD = float(os.getenv("VAD_ACTIVATION_THRESHOLD", "0.28"))
# 0.10s (100ms) captures quick single phonemes & letters ('A', 'B', 'क')
VAD_MIN_SPEECH_DURATION = float(os.getenv("VAD_MIN_SPEECH_DURATION", "0.10"))
# 300ms prefix padding preserves initial soft consonants (p, b, t, k)
VAD_PREFIX_PADDING = float(os.getenv("VAD_PREFIX_PADDING", "0.30"))
# 0.50s silence duration detects end of speech smoothly without long awkward gaps
VAD_MIN_SILENCE_DURATION = float(os.getenv("VAD_MIN_SILENCE_DURATION", "0.50"))

# =============================================================================
# 2. Turn-Taking & Endpointing Delays (Low-Latency Smooth Turn Transition)
# =============================================================================
# 0.45s min / 0.95s max endpointing keeps replies snappy (~1.5s faster per turn)
ENDPOINTING_MIN_DELAY = float(os.getenv("ENDPOINTING_MIN_DELAY", "0.45"))
ENDPOINTING_MAX_DELAY = float(os.getenv("ENDPOINTING_MAX_DELAY", "0.95"))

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
MAX_TURNS_BEFORE_PRUNING = 20  # Trigger rolling summary when turns exceed 20
RETAIN_RECENT_TURNS = 16       # Keep latest 16 messages verbatim with zero text clipping

# =============================================================================
# 5. Whisper STT Kids Language Guidance Prompt (Primes Indian Kids Vocabulary)
# =============================================================================
STT_LANGUAGE_PROMPT = (
    "Namaste Puruva didi! ABCD sunao, A for Apple, B for Ball, C for Cat, D for Dog. "
    "Sher lion, haathi elephant, baagh tiger, bhalu bear, billi cat, kutta dog, chuha mouse, mor peacock, tota parrot, khargosh rabbit, gaaye cow, bandar monkey, dinosaur. "
    "Quiz khelo, sawal poocho, puzzle khelo, jigsaw puzzle, slide puzzle, memory game, kahani sunao, paheli poocho, kavita sunao. "
    "Option A, Option B, Option C, Option D, pehla, doosra, teesra, chautha, agla question, next, haan didi, nahi didi. "
    "Ek do teen char paanch chhe saat aath nau das, sooraj sun, chanda moon, rainbow, seb apple, aam mango."
)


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
