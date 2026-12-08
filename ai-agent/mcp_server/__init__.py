"""
mcp_server - Official FastMCP Tool Server for Puruva AI Platform.
"""

from mcp_server.puruva_mcp import mcp, search_knowledge, emit_godot_world_command, suggest_companion_activity

__all__ = [
    "mcp",
    "search_knowledge",
    "emit_godot_world_command",
    "suggest_companion_activity",
]
