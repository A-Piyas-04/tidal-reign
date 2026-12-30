"""Array mesh helpers: normals, uv-seam splitting, cutting, projection."""
import numpy as np
from scipy.spatial import cKDTree


def tris(quads):
    q = np.asarray(quads)
    if q.shape[1] == 3:
        return q
    t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    return t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]


def tri_corner(a):
    """Per-corner quad data (n,4,k) -> per-corner tri data matching tris() before filtering."""
    return np.concatenate([a[:, [0, 1, 2]], a[:, [0, 2, 3]]])


def quads_to_tris(f, uv):
    t = tri_corner(f); u = tri_corner(uv)
    ok = (t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])
    return t[ok], u[ok]


def normals(v, t):
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, t[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def split_uv(t, uv, *attrs):
    """Give each (vertex, uv) pair its own index. attrs are per-vertex arrays."""
    key = np.c_[t.reshape(-1), np.round(uv.reshape(-1, 2) * 65536).astype(np.int64)]
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    src = t.reshape(-1)[first]
    return inv.reshape(-1, 3), uv.reshape(-1, 2)[first], [a[src] for a in attrs], src


def compact(t, *attrs):
    used = np.unique(t)
    m = np.full(t.max() + 1, -1); m[used] = np.arange(len(used))
    return m[t], [a[used] for a in attrs], used


class Surface:
    """A triangle mesh that can be queried for the closest point."""

    def __init__(self, v, t, w=None, n=None, uv=None):
        self.v, self.t, self.w = v, t, w
        self.n = normals(v, t) if n is None else n
        self.uv = uv  # per-corner
        self.tree = cKDTree(v[t].mean(1))
        self.tn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        self.tn /= np.maximum(np.linalg.norm(self.tn, axis=1, keepdims=True), 1e-12)

    def closest(self, p, k=24, ref_n=None):
        """Closest surface point. ref_n rejects triangles facing away from it."""
        p = np.asarray(p, float); k = min(k, len(self.t))
        _, idx = self.tree.query(p, k=k)
        idx = idx.reshape(len(p), k)
        a, b, c = (self.v[self.t[idx, i]] for i in range(3))
        q, bary = _closest_on_tri(p[:, None, :], a, b, c)
        d = ((q - p[:, None]) ** 2).sum(-1)
        if ref_n is not None:
            d = np.where((self.tn[idx] * np.asarray(ref_n)[:, None]).sum(-1) < 0.1, d + 1.0, d)
        best = d.argmin(1); r = np.arange(len(p))
        return idx[r, best], bary[r, best], q[r, best]

    def sample(self, tri, bary, arr):
        return (arr[self.t[tri]] * bary[..., None]).sum(1)

    def normal_at(self, tri, bary):
        n = self.sample(tri, bary, self.n)
        return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)

    def raycast(self, o, d, last=True):
        """Rays against all triangles; returns hit distance (outermost if last) or nan, tri."""
        o, d = np.atleast_2d(o), np.atleast_2d(d)
        a = self.v[self.t[:, 0]]; e1 = self.v[self.t[:, 1]] - a; e2 = self.v[self.t[:, 2]] - a
        out = np.full(len(o), np.nan); tri = np.full(len(o), -1)
        for i in range(len(o)):
            h = np.cross(d[i], e2); det = (e1 * h).sum(1)
            ok = np.abs(det) > 1e-14; inv = np.where(ok, 1 / np.where(ok, det, 1), 0)
            s = o[i] - a; u = (s * h).sum(1) * inv
            q = np.cross(s, e1); w = (q @ d[i]) * inv; tt = (e2 * q).sum(1) * inv
            hit = ok & (u >= -1e-6) & (w >= -1e-6) & (u + w <= 1 + 1e-6) & (tt > 1e-6)
            if hit.any():
                c = np.where(hit)[0]; j = c[tt[c].argmax() if last else tt[c].argmin()]
                out[i], tri[i] = tt[j], j
        return out, tri


