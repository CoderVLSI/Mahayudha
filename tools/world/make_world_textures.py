"""Procedural, seamless battlefield textures (no downloads). Run: python3 tools/world/make_world_textures.py"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); sys.path.insert(0, os.path.join(ROOT, "tools", "characters"))
import make_textures as mt
from make_textures import blur, noise, normal_map, save, Canvas, bevel
mt.OUT = os.path.join(ROOT, "godot", "assets", "textures", "world")
mix = lambda a, b, t: np.asarray(a) * (1 - t[..., None]) + np.asarray(b) * t[..., None]


def voronoi(n, k, seed):
    r = np.random.default_rng(seed); p = r.random((k, 2)) * n; m = np.ones((n, n), bool); lab = np.zeros((n, n), int)
    for i, (x, y) in enumerate(p): m[int(y) % n, int(x) % n] = False; lab[int(y) % n, int(x) % n] = i
    M = np.tile(m, (3, 3))[n // 2:n // 2 + 2 * n, n // 2:n // 2 + 2 * n]; Lb = np.tile(lab, (3, 3))[n // 2:n // 2 + 2 * n, n // 2:n // 2 + 2 * n]; d, idx = ndi.distance_transform_edt(M, return_indices=True); L = Lb[idx[0], idx[1]]; s = slice(n // 2, n // 2 + n); L, d = L[s, s], d[s, s]
    e = (L != np.roll(L, 1, 0)) | (L != np.roll(L, 1, 1)); return L, d, e


def dirt(n=1024):
    w = noise(n, 70, 1); f = noise(n, 6, 2, 4); L, _, e = voronoi(n, 260, 3); de = ndi.distance_transform_edt(~np.tile(e, (3, 3)))[n:2 * n, n:2 * n]; crack = np.exp(-(de / 2.2) ** 2) * np.clip(w * 2.4 - 1.05, 0, 1)
    rng = np.random.default_rng(4); peb = np.zeros((n, n)); tone = np.ones((n, n))
    for _ in range(900):
        r = rng.uniform(2, 9) * (rng.random() < .25) + rng.uniform(1.5, 3.5); x, y = rng.integers(0, n, 2); R = int(r * 1.5) + 1; yy, xx = np.mgrid[-R:R + 1, -R:R + 1]; a = rng.uniform(0, 3.1); u = xx * math.cos(a) + yy * math.sin(a); v = -xx * math.sin(a) + yy * math.cos(a); d = np.sqrt((u / r) ** 2 + (v / (r * rng.uniform(.6, .95))) ** 2); h = np.sqrt(np.clip(1 - d * d, 0, 1)) * min(1, r / 7); iy, ix = (y + yy) % n, (x + xx) % n; m = h > peb[iy, ix]; peb[iy, ix] = np.maximum(peb[iy, ix], h); tone[iy, ix] = np.where(m & (h > 0), rng.uniform(.8, 1.5), tone[iy, ix])
    h = .45 * f + .3 * w - .55 * crack + .6 * peb; c = mix((.33, .225, .135), (.52, .385, .245), np.clip(.25 + .5 * w + .5 * (f - .5), 0, 1)) * (.82 + .36 * f[..., None]); c = mix(c, (.45, .40, .34) * tone[..., None], np.clip(peb * 3, 0, 1) * .8) * (1 - .55 * crack[..., None])
    save("dirt", c); save("dirt_n", normal_map(h, 11), 1024)


def grass(n=1024):
    rng = np.random.default_rng(5); S = 2; im = Image.new("RGB", (n * S, n * S), (62, 52, 30)); hh = Image.new("L", (n * S, n * S), 40); d = ImageDraw.Draw(im); dh = ImageDraw.Draw(hh)
    for i in range(24000):
        x, y = rng.random(2) * n * S; a = rng.uniform(0, 6.28); L = rng.uniform(22, 62) * S / 2; k = i / 24000; dry = rng.random() < .62; c = np.array((150, 126, 68) if dry else (92, 98, 44)) * (.45 + .62 * k) * rng.uniform(.75, 1.2); q = [(x, y), (x + math.cos(a) * L * .5, y + math.sin(a) * L * .5), (x + math.cos(a + .3) * L, y + math.sin(a + .3) * L)]
        for ox in (-n * S, 0, n * S):
            for oy in (-n * S, 0, n * S):
                if -80 < x + ox < n * S + 80 and -80 < y + oy < n * S + 80: p = [(u + ox, v + oy) for u, v in q]; d.line(p, fill=tuple(int(min(255, t)) for t in c), width=S + 1); dh.line(p, fill=int(60 + 190 * k), width=S + 1)
    a = np.asarray(im.resize((n, n), Image.LANCZOS), float) / 255; h = np.asarray(hh.resize((n, n), Image.LANCZOS), float) / 255; w = noise(n, 60, 6); save("grass", a * (.75 + .5 * w[..., None])); save("grass_n", normal_map(blur(h, 1), 5), 1024)


def rock(n=1024):
    a = noise(n, 60, 7, 5); s = noise(n, 14, 8, 4, (.35, 3.2)); L, d, e = voronoi(n, 70, 9); de = ndi.distance_transform_edt(~np.tile(e, (3, 3)))[n:2 * n, n:2 * n]; cr = np.exp(-(de / 3.0) ** 2) * (noise(n, 40, 10) > .45); f = noise(n, 3, 11, 3); h = .6 * a + .45 * s + .16 * f - .4 * blur(cr.astype(float), 1); h = (h - h.min()) / (h.max() - h.min())
    c = mix((.27, .235, .21), (.60, .53, .45), np.clip(h * 1.25 - .1, 0, 1)); c = mix(c, (.46, .30, .19), np.clip(noise(n, 50, 12) * 1.8 - 1.05, 0, 1) * .55); c = c * (1 - .5 * blur(cr.astype(float), 1.5)[..., None]) * (.86 + .28 * f[..., None]); save("rock", c); save("rock_n", normal_map(h, 16), 1024)


def stone(n=1024):
    """Sandstone ashlar: 8 courses, with a carved lotus frieze on the top course."""
    m = np.zeros((n, n)); tone = np.zeros((n, n)); rng = np.random.default_rng(13); H = n // 8
    for r in range(8):
        k = 4; w = n // k; o = (r % 2) * w // 2
        for c in range(k):
            x0 = c * w + o; g = 4; ys = slice(r * H + g, (r + 1) * H - g); xs = np.arange(x0 + g, x0 + w - g) % n; m[np.ix_(range(ys.start, ys.stop), xs)] = 1; tone[np.ix_(range(ys.start, ys.stop), xs)] = rng.uniform(-.5, .5)
    b = bevel(m, 9); f = noise(n, 4, 14, 4); w = noise(n, 60, 15); h = .55 * b + .25 * f + .1 * w; C = Canvas(n)
    for i in range(16): C.petal((i + .5) / 16, .118, -math.pi / 2, .10, .055); C.disc((i + 1) / 16 % 1, .03, .010)
    fr = bevel(C.arr(), 8); top = np.zeros((n, n)); top[:H] = 1; h = h * (1 - top) + top * (.35 + .5 * fr + .1 * f)
    c = mix((.50, .34, .215), (.80, .62, .43), np.clip(.5 + tone * .35 + (w - .5) * .7 + (f - .5) * .5, 0, 1)); c = c * (.45 + .55 * np.clip(h * 1.6, 0, 1))[..., None]; streak = np.clip(noise(n, 10, 16, 3, (9, .6)) * 2 - 1.1, 0, 1); c = mix(c, (.26, .19, .13), streak * .45); save("stone", c); save("stone_n", normal_map(h, 12), 1024)


def bark(n=512):
    s = noise(n, 9, 17, 4, (4, .45)); r = np.abs(s - .5) * 2; f = noise(n, 2.5, 18, 3); h = r ** .7 * .8 + .2 * f; save("bark", mix((.115, .085, .06), (.42, .34, .26), np.clip(h * 1.15, 0, 1))); save("bark_n", normal_map(h, 9))


def canvas(n=512):
    y, x = np.mgrid[0:n, 0:n]; wv = .5 + .25 * np.sin(x * 2 * math.pi * 96 / n) + .25 * np.sin(y * 2 * math.pi * 96 / n); d = noise(n, 50, 19); st = np.clip(noise(n, 14, 20, 4, (5, .8)) * 2 - .95, 0, 1); a = (.80 + .16 * wv) * (.78 + .30 * d) * (1 - .30 * st); save("canvas", np.stack([a, a * .985, a * .95], -1)); save("canvas_n", normal_map(.6 * noise(n, 26, 21, 3, (3, .7)) + .06 * wv, 10))


def banner(n=1024):
    """Heraldic war banner as a mask: R = field shade, G = gold thread, B = weave."""
    c = Canvas(n); c.ring(.5, .40, .215, .018); c.ring(.5, .40, .165, .010)
    for k in range(16): a = 2 * math.pi * k / 16; c.petal(.5 + math.cos(a) * .225, .40 + math.sin(a) * .225, a, .085 if k % 2 else .06, .035)
    for k in range(8): a = 2 * math.pi * k / 8; c.stroke([(.5, .40), (.5 + math.cos(a) * .16, .40 + math.sin(a) * .16)], .014, .010)
    c.disc(.5, .40, .045)
    for x in (.045, .085, .915, .955): c.stroke([(x, i / 60) for i in range(61)], .010)
    for i in range(18): c.petal(.065, i / 18, math.pi / 2, .045, .016); c.petal(.935, i / 18, math.pi / 2, .045, .016)
    for y in (.72, .76, .88, .92): c.stroke([(i / 60, y) for i in range(61)], .008)
    for i in range(10): c.petal((i + .5) / 10, .87, -math.pi / 2, .09, .045)
    y, x = np.mgrid[0:n, 0:n]; wv = .5 + .25 * np.sin(x * 2 * math.pi * 128 / n) + .25 * np.sin(y * 2 * math.pi * 128 / n); f = noise(n, 60, 22) * .5 + .5 * noise(n, 12, 23, 3, (5, .8)); save("banner", np.stack([.55 + .45 * f, blur(c.arr(), 1), wv], -1))


def cards():
    rng = np.random.default_rng(24); n = 1024; im = Image.new("RGBA", (n, n), (96, 88, 46, 0)); d = ImageDraw.Draw(im)
    for i in range(130):
        x = rng.normal(.5, .15) * n; L = rng.uniform(.35, .97) * n; b = rng.normal(0, .24) * n; w = rng.uniform(7, 15); k = i / 130; c = np.array((186, 160, 92) if rng.random() < .55 else (112, 122, 56)) * (.45 + .65 * k); pts = [(x + b * t * t, n - L * t) for t in np.linspace(0, 1, 14)]; poly = [(p[0] - w * (1 - t) ** .7 * .5, p[1]) for p, t in zip(pts, np.linspace(0, 1, 14))] + [(p[0] + w * (1 - t) ** .7 * .5, p[1]) for p, t in list(zip(pts, np.linspace(0, 1, 14)))[::-1]]; d.polygon(poly, fill=tuple(int(min(255, q)) for q in c) + (255,))
        if rng.random() < .22: p = pts[-1]; [d.ellipse([p[0] - 6 + rng.normal(0, 3), p[1] + 11 * j - 7, p[0] + 6, p[1] + 11 * j + 7], fill=(205, 178, 112, 255)) for j in range(6)]
    bleed(im, "grass_card", 512)
    im = Image.new("RGBA", (n, n), (52, 70, 28, 0)); d = ImageDraw.Draw(im)
    for i in range(240):
        r = math.sqrt(rng.random()) * .43 * n; a = rng.uniform(0, 6.28); x, y = n / 2 + r * math.cos(a), n / 2 + r * math.sin(a); L = rng.uniform(55, 100); th = a + rng.normal(0, .7); k = i / 240; c = np.array((92, 122, 46)) * (.35 + .85 * k) * rng.uniform(.8, 1.15); c[0] *= rng.uniform(.8, 1.35); pts = []
        for t in np.linspace(0, 1, 9): pts.append((L * t, L * .27 * math.sin(math.pi * t ** .8)))
        for t in np.linspace(1, 0, 9): pts.append((L * t, -L * .27 * math.sin(math.pi * t ** .8)))
        R = [(x + u * math.cos(th) - v * math.sin(th), y + u * math.sin(th) + v * math.cos(th)) for u, v in pts]; d.polygon(R, fill=tuple(int(min(255, q)) for q in c) + (255,)); d.line([(x, y), R[8]], fill=tuple(int(min(255, q * 1.3)) for q in c) + (255,), width=3)
    bleed(im, "leaf_card", 512)


def bleed(im, name, size):
    a = np.asarray(im, float) / 255; m = (a[..., 3] > .5).astype(float); c = a[..., :3] * m[..., None]; f = np.stack([blur(c[..., i], 14, False) for i in range(3)], -1) / (blur(m, 14, False)[..., None] + 1e-3); far = c.sum((0, 1)) / m.sum(); t = np.clip(blur(m, 14, False) * 20, 0, 1)[..., None]; rgb = np.where(m[..., None] > 0, a[..., :3], f * t + far * (1 - t)); save(name, np.concatenate([rgb, a[..., 3:]], -1), size)


def fx(n=256):
    y, x = (np.mgrid[0:n, 0:n] + .5) / n * 2 - 1; r = np.hypot(x, y); one = np.ones((n, n)); g = np.clip(1 - r, 0, 1); save("fx_glow", np.stack([one] * 3 + [g ** 2.6 + .5 * np.exp(-(r / .10) ** 2)], -1))
    f = noise(n, 26, 25, 5); a = np.clip((f - .28 - .85 * np.clip(r - .15, 0, 1)) * 2.6, 0, 1); a = blur(a, 1.5, False) * np.clip((1 - r) * 4, 0, 1); lit = np.clip(.62 + .5 * (f - .5) - .22 * y, 0, 1); save("fx_smoke", np.stack([lit] * 3 + [a], -1))
    s = np.clip(np.exp(-(x / .07) ** 2) * np.clip(1 - np.abs(y), 0, 1) ** 1.6, 0, 1); save("fx_spark", np.stack([one] * 3 + [s], -1), 128)


if __name__ == "__main__":
    os.makedirs(mt.OUT, exist_ok=True); jobs = dict(dirt=dirt, grass=grass, rock=rock, stone=stone, bark=bark, canvas=canvas, banner=banner, cards=cards, fx=fx); from multiprocessing import Pool
    pick = sys.argv[1].split(",") if len(sys.argv) > 1 else list(jobs)
    with Pool(4) as p: [q.get() for q in [p.apply_async(jobs[k]) for k in pick]]
    print("ok", ", ".join(pick))
