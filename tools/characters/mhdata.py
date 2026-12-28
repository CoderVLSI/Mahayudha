"""CC0 MakeHuman base-body reader: morphs, proxies, joints, and a reduced game rig.

Data: npm package `ara3d-data` (CC0 1.0). Fetch with tools/characters/fetch_base.sh.
All output is in Blender space: metres, Z up, +Y forward, feet on z = 0.
"""
import gzip, json, os, struct
import numpy as np

T = {"Uint32Array": "<u4", "Uint16Array": "<u2", "Int16Array": "<i2", "Float32Array": "<f4", "Uint8Array": "u1", "Int32Array": "<i4", "Int8Array": "i1"}
BODY_VERTS = 13380


def load_pack(path):
    d = gzip.open(path, "rb").read()
    if d[:4] != b"MHP1":
        raise ValueError("not an MHP1 pack: " + path)
    n = struct.unpack("<I", d[4:8])[0]; h = json.loads(d[8:8 + n]); base = 8 + n
    return h["meta"], {a["name"]: np.frombuffer(d, np.dtype(T[a["type"]]), a["length"], base + a["offset"]) for a in h["arrays"]}


# game bone -> (parent, MakeHuman joint head, tail, source bones whose weights it absorbs)
RIG = [("hips", None, "root____head", "spine05____head", ["root", "pelvis.L", "pelvis.R"]),
       ("spine1", "hips", "spine05____head", "spine03____head", ["spine05", "spine04"]),
       ("spine2", "spine1", "spine03____head", "spine01____head", ["spine03", "spine02"]),
       ("spine3", "spine2", "spine01____head", "neck01____head", ["spine01", "breast.L", "breast.R"]),
       ("neck", "spine3", "neck01____head", "head____head", ["neck01", "neck02", "neck03"]),
       ("head", "neck", "head____head", "head____tail", ["head"])]
for s in "LR":
    RIG += [(f"clavicle.{s}", "spine3", f"clavicle.{s}____head", f"upperarm01.{s}____head", [f"clavicle.{s}", f"shoulder01.{s}"]),
            (f"upperarm.{s}", f"clavicle.{s}", f"upperarm01.{s}____head", f"lowerarm01.{s}____head", [f"upperarm01.{s}", f"upperarm02.{s}"]),
            (f"forearm.{s}", f"upperarm.{s}", f"lowerarm01.{s}____head", f"wrist.{s}____head", [f"lowerarm01.{s}"]),
            (f"forearm_twist.{s}", f"forearm.{s}", f"lowerarm02.{s}____head", f"wrist.{s}____head", [f"lowerarm02.{s}"]),
            (f"hand.{s}", f"forearm.{s}", f"wrist.{s}____head", f"finger3-1.{s}____head", [f"wrist.{s}"] + [f"metacarpal{i}.{s}" for i in range(1, 5)])]
    for f in range(1, 6):
        for k in range(1, 4):
            RIG.append((f"finger{f}_{k}.{s}", f"hand.{s}" if k == 1 else f"finger{f}_{k-1}.{s}", f"finger{f}-{k}.{s}____head", f"finger{f}-{k}.{s}____tail", [f"finger{f}-{k}.{s}"]))
    RIG += [(f"thigh.{s}", "hips", f"upperleg01.{s}____head", f"lowerleg01.{s}____head", [f"upperleg01.{s}", f"upperleg02.{s}"]),
            (f"shin.{s}", f"thigh.{s}", f"lowerleg01.{s}____head", f"foot.{s}____head", [f"lowerleg01.{s}", f"lowerleg02.{s}"]),
            (f"foot.{s}", f"shin.{s}", f"foot.{s}____head", f"toe2-1.{s}____head", [f"foot.{s}"]),
            (f"toe.{s}", f"foot.{s}", f"toe2-1.{s}____head", f"toe2-3.{s}____tail", [f"toe{i}-{k}.{s}" for i in range(1, 6) for k in range(1, 4)])]


class Human:
    def __init__(self, root, morphs, height):
        """morphs: {target file stem: weight}. l-/r- pairs are applied together with '*-'."""
        self.root = root; self.meta, self.a = load_pack(os.path.join(root, "base.pack"))
        V = self.a["positions"].reshape(-1, 3).astype(float).copy()
        for name, w in morphs.items():
            for nm in ([name.replace("*-", "l-"), name.replace("*-", "r-")] if "*-" in name else [name]):
                self._target(V, nm, w)
        body = V[:BODY_VERTS]
        self.k = height / (body[:, 1].max() - body[:, 1].min()); self.y0 = body[:, 1].min()
        self.raw = V; self.V = self.conv(V)
        f = self.a["faceVerts"].reshape(-1, 4)[: self.meta["faceCount"]]; fu = self.a["faceUVs"].reshape(-1, 4)[: self.meta["faceCount"]]
        self.F, self.FU, self.uv = f, fu, self.a["uvs"].reshape(-1, 2)
        self._rig()

    def conv(self, v):
        return np.stack([-v[:, 0] * self.k, v[:, 2] * self.k, (v[:, 1] - self.y0) * self.k], 1)

    def _target(self, V, stem, w):
        m, a = load_pack(os.path.join(self.root, "web", "targets", stem + ".pack"))
        for s, n, scale in m["targets"].values():
            idx = np.cumsum(a["idx"][s:s + n].astype(np.int64)) & 65535
            for c, ax in enumerate("xyz"):
                raw = a[ax + "lo"][s:s + n].astype(np.int64) | (a[ax + "hi"][s:s + n].astype(np.int64) << 8)
                d = np.cumsum(raw) & 65535; d = np.where(d > 32767, d - 65536, d)
                V[idx, c] += d * scale * w

    def joint(self, name):
        return self.V[self.meta["joints"][name]].mean(0)

    def _rig(self):
        src = {b["name"]: b["parent"] for b in self.meta["bones"]}; owner = {}
        for i, (n, p, h, t, bones) in enumerate(RIG):
            for b in bones: owner[b] = i
        def resolve(b):
            while b not in owner: b = src[b]
            return owner[b]
        remap = np.array([resolve(b["name"]) for b in self.meta["bones"]])
        self.bones = [(n, p, self.joint(h), self.joint(t)) for n, p, h, t, _ in RIG]
        self.bi = {b[0]: i for i, b in enumerate(self.bones)}
        W = np.zeros((len(self.V), len(RIG))); off = self.a["wOff"]
        vi = np.repeat(np.arange(len(self.V)), np.diff(off.astype(np.int64)))
        np.add.at(W, (vi, remap[self.a["wBone"]]), self.a["wVal"]); W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
        W[W.sum(1) < .5, self.bi["head"]] = 1
        self.W = W

    def proxy(self, stem):
        """Fit a hair/eye/brow proxy to the morphed body -> dict(verts, faces, face_uv, uv, W)."""
        m, a = load_pack(os.path.join(self.root, "proxies", stem + ".pack"))
        r = a["refs"].reshape(-1, 3); w = a["weights"].reshape(-1, 3); o = a["offsets"].reshape(-1, 3).astype(float)
        s = np.array([abs(self.raw[i, c] - self.raw[j, c]) / d for c, (i, j, d) in enumerate(m["scale"])])
        P = (self.raw[r] * w[..., None]).sum(1) + o * s[None]
        W = (self.W[r] * np.clip(w, 0, None)[..., None]).sum(1); W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
        return dict(verts=self.conv(P), faces=a["faceVerts"].reshape(-1, 4), face_uv=a["faceUVs"].reshape(-1, 4), uv=a["uvs"].reshape(-1, 2), W=W, material=m.get("material"))
