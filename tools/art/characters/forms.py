"""Costume forms built on a body surface: raised ribbons, hems, shells."""
import numpy as np
from scipy.interpolate import CubicSpline, PchipInterpolator
import meshlib as ml
from rig import unit, smooth


def spline(points, n=None, step=None):
    """Centripetal curve through 3D points, evenly resampled."""
    p = np.asarray(points, float)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1) ** 0.5)]
    cs = CubicSpline(d, p) if len(p) > 2 else None
    f = np.linspace(0, d[-1], 400)
    q = cs(f) if cs else p[0] + (p[1] - p[0]) * (f / d[-1])[:, None]
    return resample(q, n, step)


def resample(q, n=None, step=None):
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    n = n or max(4, int(round(L[-1] / step)) + 1)
    s = np.linspace(0, L[-1], n)
    return np.stack([np.interp(s, L, q[:, k]) for k in range(q.shape[1])], 1)


def on_surface(surf, pts, step=0.008, passes=3, lift=0.0, ref_n=None):
    """A smooth curve lying on the surface."""
    q = spline(pts, step=step)
    for _ in range(passes):
        tri, b, q = surf.closest(q)
        if len(q) > 4:
            q[1:-1] = 0.25 * q[:-2] + 0.5 * q[1:-1] + 0.25 * q[2:]
        q = resample(q, len(q))
    tri, b, q = surf.closest(q)
    n = surf.normal_at(tri, b)
    for _ in range(3):
        n[1:-1] = unit(n[:-2] + 2 * n[1:-1] + n[2:])
    return q + n * lift, n


def widths(n, profile):
    """profile: list of (position 0-1, width) or a peak width."""
    u = np.linspace(0, 1, n)
    if np.isscalar(profile):
        return profile * np.sin(np.pi * np.clip(u, 0, 1)) ** 0.7
    k = np.array(profile, float)
    return np.maximum(PchipInterpolator(k[:, 0], k[:, 1])(u), 0) if len(k) > 2 else np.interp(u, k[:, 0], k[:, 1])


BEVEL = np.array([(-1.0, -0.9), (-0.95, 0.5), (-0.62, 0.88), (0.1, 1.06), (0.7, 0.85), (0.95, 0.5), (1.0, -0.9)])
FLAT = np.array([(-1.0, -0.8), (-0.9, 0.7), (0.0, 1.0), (0.9, 0.7), (1.0, -0.8)])
WIDE = np.array([(-1.0, -0.6), (-0.92, 0.6), (-0.7, 0.85), (-0.4, 0.97), (0.0, 1.0), (0.4, 0.97), (0.7, 0.85), (0.92, 0.6), (1.0, -0.6)])
# broad armour wave: two polished lips with a shallow hollow between them
WAVE = np.array([(-1.0, -0.9), (-0.965, 0.45), (-0.87, 1.0), (-0.62, 0.84), (-0.1, 0.66), (0.45, 0.76), (0.85, 1.0), (0.965, 0.45), (1.0, -0.9)])
PIPE = np.array([(-1.0, -0.6), (-0.6, 0.8), (0.6, 0.8), (1.0, -0.6)])


def thin_rows(rows, tol):
    """Indices of the cross-sections worth keeping: dropping the others moves no point by more than tol."""
    rows = np.asarray(rows); m = len(rows); keep = {0, m - 1}; todo = [(0, m - 1)]
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(rows, axis=0), axis=2).mean(1))]
    while todo:
        a, b = todo.pop()
        if b - a < 2:
            continue
        t = ((L[a + 1:b] - L[a]) / max(L[b] - L[a], 1e-9))[:, None, None]
        e = np.linalg.norm(rows[a + 1:b] - rows[a] * (1 - t) - rows[b] * t, axis=2).max(1); k = int(e.argmax())
        if e[k] > tol:
            keep.add(a + 1 + k); todo += [(a, a + 1 + k), (a + 1 + k, b)]
    return np.array(sorted(keep))


