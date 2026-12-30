"""Movements of the face: closing lids (MakeHuman target) and turning eyes, as linear shapes."""
import os, gzip
import numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

HERE = os.path.dirname(os.path.abspath(__file__))
UNITS = os.path.join(HERE, "../../blender/portable/extensions/user_default/mpfb/data/targets/expression/units/caucasian")
SHAPES = ("blink", "look_x", "look_y")
GAZE = np.radians(10.0)  # eye turn at full weight


def lids(b, eyes, strength=1.0):
    """Offset of every body vertex when both eyes close."""
    d = np.zeros_like(b.v); scale = (b.v[:, 2].max() - b.v[:, 2].min()) / 17.0
    for side in ("left", "right"):
        with gzip.open(f"{UNITS}/eye-{side}-closure.target.gz", "rt") as f:
            for line in f:
                q = line.split()
                if len(q) == 4 and not line.startswith("#") and int(q[0]) < len(d):
                    x, y, z = map(float, q[1:]); d[int(q[0])] += [x, -z, y]
    d *= scale * strength; w = np.linalg.norm(d, axis=1) > 1e-5
    # a closed lid lies on the eyeball, not in it
    for s in (1, -1):
        e = eyes[eyes[:, 0] * s > 0]; c = (e.min(0) + e.max(0)) / 2; r = np.linalg.norm(e - c, axis=1).max() + 0.0006
        k = np.where(w & (b.v[:, 0] * s > 0))[0]; p = b.v[k] + d[k] - c; l = np.linalg.norm(p, axis=1)
        low = np.minimum(np.linalg.norm(b.v[k] - c, axis=1), r); p *= (np.maximum(l, low) / l)[:, None]; d[k] = p + c - b.v[k]
    return d


# rim of the upper lid in the MakeHuman body, inner corner to outer corner
RIM = (6850, 6847, 6844, 6841, 6838, 6785, 6784, 6790, 6793, 6796, 6799, 6802, 6805)


def rim(b, move, side):
    """Rim of one upper lid, open and closed, as points ordered by |x|."""
    k = np.array(RIM)
    if side < 0:
        k = cKDTree(b.v).query(b.v[k] * [-1, 1, 1])[1]
    k = k[np.argsort(np.abs(b.v[k, 0]))]
    return b.v[k], b.v[k] + move[k]


def along(line, x):
    """Points of an ordered line at the given |x|, held at its ends."""
    a = np.abs(line[:, 0]); return np.stack([np.interp(np.abs(x), a, line[:, i]) for i in range(3)], 1)


def lashes(v, f, b, move, lower=1.0):
    """Lashes grow from the rim of the lid and swing down with it. Returns resting points (lower row shortened) and the closing offset."""
    rest, close = v.copy(), np.zeros_like(v); key = np.unique(np.round(v * 1e6).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1)
    e = np.concatenate([key[f[:, [0, 1]]], key[f[:, [1, 2]]]]); n = key.max() + 1
    part = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), False)[1][key]
    turn = np.radians(-62.0); c, s = np.cos(turn), np.sin(turn)
    for sd in (1, -1):
        rows = sorted((k for k in (np.where(part == i)[0] for i in range(part.max() + 1)) if v[k, 0].mean() * sd > 0), key=lambda k: v[k, 2].mean())
        low, up = rows; is_open, shut = rim(b, move, sd)
        o = v[up] - along(is_open, v[up, 0])
        # forward is -y: tilting about x takes an upward lash forward and down
        swung = np.stack([o[:, 0], c * o[:, 1] + s * o[:, 2], -s * o[:, 1] + c * o[:, 2]], 1)
        close[up] = along(shut, v[up, 0]) + swung - v[up]
        q = v[low]; eye = b.parts["eyes"]["v"]; eye = eye[eye[:, 0] * sd > 0]; far = np.linalg.norm(q - (eye.min(0) + eye.max(0)) / 2, axis=1)
        base = q[far < np.percentile(far, 35)]; root = np.stack([q[:, 0]] + [np.polyval(np.polyfit(base[:, 0], base[:, i], 3), q[:, 0]) for i in (1, 2)], 1)
        rest[low] = root + (q - root) * lower
    return rest, close


def gaze(v):
    """look_x: towards her left; look_y: up."""
    out = np.zeros((len(v), 2, 3)); c, s = np.cos(GAZE), np.sin(GAZE)
    for sd in (1, -1):
        m = v[:, 0] * sd > 0; o = (v[m].min(0) + v[m].max(0)) / 2; q = v[m] - o
        out[m, 0] = q @ np.array([[c, -s, 0], [s, c, 0], [0, 0, 1.0]]).T @ np.eye(3) - q
        out[m, 1] = q @ np.array([[1.0, 0, 0], [0, c, s], [0, -s, c]]).T - q
    return out
