"""Generate the hero ornament textures (gold relief, brocade, leather, hair strands ...).

Every map is drawn procedurally: 2D motifs -> distance-field bevel -> height -> normal/ORM/albedo.
Usage: python3 tools/characters/make_textures.py [--base <ara3d-data assets dir>]
"""
import argparse, math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as ndi

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "godot", "assets", "textures", "heroes")
rng = np.random.default_rng(108)


def blur(a, s, wrap=True):
    return ndi.gaussian_filter(a, s, mode="wrap" if wrap else "nearest")


def noise(n, scale, seed=0, octaves=4, aspect=(1, 1)):
    """Seamless fractal noise 0..1."""
    r = np.random.default_rng(seed)
    out = np.zeros((n, n)); amp = 1.0
    for o in range(octaves):
        s = max(scale / 2 ** o, 0.6)
        a = ndi.gaussian_filter(r.standard_normal((n, n)), (s * aspect[0], s * aspect[1]), mode="wrap")
        out += amp * a / (a.std() + 1e-9); amp *= 0.55
    out -= out.min(); return out / out.max()


def bevel(mask, width, wrap=True):
    """Rounded raised relief from a binary mask."""
    m = mask > 0.5
    if wrap:
        n = m.shape[0]; p = int(width * 2) + 2
        d = ndi.distance_transform_edt(np.pad(m, p, mode="wrap"))[p:p + n, p:p + m.shape[1]]
    else:
        d = ndi.distance_transform_edt(m)
    t = np.clip(d / width, 0, 1)
    return np.sqrt(1 - (1 - t) ** 2)


def normal_map(h, strength, wrap=True):
    mode = "wrap" if wrap else "nearest"
    gx = ndi.sobel(h, 1, mode=mode) / 8; gy = ndi.sobel(h, 0, mode=mode) / 8
    nx, ny = -gx * strength, gy * strength
    l = np.sqrt(nx * nx + ny * ny + 1)
    return np.stack([nx / l, ny / l, 1 / l], -1) * 0.5 + 0.5


def save(name, a, size=None):
    a = np.clip(a, 0, 1)
    im = Image.fromarray((a * 255 + 0.5).astype("uint8"))
    if size: im = im.resize((size, size), Image.LANCZOS)
    im.save(os.path.join(OUT, name + (".png" if im.mode in ("RGBA", "L") or name.endswith("_n") else ".jpg")), quality=92)


class Canvas:
    """Anti-aliased motif canvas in 0..1 coordinates (y down)."""
    def __init__(self, n): self.n = n; self.im = Image.new("L", (n, n), 0); self.d = ImageDraw.Draw(self.im)
    def P(self, pts): return [(x * self.n, y * self.n) for x, y in pts]
    def poly(self, pts, v=255): self.d.polygon(self.P(pts), fill=v)
    def disc(self, x, y, r, v=255): n = self.n; self.d.ellipse([(x - r) * n, (y - r) * n, (x + r) * n, (y + r) * n], fill=v)
    def ring(self, x, y, r, w, v=255):
        n = self.n; self.d.ellipse([(x - r) * n, (y - r) * n, (x + r) * n, (y + r) * n], outline=v, width=max(1, int(w * n)))
    def stroke(self, pts, w0, w1=None, v=255):
        w1 = w0 if w1 is None else w1; k = len(pts)
        for i, (x, y) in enumerate(pts): self.disc(x, y, (w0 + (w1 - w0) * i / max(1, k - 1)) / 2, v)
    def petal(self, x, y, ang, L, W, v=255):
        pts = []
        for i in range(33):
            t = i / 16.0; s = 1 if t <= 1 else -1; u = t if t <= 1 else 2 - t
            pts.append((u * L, s * W * math.sin(math.pi * u ** 0.75) * 0.5))
        c, s = math.cos(ang), math.sin(ang)
        self.poly([(x + a * c - b * s, y + a * s + b * c) for a, b in pts], v)
    def scroll(self, x, y, ang, size, turns=1.35, hand=1, w=0.016, leaves=True):
        pts = []
        for i in range(160):
            t = i / 159; a = ang + hand * t * turns * 2 * math.pi; r = size * (1 - t) ** 0.85
            pts.append((x + math.cos(a) * r, y + math.sin(a) * r))
        self.stroke(pts, w, w * 0.55); self.disc(x, y, w * 1.15)
        if leaves:
            for t in (0.06, 0.2, 0.34, 0.5):
                i = int(t * 159); px, py = pts[i]; a = ang + hand * t * turns * 2 * math.pi
                self.petal(px, py, a + hand * 0.7, size * 0.42 * (1 - t * .7), size * 0.2)
    def lotus(self, x, y, r, n=12, v=255):
        for k in range(n): self.petal(x, y, 2 * math.pi * k / n, r, r * 3.6 / n, v)
    def arr(self): return np.asarray(self.im, dtype=float) / 255


