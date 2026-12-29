"""The sky of the Vishvarupa and the halo behind it, painted with numpy: python3 tools/world/make_cosmos.py

cosmos.jpg  the whole sky round about: clouds of light, dust lanes, stars, a galaxy behind the figure (at the middle of the picture)
halo.jpg    three rings to turn against each other: red the inner lotus and its rays, green beads and petals, blue the outer flames
"""
import os
import cv2
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/assets/textures/world")
rng = np.random.default_rng(11)


def noise3(p, seed, octaves=6, gain=.52):
    """Smooth noise at points on (or near) a sphere: no seam and no poles."""
    r = np.random.default_rng(seed); g = r.random((64, 64, 64)).astype(np.float32); out = np.zeros(p.shape[:2], np.float32); a = 1.0; tot = 0
    for o in range(octaves): out += a * map_coordinates(g, [(p[..., k] * 3.1 * 2 ** o + 7.3 * o + 11) % 64 for k in range(3)], order=1, mode="grid-wrap"); tot += a; a *= gain
    return out / tot


def cosmos(w=2048):
    h = w // 2; th, ph = np.meshgrid((np.arange(w) + .5) / w * 2 * np.pi - np.pi, np.pi / 2 - (np.arange(h) + .5) / h * np.pi); p = np.stack([np.cos(ph) * np.sin(th), np.sin(ph), np.cos(ph) * np.cos(th)], -1).astype(np.float32)
    q = p + .55 * np.stack([noise3(p, s, 4) - .5 for s in (1, 2, 3)], -1); a = noise3(q * 1.0, 4); b = noise3(q * 1.5, 5); d = noise3(q * 2.4, 6, 7); s = lambda x, lo, hi: np.clip((x - lo) / (hi - lo), 0, 1) ** 2 * (3 - 2 * np.clip((x - lo) / (hi - lo), 0, 1))
    lane = np.exp(-((p @ np.array([.42, .80, -.42]) + .22 * (a - .5)) / .24) ** 2); heart = np.exp(-(th / .75) ** 2 - ((ph - .42) / .55) ** 2)
    img = np.zeros((h, w, 3), np.float32) + np.array([.010, .012, .042]); body = s(a, .40, .74); fil = 1 - np.abs(d - .5) * 6; fil = np.clip(fil, 0, 1) ** 2
    img += body[..., None] * np.array([.10, .05, .24]) * 1.1; img += (s(b, .46, .74) * (.35 + lane))[..., None] * np.array([.42, .10, .34]) * .75; img += (lane * s(d, .36, .70))[..., None] * np.array([.55, .34, .40]) * .60
    img += (heart * (.25 + .9 * s(d, .38, .66)))[..., None] * np.array([1.0, .52, .18]) * .62; img += (s(noise3(q * 1.1, 8), .50, .74) * (1 - heart))[..., None] * np.array([.04, .26, .40]) * .75; img += (fil * body * (.3 + lane))[..., None] * np.array([.9, .55, .5]) * .16
    img *= (1 - .72 * s(noise3(q * 2.0, 9, 7), .50, .66) * (.35 + .65 * lane))[..., None]
    st = np.zeros_like(img)
    for n, lo, hi, r in ((16000, .12, .6, .0), (2200, .6, 1.6, .55), (190, 1.6, 4.5, 1.1)):
        y = np.arcsin(rng.uniform(-1, 1, n)); y = ((np.pi / 2 - y) / np.pi * h).astype(int).clip(3, h - 4); x = rng.integers(3, w - 3, n); m = rng.uniform(lo, hi, n) * (1 + 1.2 * lane[y, x]); tint = np.stack([rng.uniform(.75, 1, n), rng.uniform(.8, .95, n), rng.uniform(.75, 1.1, n)], 1); one = np.zeros_like(img); np.add.at(one, (y, x), tint * m[:, None]); st += one if r == 0 else np.stack([gaussian_filter(one[..., k], r) for k in range(3)], -1) * (2 * np.pi * r * r) ** .8
    for _ in range(26):  # the brightest have a cross of light
        y, x = rng.integers(60, h - 60), rng.integers(40, w - 40); L = rng.integers(8, 22)
        for k in range(-L, L + 1): v = (1 - abs(k) / (L + 1)) ** 3 * .9; st[y, x + k] += v; st[y + k, x] += v
    img = 1 - np.exp(-(img + st) * 1.5); cv2.imwrite(f"{OUT}/cosmos.jpg", (np.clip(img, 0, 1) ** (1 / 2.2) * 255 + rng.uniform(0, 1, img.shape)).clip(0, 255).astype(np.uint8)[..., ::-1], [cv2.IMWRITE_JPEG_QUALITY, 88])


