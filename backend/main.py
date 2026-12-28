"""Mahayudha Multiplayer & SFX Proxy Backend (Google Cloud Run-ready).

Provides:
- GET  /health                    Health & capability status
- POST /api/rooms                 Create a 2-player friendly battle room
- GET  /api/rooms/{code}          Inspect room status & players
- POST /api/rooms/{code}/join     Pre-register player 2 into a room
- WS   /ws/{code}/{player_id}     Real-time bidirectional match sync
- POST /api/sfx/generate          Env-configured SFX generation proxy with procedural fallback
"""

from __future__ import annotations

import asyncio
import json
import os
import secrets
import string
import time
import urllib.error
import urllib.request
from contextlib import asynccontextmanager
from dataclasses import dataclass, field
from datetime import datetime, timezone
from typing import Any, Optional

from fastapi import FastAPI, HTTPException, Response, WebSocket, WebSocketDisconnect
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

ROOM_CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
ROOM_CODE_LENGTH = 6
MAX_PLAYERS_PER_ROOM = 2
ROOM_TTL_SECONDS = 3600  # 1 hour inactivity cleanup


def _utc_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def _generate_room_code(existing: set[str]) -> str:
    for _ in range(64):
        code = "".join(secrets.choice(ROOM_CODE_ALPHABET) for _ in range(ROOM_CODE_LENGTH))
        if code not in existing:
            return code
    return "".join(secrets.choice(string.ascii_uppercase + string.digits) for _ in range(8))


def _generate_player_id() -> str:
    return "p_" + secrets.token_hex(4)


def _sfx_api_key() -> str:
    return os.environ.get("SFX_API_KEY", "").strip()


def _sfx_api_provider() -> str:
    return os.environ.get("SFX_API_PROVIDER", "elevenlabs").strip().lower() or "elevenlabs"


@dataclass
class PlayerSlot:
    player_id: str
    player_name: str = "Warrior"
    character_id: str = "arjuna"
    astra_ids: list[str] = field(default_factory=list)
    is_host: bool = False
    ready: bool = False
    connected: bool = False
    rematch_requested: bool = False
    ws: Optional[WebSocket] = None

    def public_info(self) -> dict[str, Any]:
        return {
            "player_id": self.player_id,
            "player_name": self.player_name,
            "character_id": self.character_id,
            "astra_ids": list(self.astra_ids),
            "is_host": self.is_host,
            "ready": self.ready,
            "connected": self.connected,
        }


@dataclass
class BattleRoom:
    room_code: str
    created_at: float = field(default_factory=time.time)
    last_activity: float = field(default_factory=time.time)
    status: str = "waiting"  # waiting | full | active | finished
    players: dict[str, PlayerSlot] = field(default_factory=dict)
    match_started_at: Optional[float] = None
    last_winner_id: Optional[str] = None

    def touch(self) -> None:
        self.last_activity = time.time()

    def connected_count(self) -> int:
        return sum(1 for p in self.players.values() if p.connected)

    def refresh_status(self) -> None:
        if self.status in ("active", "finished"):
            return
        if len(self.players) >= MAX_PLAYERS_PER_ROOM:
            self.status = "full"
        else:
            self.status = "waiting"

    def snapshot(self) -> dict[str, Any]:
        return {
            "room_code": self.room_code,
            "status": self.status,
            "player_count": len(self.players),
            "connected_count": self.connected_count(),
            "max_players": MAX_PLAYERS_PER_ROOM,
            "players": [p.public_info() for p in self.players.values()],
            "created_at": datetime.fromtimestamp(self.created_at, tz=timezone.utc).isoformat(),
            "match_started_at": (
                datetime.fromtimestamp(self.match_started_at, tz=timezone.utc).isoformat()
                if self.match_started_at
                else None
            ),
            "last_winner_id": self.last_winner_id,
        }