def fold(a, mx=True, my=False):
    n = a.shape[0]
    if mx: a = np.maximum(a, a[:, ::-1])
    if my: a = np.maximum(a, a[::-1])
    return a


def metal_set(name, h, strength, tone, dirt=0.75, size=1024, wrap=True, extra=None):
    """Write albedo / normal / ORM for ornate worked metal from a height field."""
    n = h.shape[0]
    wear = noise(n, 26, 5); fine = noise(n, 2.2, 6, 2)
    hh = h + 0.035 * fine + 0.05 * wear
    cav = np.clip((blur(h, 9, wrap) - h) * 2.4 + 0.10, 0, 1)
    edge = np.clip((h - blur(h, 5, wrap)) * 3.0, 0, 1)
    tone = np.array(tone)[None, None]
    alb = tone * (0.80 + 0.24 * wear[..., None])
    alb = alb * (1 - dirt * cav[..., None]) + np.array([0.09, 0.05, 0.02]) * dirt * cav[..., None] * 0.6
    alb = alb + edge[..., None] * 0.20 * (1 - alb)
    if extra is not None: alb = extra(alb)
    rough = np.clip(0.27 + 0.20 * wear + 0.42 * cav - 0.10 * edge, 0.12, 1)
    met = np.clip(1.0 - 0.55 * cav, 0, 1); ao = np.clip(1 - 0.95 * cav, 0, 1)
    save(name, alb, size); save(name + "_n", normal_map(hh, strength, wrap), size)
    save(name + "_orm", np.stack([ao, rough, met], -1), size)


def filigree(n=1024):
    c = Canvas(n)
    for x0, y0 in ((0.25, 0.25), (0.25, 0.75)):
        h = 1 if y0 < .5 else -1
        c.scroll(x0, y0, -0.4 * h, 0.185, hand=h, w=0.024)
        c.scroll(0.06, y0 + .25 * h, 1.4 * h, 0.09, hand=-h, w=0.015, leaves=False)
    a = fold(c.arr()); c2 = Canvas(n)
    c2.lotus(0.5, 0.5, 0.12, 10)
    for x, y in ((0, 0), (1, 0), (0, 1), (1, 1)): c2.lotus(x, y, 0.13, 12)
    b = c2.arr(); core = Canvas(n)
    for x, y in ((.5, .5), (0, 0), (1, 0), (0, 1), (1, 1)): core.disc(x, y, 0.035)
    return 0.62 * bevel(a, 15) + 0.72 * bevel(b, 13) * (1 - .3 * bevel(core.arr(), 20)) + .35 * bevel(core.arr(), 26)


def lamellar(n=1024, cols=8, rows=8):
    y, x = np.mgrid[0:n, 0:n] / n; h = np.zeros((n, n))
    for r in range(rows * 2 + 2):
        off = 0.5 * (r % 2); cy = (r - 1) / (rows * 2)
        u = (x * cols + off) % 1 - 0.5; v = (y - cy) * rows
        v = (v + rows / 2) % rows - rows / 2
        ins = (np.abs(u) < 0.47) & (v > -0.55) & (v < 0.62 - 1.35 * u * u)
        z = 0.35 + 0.42 * (v + .55) - 0.9 * u * u + 0.10 * (np.abs(u) < 0.045)
        stud = np.clip(1 - ((u) ** 2 + (v + .2) ** 2) / 0.006, 0, 1) ** .5 * .22
        h = np.where(ins, z + stud, h)
    return h


def border_strip(n=1024):
    """Tiling horizontal ornamental band (used on trims, belts, armlets)."""
    c = Canvas(n)
    for k in range(4):
        x = (k + .5) / 4
        c.petal(x, .86, -math.pi / 2, .62, .15); c.petal(x, .16, math.pi / 2, .2, .08)
        c.scroll(x - .075, .66, 0, .062, hand=1, w=.016, leaves=False); c.scroll(x + .075, .66, math.pi, .062, hand=-1, w=.016, leaves=False)
        for s in (0, 1): c.petal(k / 4 + s * .25, .82, -math.pi / 2, .36, .10)
    m = bevel(c.arr(), 16)
    y, x = np.mgrid[0:n, 0:n] / n
    beads = np.zeros((n, n))
    for yy in (0.055, 0.945):
        u = (x * 24) % 1 - .5; v = (y - yy) * 24
        beads = np.maximum(beads, np.sqrt(np.clip(1 - (u * u + v * v) * 5.0, 0, 1)))
    rails = np.zeros((n, n))
    for yy in (0.012, .105, .895, .988): rails = np.maximum(rails, np.clip(1 - np.abs(y - yy) / .013, 0, 1) ** .5)
    return np.maximum.reduce([m * .8, beads * .85, rails * .95])


