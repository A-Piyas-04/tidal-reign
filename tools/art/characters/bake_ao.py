"""Blender step: bake ray-traced occlusion into vertex colour red.

    blender -b --python bake_ao.py -- <build.pkl> ...
"""
import sys, pickle
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

RAYS = 40
rng = np.random.default_rng(1)
k = np.arange(RAYS) + 0.5
phi = np.pi * (1 + 5 ** 0.5) * k; r = np.sqrt(k / RAYS)
HEMI = np.stack([r * np.cos(phi), r * np.sin(phi), np.sqrt(1 - r ** 2)], 1)  # cosine weighted

for path in sys.argv[sys.argv.index("--") + 1:]:
    d = pickle.load(open(path, "rb")); S = d["surfaces"]
    solid = [s for s in S if s["material"] not in ("eyebrows", "eyelashes")]
    off = np.cumsum([0] + [len(s["v"]) for s in solid[:-1]])
    V = np.concatenate([s["v"] for s in solid]); F = np.concatenate([s["f"] + o for s, o in zip(solid, off)])
    tree = BVHTree.FromPolygons(V.tolist(), F.tolist(), epsilon=0.0)
    for s in S:
        n = s["n"] / np.maximum(np.linalg.norm(s["n"], axis=1, keepdims=True), 1e-9)
        a = np.where(np.abs(n[:, 2:3]) < 0.9, [[0, 0, 1.0]], [[1.0, 0, 0]]); t = np.cross(a, n); t /= np.linalg.norm(t, axis=1, keepdims=True); b = np.cross(n, t)
        hair = s["material"].startswith("hair"); reach = 0.05 if hair else 0.16
        key = np.round(s["v"] * 2000).astype(int); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1)
        ao = np.zeros(len(first))
        for j, i in enumerate(first):
            o = Vector(s["v"][i] + n[i] * 0.0015); m = np.stack([t[i], b[i], n[i]]); dirs = HEMI @ m; tot = 0.0
            for q in dirs:
                hit = tree.ray_cast(o, Vector(q), reach)
                tot += 1.0 if hit[3] is None else (hit[3] / reach) ** 0.7
            ao[j] = tot / RAYS
        if s["material"] == "skin_body":  # skin under a hem must not bleed its darkness in ragged points past the edge
            f = inv[s["f"]]; ao = np.maximum(ao, 0.50); m = len(first); e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]]); cnt = np.maximum(np.bincount(e[:, 0], minlength=m), 1)
            for _ in range(5):
                ao = 0.4 * ao + 0.6 * np.bincount(e[:, 0], ao[e[:, 1]], m) / cnt
        ao = ao[inv]
        col = s.get("color")
        if col is None:
            col = np.ones((len(ao), 4))
        col = np.array(col, float); base = col[:, 0].copy() if hair else 1.0
        col[:, 0] = np.clip((0.12 + 0.88 * ao ** (0.8 if hair else 1.0)) * base * (1.25 if hair else 1.06), 0, 1)
        if s.get("morph") is not None:  # the folded part of a lid is only seen when it is drawn out into the light
            slide = np.clip(np.linalg.norm(s["morph"][:, 0], axis=1) / 0.004, 0, 1); col[:, 0] += (np.maximum(col[:, 0], 0.88) - col[:, 0]) * slide
        s["color"] = col
        print(s["material"], "ao mean %.2f" % ao.mean())
    pickle.dump(d, open(path, "wb"))
