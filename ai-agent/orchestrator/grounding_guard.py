"""
orchestrator/grounding_guard.py - Post-LLM Grounding/Hallucination Guard, Language Guard,
and Universal Dynamic Choice Sheet Extractor shared by Voice & Chat.
"""

from dataclasses import dataclass
import os
import re
import uuid
from typing import Any, Dict, List, Optional, Tuple

from safety.kids_guard import sanitize_kids_output

_STOPWORDS = {
    "the", "and", "for", "with", "that", "this", "from", "have", "your", "you",
    "are", "was", "were", "can", "will", "what", "when", "where", "how", "why",
    "hai", "hain", "kya", "tum", "aap", "main", "hum", "ek", "aur", "ke", "ki",
    "ka", "ko", "se", "mein", "par", "toh", "bhi", "nahi", "haan", "chalo",
}

_HINGLISH_MARKERS = {
    "chalo", "kya", "tum", "aap", "main", "hum", "hai", "hain", "sunein", "khelein",
    "karein", "padhein", "shabash", "waah", "wah", "bahut", "badiya", "badhiya",
    "pyari", "mazedar", "kahani", "sawal", "jawab", "abhi", "aage", "naya", "bolo",
    "batao", "dekhte", "seekhte", "karte", "milenge", "dost", "namaste", "arey",
    "achha", "accha", "theek", "thik", "chhota", "chota", "phir", "ya",
}

_CHOICE_CATALOG: List[Tuple[str, str, str, Tuple[str, ...]]] = [
    ("story", "Kahani Sunein", "📖", ("kahani", "story", "stories", "tale", "कहानी")),
    ("quiz", "Quiz Khelein", "🎯", ("quiz", "sawal", "sawaal", "question", "क्विज़")),
    ("game", "Game Khelein", "🎮", ("game", "khel", "tic tac", "memory", "खेल")),
    ("puzzle", "Puzzle Solve", "🧩", ("puzzle", "paheli", "jigsaw", "swap", "पहेली")),
    ("drawing", "Drawing Karein", "🎨", ("draw", "drawing", "paint", "sketch", "color", "rang", "ड्राइंग")),
    ("rhyme", "Rhyme / Music", "🎵", ("rhyme", "poem", "song", "music", "gana", "गाना")),
    ("mystery_box", "Mystery Box", "🎁", ("mystery", "surprise", "khazana", "gift")),
    ("alphabets", "A-B-C Phonics", "🔤", ("alphabet", "abc", "phonics", "letter")),
    ("varnamala", "Hindi Varnamala", "🇮🇳", ("varnamala", "vyanjan", "swar", "hindi", "अक्षर")),
    ("maths", "Maths & Tables", "🔢", ("math", "maths", "table", "counting", "ginti", "pahada")),
    ("continue_topic", "Aage Padhein", "➡️", ("aage", "continue", "next", "more")),
    ("change_topic", "Naya Topic", "🔄", ("naya topic", "new topic", "change topic", "dusra topic", "doosra")),
]

_ENGLISH_LABELS: Dict[str, str] = {
    "story": "Listen to a Story",
    "quiz": "Play a Quiz",
    "game": "Play a Game",
    "puzzle": "Solve a Puzzle",
    "drawing": "Let's Draw",
    "rhyme": "Sing a Rhyme",
    "mystery_box": "Open Mystery Box",
    "alphabets": "ABC Phonics",
    "varnamala": "Hindi Letters",
    "maths": "Maths & Tables",
    "continue_topic": "Continue Topic",
    "change_topic": "New Topic",
}

_HINDI_LABELS: Dict[str, str] = {
    "story": "कहानी सुनें",
    "quiz": "क्विज़ खेलें",
    "game": "गेम खेलें",
    "puzzle": "पहेली सुलझाएँ",
    "drawing": "ड्राइंग करें",
    "rhyme": "कविता / गाना",
    "mystery_box": "मिस्ट्री बॉक्स",
    "alphabets": "A-B-C सीखें",
    "varnamala": "हिंदी वर्णमाला",
    "maths": "गणित और पहाड़े",
    "continue_topic": "आगे पढ़ें",
    "change_topic": "नया टॉपिक",
}


@dataclass
class GroundingReport:
    ok: bool
    grounded_score: float
    sanitized_reply: str
    reason: str
    language_consistent: bool


def _content_tokens(text: str) -> set:
    words = re.findall(r"[a-zA-Z\u0900-\u097F]{3,}", (text or "").lower())
    return {w for w in words if w not in _STOPWORDS}