def cuirass(kind, n=1024):
    """Bespoke breastplate relief; u = across chest, v = neck (0) to waist (1)."""
    c = Canvas(n)
    for y0, s, hd in ((.30, .135, 1), (.62, .11, -1), (.86, .085, 1)):
        c.scroll(.26, y0, .3 * hd, s, hand=hd, w=.020)
        c.scroll(.085, y0 + .1, 2.2, s * .62, hand=-hd, w=.014)
    for y0 in (.45, .74): c.scroll(.42, y0, 1.2, .05, hand=1, w=.012, leaves=False)
    a = .5 * bevel(fold(c.arr()), 12, False)
    e = Canvas(n)
    if kind == "sun":
        for k in range(16):
            r = .20 if k % 2 == 0 else .145
            e.petal(.5, .36, 2 * math.pi * k / 16, r, .05)
        e.petal(.5, .52, math.pi / 2, .34, .11)
    elif kind == "lotus":
        e.lotus(.5, .36, .17, 14); e.petal(.5, .5, math.pi / 2, .30, .12)
    elif kind == "bows":
        for sx in (-1, 1):
            cx = .5 + sx * .16
            pts = [(cx + sx * (.10 * math.cos(t) - .03), .38 + .15 * math.sin(t)) for t in np.linspace(-1.35, 1.35, 60)]
            e.stroke(pts, .020, .020); e.stroke([(cx - .1 + .2 * t, .46 - .16 * t if sx > 0 else .30 + .16 * t) for t in np.linspace(0, 1, 50)], .011)
        e.petal(.5, .58, math.pi / 2, .28, .13); e.lotus(.5, .22, .07, 8)
    else:  # silver patriarch: tiered plates + crest
        for k in range(3): e.petal(.5, .25 + .16 * k, math.pi / 2, .24, .17 - .03 * k)
        e.lotus(.5, .22, .09, 12)
    b = bevel(e.arr(), 20, False); core = Canvas(n); core.disc(.5, .36 if kind in ("sun", "lotus") else .22, .068 if kind == "sun" else .035)
    r = Canvas(n)
    # neck collar, centre ridge, pectoral + abdominal edging
    for w, y0 in ((.022, .10), (.012, .145)): r.stroke([(t, y0 + .11 * math.sin(math.pi * t) ** 2) for t in np.linspace(0, 1, 260)], w)
    for w, y0 in ((.018, .93), (.010, .895), (.012, .985)): r.stroke([(t, y0) for t in np.linspace(0, 1, 260)], w)
    pec = [(.5 + s * t * .40, .52 + .075 * math.sin(math.pi * t) - .05 * t) for s in (1, -1) for t in np.linspace(0, 1, 140)]
    r.stroke(pec, .013, .013)
    return np.maximum.reduce([a, .95 * b, 1.15 * bevel(core.arr(), 40, False), .85 * bevel(r.arr(), 9, False)])


def cloth_set(name, base, thread, n=1024):
    """Woven silk brocade: buta motifs and a gold border, colour variants baked per hero."""
    c = Canvas(n)
    for i in range(4):
        for j in range(4):
            x = (i + (.5 if j % 2 else 0) + .25) / 4; y = (j + .5) / 4
            for xx in (x, x - 1):
                c.petal(xx, y + .05, -math.pi / 2, .095, .062)
                for s in (-1, 1): c.petal(xx, y + .05, -math.pi / 2 + s * .95, .055, .03)
                c.disc(xx, y + .066, .008)
    m = np.clip(blur(c.arr(), 1.0), 0, 1); hole = ndi.binary_erosion(c.arr() > .5, iterations=9) & ~ndi.binary_erosion(c.arr() > .5, iterations=14)
    m = m * (1 - .85 * blur(hole.astype(float), 1))
    y, x = np.mgrid[0:n, 0:n]
    weave = .5 + .25 * np.sin(x * 2 * np.pi * 128 / n) * np.sign(np.sin(y * 2 * np.pi * 64 / n)) + .25 * np.sin(y * 2 * np.pi * 128 / n)
    mott = noise(n, 40, 11)
    alb = np.array(base)[None, None] * (.72 + .30 * mott[..., None] + .05 * weave[..., None])
    alb = alb * (1 - m[..., None]) + np.array(thread)[None, None] * (.8 + .25 * weave[..., None]) * m[..., None]
    save("cloth_" + name, alb, 512)


