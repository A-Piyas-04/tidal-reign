"""Bakes the water textures: looping wave slopes, looping caustics and foam.

    python make_water_textures.py

Waves come from an inverse FFT of a wind-sea spectrum whose frequencies are
rounded so that the animation loops. Caustics trace light through the same kind
of surface onto a flat floor.
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", "game", "assets", "textures", "water"))
TAU = 2 * np.pi


def spectrum(size, seed, low, high, falloff, spread):
    """Random complex amplitudes for a tile. Wave counts run from low to high."""
    rng = np.random.default_rng(seed)
    n = np.fft.fftfreq(size, 1 / size)
    nx, ny = np.meshgrid(n, n)
    count = np.hypot(nx, ny)
    safe = np.maximum(count, 1e-6)
    alignment = (nx / safe * 0.92 + ny / safe * 0.39)
    direction = (1 - spread) * np.clip(alignment, 0, 1) ** 2 + spread
    power = safe ** -falloff * direction * np.exp(-(low / safe) ** 2) * np.exp(-(safe / high) ** 2)
    power[count < 0.5] = 0
    phase = rng.normal(size=(size, size)) + 1j * rng.normal(size=(size, size))
    return power * phase, nx, ny, safe


def frame(data, time, loop_turns, cap):
    amplitude, nx, ny, count = data
    turns = np.minimum(np.round(np.sqrt(count) * loop_turns), cap)
    return amplitude * np.exp(-1j * TAU * turns * time)


def sheet(frames, columns):
    rows = [np.concatenate(frames[i:i + columns], axis=1) for i in range(0, len(frames), columns)]
    return np.concatenate(rows, axis=0)


def waves(size=256, count=64):
    data = spectrum(size, 7, 1.6, 70.0, 2.15, 0.12)
    _, nx, ny, _ = data
    heights, slopes_x, slopes_y = [], [], []
    for i in range(count):
        field = frame(data, i / count, 2.0, 9)
        heights.append(np.fft.ifft2(field).real)
        slopes_x.append(np.fft.ifft2(field * 1j * nx).real)
        slopes_y.append(np.fft.ifft2(field * 1j * ny).real)
    limit = 3.4 * np.std(slopes_x + slopes_y)
    tall = 3.0 * np.std(heights)
    pack = lambda v, s: np.clip(v / s * 0.5 + 0.5, 0, 1)
    frames = [np.dstack([pack(x, limit), pack(y, limit), pack(h, tall)]) for h, x, y in zip(heights, slopes_x, slopes_y)]
    save(sheet(frames, 8), "wave_slopes.png")


def caustics(size=512, count=32):
    grid = 1024
    data = spectrum(256, 21, 2.2, 9.0, 1.6, 0.75)
    amplitude, nx, ny, _ = data
    pad = lambda f: upsample(f, grid)
    out = []
    scale = None
    base = np.stack(np.meshgrid(np.arange(grid), np.arange(grid)), -1) / grid
    for i in range(count):
        field = frame(data, i / count, 1.0, 5)
        gx, gy = pad(field * 1j * nx), pad(field * 1j * ny)
        if scale is None:
            scale = 0.030 / np.std(gx)
        x = (base[..., 0] - gx * scale) * size
        y = (base[..., 1] - gy * scale) * size
        light = np.zeros(size * size)
        x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
        fx, fy = x - x0, y - y0
        for dx, wx in ((0, 1 - fx), (1, fx)):
            for dy, wy in ((0, 1 - fy), (1, fy)):
                index = ((y0 + dy) % size) * size + (x0 + dx) % size
                light += np.bincount(index.ravel(), (wx * wy).ravel(), size * size)
        light = light.reshape(size, size) * size * size / grid ** 2
        out.append(blur(light, 0.9))
    out = [np.clip((f / 5.0), 0, 1) ** 0.75 for f in out]
    save(sheet([np.dstack([f] * 3) for f in out], 8), "caustics.png")


def upsample(field, grid):
    small = field.shape[0]
    big = np.zeros((grid, grid), complex)
    index = np.fft.fftfreq(small, 1 / small).astype(int)
    big[np.ix_(index % grid, index % grid)] = field
    return np.fft.ifft2(big).real


def blur(image, sigma):
    n = image.shape[0]
    f = np.fft.fftfreq(n)
    kernel = np.exp(-2 * (np.pi * sigma) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    return np.fft.ifft2(np.fft.fft2(image) * kernel).real


def smooth_noise(size, scale, seed, octaves=4):
    rng = np.random.default_rng(seed)
    n = np.fft.fftfreq(size, 1 / size)
    count = np.maximum(np.hypot(*np.meshgrid(n, n)), 1e-6)
    band = np.exp(-(scale / count) ** 2) * count ** -1.8 * np.exp(-(count / (scale * 2 ** octaves)) ** 2)
    field = np.fft.ifft2(np.fft.fft2(rng.normal(size=(size, size))) * band).real
    return field / np.std(field)


def cells(size, count, seed, warp):
    """Distance to the nearest and second nearest of some points on a wrapped tile."""
    rng = np.random.default_rng(seed)
    points = rng.random((count, 2))
    y, x = np.mgrid[0:size, 0:size] / size
    x, y = x + warp[0], y + warp[1]
    first, second = np.full((size, size), 9.0), np.full((size, size), 9.0)
    for px, py in points:
        dx, dy = (x - px + 0.5) % 1 - 0.5, (y - py + 0.5) % 1 - 0.5
        d = np.hypot(dx, dy)
        second = np.minimum(second, np.maximum(d, first))
        first = np.minimum(first, d)
    return first * np.sqrt(count), second * np.sqrt(count)


def foam(size=1024):
    big = [smooth_noise(size, 3, s, 5) * 0.012 for s in (1, 2)]
    fine = [smooth_noise(size, 9, s, 4) * 0.004 for s in (3, 4)]
    warp = (big[0] + fine[0], big[1] + fine[1])
    # Lace: bright walls between round holes of very different sizes.
    lace = np.zeros((size, size))
    for count, seed, gain in ((70, 5, 1.0), (260, 6, 0.75), (900, 7, 0.5)):
        first, second = cells(size, count, seed, warp)
        wall = 1 - np.clip((second - first) / 0.42, 0, 1)
        lace = np.maximum(lace, wall ** 1.6 * gain)
    patches = np.clip(smooth_noise(size, 2.2, 11, 4) * 0.32 + 0.5, 0, 1)
    first, _ = cells(size, 2600, 12, fine)
    bubbles = np.clip(1 - np.abs(first - 0.42) / 0.2, 0, 1) * 0.6 + np.clip(smooth_noise(size, 30, 13, 3) * 0.2 + 0.35, 0, 1) * 0.6
    save(np.dstack([lace, np.clip(bubbles, 0, 1), patches]), "foam.png")


def save(image, name):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(image, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name), optimize=True)
    print(name, image.shape, "mean", image.mean(axis=(0, 1)))


if __name__ == "__main__":
    waves()
    caustics()
    foam()
