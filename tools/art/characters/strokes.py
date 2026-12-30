"""Painted hairs: eyebrows and the soft edge of the hairline, one tapered stroke at a time."""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage


class Canvas:
    """A flat sheet in millimetres that hairs are drawn on. Keeps coverage and a tone per hair."""

    def __init__(self, x0, x1, y0, y1, scale):
        self.x0, self.y0, self.s = x0, y0, scale
        self.cover = np.zeros((int((y1 - y0) * scale), int((x1 - x0) * scale)), np.float32); self.tone = np.full_like(self.cover, 0.5)

    def hair(self, x, y, angle, length, width, alpha, tone, bend=0.0, n=9):
        """angle and bend in degrees; starts at the root, thins to nothing at the tip."""
        a = np.radians(angle + bend * np.linspace(0, 1, n)); st = length / n
        p = np.stack([np.r_[x, x + np.cumsum(np.cos(a)) * st], np.r_[y, y + np.cumsum(np.sin(a)) * st]], 1)
        q = (p - [self.x0, self.y0]) * self.s; pad = 4 + int(width * self.s)
        lo = np.maximum(np.floor(q.min(0)).astype(int) - pad, 0); hi = np.minimum(np.ceil(q.max(0)).astype(int) + pad, self.cover.shape[::-1])
        if (hi - lo < 2).any():
            return
        k = 3; im = Image.new("L", tuple((hi - lo) * k)); d = ImageDraw.Draw(im)
        for i in range(n):
            t = i / n; w = width * self.s * k * min(1.0, 0.55 + t * 3) * (1 - t) ** 0.6
            d.line([tuple((q[i] - lo) * k), tuple((q[i + 1] - lo) * k)], fill=int(255 * (1 - 0.45 * t)), width=max(1, int(round(w))))
        c = np.asarray(im.resize(tuple(hi - lo), Image.BOX)).astype(np.float32) / 255 * alpha
        s = np.s_[lo[1]:hi[1], lo[0]:hi[0]]
        self.tone[s] = self.tone[s] * (1 - c) + tone * c; self.cover[s] = 1 - (1 - self.cover[s]) * (1 - c)

    def sample(self, img, x, y):
        return ndimage.map_coordinates(img, [(y - self.y0) * self.s, (x - self.x0) * self.s], order=1, mode="nearest")


# Her brow as drawn on the design sheet: distance from the middle, height above the pupil and thickness in mm.
BROW_F = np.array([(11.5, 9.0, 4.8), (14, 9.9, 6.3), (19, 11.6, 6.4), (26, 13.5, 5.9), (33, 15.0, 5.2), (39, 15.6, 4.3), (45, 13.7, 3.0), (50, 10.9, 1.8), (53.5, 8.6, .8)])


def brow(points, female, seed, eye=None):
    """Canvas of one brow. points: N x 2 (mm from the middle, mm height) of the shape to follow."""
    r = np.random.default_rng(seed); x0, x1 = np.percentile(points[:, 0], [1, 99]); L = x1 - x0
    edge = np.linspace(x0, x1, 22); mid = [np.median(points[(points[:, 0] >= a) & (points[:, 0] <= b), 1]) for a, b in zip(edge[:-1], edge[1:])]
    fit = np.polyfit((edge[:-1] + edge[1:]) / 2, mid, 3); zc = np.mean(mid); s = np.linspace(0, 1, 40)
    thick = np.interp(s, *zip(*(((0, 4.2), (.12, 6.4), (.4, 6.5), (.7, 4.7), (.9, 2.4), (1, .9)) if female else ((0, 4.6), (.12, 6.6), (.45, 6.8), (.72, 5.0), (.9, 2.6), (1, 1.0)))))
    # his rise to a point two thirds along and then drop; hers follow a soft arch
    shape = np.interp(s, *zip(*(((0, -.6), (.6, .9), (1, -.8)) if female else ((0, -1.6), (.62, 1.7), (1, -1.6)))))
    line = np.polyval(fit, x0 + s * L) * (.85 if female else .6) + zc * (.15 if female else .4) + shape
    line = ndimage.gaussian_filter1d(line, 3, mode="nearest"); slope = np.degrees(np.arctan(np.gradient(line, L / 39)))
    if female and eye is not None:
        k = BROW_F * [eye[0] / 29.0, 1, 1]; x0, x1 = k[0, 0], k[-1, 0]; L = x1 - x0; line = ndimage.gaussian_filter1d(np.interp(x0 + s * L, k[:, 0], k[:, 1] + eye[1]), 2.0, mode="nearest")
        thick = np.interp(x0 + s * L, k[:, 0], k[:, 2]); zc = line.mean(); slope = np.degrees(np.arctan(np.gradient(line, L / 39)))
    c = Canvas(-6, x1 + 14, zc - 24, zc + 24, 22); at = lambda q, a: np.interp(q, s, a)
    for _ in range(760 if female else 860):
        u = r.random(); v = np.clip(r.normal(0, .48), -1, 1); t = at(u, thick)
        lift = np.interp(u, [0, .10, .35, .7, 1], [66, 42, 20, 7, 2] if female else [74, 54, 26, 8, 2]) - v * np.interp(u, [0, .3, 1], [4, 20, 14])
        fade = np.interp(u, [0, .14, .85, 1], [.45, 1, 1, .7]) * (1 - .35 * abs(v))
        c.hair(x0 + u * L + r.normal(0, .3), at(u, line) + v * t / 2 - .8 * np.sin(np.radians(lift)), at(u, slope) + lift + r.normal(0, 7), np.interp(u, [0, .2, .6, 1], [4.6, 6.6, 6.2, 3.6]) * r.uniform(.75, 1.15),
               r.uniform(.13, .21), r.uniform(.42, .82) * fade, r.uniform(0, 1), -lift * .55)
    under = ndimage.gaussian_filter(c.cover, 1.1 * c.s); c.under = np.clip(under * 1.1, 0, 1) * (.42 if female else .50)
    c.cover = ndimage.gaussian_filter(c.cover, .055 * c.s); return c


def hairline(female, seed=11):
    """Canvas over the scalp edge: x = azimuth * 1.5 mm, y = height above the hairline in mm."""
    r = np.random.default_rng(seed); c = Canvas(-190, 190, -14, 34, 11)
    for _ in range(5200):
        az = r.uniform(-120, 120); sd = 1 if az > (9 if female else 24) else -1; side = np.clip(abs(az) / 70, 0, 1)
        root = r.triangular(-3.4, 5, 12); lean = np.interp(side, [0, .3, 1], [22, 42, 62]) * sd
        c.hair(az * 1.5, root, 90 - lean + r.normal(0, 11), r.uniform(6, 15) * np.interp(root, [-3.4, 1], [.55, 1]), r.uniform(.14, .26), r.uniform(.35, .85) * np.interp(root, [-3.4, 2], [.45, 1]), r.uniform(0, 1), r.normal(0, 18))
    c.cover = ndimage.gaussian_filter(c.cover, .06 * c.s); return c