def shared_cloth_maps(n=1024):
    y, x = np.mgrid[0:n, 0:n]
    w = .5 + .5 * np.sin(x * 2 * np.pi * 128 / n) * np.sin(y * 2 * np.pi * 128 / n)
    h = .10 * w + 1.6 * noise(n, 46, 21, 3, (3.2, .7))
    save("cloth_n", normal_map(h, 7), 512)


def leather(n=512):
    h = noise(n, 5, 31, 4); cr = np.abs(noise(n, 14, 32) - .5) < .02
    h = h - .35 * blur(cr.astype(float), 1.2)
    t = noise(n, 40, 33)
    save("leather", np.array([.235, .125, .062])[None, None] * (.55 + .6 * h[..., None] + .35 * t[..., None])); save("leather_n", normal_map(h, 9))


def wood(n=512):
    h = noise(n, 3.0, 41, 3, (14, .8)); t = noise(n, 9, 42, 3, (9, 1))
    save("wood", np.array([.9, .85, .8])[None, None] * (.35 + .65 * (.6 * h + .4 * t))[..., None]); save("wood_n", normal_map(h, 6))


def strands(n=1024):
    """Hair-card texture: grey strands (tinted in-engine) with ragged alpha tips. v=0 root, v=1 tip."""
    img = np.zeros((n, n)); alpha = np.zeros((n, n)); y = np.arange(n)
    for k in range(1500):
        lane = k % 4; x0 = (lane + .5 + .40 * rng.standard_normal() * .55) / 4
        x0 = np.clip(x0, (lane + .06) / 4, (lane + .94) / 4)
        L = rng.uniform(.55, .99); f = rng.uniform(.5, 1.6); ph = rng.uniform(0, 6.28); am = rng.uniform(.003, .016)
        tone = rng.uniform(.38, 1.0); ys = np.arange(int(L * n)); t = ys / n
        xs = x0 + (((lane + .5) / 4) - x0) * .55 * (t / L) ** 2 + am * np.sin(ph + t * f * 6.28) * t
        wd = 2.6 * (1 - (t / L) ** 3) + .7
        for o in range(-3, 4):
            xi = np.clip((xs * n + o).astype(int), 0, n - 1); w = np.clip(wd - abs(o), 0, 1)
            sh = tone * (1 - .16 * abs(o)) * (.72 + .28 * np.sin(t * 9 + ph) ** 2)
            new = w > alpha[ys, xi] * .85
            img[ys, xi] = np.where(new, sh, img[ys, xi]); alpha[ys, xi] = np.maximum(alpha[ys, xi], w)
    col = np.where(alpha > .05, img, 0); wt = (alpha > .05).astype(float)
    fill = blur(col, 6, False) / (blur(wt, 6, False) + 1e-3); col = np.where(alpha > .05, col, np.clip(fill, .35, .8))
    save("strands", np.stack([col] * 3 + [np.clip(alpha * 1.15, 0, 1)], -1), 512)


SKINS = {  # source texture, tint, contrast
    "arjuna": ("young_caucasian_male_bare", (.60, .42, .30)), "karna": ("young_caucasian_male2_bare", (.52, .35, .24)),
    "bhishmacharya": ("old_caucasian_male_bare", (.64, .47, .36)), "dronacharya": ("old_caucasian_male_bare", (.55, .385, .275)),
    "kripacharya": ("middleage_caucasian_male_bare", (.57, .40, .29)),
    "ashwatthama": ("young_caucasian_male2_bare", (.565, .39, .275)),
}


def skins(base):
    for hero, (src, tint) in SKINS.items():
        a = np.asarray(Image.open(os.path.join(base, "textures", f"skin_{src}.jpg")).convert("RGB"), float) / 255
        lum = a.mean(-1, keepdims=True); hp = lum[..., 0] - ndi.gaussian_filter(lum[..., 0], 10)
        tone = np.array(tint); base_l = np.median(lum); a = .45 * a / np.median(a.reshape(-1, 3), 0) + .55 * lum / base_l  # neutralise the scan's cast, keep detail
        out = np.clip(a * tone + hp[..., None] * .5 * tone, 0, 1)
        n = out.shape[0]
        save("skin_" + hero, out, 1024)
        if hero in ("arjuna", "dronacharya", "karna", "kripacharya", "bhishmacharya", "ashwatthama"):
            h = ndi.gaussian_filter(lum[..., 0], .8) + .035 * noise(n, 1.6, 3, 2)
            save("skin_" + hero + "_n", normal_map(h, 7, False), 1024)


