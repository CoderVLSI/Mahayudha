#!/usr/bin/env python3
"""Cleans the baked light of make_palace.py and puts the hall into the game.  finish_palace.py <work dir>"""
import pathlib, shutil, sys
import cv2
import numpy as np
work, game = pathlib.Path(sys.argv[1]), pathlib.Path(__file__).parents[2] / "godot/assets"
a = np.load(work / "bake.npy").astype(np.float32)  # blue, green, red
a = np.ascontiguousarray(np.clip(np.nan_to_num(a), 0, 8))
med = cv2.medianBlur(a, 5); hot = a.max(2) > med.max(2) * 1.8 + .04; a[hot] = med[hot]   # lone sparks
b = np.sqrt(a / (1 + a * .25)) * 200                                                  # the shader undoes this curve
b = np.clip(b, 0, 255).astype(np.uint8)
b = cv2.fastNlMeansDenoisingColored(b, None, 13, 16, 5, 21)
f = b.astype(np.float32); g = cv2.cvtColor(b, cv2.COLOR_BGR2GRAY).astype(np.float32) / 255              # what is left of the grain, but no edges
r, e = 7, .0012; box = lambda x: cv2.boxFilter(x, -1, (r, r))
mean = box(g); var = box(g * g) - mean * mean
for c in range(3):
    p = f[:, :, c]; k = (box(g * p) - mean * box(p)) / (var + e); f[:, :, c] = box(k) * g + box(box(p) - k * mean)
b = np.clip(f, 0, 255).astype(np.uint8)
cv2.imwrite(str(game / "textures/world/palace.jpg"), b, [cv2.IMWRITE_JPEG_QUALITY, 92])
shutil.copy(work / "palace.glb", game / "models/palace.glb")
print("palace", b.shape, (game / "textures/world/palace.jpg").stat().st_size // 1024, "KB")
