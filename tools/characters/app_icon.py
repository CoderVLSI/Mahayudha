"""The game's icon: Krishna blowing the Panchajanya before the rising sun.
Usage: app_icon.py <photo made by icon_shot.gd> <godot/assets/icons>   (needs opencv-python-headless, numpy, Pillow)
Writes app_icon.png and .ico (computers, 192 px Android) and the two layers of Android's adaptive icon."""
import sys
import cv2
import numpy as np
from PIL import Image

N = 1024
FOCUS = (0.459, 0.402)  # between the conch and the crown, in the mirrored photo
TILT = 4.0  # degrees; lifts the conch


def figure(photo, zoom, at):
    """The painted Krishna (RGBA, 0..1) with FOCUS put at `at`."""
    src = cv2.imread(photo, cv2.IMREAD_UNCHANGED).astype(np.float32) / 255.0
    n = src.shape[0]
    # mirrored: the conch rises to the top right, and the feather is on the side we see
    src = src[:, ::-1, [2, 1, 0, 3]].copy()
    m = cv2.getRotationMatrix2D((FOCUS[0] * n, FOCUS[1] * n), TILT, zoom * N / n)
    m[0, 2] += at[0] * N - FOCUS[0] * n
    m[1, 2] += at[1] * N - FOCUS[1] * n
    src[:, :, :3] *= src[:, :, 3:]
    out = cv2.warpAffine(src, m, (N, N), flags=cv2.INTER_AREA)
    a = np.clip(out[:, :, 3:], 0, 1)
    rgb = out[:, :, :3] / np.maximum(a, 1e-4)
    # skin: the deep blue of a rain cloud, brighter than in the game so that it reads when small
    blue = np.clip((rgb[:, :, 2:] - rgb[:, :, :1]) * 5.0, 0, 1) * (rgb[:, :, 2:] > rgb[:, :, 1:2])
    rgb = rgb * (1 - blue) + np.clip(rgb * np.array([0.80, 1.06, 1.36], np.float32) * 1.12, 0, 1) * blue
    rgb = cv2.bilateralFilter(rgb.astype(np.float32), 9, 0.09, 5)
    rgb += (rgb - cv2.GaussianBlur(rgb, (0, 0), 3)) * 0.7
    rgb = np.clip(rgb * 1.06, 0, 1)
    rgb = rgb * 0.7 + rgb * rgb * (3 - 2 * rgb) * 0.3
    return rgb, a


def sun(at, size=1.0):
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) / N
    dx, dy = xx - at[0], yy - at[1]
    d, turn = np.hypot(dx, dy) / size, np.arctan2(dy, dx)
    rays = 0.5 + 0.5 * np.tanh(np.sin(turn * 16) * 3.0)
    far, mid, near = (np.array(c, np.float32) for c in ((0.23, 0.02, 0.04), (0.80, 0.21, 0.05), (1.0, 0.80, 0.30)))
    t = np.clip(1.0 - d / 0.78, 0, 1)[..., None]
    pic = far + (mid - far) * t ** 0.9 + rays[..., None] * t * np.array([0.22, 0.10, 0.02], np.float32)
    disc = 1 / (1 + np.exp((d - 0.335) * 130))[..., None]
    pic = pic * (1 - disc) + (near - (d / 0.335)[..., None] ** 2 * np.array([0.02, 0.22, 0.17], np.float32)) * disc
    ring = np.exp(-((d - 0.375) / 0.008) ** 2)[..., None]
    pic = pic * (1 - ring) + np.array([1.0, 0.85, 0.42], np.float32) * ring
    return np.clip(pic, 0, 1)


def over(back, rgb, a):
    shade = cv2.GaussianBlur(a[:, :, 0], (0, 0), 14)[..., None]
    back = back * (1 - 0.45 * shade)  # a dark edge parts him from the sun
    return back * (1 - a) + rgb * a


def save(pic, path, size, alpha=None):
    if alpha is not None:
        pic = np.concatenate([pic, alpha], 2)
    im = Image.fromarray((np.clip(pic, 0, 1) * 255).astype(np.uint8)).resize((size, size), Image.LANCZOS)
    im.save(path)
    return im


photo, out = sys.argv[1:3]
full = over(sun((0.50, 0.45)), *figure(photo, 2.0, (0.50, 0.40)))
im = save(full, out + "/app_icon.png", 512)
im.save(out + "/app_icon.ico", sizes=[(n, n) for n in (16, 32, 48, 64, 128, 256)])
# phones cut the adaptive icon to a circle or a rounded square: all that matters stays in the middle two thirds
rgb, a = figure(photo, 1.22, (0.50, 0.45))
save(sun((0.5, 0.46), 0.72), out + "/app_icon_back.png", 432)
save(rgb, out + "/app_icon_front.png", 432, a)
