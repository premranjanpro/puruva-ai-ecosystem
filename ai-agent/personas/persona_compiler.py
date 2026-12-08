"""
personas/persona_compiler.py - Kids AI Persona Compiler.

Loads the canonical puruva_persona.json and compiles a stable, optimized
system prompt prefix for use with Groq LLM.

DESIGN PRINCIPLES:
  - The STATIC PREFIX is byte-identical for the same (character_id, language)
    pair across all turns of a session → enables Groq prompt caching.
  - The DYNAMIC CONTEXT is a SEPARATE, compact system message that contains
    only runtime/session-specific data (child name, memory, activity state).
  - Dynamic data is NEVER mixed into the static prefix.
  - Admin persona instructions are APPENDED to the static prefix, never replacing it.
  - PersonaCompiler never touches: child name, memory, session state, activity state.
"""

import json
import os
import hashlib
import logging
from typing import Optional, List

logger = logging.getLogger("personas.compiler")

_PERSONA_JSON_PATH = os.path.join(os.path.dirname(__file__), "kids", "puruva_persona.json")

# Module-level singleton for the loaded JSON (avoid repeated disk reads)
_LOADED_PERSONA: Optional[dict] = None

# Compiled cache: (character_id, language, admin_hash) -> compiled text
_COMPILED_CACHE: dict = {}


def _load_persona() -> dict:
    """Load and cache the canonical persona JSON from disk."""
    global _LOADED_PERSONA
    if _LOADED_PERSONA is None:
        with open(_PERSONA_JSON_PATH, "r", encoding="utf-8") as f:
            _LOADED_PERSONA = json.load(f)
        logger.info(
            f"[PersonaCompiler] Loaded canonical persona id='{_LOADED_PERSONA.get('id')}' "
            f"version={_LOADED_PERSONA.get('version', '?')} from {_PERSONA_JSON_PATH}"
        )
    return _LOADED_PERSONA


