"""Seamless creature skin: detail.png (R mottling, G scales height, B scars) and normal.png.
blender -b --python make_skin.py -- <out folder>"""

import os
import sys

import bpy
import numpy as np

SIZE = 1024
rng = np.random.default_rng(7)


def noise(cells):
    grid = rng.random((cells, cells))
    t = np.arange(SIZE) * cells / SIZE
    i = t.astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)
    n = (i + 1) % cells
    top = grid[np.ix_(i, i)] * (1 - f)[None, :] + grid[np.ix_(i, n)] * f[None, :]
    low = grid[np.ix_(n, i)] * (1 - f)[None, :] + grid[np.ix_(n, n)] * f[None, :]
    return top * (1 - f)[:, None] + low * f[:, None]


def fbm(cells, octaves):
    total, weight = np.zeros((SIZE, SIZE)), 0
    for o in range(octaves):
        total += noise(cells * 2 ** o) * 0.5 ** o
        weight += 0.5 ** o
    return total / weight


def cells(count):
    """Distance to nearest and second nearest of jittered points, tiling."""
    points = (np.stack(np.meshgrid(np.arange(count), np.arange(count), indexing="ij"), -1) + rng.random((count, count, 2)) * 0.8 + 0.1) / count
    y, x = np.meshgrid(np.arange(SIZE) / SIZE, np.arange(SIZE) / SIZE, indexing="ij")
    cy, cx = (y * count).astype(int), (x * count).astype(int)
    first, second = np.full((SIZE, SIZE), 9.0), np.full((SIZE, SIZE), 9.0)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            p = points[(cy + dy) % count, (cx + dx) % count]
            ey, ex = np.abs(p[..., 0] - y), np.abs(p[..., 1] - x)
            d = np.hypot(np.minimum(ey, 1 - ey), np.minimum(ex, 1 - ex)) * count
            second = np.where(d < first, first, np.minimum(second, d))
            first = np.minimum(first, d)
    return first, second


def save(name, data):
    image = bpy.data.images.new(name, SIZE, SIZE, alpha=False)
    image.colorspace_settings.name = "Non-Color"
    full = np.ones((SIZE, SIZE, 4), np.float32)
    full[..., :3] = np.clip(data, 0, 1)
    image.pixels.foreach_set(full.ravel())
    image.filepath_raw = os.path.join(sys.argv[-1], name + ".png")
    image.file_format = "PNG"
    image.save()


near, far = cells(46)
scales = np.clip((far - near) * 2.6, 0, 1) ** 0.6
big_near, big_far = cells(9)
creases = np.clip((big_far - big_near) * 5, 0, 1)
mottle = fbm(4, 6)
mottle = (mottle - mottle.min()) / np.ptp(mottle)
scars = np.zeros((SIZE, SIZE))
y, x = np.meshgrid(np.arange(SIZE), np.arange(SIZE), indexing="ij")
for _ in range(26):
    cy, cx, angle, length = rng.random() * SIZE, rng.random() * SIZE, rng.random() * np.pi, rng.uniform(50, 190)
    dy, dx = (y - cy + SIZE / 2) % SIZE - SIZE / 2, (x - cx + SIZE / 2) % SIZE - SIZE / 2
    along, across = dx * np.cos(angle) + dy * np.sin(angle), -dx * np.sin(angle) + dy * np.cos(angle)
    across += 6 * np.sin(along / 37)
    width = 2.4 * np.clip(1 - np.abs(along) / length, 0, 1)
    scars = np.maximum(scars, np.clip(width - np.abs(across) * 0.55, 0, 1))
height = scales * 0.45 + creases * 0.5 + fbm(24, 4) * 0.5 - scars * 0.7
save("detail", np.stack([mottle, scales * 0.6 + creases * 0.4, scars], -1))
gy, gx = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 2.2, (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 2.2
normal = np.stack([-gx, -gy, np.ones_like(gx)], -1)
normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
save("normal", normal * 0.5 + 0.5)
print("BUILT skin")