def face_and_hair(base):
    """Neutral (tintable) hair, plus eyes, brows and lashes from the CC0 base."""
    T = lambda f: Image.open(os.path.join(base, "textures", f)).convert("RGBA")
    for src, dst, size in (("hair_long01", "hair_long", 1024), ("hair_rehmanpolanski_hair_bun_brown", "hair_bun", 1024)):
        a = np.asarray(T(src + ".png"), float) / 255; g = a[..., :3].max(-1); al = a[..., 3]; m = al > .3
        lo, hi = np.percentile(g[m], (3, 97)); g = np.clip((g - lo) / (hi - lo), 0, 1) * .8 + .2
        if dst == "hair_long": yy = np.linspace(0, 1, g.shape[0])[:, None]; g = np.clip(g * (.75 + .9 * yy), 0, 1)
        save(dst, np.stack([g, g, g, al], -1), size)
    for src, dst, size in (("eyes_darkbrown", "eye_dark", 512), ("eyes_brown", "eye_brown", 512), ("eyes_grey", "eye_grey", 512), ("eyebrows_eyebrow010", "brow_heavy", 256), ("eyebrows_eyebrow001", "brow_soft", 256), ("eyelashes_eyelashes02", "lash", 256)):
        a = np.asarray(T(src + ".png"), float) / 255
        if dst.startswith("brow"): a = np.concatenate([np.clip(a[..., :3] * 0 + .8, 0, 1), np.clip(a[..., 3:] * 1.7, 0, 1)], -1)
        save(dst, a, size)


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--base"); ap.add_argument("--only"); o = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    GOLD, SILVER, BRONZE = (.93, .66, .27), (.80, .82, .86), (.74, .50, .22)
    jobs = {
        "filigree": lambda: metal_set("filigree", filigree(), 15, (1, 1, 1)),
        "lamellar": lambda: metal_set("lamellar", lamellar(), 15, (1, 1, 1), size=512),
        "border": lambda: metal_set("border", border_strip(), 15, (1, 1, 1), size=512),
        "cu1": lambda: metal_set("cuirass_lotus", cuirass("lotus"), 15, (1, 1, 1), wrap=False),
        "cu2": lambda: metal_set("cuirass_sun", cuirass("sun"), 15, (1, 1, 1), wrap=False),
        "cu3": lambda: metal_set("cuirass_bows", cuirass("bows"), 15, (1, 1, 1), wrap=False),
        "cu4": lambda: metal_set("cuirass_tier", cuirass("tier"), 15, (1, 1, 1), wrap=False),
        "cloth": lambda: (shared_cloth_maps(), cloth_set("arjuna", (.035, .075, .36), (.86, .62, .24)), cloth_set("karna", (.40, .025, .03), (.90, .60, .20)),
                  cloth_set("bhishmacharya", (.74, .70, .62), (.62, .48, .24)), cloth_set("dronacharya", (.66, .20, .035), (.88, .60, .20)),
                  cloth_set("kripacharya", (.025, .20, .115), (.80, .62, .24)), cloth_set("ashwatthama", (.135, .020, .016), (.72, .42, .17))),
        "misc": lambda: (leather(), wood(), strands()),
    }
    def oxblood(h, name):
        """Battle-worn dark red lacquer with the relief picked out in antique gold (reuses the base normal/ORM maps)."""
        n = h.shape[0]; m = np.clip((h - blur(h, 40)) * 5 - .15, 0, 1)[..., None]; w = noise(n, 60, 71)[..., None]; g = noise(n, 5, 72)[..., None]; sc = np.clip(noise(n, 3.0, 73, 3, (1.2, 16)) - .74, 0, 1)[..., None] * 5
        ox = np.array([.30, .085, .065]) * (.55 + .75 * w) + np.array([.10, .085, .075]) * np.clip(g - .55, 0, 1) * 2; ox = ox + np.array([.40, .33, .28]) * np.clip(sc, 0, 1)
        save(name, np.clip(ox * (1 - m) + np.array([.80, .56, .24]) * (.65 + .5 * w) * m, 0, 1), 1024)
    jobs["ox"] = lambda: (oxblood(filigree(), "filigree_ox"), oxblood(cuirass("lotus"), "cuirass_lotus_ox"))
    if o.base: jobs["skins"] = lambda: (skins(o.base), face_and_hair(o.base))
    for k, f in jobs.items():
        if not o.only or k in o.only.split(","): f(); print("ok", k, flush=True)


if __name__ == "__main__": main()
