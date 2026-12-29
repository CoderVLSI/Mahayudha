"""Paint the menu portraits from the photographs made by portrait_shots.gd.
Usage: portraits.py <photo dir> <out dir>   (needs opencv-python-headless, numpy)
Ashwatthama is not here on purpose: his portrait is the owner's painting."""
import sys
import cv2
import numpy as np

HEROES = {  # backdrop dark, backdrop glow, sparks (RGB)
    "arjuna": ((12, 14, 26), (58, 74, 118), (255, 200, 110)),
    "karna": ((22, 9, 7), (132, 56, 30), (255, 170, 70)),
    "bhishmacharya": ((16, 22, 30), (96, 120, 138), (225, 240, 255)),
    "dronacharya": ((22, 16, 10), (124, 86, 48), (255, 190, 90)),
    "kripacharya": ((8, 16, 14), (46, 92, 74), (190, 255, 190)),
    "bhima": ((22, 14, 7), (136, 82, 26), (255, 200, 90)),
    "abhimanyu": ((22, 9, 10), (120, 40, 34), (255, 200, 110)),
    "duryodhana": ((16, 8, 22), (84, 44, 112), (220, 170, 255)),
}


def paint(img, r):
    """Generalised Kuwahara: brush-like patches with crisp borders."""
    f = img.astype(np.float32)
    size = 2 * r + 1
    yy, xx = np.mgrid[-r:r + 1, -r:r + 1]
    ang = np.arctan2(yy, xx)
    disc = np.exp(-(xx ** 2 + yy ** 2) / (2 * (r * 0.5) ** 2)) * (xx ** 2 + yy ** 2 <= r * r)
    num = np.zeros_like(f)
    den = np.zeros(f.shape[:2] + (1,), np.float32)
    for k in range(8):
        d = np.angle(np.exp(1j * (ang - k * np.pi / 4)))
        w = (disc * np.exp(-(d / 0.42) ** 2)).astype(np.float32)
        w /= w.sum()
        m = cv2.filter2D(f, -1, w, borderType=cv2.BORDER_REFLECT)
        v = np.maximum(cv2.filter2D(f * f, -1, w, borderType=cv2.BORDER_REFLECT) - m * m, 0).sum(2, keepdims=True)
        q = 1.0 / (1.0 + (v / 120.0) ** 3)
        num += m * q
        den += q
    return num / np.maximum(den, 1e-6)


def noise(n, cells, rng):
    out = np.zeros((n, n), np.float32)
    for i in range(5):
        c = cells * 2 ** i
        out += cv2.resize(rng.random((c, c), np.float32), (n, n), interpolation=cv2.INTER_CUBIC) / 2 ** i
    return (out - out.min()) / (out.max() - out.min())


def portrait(photo, dark, glow, spark, rng):
    src = cv2.imread(photo, cv2.IMREAD_UNCHANGED)
    src = cv2.resize(src, (1024, 1024), interpolation=cv2.INTER_AREA).astype(np.float32)
    n = 1024
    a = src[:, :, 3:] / 255.0
    rgb = src[:, :, 2::-1]
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    dark, glow, spark = (np.array(c, np.float32) for c in (dark, glow, spark))
    # smoke, brightest behind the head
    d = np.hypot((xx - 0.5) * 1.05, yy - 0.42)
    light = np.clip(1.15 - d * 1.75, 0, 1) ** 1.5 * (0.45 + 0.75 * noise(n, 4, rng) ** 1.4)
    back = dark + (glow - dark) * light[..., None] * 0.8
    for _ in range(150):  # sparks
        x, y = rng.integers(0, n), int(n * rng.random() ** 0.6)
        s = rng.random() ** 3 * 3.2 + 0.8
        dot = np.zeros((n, n), np.float32)
        cv2.circle(dot, (int(x), int(y)), int(np.ceil(s)), 1.0, -1, cv2.LINE_AA)
        x0, y0, x1, y1 = max(x - 24, 0), max(y - 24, 0), x + 24, y + 24
        patch = cv2.GaussianBlur(dot[y0:y1, x0:x1], (0, 0), s * 0.9) * (1.0 + rng.random())
        back[y0:y1, x0:x1] += spark * patch[..., None]
    pic = back * (1 - a) + rgb * a
    broad, fine = paint(pic, 9), paint(pic, 4)
    face = np.exp(-(((xx - 0.5) / 0.15) ** 2 + ((yy - 0.42) / 0.19) ** 2) ** 2)[..., None]
    fig = cv2.GaussianBlur(a[..., 0], (0, 0), 3)[..., None]
    pic = broad * (1 - fig) + fine * fig
    pic = pic * (1 - face * 0.55) + (cv2.bilateralFilter(np.clip(back * (1 - a) + rgb * a, 0, 255).astype(np.float32), 7, 22, 4)) * face * 0.55
    # deeper contrast, crisp strokes, bust sinking into the dark
    pic += (pic - cv2.GaussianBlur(pic, (0, 0), 2.2)) * 0.6
    pic += (pic - cv2.GaussianBlur(pic, (0, 0), 40)) * 0.12
    t = np.clip(pic / 255.0, 0, 1)
    t = t * 0.8 + (t * t * (3 - 2 * t)) * 0.2
    grey = t.mean(2, keepdims=True)
    t = np.clip(grey + (t - grey) * 1.04, 0, 1)
    sink = np.clip((yy - 0.70) / 0.32, 0, 1) ** 1.4 * 0.72
    edge = np.clip((np.abs(xx - 0.5) - 0.30) / 0.22, 0, 1) ** 1.5 * 0.55
    k = (1 - (1 - sink) * (1 - edge))[..., None]
    t = t * (1 - k) + (dark / 255.0) * 0.8 * k
    out = cv2.resize((t * 255).astype(np.uint8), (512, 512), interpolation=cv2.INTER_AREA)
    return out[:, :, ::-1]


import os
for i, (hero, look) in enumerate(HEROES.items()):
    if not os.path.exists(f"{sys.argv[1]}/{hero}.png"): continue
    cv2.imwrite(f"{sys.argv[2]}/portrait_{hero}.png", portrait(f"{sys.argv[1]}/{hero}.png", *look, np.random.default_rng(i + 7)))