def check_language_consistency(reply: str, target_language: str = "hinglish") -> bool:
    """Return True if reply broadly matches target_language ('hinglish' | 'hindi' | 'english')."""
    txt = (reply or "").strip()
    if not txt:
        return True
    lang = (target_language or "hinglish").strip().lower()
    if lang in ("english", "en", "en-in", "en-us"):
        # Pure English shouldn't be predominantly Devanagari
        dev_chars = sum(1 for ch in txt if "\u0900" <= ch <= "\u097F")
        return dev_chars <= max(3, len(txt) * 0.2)
    if lang in ("hindi", "hi", "hi-in"):
        dev_chars = sum(1 for ch in txt if "\u0900" <= ch <= "\u097F")
        return dev_chars >= 2 or bool(set(re.findall(r"[a-z]+", txt.lower())) & _HINGLISH_MARKERS)

    # Hinglish: should contain at least one Hinglish marker or Devanagari when sentence has 6+ words
    words = re.findall(r"[a-zA-Z]+", txt.lower())
    if len(words) < 6:
        return True
    dev_chars = sum(1 for ch in txt if "\u0900" <= ch <= "\u097F")
    if dev_chars >= 2:
        return True
    return bool(set(words) & _HINGLISH_MARKERS)


def verify_grounding(
    reply: str,
    rag_context: str = "",
    target_language: str = "hinglish",
    strict: bool = False,
) -> GroundingReport:
    """
    Post-LLM grounding & hallucination verifier:
    1. Sanitizes child-unsafe patterns, raw code blocks, and leaked URLs.
    2. Computes token overlap score against retrieved RAG context (when RAG was used).
    3. Checks language consistency against child's profile language.
    """
    clean = sanitize_kids_output(reply or "")
    # Strip markdown code blocks or suspicious external links that kids shouldn't see
    clean = re.sub(r"```[\s\S]*?```", "", clean).strip()
    clean = re.sub(r"https?://\S+", "", clean).strip()
    if not clean:
        clean = "Chalo kuch mazedar seekhte hain! Bolo kya karna hai?"

    lang_ok = check_language_consistency(clean, target_language)

    ctx_tokens = _content_tokens(rag_context)
    rep_tokens = _content_tokens(clean)
    if not ctx_tokens:
        return GroundingReport(
            ok=True,
            grounded_score=1.0,
            sanitized_reply=clean,
            reason="no_rag_context_required",
            language_consistent=lang_ok,
        )

    overlap = len(ctx_tokens & rep_tokens)
    score = round(min(1.0, overlap / max(1, min(len(ctx_tokens), 8))), 3)
    ok = (score >= 0.15) if strict else (score >= 0.05 or len(rep_tokens) <= 6)
    reason = "grounded" if ok else "low_rag_overlap"
    return GroundingReport(
        ok=ok,
        grounded_score=score,
        sanitized_reply=clean,
        reason=reason,
        language_consistent=lang_ok,
    )


async def enforce_language_reply(
    reply: str,
    target_language: str = "hinglish",
) -> str:
    """
    If a reply drifts away from target_language (e.g. pure English on a Hinglish profile),
    rewrite it cleanly via fast Groq call or safe deterministic Hinglish/Hindi fallback.
    """
    txt = (reply or "").strip()
    if not txt or check_language_consistency(txt, target_language):
        return txt

    lang = (target_language or "hinglish").strip().lower()
    api_key = os.getenv("GROQ_API_KEY", "").strip()
    if api_key and not api_key.startswith("gsk_your"):
        try:
            import aiohttp
            lang_label = (
                "natural Hinglish (Roman Hindi + simple English words)"
                if lang not in ("hindi", "hi", "hi-in", "english", "en", "en-in", "en-us")
                else ("simple Devanagari Hindi" if lang in ("hindi", "hi", "hi-in") else "simple English")
            )
            async with aiohttp.ClientSession() as session:
                async with session.post(
                    "https://api.groq.com/openai/v1/chat/completions",
                    headers={"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"},
                    json={
                        "model": os.getenv("GROQ_FAST_MODEL", "llama-3.1-8b-instant"),
                        "messages": [
                            {
                                "role": "system",
                                "content": f"Rewrite this kids-teacher message into {lang_label}. Keep it warm, short (1-2 sentences), and preserve any question/options.",
                            },
                            {"role": "user", "content": txt},
                        ],
                        "max_tokens": 140,
                        "temperature": 0.3,
                    },
                    timeout=aiohttp.ClientTimeout(total=5),
                ) as resp:
                    if resp.status == 200:
                        data = await resp.json()
                        rewritten = sanitize_kids_output((data["choices"][0]["message"]["content"] or "").strip())
                        if rewritten and check_language_consistency(rewritten, lang):
                            return rewritten
        except Exception:
            pass

    # Deterministic language fallback when LLM rewrite is unavailable: preserve content with target-language framing.
    if lang in ("hindi", "hi", "hi-in"):
        return f"चलो दोस्त! {txt}"
    if lang not in ("english", "en", "en-in", "en-us"):
        return f"Chalo champ! {txt} Kya pasand hai?"
    return txt