class RoomManager:
    def __init__(self) -> None:
        self.rooms: dict[str, BattleRoom] = {}
        self.lock = asyncio.Lock()

    def cleanup_stale(self) -> int:
        now = time.time()
        stale = [
            code
            for code, room in self.rooms.items()
            if room.connected_count() == 0 and (now - room.last_activity) > ROOM_TTL_SECONDS
        ]
        for code in stale:
            del self.rooms[code]
        return len(stale)

    async def create_room(
        self, player_name: str, character_id: str, astra_ids: list[str]
    ) -> tuple[BattleRoom, PlayerSlot]:
        async with self.lock:
            self.cleanup_stale()
            code = _generate_room_code(set(self.rooms.keys()))
            player_id = _generate_player_id()
            host = PlayerSlot(
                player_id=player_id,
                player_name=(player_name or "Host Warrior")[:32],
                character_id=(character_id or "arjuna")[:32],
                astra_ids=[str(a)[:32] for a in astra_ids[:5]],
                is_host=True,
                ready=False,
                connected=False,
            )
            room = BattleRoom(room_code=code, players={player_id: host})
            self.rooms[code] = room
            return room, host

    async def get_room(self, code: str) -> Optional[BattleRoom]:
        async with self.lock:
            return self.rooms.get(code.upper())

    async def register_joiner(
        self, code: str, player_name: str, character_id: str, astra_ids: list[str]
    ) -> tuple[BattleRoom, PlayerSlot]:
        async with self.lock:
            room = self.rooms.get(code.upper())
            if room is None:
                raise HTTPException(status_code=404, detail="Room not found")
            if len(room.players) >= MAX_PLAYERS_PER_ROOM:
                raise HTTPException(status_code=409, detail="Room is full")
            player_id = _generate_player_id()
            joiner = PlayerSlot(
                player_id=player_id,
                player_name=(player_name or "Challenger")[:32],
                character_id=(character_id or "karna")[:32],
                astra_ids=[str(a)[:32] for a in astra_ids[:5]],
                is_host=False,
                ready=False,
                connected=False,
            )
            room.players[player_id] = joiner
            room.refresh_status()
            room.touch()
            return room, joiner

    async def remove_if_empty(self, code: str) -> None:
        async with self.lock:
            room = self.rooms.get(code.upper())
            if room is None:
                return
            if room.connected_count() == 0 and (time.time() - room.last_activity) > 10:
                del self.rooms[code.upper()]


manager = RoomManager()


@asynccontextmanager
async def lifespan(_app: FastAPI):
    yield
    manager.rooms.clear()


