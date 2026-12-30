"""Turns Poly Haven sky panoramas into upper-half .hdr textures for the sky shader.

    python make_skies.py

The lower half is dropped because the sea or ground always covers it. The sun is
dimmed: the DirectionalLight supplies it. Prints where the sun was, as the
texture's horizontal position (0-1) and its elevation in degrees.
"""
import os
import sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SOURCE = os.path.join(HERE, "..", "..", "downloads", "polyhaven", "hdris")
OUT = os.path.join(HERE, "..", "..", "..", "game", "assets", "environments", "skies")
# id, new name, width of the result, brightest value kept
SKIES = [
    ("kloppenheim_06_puresky", "sunrise", 8192, 24.0),
    ("overcast_soil_puresky", "storm", 8192, 12.0),
    ("industrial_sunset_puresky", "dawn", 8192, 24.0),
]


def read_hdr(path):
    with open(path, "rb") as handle:
        data = handle.read()
    end = data.index(b"\n\n") + 2
    line_end = data.index(b"\n", end)
    parts = data[end:line_end].split()
    height, width = int(parts[1]), int(parts[3])
    raw = np.frombuffer(data, np.uint8)
    at = line_end + 1
    image = np.zeros((height, 4, width), np.uint8)
    for y in range(height // 2 + 8):
        at += 4
        for channel in range(4):
            x = 0
            row = image[y, channel]
            while x < width:
                count = data[at]
                if count > 128:
                    row[x:x + count - 128] = data[at + 1]
                    x += count - 128
                    at += 2
                else:
                    row[x:x + count] = raw[at + 1:at + 1 + count]
                    x += count
                    at += 1 + count
    image = image.transpose(0, 2, 1).astype(np.float32)
    return image[..., :3] * np.exp2(image[..., 3:] - 136.0)


def write_hdr(path, image):
    height, width, _ = image.shape
    top = np.maximum(image.max(axis=2), 1e-9)
    exponent = np.ceil(np.log2(top) + 1e-6)
    scaled = np.clip(image / np.exp2(exponent)[..., None] * 256, 0, 255)
    pixels = np.dstack([scaled, exponent + 128]).astype(np.uint8)
    with open(path, "wb") as handle:
        handle.write(b"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n" % (height, width))
        handle.write(pixels.tobytes())


def main():
    os.makedirs(OUT, exist_ok=True)
    for source, name, width, ceiling in SKIES:
        image = read_hdr(os.path.join(SOURCE, source, source + ".hdr"))
        height = image.shape[0] // 2
        image = image[:height]
        light = image.sum(axis=2)
        # The brightest patch, not the brightest pixel.
        small = light[: height // 16 * 16, :].reshape(height // 16, 16, -1, 16).mean(axis=(1, 3))
        y, x = np.unravel_index(small.argmax(), small.shape)
        print(name, "sun at u=%.4f elevation=%.1f" % ((x + 0.5) / small.shape[1], 90 - (y + 0.5) * 16 / height * 90),
              "median", np.median(image, axis=(0, 1)), "horizon", image[-40:].mean(axis=(0, 1)), "zenith", image[:100].mean(axis=(0, 1)))
        step = image.shape[1] // width
        if step > 1:
            image = image.reshape(height // step, step, width, step, 3).mean(axis=(1, 3))
        image = image * np.minimum(1.0, ceiling / np.maximum(image.max(axis=2, keepdims=True), 1e-6))
        write_hdr(os.path.join(OUT, name + ".hdr"), image)
        view = image / (1 + image)
        Image.fromarray((np.clip(view, 0, 1) ** 0.4545 * 255).astype(np.uint8)).resize((1600, 400)).save(os.path.join(HERE, "..", "..", "..", "temp", "sky_%s.png" % name))


if __name__ == "__main__":
    main()