def extract_dynamic_choice_sheet(
    reply: str,
    language: str = "hinglish",
    turn_id: str = "",
    input_mode: str = "any",
    existing_sheet: Optional[Dict[str, Any]] = None,
) -> Optional[Dict[str, Any]]:
    """
    Universal AI Dynamic Bottom Sheet extractor.
    When Puruva AI asks a child to choose between 2+ options (e.g. 'Kahani sunein ya quiz khelein?',
    'Aage padhein ya naya topic?', 'Drawing karein ya game khelein?'), emits a structured
    `dynamic_choice` interactive_sheet payload usable identically in Voice and Chat.
    """
    if existing_sheet:
        return existing_sheet
    txt = (reply or "").strip()
    if not txt:
        return None
    low = txt.lower()

    is_choice_prompt = (
        "?" in txt
        or any(m in low for m in (" ya ", " or ", "chuno", "choose", "kya karein", "kya khelein", "konsa", "kaunsa"))
    )
    if not is_choice_prompt:
        return None

    lang = (language or "hinglish").strip().lower()
    matched: List[Dict[str, Any]] = []
    seen_ids = set()

    for opt_id, default_label, emoji, keywords in _CHOICE_CATALOG:
        if any(kw in low for kw in keywords):
            if opt_id in seen_ids:
                continue
            seen_ids.add(opt_id)
            if lang in ("english", "en", "en-in", "en-us"):
                lbl = _ENGLISH_LABELS.get(opt_id, default_label)
            elif lang in ("hindi", "hi", "hi-in"):
                lbl = _HINDI_LABELS.get(opt_id, default_label)
            else:
                lbl = default_label
            matched.append({
                "id": opt_id,
                "label": lbl,
                "emoji": emoji,
            })

    # If Puruva asks an open activity question ("aaj kya karein?", "kya karna hai?"),
    # surface the 4 core activity cards so the child can tap OR speak.
    open_choice_phrases = (
        "kya karein", "kya karna hai", "kya khelein", "kya sunein",
        "kya masti karein", "what shall we do", "what would you like",
    )
    if len(matched) < 2 and any(p in low for p in open_choice_phrases):
        for opt_id, default_label, emoji, _ in _CHOICE_CATALOG[:4]:
            if opt_id in seen_ids:
                continue
            seen_ids.add(opt_id)
            lbl = (
                _ENGLISH_LABELS.get(opt_id, default_label)
                if lang in ("english", "en", "en-in", "en-us")
                else (_HINDI_LABELS.get(opt_id, default_label) if lang in ("hindi", "hi", "hi-in") else default_label)
            )
            matched.append({"id": opt_id, "label": lbl, "emoji": emoji})

    # Need at least 2 distinct options to show a choice sheet
    if len(matched) < 2:
        return None

    title = (
        "Choose what to do next!"
        if lang in ("english", "en", "en-in", "en-us")
        else ("आगे क्या करें? चुनें!" if lang in ("hindi", "hi", "hi-in") else "Aage kya karein? Chuno!")
    )
    return {
        "type": "interactive_sheet",
        "component": "dynamic_choice",
        "sheet_id": f"choice_{uuid.uuid4().hex[:8]}",
        "turn_id": turn_id or uuid.uuid4().hex[:8],
        "title": title,
        "subtitle": txt[:140],
        "input_mode": input_mode or "any",
        "options": matched[:4],
    }


def build_quick_chips(
    interactive_sheet: Optional[Dict[str, Any]] = None,
    active_mode: str = "",
    language: str = "hinglish",
) -> List[Dict[str, str]]:
    """Build synchronized contextual quick chips for Flutter Chat."""
    if interactive_sheet and isinstance(interactive_sheet.get("options"), list):
        chips: List[Dict[str, str]] = []
        for opt in interactive_sheet["options"][:4]:
            if isinstance(opt, dict):
                emoji = str(opt.get("emoji") or "✨")
                label = str(opt.get("label") or opt.get("text") or "").strip()
                if label:
                    chips.append({"label": f"{emoji} {label}", "value": label})
        if chips:
            if len(chips) < 4:
                chips.append({"label": "🎁 Mystery", "value": "mystery"})
            return chips[:4]

    lang = (language or "hinglish").strip().lower()
    if lang in ("english", "en", "en-in", "en-us"):
        return [
            {"label": "🎯 Quiz", "value": "Let's play a quiz"},
            {"label": "📖 Story", "value": "Tell me a story"},
            {"label": "🧩 Puzzle", "value": "Let's solve a puzzle"},
            {"label": "🎁 Mystery", "value": "mystery"},
        ]
    return [
        {"label": "🎯 Quiz", "value": "Quiz khelein"},
        {"label": "📖 Kahani", "value": "Kahani sunao"},
        {"label": "🧩 Puzzle", "value": "Puzzle khelein"},
        {"label": "🎁 Mystery", "value": "mystery"},
    ]
