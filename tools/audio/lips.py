"""How the mouth moves to every spoken line: python3 tools/audio/lips.py godot/assets/audio/voices godot/assets/audio/lips.json
25 pairs of letters a second for each voice: how far open (A shut ... Z wide), and rounded (A) to drawn wide (Z). Read by scripts/lips.gd. Run it again after new voices."""
import json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
RATE, FPS = 16000, 25


def one(path):
    x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(RATE), "-f", "s16le", "-"], capture_output=True, check=True).stdout, np.int16) / 32768.0
    hop = RATE // FPS; n = len(x) // hop + 1; x = np.pad(x, (hop // 2, 2 * hop)); w = np.hanning(hop * 3 // 2); F = np.abs(np.fft.rfft(np.stack([x[k * hop:k * hop + len(w)] * w for k in range(n)]), axis=1)) ** 2; f = np.fft.rfftfreq(len(w), 1 / RATE)
    band = lambda a, b: F[:, (f >= a) & (f < b)].sum(1)
    voice = np.sqrt(band(250, 3000)); loud = np.quantile(voice, .95) + 1e-9; o = np.clip((voice / loud - .06) / .80, 0, 1) ** .75
    o *= 1 - .55 * np.clip(band(3500, 8000) / (band(150, 8000) + 1e-9) * 2 - .3, 0, 1)  # s, sh: teeth together
    o = np.maximum(o, .5 * np.r_[0, o[:-1]]); hi = band(1500, 3500) / (band(250, 1200) + band(1500, 3500) + 1e-9); q = np.log(hi + 1e-3); q = (q - np.median(q[o > .2])) / 1.6 if (o > .2).any() else q * 0
    q = np.convolve(np.clip(q, -1, 1), [.25, .5, .25], "same"); up = lambda v: (np.clip(v, 0, 1) * 25).round().astype(int) + 65
    return os.path.basename(path)[:-4], "".join(chr(a) + chr(b) for a, b in zip(up(o), up(q / 2 + .5)))


if __name__ == "__main__":
    files = sorted(os.path.join(sys.argv[1], f) for f in os.listdir(sys.argv[1]) if f.endswith((".mp3", ".ogg", ".wav")))
    with ThreadPoolExecutor(4) as p: out = dict(p.map(one, files))
    json.dump(out, open(sys.argv[2], "w"), separators=(",", ":"), indent=0); print(len(out), "voices,", os.path.getsize(sys.argv[2]) // 1024, "KB")
