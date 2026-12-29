"""Gives the people of the game faces that move: bones under the head for the jaw, the corners of the lips, brows and lids,
a cut between the lips of those whose mouth is only a photograph, and behind the lips a mouth with teeth and tongue.
python3 tools/characters/make_faces.py <out directory> <model.glb>...     (after fit_story.py / fit_warriors.py; refuses a model that has a jaw)
scripts/hero_face.gd moves the bones. Metres, y up, people face -z."""
import copy, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components
from scipy.sparse.linalg import spsolve
from scipy.spatial import cKDTree
import trimesh
from glbio import CT, Writer, acc, joints, load

# eyes (x, y), brows y, lip line from -x to x in steps of 2.8 mm (traced in the pictures, tenths of a millimetre)
FACES = {
    "arjuna": (.032, 1.705, 1.717, .0235, [16486, 16486, 16484, 16486, 16488, 16490, 16490, 16488, 16484, 16484, 16486, 16490, 16488, 16486, 16482, 16482, 16482]),
    "karna": (.032, 1.804, 1.815, .0255, [17364, 17364, 17368, 17372, 17378, 17378, 17378, 17378, 17374, 17374, 17374, 17378, 17378, 17374, 17372, 17364, 17358, 17358, 17358]),
    "bhishmacharya": (.031, 1.829, 1.840, .019, [17644, 17660, 17660, 17664, 17664, 17660, 17660, 17664, 17664, 17664, 17660, 17656, 17648, 17638]),
    "dronacharya": (.030, 1.701, 1.711, .018, [16348, 16362, 16362, 16370, 16370, 16370, 16366, 16370, 16370, 16366, 16364, 16358, 16350]),
    "kripacharya": (.031, 1.733, 1.743, .019, [16712, 16722, 16722, 16724, 16722, 16722, 16718, 16718, 16720, 16722, 16722, 16718, 16714, 16706]),
    "ashwatthama": (.032, 1.770, 1.781, .0255, [17060, 17060, 17062, 17064, 17068, 17068, 17066, 17064, 17060, 17060, 17064, 17064, 17064, 17064, 17060, 17056, 17052, 17052, 17052]),
}
STORY = (.033, 1.706, 1.7275, .0238, [16345, 16352, 16359, 16356, 16349, 16341, 16334, 16330, 16330, 16330, 16334, 16341, 16349, 16356, 16359, 16352, 16345])
BONES = ["jaw", "lip.L", "lip.R", "brow.L", "brow.R", "lid.L", "lid.R"]


def S(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def parts(P, I):
    u, k = np.unique(P.round(5), axis=0, return_inverse=True); k = k.ravel(); T = k[I]
    return k, connected_components(coo_matrix((np.ones(len(T) * 2), (np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]])), (len(u),) * 2))[1][k]


def settle(key, T, fixed, value):
    """Fixed vertices keep their value, the others settle between them along the skin; the lips only meet at their corners."""
    n = key.max() + 1; E = key[np.concatenate([T[:, :2], T[:, 1:], T[:, [2, 0]]])]; A = coo_matrix((np.ones(len(E)), (E[:, 0], E[:, 1])), (n, n)).tocsr(); A = ((A + A.T) > 0).astype(float)
    L = (diags(np.asarray(A.sum(1)).ravel() + 1e-6) - A).tocsr(); f = np.zeros(n, bool); v = np.zeros(n); f[key[fixed]] = True; v[key[fixed]] = value[fixed]; x = v.copy()
    x[~f] = spsolve(L[~f][:, ~f].tocsc(), -L[~f][:, f] @ v[f]); return x[key]


