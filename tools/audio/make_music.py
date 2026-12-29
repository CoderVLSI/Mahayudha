"""Two pieces of music, synthesised here, so they are free to ship: python3 tools/audio/make_music.py

story.ogg   tanpura drone with a slow bansuri line in raga Bhairavi (cutscenes, the war map, the Gita)
war.ogg     nagada and dhol war drums over a low drone, with a distant shankha (battles of the war)
Both loop without a seam: whatever rings past the end is folded back onto the start.
"""
import os
import subprocess
import numpy as np
from scipy.signal import fftconvolve, lfilter

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot/assets/audio/music")
rng = np.random.default_rng(18)
SA = 138.59  # C sharp


def pluck(f, secs, bright=.5, buzz=.35):
    """A tanpura string: harmonics that bloom and fade one after another."""
    t = np.arange(int(secs * SR)) / SR; y = np.zeros_like(t)
    for n in range(1, 26):
        if f * n > 9000: break
        bloom = 1 - np.exp(-t * (9 / (1 + buzz * n * .5))); y += np.sin(2 * np.pi * f * n * (1 + 2e-5 * n * n) * t + rng.random() * 6) * n ** -(1.15 - .4 * bright) * bloom * np.exp(-t * (.34 + .055 * n))
    return y * np.minimum(1, t * 220)


def flute(notes, total):
    """notes: (start, length, semitones above Sa, loudness); glides between notes and breathes."""
    n = int(total * SR); f = np.zeros(n); a = np.zeros(n); last = None
    for s, l, k, v in notes:
        i, j = int(s * SR), min(n, int((s + l) * SR)); hz = SA * 2 * 2 ** (k / 12); m = j - i; t = np.arange(m) / SR; fr = hz if last is None else last; g = hz + (fr - hz) * np.exp(-t * 14); vib = 1 + .006 * np.sin(2 * np.pi * 5.1 * t) * np.clip((t - .5) / .8, 0, 1)
        f[i:j] = g * vib; a[i:j] = v * np.clip(t / .16, 0, 1) * np.clip((l - t) / .35, 0, 1); last = hz
    ph = 2 * np.pi * np.cumsum(f) / SR; air = lfilter([1, -1], [1, -.75], rng.standard_normal(n)); return a * (np.sin(ph) + .32 * np.sin(2 * ph) + .10 * np.sin(3 * ph) + .03 * np.sin(4 * ph)) + a * air * .035


def drum(f0, f1, secs, click, body=1.0):
    t = np.arange(int(secs * SR)) / SR; f = f1 + (f0 - f1) * np.exp(-t * 26); y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 5.2 / secs) * body + .35 * np.sin(2 * np.pi * np.cumsum(f * 1.59) / SR) * np.exp(-t * 12 / secs)
    return y + click * lfilter([.25], [1, -.75], rng.standard_normal(len(t))) * np.exp(-t * 70)


def room(secs, dark):
    t = np.arange(int(secs * SR)) / SR; h = rng.standard_normal((2, len(t))) * np.exp(-t * 6.2 / secs); return lfilter([1 - dark], [1, -dark], h, axis=1) / 18


def mix(tracks, total, wet, hall):
    n = int(total * SR); buf = np.zeros((2, n + 8 * SR))
    for start, y, pan, g in tracks:
        i = max(0, int(start * SR)); j = min(buf.shape[1], i + len(y)); buf[0, i:j] += y[:j - i] * g * np.sqrt(1 - pan); buf[1, i:j] += y[:j - i] * g * np.sqrt(pan)
    buf += wet * np.stack([fftconvolve(buf[c], hall[c])[:buf.shape[1]] for c in range(2)]); out = buf[:, :n]; tail = buf[:, n:]; out[:, :tail.shape[1]] += tail; out -= out.mean(1, keepdims=True); return np.tanh(out / np.abs(out).max() * 1.15) * .72


