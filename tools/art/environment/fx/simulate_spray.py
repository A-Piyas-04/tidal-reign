"""Simulates thrown water as hundreds of thousands of drops and bakes flipbooks.

    python fx/simulate_spray.py [name ...]

Each sheet is 8 x 4 frames of 256 pixels: grey is light on the spray, alpha is
how much of it there is. Drops leave in filaments, slow down in the air, fall,
and vanish at the surface, which sits 12% above the bottom edge.
"""
import os
import sys
import numpy as np
from PIL import Image

OUT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "..", "game", "assets", "textures", "effects"))
SIZE = 512
FRAMES = 32
G = 9.8

# lean: degrees from upright (min, max). tilt: how far the camera looks down.
# extent: width of the picture in metres. ground: drops stop at the surface.
SHOTS = {
    "spray_crown": dict(jets=150, drops=1000, lean=(14, 58), speed=(2.2, 5.6), start=0.42, seconds=1.15, extent=3.6, tilt=14, ground=True, lump=9),
    "spray_column": dict(jets=130, drops=1200, lean=(1, 17), speed=(3.0, 8.2), start=0.26, seconds=1.45, extent=3.7, tilt=8, ground=True, lump=6),
    "spray_burst": dict(jets=170, drops=800, lean=(0, 180), speed=(1.2, 7.5), start=0.04, seconds=0.62, extent=3.4, tilt=0, ground=False, lump=12),
}


def blur(image, radius):
    kernel = np.hanning(radius * 2 + 3)[1:-1]
    kernel /= kernel.sum()
    size = image.shape[0]
    spectrum = np.fft.rfft(np.pad(kernel, (0, size - len(kernel))))
    spectrum = spectrum * np.exp(2j * np.pi * np.fft.rfftfreq(size) * radius)
    image = np.fft.irfft(np.fft.rfft(image, axis=1) * spectrum, size, axis=1)
    image = np.fft.irfft(np.fft.rfft(image, axis=0) * spectrum[:, None], size, axis=0)
    return np.maximum(image, 0)