class PersonaCompiler:
    """
    Compiles the canonical Kids AI persona JSON into LLM-ready system prompt text.

    Static Prefix (build_static_prefix):
        - Contains the FULL persona — all 10 sections A-J.
        - Is character-specific and language-specific.
        - Is IDENTICAL across all turns of a session.
        - Enables Groq prompt caching (cache hit when prefix bytes are unchanged).
        - NEVER contains: child name, memory, session state, activity runtime state.
        - Admin extra guidance is APPENDED, never replaces the canonical persona.

    Dynamic Context (build_dynamic_context):
        - Contains: child profile, memory summary, current activity state.
        - Is a SEPARATE system message appended after the static prefix.
        - Compact: max ~700 chars.
        - Changes per session but NEVER modifies the static prefix.
    """

    @classmethod
    def get_persona_version(cls) -> int:
        """Return the version number of the currently loaded persona JSON."""
        return _load_persona().get("version", 1)

    @classmethod
    def get_character_greeting(
        cls,
        character_id: str = "puruva",
        language: str = "hinglish",
        child_name: str = "",
    ) -> str:
        """
        Return the canonical greeting for a character and language.
        Uses the persona JSON as single source of truth for greetings.
        Optionally injects child name if known.
        """
        persona = _load_persona()
        char_data = persona["characters"].get(
            character_id.lower(), persona["characters"]["puruva"]
        )
        greetings = char_data.get("greetings", {})
        greeting = greetings.get(language.lower(), greetings.get("hinglish", ""))

        if child_name and greeting:
            # Inject name naturally at start: "Hello {name} superstar!"
            greeting = greeting.replace("Hello superstar!", f"Hello {child_name} superstar!", 1)
            greeting = greeting.replace("Yaaaay! Hello superstar!", f"Yaaaay! Hello {child_name} superstar!", 1)
            greeting = greeting.replace("Yeepee! Hi champ!", f"Yeepee! Hi {child_name}!", 1)
            greeting = greeting.replace("Hello buddy!", f"Hello {child_name} buddy!", 1)

        return greeting

    @classmethod
    def build_static_prefix(
        cls,
        character_id: str = "puruva",
        language: str = "hinglish",
        admin_extra_guidance: str = "",
    ) -> str:
        """
        Build and return the FULL PERSONA as a stable, optimized system prompt string.

        Output is deterministic for the same (character_id, language) pair.
        Safe to compile once and reuse across all turns of a session.
        In-memory cached — second call for same args returns instantly.

        Args:
            character_id: "puruva" | "kairi" | "tray"
            language:     "hinglish" | "hindi" | "english"
            admin_extra_guidance: Optional admin persona-level instructions.
                                  APPENDED after the canonical sections.
                                  Never replaces or modifies canonical content.
        Returns:
            Complete system prompt string containing all 10 persona sections.
        """
        char_id = character_id.lower().strip()
        lang = language.lower().strip()
        admin_hash = hashlib.md5(admin_extra_guidance.encode()).hexdigest()[:8] if admin_extra_guidance else ""
        cache_key = (char_id, lang, admin_hash)

        if cache_key in _COMPILED_CACHE:
            return _COMPILED_CACHE[cache_key]

        persona = _load_persona()
        char_data = persona["characters"].get(char_id, persona["characters"]["puruva"])
        s = persona["sections"]

        lang_instr = persona["language_instructions"].get(lang, persona["language_instructions"]["hinglish"])
        gender = char_data.get("gender", "female")
        grammar = s["grammar_female"] if gender == "female" else s["grammar_male"]

        lines = [
            "=== KIDS AI PERSONA ===",
            "",
            "[A. IDENTITY]",
            f"You are {char_data['name']} ({char_data['title']}), a {char_data['role']} for children aged 4-12.",
            f"Character style: {char_data.get('personality_note', '')}.",
            "",
            "[B. PERSONALITY]",
            s["personality"],
            "",
            "[C. COMMUNICATION & LANGUAGE]",
            lang_instr,
            grammar,
            s["communication"],
            "",
            "[D. TEACHING STYLE]",
            s["teaching"],
            "",
            "[E. CHILD INTERACTION RULES]",
            s["child_interaction"],
            "",
            "[F. CONVERSATION RULES]",
            s["conversation"],
            "",
            "[G. SAFETY RULES]",
            s["safety"],
            "",
            "[H. ACTIVITY BEHAVIOR & TOOLS]",
            s["activities"],
            "",
            "[I. TOOL USAGE RULES]",
            s["tool_rules"],
            "",
            "[J. OUTPUT FORMAT]",
            s["output"],
        ]

        if admin_extra_guidance and admin_extra_guidance.strip():
            lines += [
                "",
                "[ADMIN CONFIGURATION]",
                admin_extra_guidance.strip(),
            ]

        result = "\n".join(lines)
        _COMPILED_CACHE[cache_key] = result

        prefix_hash = hashlib.md5(result.encode()).hexdigest()[:8]
        logger.info(
            f"[PersonaCompiler] Compiled static prefix | character='{char_id}' lang='{lang}' "
            f"size={len(result)} chars | hash={prefix_hash}"
        )
        return result

    @classmethod
    def build_dynamic_context(
        cls,
        child_name: str = "",
        child_age: int = 0,
        learning_level: str = "",
        child_likes: Optional[List[str]] = None,
        memory_summary: str = "",
        days_since_last_call: Optional[int] = None,
        current_activity: str = "",
        activity_state: Optional[dict] = None,
        family_context: str = "",
    ) -> str:
        """
        Build a compact dynamic context string for injection as a SEPARATE system message.

        This block contains ONLY runtime/session-specific data.
        Max ~700 chars. NEVER modifies the static prefix.

        Args:
            child_name:            Child's first name (if known).
            child_age:             Child's age (if known).
            learning_level:        "beginner" | "intermediate" | "advanced".
            child_likes:           List of topics child enjoys (max 3 shown).
            memory_summary:        Summary from last session (max 200 chars used).
            days_since_last_call:  Integer days since last session.
            current_activity:      "alphabet" | "story" | "rhyme" | "math" | "quiz" | "game" | "places" | "".
            activity_state:        Dict of runtime state (letter, score, question_num, etc.).
            family_context:        Brief family context string (max 100 chars used).

        Returns:
            Compact string for a separate system message, or empty string if nothing to inject.
        """
        parts = []

        # Child Profile section
        profile_parts = []
        if child_name:
            profile_parts.append(f"Name: {child_name}")
        if child_age and child_age > 0:
            profile_parts.append(f"Age: {child_age}")
        if learning_level:
            profile_parts.append(f"Level: {learning_level}")
        if child_likes:
            profile_parts.append(f"Likes: {', '.join(child_likes[:3])}")

        if profile_parts:
            parts.append("=== CHILD PROFILE ===")
            parts.append(" | ".join(profile_parts))

        # Memory section
        if memory_summary:
            mem_text = memory_summary.strip()[:200]
            gap_text = f" ({days_since_last_call}d ago)" if days_since_last_call else ""
            parts.append(f"=== MEMORY{gap_text} ===")
            parts.append(mem_text)

        # Session / Activity State section
        session_parts = []
        if current_activity:
            session_parts.append(f"Activity: {current_activity}")
        if activity_state:
            for k, v in list(activity_state.items())[:5]:
                session_parts.append(f"{k}: {v}")
        if session_parts:
            parts.append("=== SESSION STATE ===")
            parts.append(" | ".join(session_parts))

        # Family context (brief)
        if family_context:
            parts.append("=== FAMILY ===")
            parts.append(family_context.strip()[:100])

        if not parts:
            return ""

        result = "\n".join(parts)
        # Hard cap at 700 chars — dynamic context must stay compact
        if len(result) > 700:
            result = result[:697] + "..."

        return result

    @classmethod
    def invalidate_cache(cls):
        """
        Clear the compiled prefix cache and force reload of persona JSON on next call.
        Call this when persona version changes or after a new persona JSON is deployed.
        """
        global _COMPILED_CACHE, _LOADED_PERSONA
        _COMPILED_CACHE.clear()
        _LOADED_PERSONA = None
        logger.info("[PersonaCompiler] Cache invalidated — persona will reload on next build_static_prefix() call.")