def _closest_on_tri(p, a, b, c):
    ab, ac, ap = b - a, c - a, p - a
    dot = lambda x, y: (x * y).sum(-1)
    d1, d2 = dot(ab, ap), dot(ac, ap)
    bp = p - b; d3, d4 = dot(ab, bp), dot(ac, bp)
    cp = p - c; d5, d6 = dot(ab, cp), dot(ac, cp)
    va, vb, vc = d3 * d6 - d5 * d4, d5 * d2 - d1 * d6, d1 * d4 - d3 * d2
    den = np.where(np.abs(va + vb + vc) < 1e-20, 1, va + vb + vc)
    v, w = vb / den, vc / den
    sd = lambda x, y: x / np.where(np.abs(y) < 1e-20, 1, y)
    conds = [(d1 <= 0) & (d2 <= 0), (d3 >= 0) & (d4 <= d3), (vc <= 0) & (d1 >= 0) & (d3 <= 0),
             (d6 >= 0) & (d5 <= d6), (vb <= 0) & (d2 >= 0) & (d6 <= 0),
             (va <= 0) & (d4 - d3 >= 0) & (d5 - d6 >= 0)]
    e1, e2 = np.clip(sd(d1, d1 - d3), 0, 1), np.clip(sd(d2, d2 - d6), 0, 1)
    e3 = np.clip(sd(d4 - d3, (d4 - d3) + (d5 - d6)), 0, 1)
    z, o = np.zeros_like(v), np.ones_like(v)
    v = np.select(conds, [z, o, e1, z, z, 1 - e3], v)
    w = np.select(conds, [z, z, z, o, e2, e3], w)
    bary = np.stack([1 - v - w, v, w], -1)
    return a + ab * v[..., None] + ac * w[..., None], bary


def cut(v, t, uv, field, attrs=()):
    """Split triangles along field == 0. Returns v, t, uv, attrs, field.

    Edge points are shared, so the cut stays watertight; the sign of each
    output triangle is unambiguous.
    """
    v, t, uv, field = v.copy(), t.copy(), uv.copy(), field.copy()
    field[np.abs(field) < 1e-6] = 1e-6
    s = field > 0
    mixed = s[t].any(1) & ~s[t].all(1)
    keep_t, keep_uv = [t[~mixed]], [uv[~mixed]]
    mt, muv = t[mixed], uv[mixed]
    ms = s[mt]
    lone = np.where(ms.sum(1) == 1, ms.argmax(1), (~ms).argmax(1))
    r = np.arange(len(mt))
    o = np.stack([mt[r, (lone + k) % 3] for k in range(3)], 1)
    ou = np.stack([muv[r, (lone + k) % 3] for k in range(3)], 1)
    nv = len(v)
    e = np.concatenate([o[:, [0, 1]], o[:, [0, 2]]])
    es = np.sort(e, 1)
    ue, inv = np.unique(es, axis=0, return_inverse=True)
    fa, fb = field[ue[:, 0]], field[ue[:, 1]]
    k = (fa / (fa - fb))
    lerp = lambda A: A[ue[:, 0]] * (1 - k.reshape(-1, *[1] * (A.ndim - 1))) + A[ue[:, 1]] * k.reshape(-1, *[1] * (A.ndim - 1))
    v2 = np.concatenate([v, lerp(v)])
    attrs2 = [np.concatenate([a, lerp(a)]) for a in attrs]
    f2 = np.concatenate([field, np.zeros(len(ue))])
    m = len(o); p1, p2 = nv + inv[:m], nv + inv[m:]
    f0, f1_, f2_ = field[o[:, 0]], field[o[:, 1]], field[o[:, 2]]
    k1, k2 = (f0 / (f0 - f1_))[:, None], (f0 / (f0 - f2_))[:, None]
    u1, u2 = ou[:, 0] * (1 - k1) + ou[:, 1] * k1, ou[:, 0] * (1 - k2) + ou[:, 2] * k2
    keep_t += [np.stack([o[:, 0], p1, p2], 1), np.stack([p1, o[:, 1], o[:, 2]], 1), np.stack([p1, o[:, 2], p2], 1)]
    keep_uv += [np.stack([ou[:, 0], u1, u2], 1), np.stack([u1, ou[:, 1], ou[:, 2]], 1), np.stack([u1, ou[:, 2], u2], 1)]
    t2, uv2 = np.concatenate(keep_t), np.concatenate(keep_uv)
    return v2, t2, uv2, attrs2, f2


def boundary_loops(t):
    """Ordered open-edge loops, following triangle winding."""
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    es = {tuple(x) for x in e.tolist()}
    nxt = {a: b for a, b in es if (b, a) not in es}
    loops = []
    while nxt:
        a, b = nxt.popitem(); loop = [a]
        while b != loop[0] and b in nxt:
            loop.append(b); b = nxt.pop(b)
        loops.append((loop, b == loop[0]))
    return loops
