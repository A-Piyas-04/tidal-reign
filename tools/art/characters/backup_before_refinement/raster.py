"""UV-space rasteriser: gives every texel its triangle and barycentrics."""
import numpy as np
from scipy import ndimage


def rasterise(uv, size):
    """uv: Tx3x2 with v up. Returns tri index (-1 empty) and barycentrics, image rows top-down."""
    tri = np.full((size, size), -1, np.int32); bary = np.zeros((size, size, 3), np.float32)
    p = np.asarray(uv, float).copy(); p[..., 1] = 1 - p[..., 1]; p = p * size - 0.5
    for i, (a, b, c) in enumerate(p):
        x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int)
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, size - 1), min(y1, size - 1)
        if x1 < x0 or y1 < y0:
            continue
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-12:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        w0 = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / d
        w1 = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / d
        w2 = 1 - w0 - w1
        m = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
        yy, xx = ys[m], xs[m]
        tri[yy, xx] = i; bary[yy, xx] = np.stack([w0[m], w1[m], w2[m]], 1)
    return tri, bary


def dilate(img, mask, px=16):
    """Bleed colours outwards so mipmaps show no seams."""
    if mask.all():
        return img
    d, (iy, ix) = ndimage.distance_transform_edt(~mask, return_indices=True)
    out = img.copy(); far = (d > 0)
    out[far] = img[iy[far], ix[far]]
    return out


def attr(tri, bary, t, a):
    """Interpolate a per-vertex attribute over the texture (0 where empty)."""
    m = tri >= 0; out = np.zeros(tri.shape + a.shape[1:], np.float32)
    k = t[tri[m]]
    out[m] = np.einsum("ij,ij...->i...", bary[m], a[k])
    return out


def noise(size, cells, seed, octaves=4):
    """Tileable value noise, 0-1."""
    r = np.random.default_rng(seed); out = np.zeros((size, size)); amp = 1.0; tot = 0
    for o in range(octaves):
        n = cells * 2 ** o
        if n > size:
            break
        g = r.random((n, n)); z = size / n
        k = np.arange(size) / z - 0.5
        i = np.floor(k).astype(int); f = k - i; f = f * f * (3 - 2 * f)
        a = g[np.ix_(i % n, i % n)]; b = g[np.ix_(i % n, (i + 1) % n)]; c = g[np.ix_((i + 1) % n, i % n)]; d = g[np.ix_((i + 1) % n, (i + 1) % n)]
        out += amp * ((a * (1 - f) + b * f) * (1 - f[:, None]) + (c * (1 - f) + d * f) * f[:, None]); tot += amp; amp *= 0.5
    return out / tot


def normal_map(h, scale):
    """Height (in pixels) to a tangent-space map; x right, y up (OpenGL)."""
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * scale; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * scale
    n = np.stack([-gx, gy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5
