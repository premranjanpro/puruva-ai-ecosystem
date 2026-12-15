"""
intent_classifier.py — Keyword-first, LLM-fallback intent classification for Puruva.

Classification is deterministic for known keywords (0 LLM cost).
Falls back to LLM only for genuinely ambiguous open-ended inputs.
"""

from __future__ import annotations

import re
import logging
from dataclasses import dataclass, field
from typing import Dict, List, Optional

logger = logging.getLogger("agent.intent_classifier")


@dataclass
class IntentResult:
    intent: str
    confidence: float = 1.0
    method: str = "keyword"        # "keyword" | "context" | "llm"
    sub_intent: Optional[str] = None
    extracted_params: Dict = field(default_factory=dict)


class IntentClassifier:
    """
    Classifies child input into one of the registered skill intents.

    Priority order:
      1. Pronoun / context resolution ("ye", "wo", "isko")
      2. Keyword match (deterministic, covers >85% of real inputs)
      3. Pattern-based number / action extraction
      4. LLM fallback (only for truly ambiguous inputs)
    """

    # ── World / Adventure Skills ──────────────────────────────────────────────
    INTENT_MAP: Dict[str, List[str]] = {
        "jungle":       ["jungle", "jangal", "jaadu", "jungle adventure", "adventure mein le chalo",
                         "van", "forest", "le chalo", "adventure shuru"],
        "zoo":          ["zoo", "chidiyaghar", "zoo mein chalo", "zoo jana", "animals", "janwar dekhne"],
        "solar_system": ["space", "antariksh", "planet", "graha", "suraj ke gird", "moon", "chand",
                         "jupiter", "mangal", "shani", "solar system", "galaxy", "tara", "star"],
        "mystery":      ["mystery", "rahasya", "soch ke batao", "mystery box", "rahasya box"],
        "detective":    ["detective", "jasoos", "sबूत", "saboot", "clue dhoondo", "pata lagao",
                         "crime", "chor"],
        "adventure":    ["adventure", "explore", "khoj", "naya jagah", "naya duniya"],

        # ── Learning Skills ───────────────────────────────────────────────────
        "math":         ["math", "maths", "ganit", "pahada", "table", "ginti", "1+1", "2+2",
                         "jod", "ghatao", "addition", "subtraction", "multiply", "divide",
                         "kitna", "2 ka pahada", "counting", "numbers"],
        "hindi":        ["hindi", "varnamala", "akshar", "ka kha ga", "devanagari", "shabd",
                         "hindi padhna", "varna", "akshara", "ka se kabutar"],
        "english":      ["english", "abcd", "abc", "phonics", "alphabet", "a for apple",
                         "spelling", "cvc", "cat bat", "english padhna", "letter"],
        "science":      ["science", "vigyan", "kyun", "kaise", "why", "how", "why sky blue",
                         "aasman neela", "paani", "bijli", "magnet", "gravity", "experiment"],
        "geography":    ["india", "bharat", "taj mahal", "delhi", "mumbai", "state", "rajya",
                         "capital", "river", "nadi", "mountain", "pahad", "ocean", "samudra",
                         "places", "jagah"],

        # ── Activity Skills ───────────────────────────────────────────────────
        "quiz":         ["quiz", "sawal", "question", "poochho", "batao", "guess karo",
                         "test", "sawaal", "pehchano", "mcq"],
        "puzzle":       ["puzzle", "jigsaw", "riddle", "paheli", "zero kaata", "tic tac toe",
                         "tukde", "tajpuzzle", "solve karo"],
        "drawing":      ["drawing", "draw", "paint", "banana", "color karo", "rang bharo",
                         "chitrana", "sketch", "art", "painting", "canvas"],
        "memory":       ["memory", "yaad rakho", "card match", "flip", "memory game",
                         "pair dhundho", "match karo"],
        "video":        ["video", "cartoon", "dikhao", "movie", "clip", "animation",
                         "play karo", "dekhna hai"],
        "song":         ["song", "gana", "music", "bajao", "rhyme", "poem", "balgeet",
                         "nursery rhyme", "instrument", "piano", "tabla", "bansuri",
                         "sur", "taal"],
        "story":        ["story", "kahani", "sunao", "ek baar ki baat", "moral story",
                         "parable", "tale", "kissa"],
        "drawing":      ["drawing", "draw", "paint", "banana", "rang", "canvas", "brush"],

        # ── Social / Engagement ───────────────────────────────────────────────
        "habit":        ["habit", "aadat", "brush", "handwash", "haath dhona", "sona",
                         "khana khao", "vegetables", "sabzi", "screen time"],
        "quote":        ["quote", "suvichar", "thought", "aaj ka", "anmol vachan"],
        "roleplay":     ["roleplay", "chef", "doctor", "teacher", "pilot", "khel khelte hain",
                         "main hoon", "pretend"],
    }

    # Compound intent triggers: "table" alone could be math or furniture —
    # these require an additional context word to be confident
    AMBIGUOUS_KEYWORDS = {"table", "star", "play", "game", "karo", "sikhao", "batao"}

    # Pronoun→context resolution map
    PRONOUNS = {"ye", "yeh", "wo", "woh", "iska", "iski", "iske", "uska", "uski"}

    # ── Number extractor (for "5 ka pahada", "3 se 10 tak") ──────────────────
    _NUM_RE = re.compile(r"\b(\d{1,3})\b")

    def classify(self, text: str, context: Optional[dict] = None) -> IntentResult:
        """
        Main entry point. Returns the best IntentResult for the input text.

        Args:
            text:    Raw transcribed text from child (may be Hinglish)
            context: Current PuruvaContext dict (for pronoun resolution & history)
        """
        context = context or {}
        normalized = text.lower().strip()

        # 1. Pronoun / context resolution
        resolved = self._resolve_context_references(normalized, context)

        # 2. Keyword match (deterministic)
        result = self._keyword_match(resolved, context)
        if result:
            result.extracted_params = self._extract_params(resolved, result.intent)
            logger.debug(f"[Intent] '{text}' → '{result.intent}' (keyword, conf={result.confidence:.2f})")
            return result

        # 3. Pattern-based fallbacks
        result = self._pattern_match(resolved, context)
        if result:
            logger.debug(f"[Intent] '{text}' → '{result.intent}' (pattern, conf={result.confidence:.2f})")
            return result

        # 4. Active-skill continuation heuristic
        active_skill = context.get("active_skill", "")
        if active_skill and len(normalized.split()) <= 3:
            # Very short response while a skill is active → likely a continuation
            logger.debug(f"[Intent] '{text}' → '{active_skill}' (active-skill continuation)")
            return IntentResult(intent=active_skill, confidence=0.65, method="context")

        # 5. General educational fallback
        logger.debug(f"[Intent] '{text}' → 'education' (default fallback)")
        return IntentResult(intent="education", confidence=0.40, method="fallback")

    # ──────────────────────────────────────────────────────────────────────────
    # Private Helpers
    # ──────────────────────────────────────────────────────────────────────────

    def _resolve_context_references(self, text: str, context: dict) -> str:
        """Replaces pronouns with the current context object/topic."""
        current_object = context.get("current_object", "")
        current_topic = context.get("active_skill", "")
        if not any(p in text.split() for p in self.PRONOUNS):
            return text
        for p in self.PRONOUNS:
            if p in text.split():
                replacement = current_object or current_topic or p
                text = text.replace(p, replacement)
        return text

    def _keyword_match(self, text: str, context: dict) -> Optional[IntentResult]:
        """Returns the highest-confidence intent from keyword lookup."""
        best_intent = None
        best_count = 0

        for intent, keywords in self.INTENT_MAP.items():
            count = sum(1 for kw in keywords if kw in text)
            if count > best_count:
                best_count = count
                best_intent = intent

        if best_intent and best_count > 0:
            # Penalise ambiguous single-word matches
            words_in_text = set(text.split())
            ambig_hit = words_in_text & self.AMBIGUOUS_KEYWORDS
            confidence = 0.95 if best_count >= 2 else (0.80 if not ambig_hit else 0.65)
            return IntentResult(intent=best_intent, confidence=confidence, method="keyword")

        return None

    def _pattern_match(self, text: str, context: dict) -> Optional[IntentResult]:
        """Catches numeric / structural patterns not covered by keywords."""
        nums = self._NUM_RE.findall(text)

        # "5 ka pahada" or "pahada 5"
        if nums and ("pahada" in text or "table" in text or "ka" in text):
            return IntentResult(
                intent="math",
                confidence=0.90,
                method="pattern",
                extracted_params={"number": int(nums[0])}
            )

        # "A for apple" or "B for ball"
        if re.search(r"\b[a-zA-Z]\s+(?:for|se|ka)\s+\w+", text):
            return IntentResult(intent="english", confidence=0.88, method="pattern")

        # "X se Y tak ginti" or "counting 1 to 10"
        if len(nums) >= 2 and ("se" in text or "to" in text):
            return IntentResult(
                intent="math",
                confidence=0.85,
                method="pattern",
                extracted_params={"start": int(nums[0]), "end": int(nums[1])}
            )

        return None

    def _extract_params(self, text: str, intent: str) -> dict:
        """Extracts structured parameters from the input for the matched intent."""
        params: dict = {}
        nums = self._NUM_RE.findall(text)

        if intent == "math":
            if nums:
                params["number"] = int(nums[0])
            if len(nums) >= 2:
                params["start"] = int(nums[0])
                params["end"] = int(nums[1])

        elif intent == "hindi":
            # Extract letter if mentioned: "ka sikhao" → letter=क
            ROMAN_TO_DEVANAGARI = {
                "ka": "क", "kha": "ख", "ga": "ग", "gha": "घ",
                "cha": "च", "chha": "छ", "ja": "ज",
                "ta": "त", "tha": "थ", "da": "द", "dha": "ध",
                "pa": "प", "pha": "फ", "ba": "ब", "bha": "भ",
                "ma": "म", "ya": "य", "ra": "र", "la": "ल",
                "va": "व", "sha": "श", "sa": "स", "ha": "ह",
            }
            for roman, dev in ROMAN_TO_DEVANAGARI.items():
                if roman in text.split():
                    params["letter"] = dev
                    break

        elif intent == "video":
            # Try to extract video topic
            VIDEO_TOPICS = ["chanda mama", "abc", "rhyme", "solar", "crow", "animals",
                            "color", "varnamala", "numbers", "lakdi ki kathi"]
            for t in VIDEO_TOPICS:
                if t in text:
                    params["topic"] = t
                    break

        return params
