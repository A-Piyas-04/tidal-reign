"""Bakes sixteen billowing smoke puffs, for fires and explosions seen up close and far away.

    python fx/make_smoke.py

Each puff is a heap of round billows, lit from above, with fraying edges.
"""
import os
import sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
from make_water_textures import smooth_noise

OUT = os.path.join(HERE, "..", "..", "..", "..", "game", "assets", "textures", "effects", "smoke_puff.png")
SIZE = 256


def puff(seed):
    rng = np.random.default_rng(seed)
    y, x = (np.mgrid[0:SIZE, 0:SIZE] + 0.5) / SIZE * 2 - 1
    warp = [smooth_noise(SIZE, 4, seed * 3 + k, 3) for k in range(2)]
    warp = [w / np.std(w) * 0.04 for w in warp]
    x, y = x + warp[0], y + warp[1]
    top = np.full((SIZE, SIZE), -1.0)
    alpha = np.zeros((SIZE, SIZE))
    # Large billows first, then smaller ones breaking out of their edges.
    for count, reach, low, high in ((7, 0.26, 0.28, 0.42), (24, 0.50, 0.16, 0.28), (46, 0.66, 0.08, 0.16)):
        for _ in range(count):
            turn, far = rng.uniform(0, 2 * np.pi), reach * np.sqrt(rng.uniform(0.05, 1))
            radius = rng.uniform(low, high)
            cx, cy = np.cos(turn) * far, np.sin(turn) * far * 0.92
            cz = rng.uniform(-0.1, 0.25) * (1 - far)
            inside = 1 - ((x - cx) ** 2 + (y - cy) ** 2) / radius ** 2
            top = np.maximum(top, np.where(inside > 0, cz + radius * np.sqrt(np.maximum(inside, 0)), -1.0))
            alpha = 1 - (1 - alpha) * (1 - np.clip(inside, 0, 1) ** 1.3 * 0.6)
    height = np.where(top > -1, top, 0)
    for _ in range(14):
        height = (height + np.roll(height, 1, 0) + np.roll(height, -1, 0) + np.roll(height, 1, 1) + np.roll(height, -1, 1)) / 5
    dy, dx = np.gradient(height, 2 / SIZE)
    light = (0.25 * -dx + 0.85 * dy + 0.9) / np.sqrt(dx ** 2 + dy ** 2 + 1) / 1.27
    fray = smooth_noise(SIZE, 9, seed + 90, 5)
    fray = fray / np.std(fray)
    solid = np.clip(alpha * 1.35, 0, 1)
    alpha = np.clip(solid - 0.10 + 0.16 * fray * solid * (1 - solid), 0, 1) ** 1.15
    border = np.clip((1 - np.maximum(abs(x), abs(y))) * 7, 0, 1)
    shade = np.clip(0.34 + 0.54 * np.clip(light, 0, 1) + 0.10 * height + 0.012 * fray, 0, 1)
    return np.dstack([shade] * 3 + [alpha * border])


frames = [puff(200 + i) for i in range(16)]
sheet = np.concatenate([np.concatenate(frames[i:i + 4], 1) for i in range(0, 16, 4)])
Image.fromarray((np.clip(sheet, 0, 1) * 255 + 0.5).astype(np.uint8)).save(OUT)
print("smoke_puff.png", sheet.shape)
