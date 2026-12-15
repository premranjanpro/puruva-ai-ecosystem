"""
mcp_server/tool_client.py - Decoupled MCP ToolExecutor & Client Adapters.

Provides a stable typed interface (`ToolExecutor`) so LangGraph workflows and
voice agents invoke tools through MCP discovery/invocation contracts rather
than tightly importing server implementation functions.
"""

from __future__ import annotations

import asyncio
import json
import logging
import os
import sys
import time
import uuid
from abc import ABC, abstractmethod
from pathlib import Path
from typing import Any, Dict, List, Optional

logger = logging.getLogger("mcp.tool_client")

ALLOWED_GODOT_WORLDS = frozenset({
    "zoo",
    "jungle",
    "space",
    "science",
    "museum",
    "water_park",
    "india",
    "school",
    "park",
    "city",
    "hill_station",
})

ALLOWED_GODOT_ACTIONS = frozenset({
    "enter_world",
    "focus_target",
    "play_animation",
    "ask_object_question",
    "celebrate",
})


def validate_godot_payload(payload: Dict[str, Any], correlation_id: str) -> Dict[str, Any]:
    """Validate and normalize a versioned Godot action payload against the allowlist."""
    world = str(payload.get("world") or "zoo").strip().lower()
    if world not in ALLOWED_GODOT_WORLDS:
        raise ValueError(f"Unsupported Godot world '{world}'")

    action = str(payload.get("type") or "enter_world").strip().lower()
    if action not in ALLOWED_GODOT_ACTIONS:
        action = "enter_world"

    return {
        "schema_version": "1.0",
        "correlation_id": correlation_id,
        "type": action,
        "world": world,
        "destination": str(payload.get("destination") or "main_plaza"),
        "character": str(payload.get("character") or "puruva"),
        "emotion": str(payload.get("emotion") or "excited"),
    }


class ToolExecutor(ABC):
    """Typed interface for tool discovery and invocation."""

    @abstractmethod
    async def list_tools(self) -> List[str]:
        """Return discovered tool names."""

    @abstractmethod
    async def call_tool(
        self,
        tool_name: str,
        arguments: Dict[str, Any],
        correlation_id: Optional[str] = None,
        timeout_sec: float = 4.0,
    ) -> Dict[str, Any]:
        """Execute a tool by name with schema-validated arguments."""


class McpStdioToolClient(ToolExecutor):
    """Real MCP client connecting to mcp_server/puruva_mcp.py over stdio transport."""

    def __init__(self, server_script: Optional[str] = None) -> None:
        default_script = str(Path(__file__).resolve().parent / "puruva_mcp.py")
        self._server_script = server_script or default_script
        self._agent_root = str(Path(__file__).resolve().parents[1])

    async def _with_session(self, fn):
        from mcp import ClientSession, StdioServerParameters
        from mcp.client.stdio import stdio_client

        env = dict(os.environ)
        env["PYTHONPATH"] = self._agent_root + os.pathsep + env.get("PYTHONPATH", "")
        params = StdioServerParameters(
            command=sys.executable,
            args=[self._server_script],
            env=env,
        )
        async with stdio_client(params) as (read_stream, write_stream):
            async with ClientSession(read_stream, write_stream) as session:
                await session.initialize()
                return await fn(session)

    async def list_tools(self) -> List[str]:
        async def _discover(session):
            result = await session.list_tools()
            return [t.name for t in result.tools]

        return await asyncio.wait_for(self._with_session(_discover), timeout=6.0)

    async def call_tool(
        self,
        tool_name: str,
        arguments: Dict[str, Any],
        correlation_id: Optional[str] = None,
        timeout_sec: float = 5.0,
    ) -> Dict[str, Any]:
        cid = correlation_id or uuid.uuid4().hex[:12]

        async def _invoke(session):
            res = await session.call_tool(tool_name, arguments=arguments)
            text_parts = [
                getattr(c, "text", "")
                for c in (res.content or [])
                if getattr(c, "type", "text") == "text"
            ]
            raw = "\n".join(p for p in text_parts if p).strip()
            parsed = json.loads(raw) if raw.startswith("{") else {"raw": raw}
            if tool_name == "emit_godot_world_command" and isinstance(parsed, dict):
                return validate_godot_payload(parsed, cid)
            if isinstance(parsed, dict):
                parsed.setdefault("correlation_id", cid)
            return parsed

        return await asyncio.wait_for(self._with_session(_invoke), timeout=timeout_sec)


