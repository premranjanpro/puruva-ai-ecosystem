"""
events/data_channel.py - WebRTC Data Channel Subtitle / Caption Broadcaster.
Broadcasts real-time spoken text to web and mobile clients reliably.
"""

import json
import logging
import uuid
from collections import OrderedDict
from typing import Any, Awaitable, Callable, Dict, Optional
from livekit import rtc

logger = logging.getLogger("events.datachannel")


class CaptionBroadcaster:
    """Broadcasts user and agent captions over LiveKit room DataChannel."""

    @staticmethod
    async def broadcast(room: rtc.Room, role: str, text: str):
        if not text or not text.strip() or not room.local_participant:
            return

        clean = text.strip()
        # Ignore system prompt or memory injection text
        if clean.startswith("PAST USER MEMORY") or clean.startswith("System:"):
            return

        try:
            payload = json.dumps({
                "type": "caption",
                "role": role,
                "text": clean,
            }).encode("utf-8")
            await room.local_participant.publish_data(payload, reliable=True)
        except Exception as e:
            logger.debug(f"[CaptionBroadcaster] Caption publish notice: {e}")


class GodotDataChannelBridge:
    """Bidirectional reliable DataChannel bridge for Godot ↔ LiveKit Agent.

    Provides:
      - Outbound command tracking with correlation_id & seq
      - Bounded reconnect queue when local_participant is temporarily unavailable
      - Inbound event_id deduplication + automatic event_ack back to Flutter/Godot
    """

    MAX_SEEN_EVENT_IDS = 256
    MAX_PENDING_COMMANDS = 32

    def __init__(self) -> None:
        self._seq: int = 0
        self._seen_event_ids: OrderedDict[str, bool] = OrderedDict()
        self._pending_commands: Dict[str, Dict[str, Any]] = {}
        self._queued_outbound: list[Dict[str, Any]] = []

    async def send_godot_command(
        self,
        room: Optional[rtc.Room],
        command: Dict[str, Any],
        correlation_id: Optional[str] = None,
    ) -> str:
        cid = correlation_id or str(command.get("correlation_id") or uuid.uuid4().hex[:12])
        self._seq += 1
        packet = {
            **command,
            "correlation_id": cid,
            "seq": command.get("seq", self._seq),
        }
        self._pending_commands[cid] = packet

        if not room or not getattr(room, "local_participant", None):
            if len(self._queued_outbound) >= self.MAX_PENDING_COMMANDS:
                self._queued_outbound.pop(0)
            self._queued_outbound.append(packet)
            return cid

        try:
            await room.local_participant.publish_data(
                json.dumps(packet).encode("utf-8"),
                reliable=True,
            )
        except Exception as exc:
            logger.warning(f"[GodotDataChannel] Failed to publish command {cid}, queued: {exc}")
            if len(self._queued_outbound) >= self.MAX_PENDING_COMMANDS:
                self._queued_outbound.pop(0)
            self._queued_outbound.append(packet)
        return cid

    async def flush_pending(self, room: Optional[rtc.Room]) -> int:
        if not room or not getattr(room, "local_participant", None) or not self._queued_outbound:
            return 0
        flushed = 0
        pending = list(self._queued_outbound)
        self._queued_outbound.clear()
        for pkt in pending:
            try:
                await room.local_participant.publish_data(
                    json.dumps(pkt).encode("utf-8"),
                    reliable=True,
                )
                flushed += 1
            except Exception as exc:
                logger.warning(f"[GodotDataChannel] Re-queueing command on flush error: {exc}")
                self._queued_outbound.append(pkt)
        return flushed

    async def handle_incoming_packet(
        self,
        room: Optional[rtc.Room],
        payload: Dict[str, Any],
        on_godot_event: Optional[Callable[[Dict[str, Any]], Awaitable[None]]] = None,
    ) -> bool:
        p_type = str(payload.get("type") or "")
        if p_type == "action_ack":
            cid = str(payload.get("correlation_id") or "")
            if cid and cid in self._pending_commands:
                self._pending_commands.pop(cid, None)
            logger.debug(f"[GodotDataChannel] Received action_ack cid={cid} status={payload.get('status')}")
            return True

        if p_type == "godot_event":
            evt_id = str(payload.get("event_id") or payload.get("correlation_id") or "")
            if evt_id:
                if evt_id in self._seen_event_ids:
                    # Still send ack in case the previous ack was lost on reconnect
                    await self._send_event_ack(room, evt_id, "duplicate_ok")
                    return True
                self._seen_event_ids[evt_id] = True
                while len(self._seen_event_ids) > self.MAX_SEEN_EVENT_IDS:
                    self._seen_event_ids.popitem(last=False)
                await self._send_event_ack(room, evt_id, "ok")

            if on_godot_event is not None:
                await on_godot_event(payload)
            return True

        return False

    @staticmethod
    async def _send_event_ack(room: Optional[rtc.Room], event_id: str, status: str = "ok") -> None:
        if not room or not getattr(room, "local_participant", None):
            return
        try:
            ack = json.dumps({
                "type": "event_ack",
                "event_id": event_id,
                "status": status,
            }).encode("utf-8")
            await room.local_participant.publish_data(ack, reliable=True)
        except Exception as exc:
            logger.debug(f"[GodotDataChannel] event_ack publish notice: {exc}")
