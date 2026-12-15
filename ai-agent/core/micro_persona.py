"""Per-item micro-persona prompt builder for Puruva Kids."""
from typing import Optional


def build_micro_persona_block(
    persona_hint: Optional[str],
    item_title: Optional[str] = None,
) -> str:
    """Format === ACTIVE MICRO-PERSONA === block for LLM system context."""
    hint = (persona_hint or "").strip()
    if not hint:
        return ""
    title_part = f" for '{item_title}'" if item_title else ""
    return (
        f"\n=== ACTIVE MICRO-PERSONA{title_part} ===\n"
        f"{hint}\n"
        "Always: (1) adopt this tone, (2) ask the child to speak/repeat/answer, "
        "(3) suggest the next logical activity when done.\n"
    )
