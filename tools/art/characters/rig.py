"""The skeleton shared by every humanoid, and bodies fitted to it.

All characters use identical rest rotations (only bone lengths differ), so one
animation library drives them all.
"""
import os
import numpy as np
from scipy.spatial.transform import Rotation as R
import meshlib as ml

NBODY = 13380  # MakeHuman body vertices; the rest are fitting helpers
FINGERS = ("thumb", "index", "middle", "ring", "pinky")
TWIST = {"upperarm_twist_01": "upperarm", "lowerarm_twist_01": "lowerarm"}


def unit(a):
    a = np.asarray(a, float)
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)


def swing(a, b):
    """Smallest rotation taking direction a to b."""
    a, b = unit(a), unit(b); c = np.cross(a, b); s = np.linalg.norm(c)
    if s < 1e-9:
        return np.eye(3)
    return R.from_rotvec(c / s * np.arctan2(s, a @ b)).as_matrix()


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _load(work, name):
    d = dict(np.load(os.path.join(work, name + "_body.npz")))
    names = [str(b) for b in d["bones"]]
    # Bone direction: towards the next joint of the chain.
    nxt = {"pelvis": "spine_01", "spine_01": "spine_02", "spine_02": "spine_03", "spine_03": "neck_01", "neck_01": "head"}
    for s in "lr":
        nxt.update({f"clavicle_{s}": f"upperarm_{s}", f"upperarm_{s}": f"lowerarm_{s}", f"lowerarm_{s}": f"hand_{s}",
                    f"hand_{s}": f"middle_01_{s}", f"thigh_{s}": f"calf_{s}", f"calf_{s}": f"foot_{s}", f"foot_{s}": f"ball_{s}"})
        for fg in FINGERS:
            nxt[f"{fg}_01_{s}"], nxt[f"{fg}_02_{s}"] = f"{fg}_02_{s}", f"{fg}_03_{s}"
    h = d["heads"]; dirs = d["tails"] - h
    for a, b in nxt.items():
        dirs[names.index(a)] = h[names.index(b)] - h[names.index(a)]
    # The female neck joint sits high; keep proportions comparable.
    return d, names, unit(dirs)


def canonical(work):
    """Mean bone directions of the two heroes, mirrored exactly.

    Frozen in rest_directions.npz: every clip and every body relies on them, so
    reshaping one character must not turn the bones of the others.
    """
    frozen = os.path.join(os.path.dirname(os.path.abspath(__file__)), "rest_directions.npz")
    if os.path.exists(frozen):
        d = np.load(frozen); return [str(x) for x in d["names"]], d["dirs"]
    a = _load(work, "hero_female"); b = _load(work, "hero_male")
    names = a[1]; m = unit(a[2] + b[2])
    out = m.copy()
    for i, n in enumerate(names):
        if n.endswith("_l"):
            j = names.index(n[:-2] + "_r")
            s = unit(m[i] + m[j] * [-1, 1, 1]); out[i], out[j] = s, s * [-1, 1, 1]
        elif not n.endswith("_r"):
            out[i] = unit(m[i] * [0, 1, 1])
    out[names.index("Root")] = [0, 0, 1]
    out[names.index("head")] = [0, 0, 1]
    return names, out


def rest_frames(names, dirs):
    """World rest rotation per bone: Y along the bone, X the hinge axis."""
    rot = []
    for i, n in enumerate(names):
        y = dirs[i]; side = 1.0 if n.endswith("_l") else -1.0
        base = n.split("_")[0]
        if base in ("upperarm", "lowerarm"):
            u = dirs[names.index("upperarm_" + n[-1])]; l = dirs[names.index("lowerarm_" + n[-1])]
            x = np.cross(u, l)
        elif base == "hand" or base in FINGERS:
            # Hinge runs across the knuckles; dirs alone cannot give it, so use the forward axis.
            x = np.cross(y, [side, 0, 0.3])
            if base == "thumb":
                x = np.cross(y, [side * 0.3, 0.5, -1])
        else:
            x = np.array([1.0, 0, 0])
        x = unit(x - y * (x @ y))
        rot.append(np.stack([x, y, np.cross(x, y)], 1))
    return np.array(rot)