def split(A, I, where):
    """Splits every edge for which where(p, q) gives a place between 0 and 1. A: one row per vertex, position first."""
    E = np.concatenate([I[:, [0, 1]], I[:, [1, 2]], I[:, [2, 0]]]); s = np.sort(E, 1); e, r = np.unique(s, axis=0, return_inverse=True); r = r.ravel().reshape(3, -1).T
    p, q = A[e[:, 0], :3], A[e[:, 1], :3]; swap = np.array([tuple(a) > tuple(b) for a, b in zip(p, q)])
    a = np.where(swap, e[:, 1], e[:, 0]); b = np.where(swap, e[:, 0], e[:, 1]); t = where(A[a, :3], A[b, :3]); m = t > 0
    new = np.full(len(e), -1); new[m] = len(A) + np.arange(m.sum()); A = np.r_[A, A[a[m]] * (1 - t[m, None]) + A[b[m]] * t[m, None]]
    out = []
    for (x, y, z), k in zip(I, new[r]):
        n = (k >= 0).sum()
        if n == 0: out.append((x, y, z)); continue
        if n == 3: out += [(x, k[0], k[2]), (k[0], y, k[1]), (k[2], k[1], z), (k[0], k[1], k[2])]; continue
        v, w = [x, y, z], list(k)
        if n == 1:
            while w[0] < 0: v, w = v[1:] + v[:1], w[1:] + w[:1]
            out += [(v[0], w[0], v[2]), (w[0], v[1], v[2])]
        else:
            while w[2] >= 0: v, w = v[1:] + v[:1], w[1:] + w[:1]
            out += [(w[0], v[1], w[1]), (v[0], w[0], w[1]), (v[0], w[1], v[2])]
    return A, np.array(out)


class Face:
    def __init__(self, who):
        self.photo = who in FACES; self.ex, self.ey, self.by, self.hw, line = FACES.get(who, STORY); self.lx = np.linspace(-1, 1, len(line)) * self.hw; self.ly = np.array(line) * 1e-4; self.yc = float(self.line(0.0))
    def line(self, x): return np.interp(x, self.lx, self.ly)
    def jaw(self, P):
        """How far a point goes with the jaw, by its place."""
        x, y, z = P.T; d = self.line(x) - y; half = self.hw * .95 + 1.4 * np.maximum(d, 0); t = np.clip(1 - (np.abs(x) / half) ** 2, 0, 1) ** .6
        return np.where(d >= 0, t, 0) * S(-.035, -.085, z)
    def rest(self, P, skin):
        """Lips' corners, brows and lids: n x 6"""
        x, y, z = P.T; out = np.zeros((len(P), 6)); front = S(-.055, -.085, z)
        for k, s in enumerate((self.left, -self.left)):
            sx = x * s
            out[:, k] = .85 * np.exp(-((sx - self.hw) / .012) ** 2 - ((y - self.line(x)) / .013) ** 2) * front
            out[:, 2 + k] = np.exp(-((sx - self.ex) / .020) ** 2 - ((y - self.by) / .0085) ** 2) * front
            c = np.sqrt(np.clip(1 - ((sx - self.ex) / .0185) ** 2, 0, 1)); d = y - self.ey
            low = S(-.0040, .0035, d) if self.photo else S(-.0005, .0020, d); out[:, 4 + k] = low * S(.0165, .0055, d) * c * front * skin
        out[:, 4:] *= (1 - np.clip(out[:, 2:4], 0, 1) * .5); return out


