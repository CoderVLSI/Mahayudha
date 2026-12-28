"""End-to-end tests for Mahayudha FastAPI + WebSocket multiplayer backend.

Works with either `pytest` or `python3 -m unittest backend/test_backend.py`.
Uses a real ephemeral Uvicorn TCP server with stdlib urllib + websocket-client
so the tests verify real HTTP and WebSocket framing without requiring httpx.
"""

from __future__ import annotations

import json
import os
import socket
import sys
import threading
import time
import unittest
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

import uvicorn
from websocket import WebSocketConnectionClosedException, create_connection

# Allow running from repo root or backend/
BACKEND_DIR = Path(__file__).resolve().parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

import main as backend_main  # noqa: E402


def _free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        return int(s.getsockname()[1])


def _http_json(
    base_url: str,
    method: str,
    path: str,
    body: dict[str, Any] | None = None,
) -> tuple[int, dict[str, Any]]:
    data = json.dumps(body).encode("utf-8") if body is not None else None
    headers = {"Content-Type": "application/json"} if data is not None else {}
    req = urllib.request.Request(f"{base_url}{path}", data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=5) as resp:
            return resp.status, json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as err:
        return err.code, json.loads(err.read().decode("utf-8"))


class MahayudhaBackendTests(unittest.TestCase):
    server: uvicorn.Server
    thread: threading.Thread
    port: int
    base_url: str
    ws_base_url: str

    @classmethod
    def setUpClass(cls) -> None:
        cls._orig_sfx_key = os.environ.pop("SFX_API_KEY", None)
        backend_main.manager.rooms.clear()
        cls.port = _free_port()
        cls.base_url = f"http://127.0.0.1:{cls.port}"
        cls.ws_base_url = f"ws://127.0.0.1:{cls.port}"

        config = uvicorn.Config(
            backend_main.app,
            host="127.0.0.1",
            port=cls.port,
            log_level="error",
            ws="auto",
        )
        cls.server = uvicorn.Server(config)
        cls.thread = threading.Thread(target=cls.server.run, daemon=True)
        cls.thread.start()

        deadline = time.time() + 10.0
        while time.time() < deadline:
            try:
                status, _ = _http_json(cls.base_url, "GET", "/health")
                if status == 200:
                    return
            except Exception:
                time.sleep(0.05)
        raise RuntimeError("Uvicorn test server failed to start in time")

    @classmethod
    def tearDownClass(cls) -> None:
        cls.server.should_exit = True
        cls.thread.join(timeout=5)
        if cls._orig_sfx_key is not None:
            os.environ["SFX_API_KEY"] = cls._orig_sfx_key

    def setUp(self) -> None:
        backend_main.manager.rooms.clear()
        os.environ.pop("SFX_API_KEY", None)

    def _recv_json(self, ws) -> dict[str, Any]:
        return json.loads(ws.recv())

    def test_health_endpoint(self) -> None:
        status, data = _http_json(self.base_url, "GET", "/health")
        self.assertEqual(status, 200)
        self.assertEqual(data["status"], "ok")
        self.assertEqual(data["rooms_active"], 0)
        self.assertFalse(data["sfx_api_configured"])
        self.assertEqual(data["sfx_api_provider"], "procedural")

    def test_create_and_lookup_room(self) -> None:
        status, created = _http_json(
            self.base_url,
            "POST",
            "/api/rooms",
            {
                "player_name": "Arjuna",
                "character_id": "arjuna",
                "astra_ids": ["agneyastra", "varunastra", "nagastra", "indrastra", "brahmastra"],
            },
        )
        self.assertEqual(status, 201)
        code = created["room_code"]
        self.assertEqual(len(code), 6)
        self.assertTrue(code.isalnum())
        self.assertTrue(created["ws_path"].startswith(f"/ws/{code}/"))
        self.assertTrue(created["is_host"])

        # Case-insensitive lookup
        status, room = _http_json(self.base_url, "GET", f"/api/rooms/{code.lower()}")
        self.assertEqual(status, 200)
        self.assertEqual(room["room_code"], code)
        self.assertEqual(room["status"], "waiting")
        self.assertEqual(room["player_count"], 1)
        self.assertEqual(room["players"][0]["character_id"], "arjuna")

        # Missing room returns 404
        status_404, _ = _http_json(self.base_url, "GET", "/api/rooms/NOPE99")
        self.assertEqual(status_404, 404)

    def test_rest_join_and_capacity_limit(self) -> None:
        _, created = _http_json(
            self.base_url,
            "POST",
            "/api/rooms",
            {"player_name": "Host", "character_id": "bhishmacharya"},
        )
        code = created["room_code"]

        status, joined = _http_json(
            self.base_url,
            "POST",
            f"/api/rooms/{code}/join",
            {"player_name": "Brother", "character_id": "arjuna"},
        )
        self.assertEqual(status, 200)
        self.assertEqual(joined["status"], "full")
        self.assertEqual(len(joined["players"]), 2)

        # Third player must be rejected with 409
        status_full, err = _http_json(
            self.base_url,
            "POST",
            f"/api/rooms/{code}/join",
            {"player_name": "Spectator", "character_id": "karna"},
        )
        self.assertEqual(status_full, 409)
        self.assertIn("full", err["detail"].lower())

    def test_two_player_websocket_relay_and_disconnect(self) -> None:
        _, created = _http_json(
            self.base_url,
            "POST",
            "/api/rooms",
            {
                "player_name": "Arjuna",
                "character_id": "arjuna",
                "astra_ids": ["nagastra", "brahmastra"],
            },
        )
        code = created["room_code"]
        p1_id = created["player_id"]

        _, joined = _http_json(
            self.base_url,
            "POST",
            f"/api/rooms/{code}/join",
            {
                "player_name": "Karna",
                "character_id": "karna",
                "astra_ids": ["agneyastra", "vajrastra"],
            },
        )
        p2_id = joined["player_id"]

        ws1 = create_connection(f"{self.ws_base_url}/ws/{code}/{p1_id}", timeout=5)
        ws2 = None
        try:
            snap1 = self._recv_json(ws1)
            self.assertEqual(snap1["type"], "room_snapshot")
            self.assertTrue(snap1["is_host"])

            ws2 = create_connection(f"{self.ws_base_url}/ws/{code}/{p2_id}", timeout=5)
            snap2 = self._recv_json(ws2)
            self.assertEqual(snap2["type"], "room_snapshot")
            self.assertFalse(snap2["is_host"])

            join_notice = self._recv_json(ws1)
            self.assertEqual(join_notice["type"], "join")
            self.assertEqual(join_notice["player"]["character_id"], "karna")

            # Ping / pong
            ws1.send(json.dumps({"type": "ping", "t": 12345}))
            pong = self._recv_json(ws1)
            self.assertEqual(pong["type"], "pong")
            self.assertEqual(pong["t"], 12345)

            # Ready + Start Match
            ws2.send(json.dumps({"type": "ready", "ready": True}))
            r1 = self._recv_json(ws1)
            r2 = self._recv_json(ws2)
            self.assertEqual(r1["type"], "ready")
            self.assertEqual(r2["type"], "ready")

            ws1.send(json.dumps({"type": "start_match"}))
            s1 = self._recv_json(ws1)
            s2 = self._recv_json(ws2)
            self.assertEqual(s1["type"], "start_match")
            self.assertEqual(s2["type"], "start_match")

            _, active_room = _http_json(self.base_url, "GET", f"/api/rooms/{code}")
            self.assertEqual(active_room["status"], "active")

            # Relay state
            ws1.send(
                json.dumps(
                    {
                        "type": "state",
                        "pos": [0.0, 0.0, 12.0],
                        "rot": [0.0, 3.14, 0.0],
                        "hp": 100.0,
                        "energy": 80.0,
                        "quiver": 11,
                        "draw_ratio": 0.75,
                    }
                )
            )
            state_rx = self._recv_json(ws2)
            self.assertEqual(state_rx["type"], "state")
            self.assertEqual(state_rx["from_player_id"], p1_id)
            self.assertEqual(state_rx["quiver"], 11)

            # Relay fire_arrow
            ws1.send(
                json.dumps(
                    {
                        "type": "fire_arrow",
                        "origin": [0.0, 1.5, 11.0],
                        "dir": [0.0, 0.1, -1.0],
                        "power": 0.9,
                        "astra_id": "nagastra",
                    }
                )
            )
            fire_rx = self._recv_json(ws2)
            self.assertEqual(fire_rx["type"], "fire_arrow")
            self.assertEqual(fire_rx["astra_id"], "nagastra")

            # Relay cast_astra
            ws2.send(
                json.dumps(
                    {
                        "type": "cast_astra",
                        "astra_id": "brahmastra",
                        "origin": [0.0, 1.5, -11.0],
                        "target": [0.0, 0.0, 12.0],
                    }
                )
            )
            astra_rx = self._recv_json(ws1)
            self.assertEqual(astra_rx["type"], "cast_astra")
            self.assertEqual(astra_rx["astra_id"], "brahmastra")

            # Relay hit
            ws1.send(json.dumps({"type": "hit", "damage": 22.5, "new_hp": 77.5}))
            hit_rx = self._recv_json(ws2)
            self.assertEqual(hit_rx["type"], "hit")
            self.assertEqual(hit_rx["damage"], 22.5)

            # Relay chat_emote
            ws2.send(json.dumps({"type": "chat_emote", "emote": "Pranam!"}))
            emote_rx = self._recv_json(ws1)
            self.assertEqual(emote_rx["type"], "chat_emote")
            self.assertEqual(emote_rx["emote"], "Pranam!")

            # Match over + Rematch
            ws1.send(json.dumps({"type": "match_over", "winner_id": p1_id}))
            self.assertEqual(self._recv_json(ws1)["type"], "match_over")
            self.assertEqual(self._recv_json(ws2)["type"], "match_over")

            ws1.send(json.dumps({"type": "rematch"}))
            self.assertEqual(self._recv_json(ws1)["type"], "rematch")
            self.assertEqual(self._recv_json(ws2)["type"], "rematch")

            # Third player WS rejected
            ws3_closed = False
            try:
                ws3 = create_connection(f"{self.ws_base_url}/ws/{code}/p_intruder", timeout=5)
                ws3.recv()
                ws3.close()
            except WebSocketConnectionClosedException:
                ws3_closed = True
            except Exception:
                ws3_closed = True
            self.assertTrue(ws3_closed)

            # Disconnect broadcast
            ws2.close()
            ws2 = None
            disc = self._recv_json(ws1)
            self.assertEqual(disc["type"], "opponent_disconnected")
            self.assertEqual(disc["player_id"], p2_id)
        finally:
            if ws2 is not None:
                ws2.close()
            ws1.close()

    def test_sfx_generate_fallback_without_key(self) -> None:
        status, data = _http_json(
            self.base_url,
            "POST",
            "/api/sfx/generate",
            {
                "sound_id": "astra_brahmastra",
                "prompt": "epic cosmic golden beam blast",
                "duration_seconds": 2.0,
            },
        )
        self.assertEqual(status, 503)
        self.assertEqual(data["fallback"], "procedural")
        self.assertIn("SFX_API_KEY", data["reason"])
        self.assertEqual(data["sound_id"], "astra_brahmastra")


if __name__ == "__main__":
    unittest.main()