def ribbon(surf, pts, width, height, material, section=BEVEL, step=0.0135, shift=0.0, closed=False, curve=None,
           base=0.0, ridge=0.0, cap=False, even=0):
    """A raised band following a curve on a surface.

    width: full width profile in metres; height: raise at full width (thin
    parts are lower); shift: moves the crest sideways (-1 to 1); ridge adds a
    crisp crest; even: passes that calm small dents of the surface below.
    """
    c, n = curve if curve is not None else on_surface(surf, pts, step)
    m = len(c)
    w = widths(m, width) if not callable(width) else width(np.linspace(0, 1, m))
    t = unit(np.gradient(c, axis=0) if not closed else np.roll(c, -1, 0) - np.roll(c, 1, 0))
    b = unit(np.cross(t, n))
    peak = max(w.max(), 1e-6)
    h = height * np.clip(w / peak, 0.12, 1) ** 0.45
    k = len(section)
    rows = []
    for s, hh in section:
        p = c + b * (s * w / 2)[:, None]
        tri, ba, q = surf.closest(p, ref_n=n)
        sn = unit(surf.normal_at(tri, ba) + n)
        crest = hh + ridge * np.exp(-((s - shift) / 0.18) ** 2) if hh > 0 else hh * 1.2
        rows.append(q + sn * (base + h * crest)[:, None])
    grid = np.stack(rows, 1)
    for _ in range(even if m > 6 and not closed else 0):
        d = grid - c[:, None]; d[1:-1] = .25 * d[:-2] + .5 * d[1:-1] + .25 * d[2:]; grid = c[:, None] + d
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]; at = np.linspace(0, 1, m)
    ids = thin_rows(np.concatenate([grid, grid[:1]]) if closed else grid, 0.0003 if material != "leather" else 0.0005)
    ids = ids[ids < m]; grid, L, at, w, n, m = grid[ids], L[ids], at[ids], w[ids], n[ids], len(ids)
    if cap and not closed:  # blunt ends dive into the surface instead of showing a hollow
        for end in (0, -1):
            if w[end] < 0.003:
                continue
            drop = np.maximum(((grid[end] - c[0 if end == 0 else -1]) * n[end]).sum(1), 0) + 0.002
            row = grid[end] - n[end] * drop[:, None] + (t[0] if end == 0 else t[-1]) * (-0.0012 if end == 0 else 0.0012)
            join = (lambda a, r: np.concatenate([r[None], a])) if end == 0 else (lambda a, r: np.concatenate([a, r[None]]))
            grid, L, at, w, n, m = join(grid, row), join(L, L[end]), join(at, at[end]), join(w, w[end]), join(n, n[end]), m + 1
    v = grid.reshape(-1, 3)
    uv = np.stack([np.repeat(L, k), np.tile(section[:, 0] * 0.5, m) * np.repeat(np.maximum(w, 0.004), k)], 1)
    f = []
    for i in range(m if closed else m - 1):
        j = (i + 1) % m
        for a in range(k - 1):
            f += [(i * k + a, j * k + a, j * k + a + 1), (i * k + a, j * k + a + 1, i * k + a + 1)]
    f = np.array(f)
    ok = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1) > 1e-12
    f = f[ok][:, ::-1] if _faces_in(v, f[ok], np.repeat(n, k, 0)) else f[ok]
    u01 = np.repeat(at, k)
    return part(v, f, uv, material, surf, uv2=np.stack([u01, np.tile((section[:, 0] + 1) / 2, m)], 1))


def _faces_in(v, f, n):
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    return (fn * n[f[:, 0]]).sum() < 0


def part(v, f, uv, material, surf=None, w=None, uv2=None, n=None, color=None):
    """Bundle arrays as an exportable surface; weights come from surf if given."""
    if w is None:
        tri, b, _ = surf.closest(v)
        w = surf.sample(tri, b, surf.w)
    n = ml.normals(v, f) if n is None else n
    return dict(v=v, f=f, uv=uv, material=material, w=w, n=n, uv2=uv2, color=color)