def half(values):
    return values.reshape(SIZE // 2, 2, SIZE // 2, 2).mean((1, 3))


def simulate(name, jets, drops, lean, speed, start, seconds, extent, tilt, ground, lump):
    rng = np.random.default_rng(len(name) * 7 + jets)
    turn = rng.uniform(0, 2 * np.pi, jets)
    # Filaments gather in lumps, so the crown has fingers instead of an even wall.
    phase = rng.uniform(0, 6.28, 3)
    fingers = sum(np.sin(turn * k + p) * w for k, p, w in zip((lump, lump * 2 + 1, 3), phase, (0.5, 0.3, 0.35)))
    turn += np.cos(turn * lump + phase[0]) * 0.55 / lump
    fast = np.clip(0.5 + fingers * 0.5 + rng.normal(0, 0.26, jets), 0.02, 1.15)
    angle = np.radians(rng.uniform(*lean, jets)) if ground else np.arccos(rng.uniform(-1, 1, jets))
    direction = np.stack([np.sin(angle) * np.cos(turn), np.cos(angle), np.sin(angle) * np.sin(turn)], 1)
    jet_speed = speed[0] + (speed[1] - speed[0]) * fast
    ids = np.repeat(np.arange(jets), drops)
    total = len(ids)
    along = rng.beta(1.6, 1.25, total)
    size = np.minimum(rng.pareto(2.6, total) + 0.35, 5.0)
    velocity = direction[ids] * (jet_speed[ids] * (0.18 + 0.82 * along))[:, None]
    # Sideways break-up: a slow wobble shared by neighbours plus random scatter.
    wobble = np.stack([np.sin(along * k + ids * s) for k, s in ((23, 1.7), (17, 2.9), (29, 0.7))], 1)
    velocity += (wobble * 0.05 + rng.normal(0, 0.035, (total, 3))) * jet_speed[ids][:, None]
    rim = direction * np.array([1, 0, 1])
    rim /= np.linalg.norm(rim, axis=1, keepdims=True) + 1e-6
    position = rim[ids] * start * rng.uniform(0.75, 1.1, (total, 1)) + rng.normal(0, 0.012, (total, 3))
    # Water keeps leaving for a moment: the slow drops start later.
    born = rng.exponential(0.035, total) + (1 - along) * 0.10 * (1 if ground else 0.35)
    drag = 0.9 / size ** 0.9 + (0.25 if ground else 2.25)
    sine, cosine = np.sin(np.radians(tilt)), np.cos(np.radians(tilt))
    pull = np.array([0, G if ground else 5.0, 0])
    y, x = (np.mgrid[0:SIZE, 0:SIZE] + 0.5) / SIZE
    border = np.clip(np.minimum(np.minimum(x, 1 - x), y) * 16, 0, 1) * np.clip((1 - y) * 24, 0, 1)
    out = []
    span = seconds / FRAMES
    for frame in range(FRAMES):
        now = (frame + 0.6) * span
        density = np.zeros(SIZE * SIZE)
        light = np.zeros(SIZE * SIZE)
        for sub in range(6):
            age = now - span * 0.75 * sub / 5 - born
            alive = age > 0
            a, d = age[alive, None], drag[alive, None]
            ease = (1 - np.exp(-d * a)) / d
            p = position[alive] + velocity[alive] * ease - pull * (a - ease) / d
            keep = p[:, 1] > 0 if ground else np.ones(len(p), bool)
            p, s = p[keep], size[alive][keep]
            px = p[:, 0] / extent * SIZE + SIZE / 2
            height = p[:, 1] * cosine - p[:, 2] * sine
            py = SIZE * (0.88 if ground else 0.5) - height / extent * SIZE
            depth = np.clip(p[:, 2] / extent + 0.5, 0, 1)
            weight = np.minimum(s ** 1.6, 9) * np.clip(1.15 - now / seconds * 0.5, 0, 1)
            for dx, dy, share in ((0, 0, 0.4), (1, 0, 0.15), (-1, 0, 0.15), (0, 1, 0.15), (0, -1, 0.15)):
                ix, iy = (px + dx).astype(int), (py + dy).astype(int)
                inside = (ix >= 0) & (ix < SIZE) & (iy >= 0) & (iy < SIZE)
                where = iy[inside] * SIZE + ix[inside]
                amount = weight[inside] * share
                density += np.bincount(where, amount, SIZE * SIZE)
                light += np.bincount(where, amount * (0.55 + 0.45 * depth[inside]), SIZE * SIZE)
        density = density.reshape(SIZE, SIZE) / 6
        light = light.reshape(SIZE, SIZE) / 6
        veil = blur(blur(density, 6), 11)
        shade = np.where(density > 1e-4, light / np.maximum(density, 1e-6), 0.8)
        # Spray shades the spray under it.
        above = np.cumsum(blur(density, 3), 0) / 60
        shade = shade * (0.8 + 0.2 * np.exp(-above))
        # Nothing may pop out at the last frame.
        fade = np.clip((1 - now / seconds) * 3.5, 0, 1)
        alpha = fade * (1 - np.exp(-(density * 0.5 + veil * 0.17))) * border
        a = half(alpha)
        c = np.where(a > 0.004, half(shade * alpha) / np.maximum(a, 1e-4), 0.8)
        out.append(np.dstack([np.clip(c * 1.15, 0, 1)] * 3 + [a]))
    sheet = np.concatenate([np.concatenate(out[i:i + 8], 1) for i in range(0, FRAMES, 8)])
    Image.fromarray((np.clip(sheet, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))
    print(name, sheet.shape, "coverage", round(float(sheet[..., 3].mean()), 3))


if __name__ == "__main__":
    for key, shot in SHOTS.items():
        if len(sys.argv) < 2 or key in sys.argv[1:]:
            simulate(key, **shot)
