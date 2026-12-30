"""Removes triangles that do not change the shape.

A vertex may only slide onto a neighbour, so texture coordinates, weights and
normals stay exactly as authored. Edges of a surface, which include texture
seams, never move: no cracks, no smeared texture.
"""
import heapq
import numpy as np


def slim(p, tol, longest=0.045, bend=0.35, turn=0.90):
    """tol: allowed shape error in metres; bend: how different the skin weights of a pair may be."""
    v, f, w, n = p["v"], np.asarray(p["f"]).copy(), p["w"], p["n"]
    e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); ue, cnt = np.unique(e, axis=0, return_counts=True)
    lock = np.zeros(len(v), bool); lock[ue[cnt != 2]] = True
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
    pl = np.c_[fn, -(fn * v[f[:, 0]]).sum(1)]; Q = np.zeros((len(v), 4, 4)); q = pl[:, :, None] * pl[:, None]
    for k in range(3):
        np.add.at(Q, f[:, k], q)
    tris = [set() for _ in v]; T = [list(map(int, t)) for t in f]; alive = np.ones(len(T), bool)
    for i, t in enumerate(T):
        for x in t:
            tris[x].add(i)
    stamp = np.zeros(len(v), int); h = np.c_[v, np.ones(len(v))]; heap = []; lim = tol * tol

    def push(a):
        if lock[a] or not tris[a]:
            return
        best = None
        for b in {x for i in tris[a] for x in T[i]} - {a}:
            d = np.linalg.norm(v[a] - v[b])
            if d > longest or np.abs(w[a] - w[b]).sum() > bend or n[a] @ n[b] < 0.5:
                continue
            c = float(h[b] @ (Q[a] + Q[b]) @ h[b])
            if c < lim and (best is None or c + d * d * 1e-7 < best[0]):
                best = (c + d * d * 1e-7, a, b, stamp[a])
        if best:
            heapq.heappush(heap, best)

    def unit_n(t):
        c = np.cross(v[t[1]] - v[t[0]], v[t[2]] - v[t[0]]); l = np.linalg.norm(c); return c / l if l > 1e-10 else None

    for a in range(len(v)):
        push(a)
    while heap:
        _, a, b, s = heapq.heappop(heap)
        if s != stamp[a] or not tris[a] or not tris[b]:
            continue
        ring = {x for i in tris[a] for x in T[i]}; shared = tris[a] & tris[b]
        if len(shared) != 2 or len(ring & {x for i in tris[b] for x in T[i]}) != 4:
            continue
        ok = True
        for i in tris[a] - shared:
            new = [b if x == a else x for x in T[i]]; m0, m1 = unit_n(T[i]), unit_n(new)
            if m1 is None or (m0 is not None and m0 @ m1 < turn) or max(np.linalg.norm(v[new[k]] - v[new[k - 1]]) for k in range(3)) > longest * 1.4:
                ok = False; break
        if not ok:
            continue
        for i in shared:
            alive[i] = False
            for x in T[i]:
                tris[x].discard(i)
        for i in list(tris[a]):
            T[i] = [b if x == a else x for x in T[i]]; tris[b].add(i)
        tris[a] = set(); Q[b] = Q[a] + Q[b]
        for x in ring - {a}:
            stamp[x] += 1; push(x)
    f2 = np.array([t for t, k in zip(T, alive) if k]); used = np.unique(f2); m = np.full(len(v), -1); m[used] = np.arange(len(used))
    out = dict(p); out["f"] = m[f2]
    for k in ("v", "n", "uv", "w", "uv2", "color", "morph"):
        if p.get(k) is not None:
            out[k] = p[k][used]
    return out
