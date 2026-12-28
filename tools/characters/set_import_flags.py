"""Turn on mipmaps + VRAM compression for 3D textures (Godot defaults to 2D import)."""
import glob, os, re
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "textures")
for f in glob.glob(os.path.join(R, "**", "*.import"), recursive=True):
    s = open(f).read(); nrm = re.search(r"_n\.\w+\.import$", f)
    for k, v in (("compress/mode", 2), ("compress/high_quality", "false"), ("mipmaps/generate", "true"), ("compress/normal_map", 1 if nrm else 0), ("detect_3d/compress_to", 0)):
        s = re.sub(rf"(?m)^{re.escape(k)}=.*$", f"{k}={v}", s)
    open(f, "w").write(s)