def merge(parts):
    """Join parts that share a material."""
    out = {}
    for p in parts:
        out.setdefault(p["material"], []).append(p)
    res = []
    for m, ps in out.items():
        off = np.cumsum([0] + [len(p["v"]) for p in ps[:-1]])
        d = dict(material=m, f=np.concatenate([p["f"] + o for p, o in zip(ps, off)]))
        for k in ("v", "n", "uv", "w"):
            d[k] = np.concatenate([p[k] for p in ps])
        for k, size, fill in (("uv2", 2, 0.0), ("color", 4, 1.0)):
            if any(p.get(k) is not None for p in ps):
                d[k] = np.concatenate([p[k] if p.get(k) is not None else np.full((len(p["v"]), size), fill) for p in ps])
        if ps[0].get("morph") is not None:
            d["morph"] = np.concatenate([p["morph"] for p in ps])
        res.append(d)
    return res


def smooth_loop(q, passes=4):
    for _ in range(passes):
        q = 0.25 * np.roll(q, 1, 0) + 0.5 * q + 0.25 * np.roll(q, -1, 0)
    return q


def inner_hem(v, n, t, depth=0.006, turn=0.004):
    """Give open cloth edges thickness: a lip folded inwards. Returns v, t additions."""
    nv, add_v, add_t, src = len(v), [], [], []
    for loop, closed in ml.boundary_loops(t):
        if len(loop) < 8:
            continue
        L = np.array(loop); m = len(L)
        a = v[L] - n[L] * depth
        base = nv + sum(len(x) for x in add_v)
        add_v.append(a); src.append(L)
        for i in range(m if closed else m - 1):
            j = (i + 1) % m
            add_t += [(L[j], L[i], base + i), (L[j], base + i, base + j)]
    if not add_v:
        return v, t, np.arange(nv)
    return np.concatenate([v] + add_v), np.concatenate([t, np.array(add_t)]), np.concatenate([np.arange(nv)] + src)


def finite(p):
    """Drops points whose ray left through an opening such as an armhole."""
    p = np.asarray(p, float)
    return p[np.isfinite(p).all(1)]


class Limb:
    """Angles and positions around a limb or the torso.

    axis: polyline of joint positions; t runs 0..len-1 along it. The angle is
    0 at `front` and grows towards `side`.
    """

    def __init__(self, surf, axis, front, side, last=True):
        self.surf, self.axis, self.front, self.side, self.last = surf, np.asarray(axis, float), unit(front), unit(side), last

    def centre(self, t):
        t = np.asarray(t, float); n = len(self.axis) - 1
        i = np.clip(np.floor(t).astype(int), 0, n - 1); k = (t - i)[..., None]
        return self.axis[i] * (1 - k) + self.axis[i + 1] * k, unit(self.axis[i + 1] - self.axis[i])

    def ray(self, deg, t):
        deg, t = np.broadcast_arrays(np.asarray(deg, float), np.asarray(t, float))
        c, ax = self.centre(t); a = np.radians(deg)[..., None]
        f = unit(self.front - ax * (ax @ self.front)[..., None]); s = self.side - ax * (ax @ self.side)[..., None]
        s = unit(s - f * (s * f).sum(-1, keepdims=True))
        return c, np.cos(a) * f + np.sin(a) * s

    def at(self, deg, t):
        o, d = self.ray(deg, t); shp = o.shape
        h, _ = self.surf.raycast(o.reshape(-1, 3), d.reshape(-1, 3), self.last)
        return (o.reshape(-1, 3) + d.reshape(-1, 3) * h[:, None]).reshape(shp)

    def pts(self, *dt):
        """Points from (deg, t) pairs."""
        a = np.array(dt, float)
        return finite(self.at(a[:, 0], a[:, 1]))


def seat_brows(b):
    """Lay the brow cards on the skin so they and their painted tint line up from every angle."""
    t, _ = ml.quads_to_tris(b.f, b.uv); s = ml.Surface(b.v, t); p = b.parts["eyebrows"]
    tri, ba, q = s.closest(p["v"]); p["v"] = q + s.normal_at(tri, ba) * 0.0009