def cut(f, A, I):
    """Finer triangles about mouth and eyes, then the lips are parted along their line. Returns also which side of it a vertex is on."""
    def fine(limit):
        def where(p, q):
            m = (p + q) / 2; ax = np.abs(m[:, 0]); near = (ax < f.hw + .012) & (np.abs(m[:, 1] - f.yc) < .016) | (np.abs(ax - f.ex) < .021) & (np.abs(m[:, 1] - f.ey - .003) < .015)
            return np.where(near & (m[:, 2] < -.07) & (np.linalg.norm(p - q, axis=1) > limit), .5, 0)
        return where
    for limit in (.003, .0022, .0018): A, I = split(A, I, fine(limit))
    on = lambda P: (np.abs(P[:, 0]) < f.hw) & (P[:, 2] < -.09)
    d = A[:, 1] - f.line(A[:, 0]); near = on(A) & (np.abs(d) < .00035); A[near, 1] = f.line(A[near, 0])
    def cross(p, q):
        a, b = p[:, 1] - f.line(p[:, 0]), q[:, 1] - f.line(q[:, 0]); lo, hi = np.zeros(len(p)), np.ones(len(p)); ok = (a * b < 0) & (np.minimum(np.abs(a), np.abs(b)) > 1e-6)
        for _ in range(30):
            m = (lo + hi) / 2; x = p + (q - p) * m[:, None]; same = (x[:, 1] - f.line(x[:, 0])) * a > 0; lo, hi = np.where(same, m, lo), np.where(same, hi, m)
        x = p + (q - p) * lo[:, None]; return np.where(ok & on(x), np.clip(lo, 1e-4, 1 - 1e-4), 0)
    A, I = split(A, I, cross); d = A[:, 1] - f.line(A[:, 0]); lipline = on(A) & (np.abs(d) < 2e-6); c = A[I, :3].mean(1); low = c[:, 1] < f.line(c[:, 0])
    k = np.nonzero(lipline)[0]; twin = np.arange(len(A)); twin[k] = len(A) + np.arange(len(k)); side = np.r_[np.where(d >= -2e-6, 1, -1), -np.ones(len(k))]; A = np.r_[A, A[k]]; I = np.where(low[:, None], twin[I], I)
    return A, I, side


def mouth(f, hit, low, skin):
    """The hollow behind the lips: position, normal, colour, (jaw weight) and triangles. hit(x) -> z of the lips, low(x) -> how far the lower lip follows the jaw."""
    V, N, C, W, T = [], [], [], [], []
    def grid(p, n, c, w, turn=False):
        a, b = p.shape[:2]; o = sum(map(len, V)); V.append(p.reshape(-1, 3)); N.append(n.reshape(-1, 3)); C.append(np.broadcast_to(c, p.shape).reshape(-1, 3)); W.append(np.broadcast_to(w, (a, b)).reshape(-1)); i = np.arange((a - 1) * b).reshape(a - 1, b)[:, :-1].ravel() + o
        t = np.r_[np.c_[i, i + b, i + 1], np.c_[i + 1, i + b, i + b + 1]]; T.append(t[:, ::-1] if turn else t)
    e = f.hw * .97; xs = np.linspace(-e, e, 25); r = np.sqrt(np.clip(1 - (xs / e) ** 2, 0, 1)); z0 = hit(xs); w = low(xs); a = np.linspace(0, 1, 13)
    s = np.sin(np.pi * a) ; p = np.stack([np.broadcast_to(xs * 1.0, (13, 25)) * (1 - .25 * s[:, None]), f.line(xs) + .007 * np.sin(2 * np.pi * a)[:, None] * r, z0 + .0005 + .030 * s[:, None] * r], -1); deep = s[:, None, None] ** .6
    grid(p, np.tile([0, 0, -1.0], (13, 25, 1)), np.array([.34, .09, .08]) * (1 - deep) + np.array([.055, .012, .012]) * deep, w * S(.3, .8, a)[:, None])
    back = .0032 if f.photo else .0050; n = 5
    for up in (True, False):
        sz = np.array([.0043, .0036, .0039, .0034, .0032]) * (1 if up else .82) * f.hw / .0245; edge = np.r_[0, np.cumsum(sz)]
        for k in range(n):
            for s_ in (1, -1):
                u = np.linspace(edge[k] + .00012, edge[k + 1] - .00012, 5); x = s_ * u; bulge = .0007 * (1 - np.linspace(-1, 1, 5) ** 2); z = hit(np.zeros(1)) + back + 13 * x * x - bulge; top, end = (f.yc + .0065, f.yc - .0030 + .0004 * (k == 1) + .0006 * (k > 2)) if up else (f.yc - .0085, f.yc - .0016 - .0004 * (k > 2))
                v = np.linspace(0, 1, 4)[:, None]; rnd = .0007 * np.linspace(-1, 1, 5) ** 4 * v * (1 if up else -1); q = np.stack([np.broadcast_to(x, (4, 5)), top + (end - top) * v + rnd, np.broadcast_to(z, (4, 5)) + .0004 * (1 - v)], -1); nn = np.stack([np.broadcast_to(s_ * np.linspace(-.5, .5, 5) + x * 20, (4, 5)), np.zeros((4, 5)), -np.ones((4, 5))], -1)
                q[..., 2] = np.maximum(q[..., 2], skin(q.reshape(-1, 3)).reshape(4, 5) + (.0022 if f.photo else .0045)); grid(q, nn / np.linalg.norm(nn, axis=-1, keepdims=True), np.array([.80, .75, .66]) * (.72 + .28 * v[..., None]) * (1 - .06 * k), 0 if up else 1, turn=s_ < 0)
    u = np.linspace(-1, 1, 9); v = np.linspace(0, 1, 6); U, Vv = np.meshgrid(u, v); q = np.stack([U * f.hw * .55 * np.sqrt(1 - .6 * (1 - Vv) ** 2), f.yc - .0075 + .0040 * np.sqrt(np.clip(1 - U ** 2, 0, 1)) * np.sin(np.pi * (.25 + .75 * Vv)), hit(np.zeros(1)) + .0085 + .018 * Vv], -1)
    grid(q, np.tile([0, .8, -.6], (6, 9, 1)), np.array([.52, .20, .19]), 1); V, N, C, W, T = (np.concatenate(k) for k in (V, N, C, W, T))
    n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); away = (n * N[T].mean(1)).sum(1) < 0; T[away] = T[away][:, ::-1]; return V, N, C, W, T