def save(name, y):
    p = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "3", f"{OUT}/{name}.ogg"], input=y.T.astype(np.float32).tobytes(), check=True)
    print(name, round(y.shape[1] / SR, 1), "s, loudness", round(float(np.sqrt((y ** 2).mean())), 3), os.path.getsize(f"{OUT}/{name}.ogg") // 1024, "KB")


def tanpura(total, step, g):
    out = []
    for k in range(int(total / step)):
        f = [SA * .75, SA, SA, SA * .5][k % 4]; out.append((k * step + rng.uniform(-.012, .012), pluck(f, 5.5), .5 + [.18, -.1, .1, -.18][k % 4], g * [.8, .75, .75, 1][k % 4]))
    return out


# Sa re ga ma pa dha ni of Bhairavi: 0 1 3 5 7 8 10
line = [(6, 3.2, 7, .8), (9.4, 1.2, 8, .7), (10.7, 3.6, 7, .8), (15.5, 1.1, 5, .7), (16.7, 1.1, 3, .7), (17.9, 1.0, 1, .7), (19, 4.6, 0, .85), (27, 1.4, 3, .7), (28.5, 1.4, 5, .75), (30, 4.2, 7, .85), (35, 1.0, 10, .7), (36.1, 1.0, 8, .7), (37.2, 3.8, 7, .8), (42.5, 2.4, 12, .8), (45, .9, 10, .65), (46, .9, 8, .65), (47, 1.1, 7, .7), (48.2, 1, 5, .65), (49.3, 1.2, 3, .65), (50.6, 1.0, 1, .7), (51.7, 5.0, 0, .85)]
T = 64.0; save("story", mix(tanpura(T, 1.0, .5) + [(0, flute(line, T), .56, .34)], T, .9, room(3.2, .72)))
BPM = 92; b = 60 / BPM; bars = 16; T = bars * 4 * b; tr = []
big, mid, high = [drum(105, 47, 1.5, .25), drum(98, 50, 1.4, .3)], [drum(190, 96, .7, .35), drum(182, 92, .7, .3)], [drum(420, 250, .22, .6, .7), drum(450, 270, .2, .7, .7)]
for bar in range(bars):
    full = bar % 8 >= 2
    for beat, kind, g in [(0, big, 1), (1.5, big, .72), (2, mid, .7), (2.75, mid, .5), (3, big, .8), (3.5, mid, .65)]: tr.append(((bar * 4 + beat) * b + rng.uniform(0, .008), kind[rng.integers(2)], .5 + rng.uniform(-.12, .12), g))
    if full:
        for s in range(16):
            if s % 4 == 0 or rng.random() < .62: tr.append(((bar * 4 + s / 4) * b + rng.uniform(0, .01), high[rng.integers(2)], .32 if s % 2 else .68, .16 + .16 * (s % 4 == 0) + .06 * rng.random()))
    if bar % 8 == 7:
        for s in range(8): tr.append(((bar * 4 + 2 + s / 4) * b, mid[s % 2], .5, .35 + .07 * s))
def shankha(secs, hz): t = np.arange(int(secs * SR)) / SR; f = hz * (1 - .12 * np.exp(-t * 5)) * (1 + .004 * np.sin(2 * np.pi * 5.5 * t)); ph = 2 * np.pi * np.cumsum(f) / SR; return sum(np.sin(n * ph) / n ** 1.2 for n in range(1, 9)) * np.clip(t / .5, 0, 1) * np.clip((secs - t) / 1.0, 0, 1)
t = np.arange(int(T * SR)) / SR; low = sum(np.sin(2 * np.pi * round(SA / 2 * m * T) / T * t + m) / m for m in (1, 2, 3, 4)) * (.75 + .25 * np.sin(2 * np.pi * 2 * t / T))
save("war", mix(tr + [(0, low, .5, .10), (4 * 4 * b, shankha(5, SA * 2), .25, .11), (12 * 4 * b, shankha(5.5, SA * 1.5), .75, .11)], T, .5, room(2.2, .6)))
