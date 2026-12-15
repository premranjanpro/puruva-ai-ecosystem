"""
context_engine/context_builder.py - Unified priority-budgeted system prompt assembler.
"""

from __future__ import annotations

from typing import Any, Dict, List


def assemble_context_blocks(
    persona_prompt: str,
    mode: str = "talk",
    memory_summary: str = "",
    vector_memories: Optional[List[Dict[str, Any]]] = None,
    adventure_context: str = "",
    rag_context: str = "",
    mcp_action_json: str = "",
) -> str:
    """
    Assemble system prompt blocks under strict priority character budgets:
      - Persona static rules: NEVER truncated
      - Mode + short instruction: <= 200 chars
      - Long-term / session memory summary: <= 300 chars
      - Vector conversation memories: <= 400 chars
      - Adventure context: <= 350 chars
      - RAG context: <= 600 chars
    """
    parts: List[str] = [
        persona_prompt,
        f"CURRENT WORKFLOW MODE: {mode}.",
        "Keep responses warm, natural, conversational (2-4 concise sentences), and interactive.",
    ]

    if memory_summary:
        parts.append(f"USER LONG-TERM MEMORY:\n{memory_summary.strip()[:300]}")

    if vector_memories:
        mem_lines = [f"- {m.get('text', '').strip()}" for m in vector_memories if m.get("text")]
        if mem_lines:
            joined = "\n".join(mem_lines)[:400]
            parts.append(f"RECALLED CONVERSATION MEMORIES:\n{joined}")

    if adventure_context:
        parts.append(f"ADVENTURE BRAIN CONTEXT:\n{adventure_context.strip()[:350]}")

    if rag_context:
        parts.append(f"RELEVANT KNOWLEDGE (RAG):\n{rag_context.strip()[:600]}")

    if mcp_action_json:
        parts.append(f"SUGGESTED INTERACTIVE ACTION (MCP):\n{mcp_action_json[:400]}")

    return "\n\n".join(parts)