def main(path, out):
    who = os.path.basename(path)[:-4]; j, B = load(path); j = copy.deepcopy(j); names = [j["nodes"][n]["name"] for n in j["skins"][0]["joints"]]
    if "jaw" in names: sys.exit(path + " has a face already")
    bind = joints(j, B); f = Face(who); f.left = float(np.sign(bind["hand.L"][0, 3])); head = names.index("head"); nj = len(names); D = {}; mesh = j["meshes"][0]; ps = {}
    data = {i: np.array(acc(j, B, i)) for i in range(len(j["accessors"]))}; types = [a["type"] for a in j["accessors"]]; norm = [a.get("normalized", False) for a in j["accessors"]]
    def put(x, type_): data[len(types)] = x; types.append(type_); norm.append(False); return len(types) - 1
    for m in j["meshes"]:
        for p in m["primitives"]:
            name = j["materials"][p["material"]]["name"].split(".")[0]
            if name != "w_face" and (f.photo or name != "w_body"): continue
            at = p["attributes"]; A = {k: data[v].astype(np.float64) for k, v in at.items()}; I = data[p["indices"]].reshape(-1, 3).astype(np.int64); P = A["POSITION"]; keys = [k for k in at if k not in ("JOINTS_0", "WEIGHTS_0")]
            full = np.zeros((len(P), nj + 7)); J, W = A["JOINTS_0"].astype(int), A["WEIGHTS_0"]
            for k in range(4): np.add.at(full, (np.arange(len(P)), J[:, k]), W[:, k])
            side = None; skin = np.ones(len(P))
            if name == "w_face" and f.photo:
                X = np.concatenate([P] + [A[k] for k in keys if k != "POSITION"] + [full], 1); X, I, side = cut(f, X, I); o = 3; P = A["POSITION"] = X[:, :3]
                for k in keys:
                    if k != "POSITION": n = A[k].shape[1]; A[k] = X[:, o:o + n]; o += n
                full = X[:, o:]; A["NORMAL"] /= np.linalg.norm(A["NORMAL"], axis=1, keepdims=True); jaw = f.jaw(P) * (side < 0); skin = np.ones(len(P))
            elif name == "w_face":
                jaw = f.jaw(P); up = np.nonzero(P[I][:, :, 1].min(1) > 1.50)[0]; key, part = parts(P, I[up]); x, y, z = P.T; ax = np.abs(x); c = np.bincount(part[I[up].ravel()]); body = part == c.argmax(); used = np.zeros(len(P), bool); used[I[up].ravel()] = True; body &= used
                g = f.jaw(P); chin = (f.line(x) - y > .0085) & (z < -.09); still = (y > 1.650) | (y < 1.545) | (z > -.028); t = up[body[I[up][:, 0]]]; u, r = np.unique(I[t], return_inverse=True); r = r.reshape(-1, 3); kk = np.unique(P[u].round(5), axis=0, return_inverse=True)[1].ravel()
                w = np.clip(settle(kk, r, (chin | still)[u], np.where(chin, g, 0)[u]), 0, 1); q = np.nonzero((ax[u] < .006) & (y[u] < f.yc - .002) & (z[u] < -.13))[0]; w = np.clip(w / max(.4, np.quantile(w[q], .8)), 0, 1); jaw[u] = w; skin = body.astype(float)
                dark = (A["COLOR_0"][:, :3].max(1) < .06) & (np.abs(y - f.line(x)) < .0035) & (ax < f.hw + .003) & ~body; jaw[dark] = 0
                tree = cKDTree(P[u]); low_ = lambda xs: jaw[u][tree.query(np.stack([xs, f.line(xs) - .0030, ztop(xs)], 1))[1]]
            else: jaw = f.jaw(P); skin[:] = 0
            if name == "w_face":
                ray = trimesh.ray.ray_pyembree.RayMeshIntersector(trimesh.Trimesh(P, I, process=False), scale_to_box=False)
                def ztop(xs, dy=0.0):
                    xs = np.atleast_1d(xs); z_ = np.full(len(xs), np.nan)
                    for dy in (.0004, -.0004, .0015, -.0015):
                        l, r_, _ = ray.intersects_location(np.stack([xs, f.line(xs) + dy, np.full(len(xs), -.4)], 1), np.tile([0, 0, 1.0], (len(xs), 1)), multiple_hits=False); r_, l = r_[l[:, 2] < -.10], l[l[:, 2] < -.10]; z_[r_] = np.where(np.isnan(z_[r_]), l[:, 2], np.maximum(z_[r_], l[:, 2]) if not f.photo else z_[r_])
                    k = ~np.isnan(z_); return np.interp(xs, xs[k], z_[k]) if k.sum() > 1 else np.where(k, z_, front(np.stack([xs, f.line(xs)], 1)))
                sheet = P[(np.abs(P[:, 0]) < f.hw + .01) & (np.abs(P[:, 1] - f.yc) < .02) & (P[:, 2] < -.09)]; near_ = cKDTree(sheet[:, :2])
                front = lambda q: np.array([sheet[k][:, 2].max() if f.photo else sheet[k][:, 2].min() for k in near_.query(q[:, :2], 5)[1]])
                q = P[(np.abs(np.abs(P[:, 0]) - f.ex) < .010) & (np.abs(P[:, 1] - f.ey) < .008) & (P[:, 2] < -.08)]; f.eyez = float(np.quantile(q[:, 2], .1)); f.mz = float(ztop(0.0)[0])
                e = f.hw * .95; low = (lambda xs: np.clip(1 - (xs / e) ** 2, 0, 1) ** .6) if f.photo else low_
                mp, mn, mc, mw, mt = mouth(f, ztop, low, front); jw = low(np.zeros(1))[0]; mw = mw * np.where(mw == 1, max(jw, .8), 1)
            rest = f.rest(P, skin) if name == "w_face" else np.c_[f.rest(P, skin)[:, :2], np.zeros((len(P), 4))]
            h = full[:, head].copy(); c = rest[:, :2].sum(1).clip(0, .9); jaw = jaw * (1 - .75 * c); new = np.c_[jaw, rest]; t = new.sum(1); new /= np.maximum(t, 1)[:, None]; full[:, nj:] = new * h[:, None]; full[:, head] = h * (1 - new.sum(1)); o = np.argsort(-full, 1)[:, :4]; w = np.take_along_axis(full, o, 1); w /= w.sum(1, keepdims=True)
            A["JOINTS_0"], A["WEIGHTS_0"] = np.where(w > 0, o, 0), w
            for k in at: at[k] = put(A[k].astype(np.uint8 if k == "JOINTS_0" else np.float32), types[at[k]])
            p["indices"] = put(I.astype(np.uint32).ravel(), "SCALAR")
    J = np.zeros((len(mp), 4), np.uint8); J[:, 0] = nj; J[:, 1] = head; W = np.zeros((len(mp), 4), np.float32); W[:, 0] = mw; W[:, 1] = 1 - mw; j["materials"].append({"name": "w_mouth", "doubleSided": True})
    mesh["primitives"].append({"attributes": {"POSITION": put(mp.astype(np.float32), "VEC3"), "NORMAL": put(mn.astype(np.float32), "VEC3"), "TEXCOORD_0": put(np.tile([0, .38], (len(mp), 1)).astype(np.float32), "VEC2"), "COLOR_0": put(np.c_[mc, np.ones(len(mc))].astype(np.float32), "VEC4"), "JOINTS_0": put(J, "VEC4"), "WEIGHTS_0": put(W, "VEC4")}, "indices": put(mt.astype(np.uint32).ravel(), "SCALAR"), "material": len(j["materials"]) - 1})
    L = f.left; at = [(0, f.yc + .040, f.mz + .118), (L * f.hw, f.yc, f.mz + .01), (-L * f.hw, f.yc, f.mz + .01), (L * f.ex, f.by, f.eyez), (-L * f.ex, f.by, f.eyez), (L * f.ex, f.ey, f.eyez + .0155), (-L * f.ex, f.ey, f.eyez + .0155)]
    hn = j["skins"][0]["joints"][head]; ibm = [data[j["skins"][0]["inverseBindMatrices"]]]
    for b, q in zip(BONES, at):
        G = np.eye(4); G[:3, 3] = q; j["nodes"].append({"name": b, "matrix": (np.linalg.inv(bind["head"]) @ G).T.ravel().tolist()}); k = len(j["nodes"]) - 1; j["nodes"][hn].setdefault("children", []).append(k); j["skins"][0]["joints"].append(k); ibm.append(np.linalg.inv(G).T.astype(np.float32).reshape(1, 16))
    j["skins"][0]["inverseBindMatrices"] = put(np.concatenate(ibm).astype(np.float32), "MAT4")
    # The nodes are written as translation and rotation, as the others are.
    from scipy.spatial.transform import Rotation as Ro
    for n in j["nodes"][-7:]: M = np.array(n.pop("matrix")).reshape(4, 4).T; n["translation"] = M[:3, 3].tolist(); n["rotation"] = Ro.from_matrix(M[:3, :3]).as_quat().tolist()
    w = Writer(); seen = {}
    def keep(i, target=None):
        if i not in seen:
            a = j["accessors"][i] if i < len(j["accessors"]) else {}; seen[i] = w.add(data[i], types[i], target, True if "min" in a or target == 34962 and types[i] == "VEC3" else False)
            if norm[i]: w.j["accessors"][seen[i]]["normalized"] = True
        return seen[i]
    for m in j["meshes"]:
        for p in m["primitives"]: p["attributes"] = {k: keep(v, 34962) for k, v in p["attributes"].items()}; p["indices"] = keep(p["indices"], 34963); p["targets"] = [{k: keep(v, 34962) for k, v in t.items()} for t in p.get("targets", [])] or None; p.pop("targets") if p["targets"] is None else 0
    for s in j["skins"]: s["inverseBindMatrices"] = keep(s["inverseBindMatrices"])
    for a in j.get("animations", []):
        for s in a["samplers"]: s["input"], s["output"] = keep(s["input"]), keep(s["output"])
    for k, v in j.items():
        if k not in ("accessors", "bufferViews", "buffers", "asset"): w.j[k] = v
    assert "images" not in j; os.makedirs(out, exist_ok=True); w.save(os.path.join(out, who + ".glb")); print(who, os.path.getsize(path) // 1024, "->", os.path.getsize(os.path.join(out, who + ".glb")) // 1024, "KB, lower lip follows", round(float(jw), 2), "eye", round(f.eyez, 3), "lips", round(f.mz, 3))


if __name__ == "__main__":
    for p in sys.argv[2:]: main(p, sys.argv[1])