def halo(n=1024):
    k = 2; N = n * k; c = (N - 1) / 2; U = N / 2
    def draw(f): im = np.zeros((N, N), np.uint8); f(im); return im.astype(np.float32) / 255
    pt = lambda r, a: (int((c + r * U * np.cos(a)) * 16), int((c + r * U * np.sin(a)) * 16)); ring = lambda im, r, t, v=255: cv2.circle(im, pt(0, 0), int(r * U * 16), v, max(1, int(t * U)), cv2.LINE_AA, 4)
    def petal(im, r0, r1, w, a, v, t=0, tip=1.0):
        s = np.linspace(0, 1, 24); half = w * np.sin(np.pi * s ** .8) ** .9; q = [pt(r0 + (r1 - r0) * x, a + y) for x, y in zip(s, half)] + [pt(r0 + (r1 - r0) * x, a - y) for x, y in zip(s[::-1], half[::-1])]; q = np.array([q], np.int32); cv2.fillPoly(im, q, v, cv2.LINE_AA, 4) if t == 0 else cv2.polylines(im, q, True, v, max(1, int(t * U)), cv2.LINE_AA, 4)
    def inner(im):
        for i in range(24): petal(im, .30, .47, .115, i * np.pi / 12, 70); petal(im, .30, .47, .115, i * np.pi / 12, 255, .004)
        for i in range(24): petal(im, .30, .43, .055, (i + .5) * np.pi / 12, 150); petal(im, .30, .43, .055, (i + .5) * np.pi / 12, 255, .003)
        for r, t in ((.295, .010), (.275, .003), (.255, .003), (.478, .005)): ring(im, r, t)
        for i in range(72): cv2.circle(im, pt(.265, i * np.pi / 36), int(.0055 * U * 16), 255, -1, cv2.LINE_AA, 4)
    def middle(im):
        for r, t in ((.500, .004), (.520, .010), (.612, .010), (.632, .003), (.700, .006)): ring(im, r, t)
        for i in range(36):
            a = i * np.pi / 18; petal(im, .530, .602, .062, a, 120); petal(im, .530, .602, .062, a, 255, .0035); cv2.circle(im, pt(.566, a + np.pi / 36), int(.010 * U * 16), 255, max(1, int(.003 * U)), cv2.LINE_AA, 4)
        for i in range(108): cv2.circle(im, pt(.652, i * np.pi / 54), int(.0085 * U * 16), 230, -1, cv2.LINE_AA, 4)
        for i in range(54): q = np.array([[pt(.668, i * np.pi / 27 - .045), pt(.695, i * np.pi / 27), pt(.668, i * np.pi / 27 + .045)]], np.int32); cv2.polylines(im, q, False, 255, max(1, int(.003 * U)), cv2.LINE_AA, 4)
    def outer(im):
        for i in range(48):
            a = i * np.pi / 24; L = .93 if i % 2 else .84
            for g, v in ((1.0, 90), (.62, 170), (.30, 255)):
                s = np.linspace(0, 1, 26); r = .712 + (L - .712) * s * (.5 + .5 * g if g < 1 else 1); wob = .055 * np.sin(s * 5.0) * s; half = .058 * g * (1 - s) ** .8 * (1 + .6 * np.sin(s * 3)); q = [pt(x, a + y + z) for x, y, z in zip(r, wob, half)] + [pt(x, a + y - z) for x, y, z in zip(r[::-1], wob[::-1], half[::-1])]; cv2.fillPoly(im, np.array([q], np.int32), v, cv2.LINE_AA, 4)
        ring(im, .710, .006)
    y, x = np.mgrid[0:N, 0:N]; r = np.hypot(x - c, y - c) / U; a = np.arctan2(y - c, x - c); rays = (np.clip(np.cos(a * 24), 0, 1) ** 6 * .30 + np.clip(np.cos(a * 60 + 1), 0, 1) ** 10 * .16) * np.clip((.30 - np.abs(r - .30)) / .30, 0, 1); out = []
    for f, extra in ((inner, rays), (middle, 0), (outer, 0)): m = draw(f); m = np.clip(m * .80 + gaussian_filter(m, 5 * k) * .55 + gaussian_filter(m, 18 * k) * .5 + extra, 0, 1); out.append(cv2.resize(m.astype(np.float32), (n, n), interpolation=cv2.INTER_AREA))
    cv2.imwrite(f"{OUT}/halo.jpg", (np.stack(out[::-1], -1) * 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 90, cv2.IMWRITE_JPEG_SAMPLING_FACTOR, cv2.IMWRITE_JPEG_SAMPLING_FACTOR_444])


if __name__ == "__main__": cosmos(); halo()