app = FastAPI(
    title="Mahayudha Multiplayer Backend",
    description="Real-time WebSocket room relay and SFX proxy for Mahayudha (Kurukshetra Archery Duel).",
    version="1.0.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


class CreateRoomRequest(BaseModel):
    player_name: str = Field(default="Arjuna Player", max_length=32)
    character_id: str = Field(default="arjuna", max_length=32)
    astra_ids: list[str] = Field(
        default_factory=lambda: [
            "agneyastra",
            "varunastra",
            "nagastra",
            "indrastra",
            "brahmastra",
        ],
        max_length=5,
    )


class JoinRoomRequest(BaseModel):
    player_name: str = Field(default="Karna Player", max_length=32)
    character_id: str = Field(default="karna", max_length=32)
    astra_ids: list[str] = Field(
        default_factory=lambda: [
            "agneyastra",
            "varunastra",
            "nagastra",
            "indrastra",
            "brahmastra",
        ],
        max_length=5,
    )


class SfxGenerateRequest(BaseModel):
    sound_id: str = Field(min_length=1, max_length=64)
    prompt: str = Field(min_length=1, max_length=300)
    duration_seconds: float = Field(default=1.5, ge=0.2, le=10.0)


@app.get("/health")
async def health() -> dict[str, Any]:
    manager.cleanup_stale()
    key_set = bool(_sfx_api_key())
    return {
        "status": "ok",
        "rooms_active": len(manager.rooms),
        "sfx_api_configured": key_set,
        "sfx_api_provider": _sfx_api_provider() if key_set else "procedural",
        "timestamp": _utc_iso(),
    }


@app.post("/api/rooms", status_code=201)
async def create_room(req: CreateRoomRequest) -> dict[str, Any]:
    room, host = await manager.create_room(req.player_name, req.character_id, req.astra_ids)
    return {
        "room_code": room.room_code,
        "player_id": host.player_id,
        "ws_path": f"/ws/{room.room_code}/{host.player_id}",
        "is_host": True,
        "status": room.status,
        "host": host.public_info(),
    }


@app.get("/api/rooms/{code}")
async def get_room(code: str) -> dict[str, Any]:
    room = await manager.get_room(code)
    if room is None:
        raise HTTPException(status_code=404, detail="Room not found")
    return room.snapshot()


@app.post("/api/rooms/{code}/join")
async def join_room(code: str, req: JoinRoomRequest) -> dict[str, Any]:
    room, joiner = await manager.register_joiner(
        code, req.player_name, req.character_id, req.astra_ids
    )
    return {
        "room_code": room.room_code,
        "player_id": joiner.player_id,
        "ws_path": f"/ws/{room.room_code}/{joiner.player_id}",
        "is_host": False,
        "status": room.status,
        "players": [p.public_info() for p in room.players.values()],
    }


async def _send_json(ws: Optional[WebSocket], payload: dict[str, Any]) -> bool:
    if ws is None:
        return False
    try:
        await ws.send_json(payload)
        return True
    except Exception:
        return False


async def _broadcast(
    room: BattleRoom, payload: dict[str, Any], exclude_player_id: Optional[str] = None
) -> None:
    targets = [
        p
        for pid, p in list(room.players.items())
        if pid != exclude_player_id and p.connected and p.ws is not None
    ]
    for player in targets:
        await _send_json(player.ws, payload)


@app.websocket("/ws/{code}/{player_id}")
async def room_websocket(websocket: WebSocket, code: str, player_id: str) -> None:
    norm_code = code.upper()
    room = await manager.get_room(norm_code)
    if room is None:
        await websocket.close(code=4004, reason="Room not found")
        return

    async with manager.lock:
        slot = room.players.get(player_id)
        if slot is None:
            if len(room.players) >= MAX_PLAYERS_PER_ROOM:
                await websocket.close(code=4003, reason="Room is full")
                return
            slot = PlayerSlot(
                player_id=player_id,
                player_name="Challenger",
                character_id="karna",
                is_host=(len(room.players) == 0),
            )
            room.players[player_id] = slot
        slot.ws = websocket
        slot.connected = True
        room.refresh_status()
        room.touch()

    await websocket.accept()

    # Send initial snapshot directly to the connecting player
    await _send_json(
        websocket,
        {
            "type": "room_snapshot",
            "room_code": room.room_code,
            "player_id": player_id,
            "is_host": slot.is_host,
            "room": room.snapshot(),
        },
    )

    # Notify opponent that this player connected
    await _broadcast(
        room,
        {
            "type": "join",
            "player_id": player_id,
            "player": slot.public_info(),
            "room": room.snapshot(),
        },
        exclude_player_id=player_id,
    )

    try:
        while True:
            raw = await websocket.receive_text()
            try:
                msg = json.loads(raw)
            except json.JSONDecodeError:
                await _send_json(websocket, {"type": "error", "detail": "Invalid JSON"})
                continue

            if not isinstance(msg, dict):
                continue

            msg_type = str(msg.get("type", "")).strip()
            room.touch()

            if msg_type == "ping":
                await _send_json(
                    websocket,
                    {
                        "type": "pong",
                        "t": msg.get("t"),
                        "server_time": time.time(),
                    },
                )

            elif msg_type == "join":
                if "player_name" in msg:
                    slot.player_name = str(msg["player_name"])[:32]
                if "character_id" in msg:
                    slot.character_id = str(msg["character_id"])[:32]
                if isinstance(msg.get("astra_ids"), list):
                    slot.astra_ids = [str(a)[:32] for a in msg["astra_ids"][:5]]
                await _broadcast(
                    room,
                    {
                        "type": "join",
                        "player_id": player_id,
                        "player": slot.public_info(),
                        "room": room.snapshot(),
                    },
                    exclude_player_id=player_id,
                )

            elif msg_type == "ready":
                slot.ready = bool(msg.get("ready", True))
                await _broadcast(
                    room,
                    {
                        "type": "ready",
                        "player_id": player_id,
                        "ready": slot.ready,
                        "all_ready": (
                            len(room.players) == MAX_PLAYERS_PER_ROOM
                            and all(p.ready for p in room.players.values())
                        ),
                    },
                    exclude_player_id=None,
                )

            elif msg_type == "start_match":
                room.status = "active"
                room.match_started_at = time.time()
                room.last_winner_id = None
                for p in room.players.values():
                    p.rematch_requested = False
                payload = {
                    **msg,
                    "type": "start_match",
                    "room_code": room.room_code,
                    "started_by": player_id,
                    "match_started_at": datetime.fromtimestamp(
                        room.match_started_at, tz=timezone.utc
                    ).isoformat(),
                    "players": [p.public_info() for p in room.players.values()],
                }
                await _broadcast(room, payload, exclude_player_id=None)

            elif msg_type in ("state", "fire_arrow", "cast_astra", "hit", "chat_emote"):
                relay = {**msg, "from_player_id": player_id}
                await _broadcast(room, relay, exclude_player_id=player_id)

            elif msg_type == "match_over":
                room.status = "finished"
                room.last_winner_id = msg.get("winner_id")
                payload = {
                    **msg,
                    "type": "match_over",
                    "from_player_id": player_id,
                }
                await _broadcast(room, payload, exclude_player_id=None)

            elif msg_type == "rematch":
                slot.rematch_requested = True
                both_requested = (
                    len(room.players) == MAX_PLAYERS_PER_ROOM
                    and all(p.rematch_requested for p in room.players.values())
                )
                await _broadcast(
                    room,
                    {
                        "type": "rematch",
                        "from_player_id": player_id,
                        "both_ready": both_requested,
                    },
                    exclude_player_id=None,
                )
                if both_requested:
                    room.status = "active"
                    room.match_started_at = time.time()
                    room.last_winner_id = None
                    for p in room.players.values():
                        p.rematch_requested = False
                    await _broadcast(
                        room,
                        {
                            "type": "start_match",
                            "room_code": room.room_code,
                            "rematch": True,
                            "players": [p.public_info() for p in room.players.values()],
                        },
                        exclude_player_id=None,
                    )

            else:
                await _send_json(
                    websocket,
                    {"type": "error", "detail": f"Unknown message type: {msg_type}"},
                )

    except WebSocketDisconnect:
        pass
    except Exception:
        pass
    finally:
        async with manager.lock:
            slot.connected = False
            slot.ws = None
            slot.ready = False
            if room.status != "finished":
                room.status = "waiting" if len(room.players) < MAX_PLAYERS_PER_ROOM else "full"
            room.touch()

        await _broadcast(
            room,
            {
                "type": "opponent_disconnected",
                "player_id": player_id,
                "reason": "disconnected",
            },
            exclude_player_id=player_id,
        )


def _proxy_sfx_sync(provider: str, api_key: str, req: SfxGenerateRequest) -> tuple[bytes, str]:
    """Perform outbound SFX generation request using only stdlib urllib."""
    if provider == "elevenlabs":
        url = os.environ.get(
            "SFX_API_URL", "https://api.elevenlabs.io/v1/sound-generation"
        ).strip()
        body = json.dumps(
            {
                "text": req.prompt,
                "duration_seconds": req.duration_seconds,
                "prompt_influence": 0.4,
            }
        ).encode("utf-8")
        headers = {
            "xi-api-key": api_key,
            "Content-Type": "application/json",
            "Accept": "audio/mpeg",
        }
    else:
        url = os.environ.get("SFX_API_URL", "").strip()
        if not url:
            raise ValueError("SFX_API_URL is required for custom SFX_API_PROVIDER")
        body = json.dumps(req.model_dump()).encode("utf-8")
        headers = {
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json",
        }

    http_req = urllib.request.Request(url, data=body, headers=headers, method="POST")
    with urllib.request.urlopen(http_req, timeout=20) as resp:
        content_type = resp.headers.get("Content-Type", "audio/mpeg")
        return resp.read(), content_type


@app.post("/api/sfx/generate")
async def generate_sfx(req: SfxGenerateRequest) -> Response:
    api_key = _sfx_api_key()
    provider = _sfx_api_provider()

    if not api_key:
        return Response(
            content=json.dumps(
                {
                    "fallback": "procedural",
                    "reason": "SFX_API_KEY not configured",
                    "sound_id": req.sound_id,
                    "provider": provider,
                }
            ),
            status_code=503,
            media_type="application/json",
        )

    try:
        audio_bytes, content_type = await asyncio.to_thread(
            _proxy_sfx_sync, provider, api_key, req
        )
        return Response(
            content=audio_bytes,
            status_code=200,
            media_type=content_type,
            headers={"X-Mahayudha-SFX-Provider": provider},
        )
    except (urllib.error.URLError, ValueError, TimeoutError) as exc:
        return Response(
            content=json.dumps(
                {
                    "fallback": "procedural",
                    "reason": f"Upstream SFX provider error: {exc}",
                    "sound_id": req.sound_id,
                    "provider": provider,
                }
            ),
            status_code=502,
            media_type="application/json",
        )


if __name__ == "__main__":
    import uvicorn

    port = int(os.environ.get("PORT", "8080"))
    uvicorn.run(app, host="0.0.0.0", port=port)

