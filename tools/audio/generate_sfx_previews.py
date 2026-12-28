#!/usr/bin/env python3
"""Mahayudha offline SFX preview & prompt verification utility.

Usage:
  python3 tools/audio/generate_sfx_previews.py --list
  python3 tools/audio/generate_sfx_previews.py --out tools/audio/previews
"""

from __future__ import annotations

import argparse
import json
import math
import random
import struct
import wave
from pathlib import Path

SAMPLE_RATE = 22050
TAU = math.tau


def _clamp(x: float, lo: float = -0.99, hi: float = 0.99) -> float:
    return max(lo, min(hi, x))


def _lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def _adsr(t: float, dur: float, a: float, d: float, s: float, r: float) -> float:
    if t < 0.0 or t > dur:
        return 0.0
    if t < a:
        return t / max(a, 1e-4)
    if t < a + d:
        return _lerp(1.0, s, (t - a) / max(d, 1e-4))
    if t > dur - r:
        return _lerp(s, 0.0, (t - (dur - r)) / max(r, 1e-4))
    return s


def _write_wav(path: Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in samples:
            iv = int(round(_clamp(s) * 32767.0))
            frames.extend(struct.pack("<h", iv))
        wf.writeframes(bytes(frames))


def synth_conch(dur: float, f_start: float, f_peak: float, f_end: float, seed: int) -> list[float]:
    rng = random.Random(seed)
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    phase = 0.0
    breath_lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        if u < 0.22:
            freq = _lerp(f_start, f_peak, u / 0.22)
        elif u < 0.75:
            freq = f_peak + math.sin(TAU * 4.8 * t) * 4.0
        else:
            freq = _lerp(f_peak, f_end, (u - 0.75) / 0.25)
        phase += TAU * freq / SAMPLE_RATE
        horn = (
            math.sin(phase) * 0.44
            + math.sin(phase * 2.0) * 0.34
            + math.sin(phase * 3.0) * 0.24
            + math.sin(phase * 4.0) * 0.15
            + math.sin(phase * 5.0) * 0.09
            + math.sin(phase * 6.0) * 0.05
        )
        breath_lp = _lerp(breath_lp, rng.uniform(-1.0, 1.0), 0.14)
        env = _adsr(t, dur, 0.20, 0.18, 0.85, 0.45)
        out[i] = (horn * 0.68 + breath_lp * 0.14) * env
    return out


def synth_bow_release(dur: float = 0.25) -> list[float]:
    rng = random.Random(42)
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    phase = 0.0
    prev = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 135.0 + 190.0 * math.exp(-t * 28.0)
        phase += TAU * freq / SAMPLE_RATE
        twang = (math.sin(phase) * 0.65 + math.sin(phase * 2.0) * 0.3 + math.sin(phase * 3.0) * 0.12) * math.exp(-t * 14.0)
        w = rng.uniform(-1.0, 1.0)
        snap = (w - prev) * 0.45 * math.exp(-t * 75.0)
        prev = w
        out[i] = twang * 0.72 + snap * 0.6
    return out


def synth_brahmastra(dur: float = 2.40) -> list[float]:
    rng = random.Random(9001)
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    drone_p = 0.0
    beam_p = 0.0
    lp = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        drone_p += TAU * 73.42 / SAMPLE_RATE
        choir = (
            math.sin(drone_p) * 0.35
            + math.sin(drone_p * 1.5) * 0.22
            + math.sin(drone_p * 2.0) * 0.18
            + math.sin(drone_p * 3.0) * 0.10
        )
        ru = min(1.0, t / 0.95)
        beam_p += TAU * _lerp(146.8, 880.0, ru * ru) / SAMPLE_RATE
        beam = math.sin(beam_p) * 0.22 * _adsr(t, 1.15, 0.10, 0.10, 0.90, 0.25)
        boom = 0.0
        roar = 0.0
        if t >= 0.85:
            bt = t - 0.85
            boom = math.sin(TAU * (50.0 + 95.0 * math.exp(-bt * 8.0)) * bt) * math.exp(-bt * 2.2) * 0.65
            lp = _lerp(lp, rng.uniform(-1.0, 1.0), 0.12)
            roar = lp * math.exp(-bt * 1.8) * 0.72
        out[i] = (choir * 0.65 + beam) * _adsr(t, dur, 0.18, 0.20, 0.88, 0.60) + boom + roar
    return out


def main() -> None:
    parser = argparse.ArgumentParser(description="Mahayudha audio preview & prompt helper")
    parser.add_argument("--list", action="store_true", help="List all SFX IDs and prompts")
    parser.add_argument("--out", type=Path, default=None, help="Output directory for sample preview WAVs")
    args = parser.parse_args()

    prompts_path = Path(__file__).with_name("sfx_prompts.json")
    data = json.loads(prompts_path.read_text(encoding="utf-8"))

    if args.list or args.out is None:
        print(f"Mahayudha SFX registry ({len(data['sfx'])} entries):")
        for sfx_id, meta in data["sfx"].items():
            print(f"  - {sfx_id:22s} ({meta['duration_seconds']:.2f}s) :: {meta['prompt']}")

    if args.out is not None:
        _write_wav(args.out / "conch_start.wav", synth_conch(1.90, 215.0, 246.94, 242.0, 101))
        _write_wav(args.out / "bow_release.wav", synth_bow_release())
        _write_wav(args.out / "astra_brahmastra.wav", synth_brahmastra())
        print(f"Wrote preview WAV files to {args.out}")


if __name__ == "__main__":
    main()
