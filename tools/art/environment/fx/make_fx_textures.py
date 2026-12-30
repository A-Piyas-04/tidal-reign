"""Packs the splash frames into sheets and bakes the other effect textures.

    python fx/make_fx_textures.py
"""
import os
import sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
from make_water_textures import smooth_noise, cells

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
OUT = os.path.join(ROOT, "game", "assets", "textures", "effects")


def save(image, name):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(image, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name))
    print(name, image.shape)


def flipbooks():
    for name in ("crown", "burst", "blob"):
        folder = os.path.join(ROOT, "temp", "env_flip", name)
        frames = []
        for i in range(32):
            pixels = np.asarray(Image.open(os.path.join(folder, "%02d.png" % i)).convert("RGBA"), np.float32) / 255
            # Outside the water the direction is flat, so mipmaps do not darken the rim.
            covered = pixels[..., 3:] > 0.02
            colour = np.where(covered, pixels[..., :3], np.array([0.5, 0.5, 1.0], np.float32))
            frames.append(np.dstack([colour, pixels[..., 3]]))
        rows = [np.concatenate(frames[i:i + 8], axis=1) for i in range(0, 32, 8)]
        save(np.concatenate(rows), f"splash_{name}.png")


def mist():
    """Sixteen soft spray puffs that swell and tear apart."""
    size = 128
    y, x = (np.mgrid[0:size, 0:size] + 0.5) / size * 2 - 1
    out = []
    broad = [smooth_noise(size, 2, s, 5) for s in (41, 42)]
    for i in range(16):
        t = i / 15
        noise = broad[0] * (1 - t) + broad[1] * t
        noise = noise / np.std(noise)
        radius = np.hypot(x, y) + noise * (0.10 + 0.13 * t)
        body = np.clip(1 - radius / (0.62 + 0.25 * t), 0, 1) ** 1.25
        torn = np.clip(body * (1.5 - t * 0.5) - np.clip(noise * 0.3 + t * 0.45 - 0.1, 0, 1) * 0.55, 0, 1)
        edge = np.clip((1 - np.maximum(abs(x), abs(y))) * 8, 0, 1)
        shade = np.clip(0.82 - y * 0.15 + noise * 0.06, 0, 1)
        out.append(np.dstack([shade] * 3 + [torn * edge]))
    save(np.concatenate([np.concatenate(out[i:i + 4], axis=1) for i in range(0, 16, 4)]), "mist.png")


def small_shapes():
    size = 64
    y, x = (np.mgrid[0:size, 0:size] + 0.5) / size * 2 - 1
    r = np.hypot(x, y)
    # A bubble: bright rim, highlight, clear middle.
    rim = np.exp(-((r - 0.78) / 0.11) ** 2)
    shine = np.exp(-(((x + 0.32) / 0.2) ** 2 + ((y + 0.36) / 0.16) ** 2))
    glow = np.exp(-(((x - 0.3) / 0.35) ** 2 + ((y - 0.42) / 0.2) ** 2)) * 0.4
    alpha = np.clip(rim * 0.85 + shine + glow + 0.10 * (r < 0.8), 0, 1) * (r < 0.98)
    save(np.dstack([np.clip(0.65 + shine * 0.5 + rim * 0.2, 0, 1)] * 3 + [alpha]), "bubble.png")
    # A soft round glow and a spark streak.
    soft = np.clip(1 - r, 0, 1) ** 2
    save(np.dstack([np.ones_like(r)] * 3 + [soft]), "soft_dot.png")
    streak = np.exp(-(x / 0.12) ** 2) * np.clip(1 - y ** 2, 0, 1) ** 1.5
    save(np.dstack([np.ones_like(r)] * 3 + [streak]), "streak.png")
    # A droplet with a surface direction, for lit drops.
    inside = np.clip(1 - r ** 2 * 1.15, 0, 1)
    nz = np.sqrt(inside)
    save(np.dstack([x * 0.5 + 0.5, -y * 0.5 + 0.5, nz * 0.5 + 0.5, np.clip((0.93 - r) * 12, 0, 1)]), "droplet.png")


def flow():
    """Red: streaks along v. Green: billows. Blue: thin veins. For moving water skins."""
    size = 512
    n = np.fft.fftfreq(size, 1 / size)
    nx, ny = np.meshgrid(n, n)
    rng = np.random.default_rng(3)
    band = np.exp(-((np.hypot(nx, ny * 5) - 9) / 6) ** 2)
    streaks = np.fft.ifft2(np.fft.fft2(rng.normal(size=(size, size))) * band).real
    streaks = np.clip(streaks / np.std(streaks) * 0.25 + 0.5, 0, 1)
    billow = np.clip(smooth_noise(size, 4, 31, 4) * 0.25 + 0.5, 0, 1)
    warp = (smooth_noise(size, 4, 32, 4) * 0.012, smooth_noise(size, 4, 33, 4) * 0.012)
    first, second = cells(size, 60, 34, warp)
    veins = np.clip(1 - (second - first) / 0.22, 0, 1) ** 2
    save(np.dstack([streaks, billow, veins]), "flow.png")


def footprint():
    size = 128
    y, x = (np.mgrid[0:size, 0:size] + 0.5) / size * 2 - 1
    sole = np.hypot(x / (0.34 + 0.06 * np.sin(y * 2.2 + 2.6)), (y + 0.28) / 0.6)
    heel = np.hypot(x / 0.27, (y - 0.62) / 0.28)
    noise = smooth_noise(size, 5, 51, 3) * 0.06
    alpha = np.clip((1 - np.minimum(sole, heel) + noise) * 5, 0, 1)
    save(np.dstack([np.full_like(x, 0.10), np.full_like(x, 0.13), np.full_like(x, 0.15), alpha * 0.8]), "footprint_albedo.png")
    save(np.dstack([np.ones_like(x), np.full_like(x, 0.12), np.zeros_like(x), alpha]), "footprint_orm.png")


if __name__ == "__main__":
    flipbooks()
    mist()
    small_shapes()
    flow()
    footprint()
