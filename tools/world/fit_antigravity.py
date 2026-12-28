"""Turn the assets on the `antigravity-assets` branch into game files.

git archive origin/antigravity-assets incoming_assets | tar -x -C <dir>
python3 tools/world/fit_antigravity.py <dir>/incoming_assets
Then import, run tools/characters/set_import_flags.py, import again.
"""
import glob, io, json, os, shutil, struct, sys, wave
import numpy as np
from PIL import Image

SRC = sys.argv[1]; G = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets"))

# Icons, voices, fonts
for f in glob.glob(f"{SRC}/icons/astra_*.png"): Image.open(f).convert("RGB").resize((512, 512), Image.LANCZOS).save(f"{G}/icons/{os.path.basename(f)}")
for f in glob.glob(f"{SRC}/voices/*.mp3"): shutil.copyfile(f, f"{G}/audio/voices/{os.path.basename(f)}")
for f in glob.glob(f"{SRC}/ui/font_*"): shutil.copyfile(f, f"{G}/fonts/{os.path.basename(f)}")
shutil.copyfile(f"{SRC}/music/ambience_battlefield.ogg", f"{G}/audio/music/ambience_battlefield.ogg")

# Sounds: several arrive almost silent, others very loud. Bring each to a level that fits its job.
LEVEL = {"ui_hover": -30, "ui_click": -24, "footstep": -25, "jump": -23, "land": -20, "dodge": -21, "reload": -22, "bow": -20, "arrow": -22, "astra": -15, "conch": -15, "heartbeat": -20}
for f in glob.glob(f"{SRC}/sfx/*.wav"):
    w = wave.open(f); rate = w.getframerate(); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(float) / 32768; name = os.path.basename(f)[:-4]
    rms = np.sqrt((a ** 2).mean()); want = next((v for k, v in LEVEL.items() if name.startswith(k)), -18); a = a * (10 ** (want / 20) / rms)
    a = np.where(np.abs(a) > .7, np.sign(a) * (.7 + .28 * np.tanh((np.abs(a) - .7) / .28)), a)
    o = wave.open(f"{G}/audio/sfx/{name}.wav", "wb"); o.setnchannels(1); o.setsampwidth(2); o.setframerate(rate); o.writeframes((a * 32767).astype("<i2").tobytes()); o.close()
    if 20 * np.log10(rms) < -28: print("quiet source raised", name, round(20 * np.log10(rms)), "->", want, "dB")

# Surfaces, 1024 px. grade = (gain, tint, how grey)
for src, out, gain, tint, grey in (("dirt", "dirt", 1.25, (1.04, .97, .86), 0), ("grass", "grass", 2.0, (1.10, .98, .80), .15), ("rock", "rock", 1.15, (.98, .97, .98), .35), ("sandstone", "stone", 1.35, (1.10, .97, .80), .2), ("fabric", "canvas", 1.0, (1, 1, 1), 1)):
    a = np.asarray(Image.open(f"{SRC}/textures/{src}_albedo.jpg").convert("RGB").resize((1024, 1024), Image.LANCZOS)).astype(float) / 255; l = a.mean(2, keepdims=True)
    if grey == 1: l = np.clip(.86 + (l - l.mean()) * 2.2, 0, 1)
    a = np.clip((a * (1 - grey) + l * grey) * gain * tint, 0, 1); Image.fromarray((a * 255).astype("uint8")).save(f"{G}/textures/world/{out}.jpg", quality=88)
    Image.open(f"{SRC}/textures/{src}_normal.jpg").convert("RGB").resize((1024, 1024), Image.LANCZOS).save(f"{G}/textures/world/{out}_n.jpg", quality=90)


# Sky: upper half of the panorama as sqrt(value / 2.5), decoded in kurukshetra_sky.gdshader
def read_hdr(p):
    b = open(p, "rb").read(); i = b.index(b"\n\n") + 2; j = b.index(b"\n", i); h, w = [int(x) for x in b[i:j].split()[1::2]]; i = j + 1; out = np.zeros((h // 2, w, 4), np.uint8); d = np.frombuffer(b, np.uint8)
    for y in range(h // 2):
        i += 4
        for c in range(4):
            x = 0
            while x < w:
                n = int(d[i])
                if n > 128: out[y, x:x + n - 128, c] = d[i + 1]; x += n - 128; i += 2
                else: out[y, x:x + n, c] = d[i + 1:i + 1 + n]; x += n; i += 1 + n
    e = out[..., 3].astype(int); return out[..., :3].astype(np.float32) * np.exp2(e - 136.0)[..., None].astype(np.float32)


sky = read_hdr(f"{SRC}/sky/sky_battlefield.hdr"); sky = (sky[::2, ::2] + sky[1::2, ::2] + sky[::2, 1::2] + sky[1::2, 1::2]) / 4
code = np.sqrt(np.clip(sky / 2.5, 0, 1)) * 255 + np.random.default_rng(1).uniform(-.5, .5, sky.shape); Image.fromarray(np.clip(code + .5, 0, 255).astype("uint8")).save(f"{G}/textures/sky/sky_battlefield.jpg", quality=94)

# Scanned models: same meshes, lighter pictures. (env_dead_tree is a fallen trunk 74 m long; arena.gd scales it.)
for f in glob.glob(f"{SRC}/models/env_*.glb"):
    b = open(f, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); body = b[28 + n:]; views = [body[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]] for v in j["bufferViews"]]
    for im in j["images"]:
        o = io.BytesIO(); Image.open(io.BytesIO(views[im["bufferView"]])).convert("RGB").resize((512, 512), Image.LANCZOS).save(o, "JPEG", quality=88); views[im["bufferView"]] = o.getvalue(); im["mimeType"] = "image/jpeg"
    data = b""
    for v, d in zip(j["bufferViews"], views): v["byteOffset"] = len(data); v["byteLength"] = len(d); data += d + b"\0" * (-len(d) % 4)
    j["buffers"] = [{"byteLength": len(data)}]; h = json.dumps(j, separators=(",", ":")).encode(); h += b" " * (-len(h) % 4)
    open(f"{G}/models/{os.path.basename(f)}", "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(h) + len(data)) + struct.pack("<II", len(h), 0x4E4F534A) + h + struct.pack("<II", len(data), 0x004E4942) + data)