class InProcessMcpToolClient(ToolExecutor):
    """In-process MCP server registry adapter for fast calls & deterministic unit tests."""

    async def list_tools(self) -> List[str]:
        from mcp_server.puruva_mcp import mcp

        tools = await mcp.list_tools()
        return [t.name for t in tools]

    async def call_tool(
        self,
        tool_name: str,
        arguments: Dict[str, Any],
        correlation_id: Optional[str] = None,
        timeout_sec: float = 4.0,
    ) -> Dict[str, Any]:
        from mcp_server.puruva_mcp import mcp

        cid = correlation_id or uuid.uuid4().hex[:12]
        result = await asyncio.wait_for(mcp.call_tool(tool_name, arguments), timeout=timeout_sec)
        # MCPServer.call_tool returns CallToolResult(.content=[TextContent(...)]) or tuple/list
        content_items = getattr(result, "content", None)
        if content_items is None:
            content_items = result[0] if isinstance(result, tuple) else result
        raw = ""
        for item in content_items or []:
            txt = getattr(item, "text", None)
            if txt:
                raw = txt
                break
        if not raw and isinstance(result, str):
            raw = result
        parsed = json.loads(raw) if raw.strip().startswith("{") else {"raw": raw}
        if tool_name == "emit_godot_world_command" and isinstance(parsed, dict):
            return validate_godot_payload(parsed, cid)
        if isinstance(parsed, dict):
            parsed.setdefault("correlation_id", cid)
        return parsed


class ResilientMcpToolClient(ToolExecutor):
    """Tries real MCP stdio client when enabled, falling back cleanly to in-process MCP server."""

    def __init__(self, use_stdio: Optional[bool] = None) -> None:
        if use_stdio is None:
            use_stdio = os.getenv("PURUVA_MCP_TRANSPORT", "inprocess").strip().lower() == "stdio"
        self._stdio = McpStdioToolClient() if use_stdio else None
        self._local = InProcessMcpToolClient()
        self._tools_cache: Optional[List[str]] = None
        self._tools_cache_at: float = 0.0

    async def list_tools(self) -> List[str]:
        now = time.monotonic()
        if self._tools_cache is not None and (now - self._tools_cache_at) < 60.0:
            return list(self._tools_cache)
        if self._stdio is not None:
            try:
                tools = await self._stdio.list_tools()
                self._tools_cache = list(tools)
                self._tools_cache_at = now
                return tools
            except Exception as exc:
                logger.warning(f"[MCP] Stdio discovery fallback to in-process: {exc}")
        tools = await self._local.list_tools()
        self._tools_cache = list(tools)
        self._tools_cache_at = now
        return tools

    async def call_tool(
        self,
        tool_name: str,
        arguments: Dict[str, Any],
        correlation_id: Optional[str] = None,
        timeout_sec: float = 4.0,
    ) -> Dict[str, Any]:
        if self._stdio is not None:
            try:
                return await self._stdio.call_tool(
                    tool_name, arguments, correlation_id=correlation_id, timeout_sec=timeout_sec
                )
            except Exception as exc:
                logger.warning(f"[MCP] Stdio call '{tool_name}' fallback to in-process: {exc}")
        return await self._local.call_tool(
            tool_name, arguments, correlation_id=correlation_id, timeout_sec=timeout_sec
        )


_DEFAULT_CLIENT: Optional[ToolExecutor] = None


def get_default_tool_client() -> ToolExecutor:
    global _DEFAULT_CLIENT
    if _DEFAULT_CLIENT is None:
        _DEFAULT_CLIENT = ResilientMcpToolClient()
    return _DEFAULT_CLIENT