class Body:
    """A character body re-posed so its bones match the shared rest pose."""

    def __init__(self, work, name):
        d, names, dirs = _load(work, name)
        cn, cd = canonical(work)
        assert cn == names
        par = d["parents"]; h = d["heads"]
        rot = [swing(dirs[i], cd[i]) for i in range(len(names))]
        rot[names.index("Root")] = np.eye(3)
        for n in ("ball_l", "ball_r"):  # keep toes with the foot
            rot[names.index(n)] = rot[names.index(n.replace("ball", "foot"))]
        pos = h.copy()
        for i in range(len(names)):
            if par[i] >= 0:
                pos[i] = pos[par[i]] + rot[par[i]] @ (h[i] - h[par[i]])
        for tag in ("body", "eyes", "eyebrows", "eyelashes", "shoes"):
            v, w = d[tag + "_v"], d[tag + "_w"]
            out = np.zeros_like(v)
            for i in range(len(names)):
                k = w[:, i] > 0
                out[k] += w[k, i, None] * ((v[k] - h[i]) @ rot[i].T + pos[i])
            none = w.sum(1) <= 0
            out[none] = v[none]
            d[tag + "_v"] = out
        lift = -d["body_v"][:NBODY, 2].min()
        self.names, self.parents = list(names), list(par)
        self.rot, self.pos = rest_frames(names, cd), pos + [0, 0, lift]
        self.dirs = cd
        for tag in ("body", "eyes", "eyebrows", "eyelashes", "shoes"):
            d[tag + "_v"][:, 2] += lift
        self.parts = {t: dict(v=d[t + "_v"], f=d[t + "_f"], uv=d[t + "_uv"], w=d[t + "_w"])
                      for t in ("eyes", "eyebrows", "eyelashes", "shoes")}
        f, uv = d["body_f"], d["body_uv"]; keep = f.max(1) < NBODY
        self.v, self.f, self.uv, self.w = d["body_v"][:NBODY], f[keep], uv[keep], d["body_w"][:NBODY]
        self._add_twist()
        self.dirs = self.rot[:, :, 1]

    def _add_twist(self):
        for tb, base in TWIST.items():
            for s in "lr":
                i = self.names.index(f"{base}_{s}")
                j = self.names.index({"upperarm": "lowerarm", "lowerarm": "hand"}[base] + "_" + s)
                a, b = self.pos[i], self.pos[j]
                self.names.append(f"{tb}_{s}"); self.parents.append(i)
                self.rot = np.concatenate([self.rot, self.rot[i:i + 1]])
                self.pos = np.concatenate([self.pos, a[None] if base == "upperarm" else (a + 0.5 * (b - a))[None]])
                for m in [self] + list(self.parts.values()):
                    v = m.v if m is self else m["v"]; w = m.w if m is self else m["w"]
                    t = (v - a) @ (b - a) / ((b - a) @ (b - a))
                    k = 1 - smooth(0.05, 0.65, t) if base == "upperarm" else smooth(0.25, 0.95, t)
                    col = w[:, i] * k; w2 = np.c_[w, col]; w2[:, i] -= col
                    if m is self:
                        self.w = w2
                    else:
                        m["w"] = w2

    def i(self, name):
        return self.names.index(name)

    def p(self, name):
        return self.pos[self.i(name)]

    def weight(self, *prefixes, w=None):
        w = self.w if w is None else w
        return w[:, [i for i, n in enumerate(self.names) if n.startswith(prefixes)]].sum(1)

    def subdivided(self, v=None):
        """One Catmull-Clark step. Returns v, quads, uv, w."""
        v = self.v if v is None else v
        return catmull(v, self.f, self.uv, self.w)


