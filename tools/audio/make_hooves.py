"""Two galloping horses and the rumble of the wheels, one seamless loop. python3 tools/audio/make_hooves.py"""
import os, wave
import numpy as np
R = 22050; T = 1.84; n = int(R * T); rng = np.random.default_rng(4)
out = np.zeros(n)


def add(at, x):
    i = (int(at * R) + np.arange(len(x))) % n; np.add.at(out, i, x)


def low(x, k): return np.fft.irfft(np.fft.rfft(x) * (1 / (1 + (np.fft.rfftfreq(len(x), 1 / R) / k) ** 4)), len(x))


leap = T / 4
for horse, late in ((1.0, 0.0), (.8, .055)):
    for k in range(4):
        for beat, loud in ((0, .75), (.14, .65), (.50, 1.0), (.64, .8)):
            m = int(.13 * R); t = np.arange(m) / R; f = 95 + rng.uniform(-14, 14)
            thud = np.sin(2 * np.pi * f * t * (1 - .9 * t)) * np.exp(-t * 34) + low(rng.normal(size=m), 900) * np.exp(-t * 60) * 1.3
            add(k * leap + beat * leap + late + rng.uniform(-.006, .006), thud * loud * horse * rng.uniform(.85, 1.1))
t = np.arange(n) / R; rumble = low(rng.normal(size=n), 160); rumble /= np.abs(rumble).max()
out = out / np.abs(out).max() + rumble * (.16 + .05 * np.sin(2 * np.pi * 4 * t / T))
out = np.tanh(out / np.abs(out).max() * 1.2) * .8
p = os.path.join(os.path.dirname(__file__), "../../godot/assets/audio/sfx/hooves_loop.wav")
with wave.open(p, "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((out * 32767).astype("<i2").tobytes())
