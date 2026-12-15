"""Dynamic Context + Tool Selection Engine for Puruva AI."""

from context_engine.answer_cache import build_scope_hash, is_eligible_for_cache, lookup_cache, store_cache_async
from context_engine.context_builder import assemble_context_blocks
from context_engine.flags import ContextFlags, get_flags
from context_engine.memory_store import extract_memory_candidates, record_memory_async, search_memories
from context_engine.tool_catalog import ToolCatalog, get_tool_catalog
from context_engine.tool_selector import ToolSubsetContext, select_tools_for_turn
from context_engine.turn_embedder import embed_turn_once

__all__ = [
    "ContextFlags",
    "get_flags",
    "ToolCatalog",
    "get_tool_catalog",
    "ToolSubsetContext",
    "select_tools_for_turn",
    "embed_turn_once",
    "build_scope_hash",
    "is_eligible_for_cache",
    "lookup_cache",
    "store_cache_async",
    "extract_memory_candidates",
    "record_memory_async",
    "search_memories",
    "assemble_context_blocks",
]