def catmull(v, f, uv, w):
    nv, nf = len(v), len(f)
    e = np.concatenate([f[:, [k, (k + 1) % 4]] for k in range(4)]); es = np.sort(e, 1)
    ue, inv, cnt = np.unique(es, axis=0, return_inverse=True, return_counts=True); inv = inv.reshape(4, nf)

    def sub(a):
        fp = a[f].mean(1); mid = a[ue].mean(1)
        acc = np.zeros((len(ue), a.shape[1]))
        for k in range(4):
            np.add.at(acc, inv[k], fp)
        inner = (cnt == 2)[:, None]
        ep = np.where(inner, (mid * 2 + acc) / 4, mid)
        val = np.zeros(nv); F = np.zeros_like(a); np.add.at(val, f.reshape(-1), 1)
        for k in range(4):
            np.add.at(F, f[:, k], fp)
        ne = np.zeros(nv); E = np.zeros_like(a)
        bn = np.zeros(nv); Bm = np.zeros_like(a)
        for k in range(2):
            np.add.at(ne, ue[:, k], 1); np.add.at(E, ue[:, k], mid)
            b = cnt == 1; np.add.at(bn, ue[b, k], 1); np.add.at(Bm, ue[b, k], mid[b])
        n = np.maximum(ne, 1)[:, None]
        vp = (F / np.maximum(val, 1)[:, None] + 2 * E / n + (n - 3) * a) / n
        bnd = bn > 0
        vp[bnd] = (Bm[bnd] / bn[bnd, None] + a[bnd]) / 2
        return np.concatenate([vp, ep, fp])

    V = sub(v); W = np.concatenate([w, w[ue].mean(1), w[f].mean(1)])
    fc = nv + len(ue) + np.arange(nf); ei = nv + inv
    cu = uv.mean(1); eu = [(uv[:, k] + uv[:, (k + 1) % 4]) / 2 for k in range(4)]
    F, U = [], []
    for k in range(4):
        F.append(np.stack([f[:, k], ei[k], fc, ei[(k + 3) % 4]], 1))
        U.append(np.stack([uv[:, k], eu[k], cu, eu[(k + 3) % 4]], 1))
    return V, np.concatenate(F), np.concatenate(U), W


def fair(v, f, mask, hold):
    """Stretched cloth: the surface with the least change of curvature that still follows the old one (hold, per vertex) and leaves unmasked vertices alone."""
    from scipy.sparse import coo_matrix, diags
    from scipy.sparse.linalg import splu
    e = np.concatenate([f[:, [k, (k + 1) % f.shape[1]]] for k in range(f.shape[1])]); e = np.unique(np.sort(e, 1), axis=0); e = e[e[:, 0] != e[:, 1]]
    near = np.zeros(len(v), bool); near[mask > 0] = True
    for _ in range(3):
        near[np.unique(e[near[e].any(1)])] = True
    at = np.full(len(v), -1); at[near] = np.arange(near.sum()); e = at[e[near[e].all(1)]]; n = int(near.sum()); p = v[near]
    k = np.ones(len(e))
    A = coo_matrix((np.r_[k, k], (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr(); L = diags(1 / np.asarray(A.sum(1)).ravel()) @ A - diags(np.ones(n))
    m = np.clip(mask[near], 0, 1); w = np.where(m > 0, hold / np.maximum(m, 1e-3) ** 2, 1e6)
    out = v.copy(); out[near] = splu((L.T @ L + diags(w)).tocsc()).solve(w[:, None] * p); return out


def laplace(v, f, mask, iterations=5, strength=0.6):
    """Smooth vertices by mask (0-1)."""
    e = np.concatenate([f[:, [k, (k + 1) % 4]] for k in range(4)]); e = np.unique(np.sort(e, 1), axis=0)
    e = e[e[:, 0] != e[:, 1]]
    c = np.zeros(len(v)); np.add.at(c, e[:, 0], 1); np.add.at(c, e[:, 1], 1)
    v = v.copy()
    for _ in range(iterations):
        a = np.zeros_like(v); np.add.at(a, e[:, 0], v[e[:, 1]]); np.add.at(a, e[:, 1], v[e[:, 0]])
        v += (a / np.maximum(c, 1)[:, None] - v) * (mask * strength)[:, None]
    return v
