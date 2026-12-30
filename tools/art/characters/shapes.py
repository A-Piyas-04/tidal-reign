"""Corrective shapes: how her body and costume settle when a joint bends far.

    python shapes.py <build.pkl> [<joint_shapes.json>]
Runs after build_hero.py. For each pose below the body is skinned the way the
engine does it, smoothed while keeping its details, and the difference is
turned back into the rest pose. The result is copied to every surface that lies
on the body (key "fix"); boots, bracers and hair stay rigid. The json tells the
game which bone direction calls for which shape.
"""
import sys, os, json, pickle
import numpy as np
from scipy.spatial.transform import Rotation
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import meshlib as ml
from glb import AXES
from rig import unit, smooth

# bone, child that shows its direction, axis (Blender: x to her left, y back, z up), degrees for the left side, reach in metres
POSES = {
    "hip_front": ("thigh", "calf", (1, 0, 0), -100, .26), "hip_side": ("thigh", "calf", (0, 1, 0), -65, .24), "knee": ("calf", "foot", (1, 0, 0), 115, .17),
    "arm_up": ("upperarm", "lowerarm", (0, 1, 0), -75, .20), "arm_down": ("upperarm", "lowerarm", (0, 1, 0), 38, .18), "arm_front": ("upperarm", "lowerarm", (0, 0, 1), -80, .20), "elbow": ("lowerarm", "hand", None, 115, .12),
}
LIMIT = 0.024


def neighbours(f, n):
    from scipy.sparse import coo_matrix
    e = np.concatenate([f[:, [k, (k + 1) % 4]] for k in range(4)]); e = np.unique(np.sort(e[e[:, 0] != e[:, 1]], 1), axis=0); e = np.concatenate([e, e[:, ::-1]])
    a = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)).tocsr(); return a.multiply(1 / np.maximum(np.asarray(a.sum(1)), 1)).tocsr()


def frames(v, t, a):
    """A turning frame per vertex: its normal and the way to its neighbours."""
    n = ml.normals(v, t); w = a[0] @ v * 0 + v[a[1]] - v; x = unit(w - n * (w * n).sum(1, keepdims=True) + 1e-12); return np.stack([x, np.cross(n, x), n], 2)


def main(path, table=None):
    d = pickle.load(open(path, "rb")); v, f, w = d["base"]; names, parents = d["names"], d["parents"]; rot, pos = np.array(d["rot"]), np.array(d["pos"]); at = names.index
    A = neighbours(f, len(v)); t, _ = ml.quads_to_tris(f, np.zeros((*f.shape, 2))); first = np.maximum(np.asarray(A.argmax(1)).ravel(), 0); surf = ml.Surface(v, t)
    def even(x, k=10):
        for _ in range(k):
            x = .4 * x + .6 * (A @ x)
        return x
    soft = even(v); F0 = frames(soft, t, (A, first)); detail = np.einsum("nji,nj->ni", F0, v - soft); fixes, info = {}, {}
    kids = {i: [j for j, p in enumerate(parents) if p == i] for i in range(len(names))}
    def below(i):
        return [i] + [k for j in kids[i] for k in below(j)]
    for key, (bone, child, axis, deg, reach) in POSES.items():
        for s, sd in (("l", 1), ("r", -1)):
            i, c = at(f"{bone}_{s}"), at(f"{child}_{s}"); way = pos[c] - pos[i]
            if axis is None:  # the forearm folds towards the front
                ax = unit(np.cross(way, [0, -1.0, 0])); turn = deg
            else:
                ax = np.array(axis, float); turn = deg * (1 if ax[0] else sd)
            R = Rotation.from_rotvec(ax * np.radians(turn)).as_matrix(); M = np.repeat(np.eye(3)[None], len(names), 0); T = np.zeros((len(names), 3))
            for j in below(i):
                M[j] = R; T[j] = pos[i] - R @ pos[i]
            B = np.einsum("nb,bij->nij", w, M); posed = np.einsum("nij,nj->ni", B, v) + w @ T; s1 = even(posed); goal = s1 + np.einsum("nij,nj->ni", frames(s1, t, (A, first)), detail)
            back = np.linalg.solve(B + np.eye(3) * 1e-3, (goal - posed)[..., None])[..., 0]; away = np.linalg.norm(v - pos[i], axis=1); back *= smooth(reach, reach * .45, away)[:, None]
            L = np.linalg.norm(back, axis=1, keepdims=True); back *= LIMIT * np.tanh(L / LIMIT) / np.maximum(L, 1e-9); back = even(back, 3); fixes[f"{key}_{s}"] = back
            P = AXES @ rot[parents[i]]; g = lambda q: [round(float(x), 5) for x in unit(P.T @ (AXES @ q))]; info[f"{key}_{s}"] = dict(bone=names[i], child=names[c], rest=g(way), target=g(R @ way))
    # breathing: ribs widen and the breastbone lifts
    z0, z1 = pos[at("spine_02")][2] - .02, pos[at("clavicle_l")][2] + .01; arm = w[:, [k for k, n in enumerate(names) if n.startswith(("upperarm", "lowerarm", "hand", "neck", "head"))]].sum(1); n = ml.normals(v, t)
    k = smooth(z0, z0 + .10, v[:, 2]) * smooth(z1 + .03, z1 - .05, v[:, 2]) * smooth(.5, .1, arm) * (.45 + .55 * smooth(.02, -.06, v[:, 1])); fixes["breathe"] = even(n * (.0055 * k)[:, None] + [0, 0, 0] + np.array([0, 0, .0030]) * k[:, None], 3)
    d["fixes"] = list(fixes); D = np.stack([fixes[q] for q in d["fixes"]], 1); ids = names
    for s in d["surfaces"]:
        if s.get("gear") or s.get("morph") is not None:
            continue
        tri, ba, _ = surf.closest(s["v"]); s["fix"] = surf.sample(tri, ba, D.reshape(len(v), -1)).reshape(len(s["v"]), -1, 3)
    pickle.dump(d, open(path, "wb"))
    if table:
        json.dump(info, open(table, "w", newline="\n"), indent="\t")
    print("shapes", {q: "%.0f mm" % (np.linalg.norm(x, axis=1).max() * 1000) for q, x in fixes.items()})


if __name__ == "__main__":
    main(*sys.argv[1:3])
