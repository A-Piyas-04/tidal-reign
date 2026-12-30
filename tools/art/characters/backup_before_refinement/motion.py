"""Motion tools: read source clips, retarget to the shared skeleton, pose by hand.

World space here is Blender style: Z up, the character faces -Y, its left is +X.
"""
import json, struct
import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp
from rig import Body, unit, smooth, swing, FINGERS

FPS = 30
C = np.array([[1.0, 0, 0], [0, 0, -1], [0, 1, 0]])  # source (Y up, facing +Z) -> here
UAL1 = {"DEF-hips": "pelvis", "DEF-spine.001": "spine_01", "DEF-spine.002": "spine_02", "DEF-spine.003": "spine_03", "DEF-neck": "neck_01", "DEF-head": "head"}
for s in "LR":
    l = s.lower()
    UAL1.update({f"DEF-shoulder.{s}": f"clavicle_{l}", f"DEF-upper_arm.{s}": f"upperarm_{l}", f"DEF-forearm.{s}": f"lowerarm_{l}", f"DEF-hand.{s}": f"hand_{l}",
                 f"DEF-thigh.{s}": f"thigh_{l}", f"DEF-shin.{s}": f"calf_{l}", f"DEF-foot.{s}": f"foot_{l}", f"DEF-toe.{s}": f"ball_{l}"})
    for i in (1, 2, 3):
        UAL1[f"DEF-thumb.0{i}.{s}"] = f"thumb_0{i}_{l}"
        for f in ("index", "middle", "ring", "pinky"):
            UAL1[f"DEF-f_{f}.0{i}.{s}"] = f"{f}_0{i}_{l}"


class Source:
    """An animation library .glb sampled to world rotations and positions."""

    def __init__(self, path, rename=None):
        d = open(path, "rb").read(); n = struct.unpack("<I", d[12:16])[0]
        self.j = json.loads(d[20:20 + n]); self.bin = d[28 + n:]
        N = self.j["nodes"]; self.parent = [-1] * len(N)
        for i, x in enumerate(N):
            for c in x.get("children", []):
                self.parent[c] = i
        self.names = [(rename or {}).get(x.get("name", ""), x.get("name", "")) for x in N]
        self.names = ["head" if x == "Head" else x for x in self.names]
        self.idx = {x: i for i, x in enumerate(self.names)}
        self.order = []
        def visit(i):
            self.order.append(i)
            for c in N[i].get("children", []):
                visit(c)
        for i, p in enumerate(self.parent):
            if p < 0:
                visit(i)
        self.t0 = np.array([x.get("translation", [0, 0, 0]) for x in N], float)
        self.r0 = np.array([x.get("rotation", [0, 0, 0, 1]) for x in N], float)
        self.s0 = np.array([x.get("scale", [1, 1, 1]) for x in N], float)
        self.anims = {a["name"]: a for a in self.j["animations"]}
        self.rest = self._world(self.t0[None], self.r0[None])
        tp = [k for k in self.anims if "TPose" in k][0]
        w = self.sample(tp); self.tpose = (w[0][0], w[1][0])

    def acc(self, i):
        a = self.j["accessors"][i]; v = self.j["bufferViews"][a["bufferView"]]
        c = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        dt = {5126: np.float32, 5122: np.int16, 5120: np.int8}[a["componentType"]]
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        x = np.frombuffer(self.bin, dt, a["count"] * c, o).reshape(-1, c).astype(float)
        return x / {5126: 1, 5122: 32767, 5120: 127}[a["componentType"]]

    def _world(self, t, r):
        n = len(t); W = np.zeros((n, len(self.names), 3, 3)); P = np.zeros((n, len(self.names), 3))
        for i in self.order:
            m = R.from_quat(r[:, i]).as_matrix(); p = self.parent[i]
            if p < 0:
                W[:, i], P[:, i] = m, t[:, i]
            else:
                W[:, i] = W[:, p] @ m; P[:, i] = P[:, p] + np.einsum("nij,nj->ni", W[:, p], t[:, i] * self.scale[p])
        return np.einsum("ij,njk,lk->nil", C, W.reshape(-1, 3, 3), C).reshape(W.shape), P @ C.T

    @property
    def scale(self):
        if not hasattr(self, "_sc"):
            s = np.ones((len(self.names), 1))
            for i in self.order:
                s[i] = self.s0[i, 0] * (s[self.parent[i]] if self.parent[i] >= 0 else 1)
            self._sc = s
        return self._sc

    def sample(self, name, fps=FPS):
        a = self.anims[name]; T = 0
        for s in a["samplers"]:
            T = max(T, self.j["accessors"][s["input"]]["max"][0])
        n = int(round(T * fps)) + 1; ts = np.arange(n) / fps
        t = np.repeat(self.t0[None], n, 0); r = np.repeat(self.r0[None], n, 0)
        for ch in a["channels"]:
            s = a["samplers"][ch["sampler"]]; k = self.acc(s["input"])[:, 0]; v = self.acc(s["output"]); i = ch["target"]["node"]
            q = np.clip(ts, k[0], k[-1])
            if ch["target"]["path"] == "rotation":
                r[:, i] = Slerp(k, R.from_quat(v))(q).as_quat() if len(k) > 1 else v[0]
            elif ch["target"]["path"] == "translation":
                t[:, i] = np.stack([np.interp(q, k, v[:, c]) for c in range(3)], 1) if len(k) > 1 else v[0]
        return self._world(t, r)


def frame(d, h):
    """Orthonormal frame: first axis d, second as near h as possible."""
    d = unit(d); h = np.asarray(h, float); h = unit(h - d * (h * d).sum(-1, keepdims=True))
    return np.stack([d, h, np.cross(d, h)], -1)


class Skeleton:
    """The shared rest skeleton in world space, with forward kinematics."""

    def __init__(self, work, name="hero_male"):
        b = Body(work, name); self.names, self.parents = b.names, b.parents
        self.rot, self.pos = b.rot, b.pos; self.n = len(self.names); self.i = self.names.index
        self.hip = self.pos[self.i("pelvis")][2]
        self.sole = b.parts["shoes"]["v"]

    def d(self, a, b):
        return unit(self.pos[self.i(b)] - self.pos[self.i(a)])

    def fk(self, W, pelvis):
        """World rotations (n,b,3,3) and pelvis position (n,3) -> joint positions."""
        P = np.zeros(W.shape[:2] + (3,)); P[:, self.i("pelvis")] = pelvis
        for i in range(self.n):
            p = self.parents[i]
            if p < 0 or self.names[i] == "pelvis":
                continue
            off = self.rot[p].T @ (self.pos[i] - self.pos[p]); P[:, i] = P[:, p] + W[:, p] @ off
        return P


class Clip:
    """World rotations per bone plus pelvis position, at FPS."""

    def __init__(self, sk, W, pelvis, loop=False, events=()):
        self.sk, self.W, self.p, self.loop, self.events = sk, W, pelvis, loop, list(events)

    def __len__(self):
        return len(self.W)

    def copy(self, **kw):
        c = Clip(self.sk, self.W.copy(), self.p.copy(), self.loop, self.events)
        for k, v in kw.items():
            setattr(c, k, v)
        return c

    def slice(self, a, b=None, speed=1.0):
        """Frames a..b (seconds) played at a different speed."""
        t0 = a * FPS; t1 = (len(self) - 1) if b is None else min(b * FPS, len(self) - 1)
        n = max(2, int(round((t1 - t0) / speed)) + 1); x = np.linspace(t0, t1, n)
        return self.at_frames(x)

    def at_frames(self, x):
        k = np.arange(len(self)); W = np.zeros((len(x),) + self.W.shape[1:])
        for b in range(self.W.shape[1]):
            W[:, b] = Slerp(k, R.from_matrix(self.W[:, b]))(x).as_matrix()
        p = np.stack([np.interp(x, k, self.p[:, c]) for c in range(3)], 1)
        return Clip(self.sk, W, p, self.loop, self.events)

    def pitch(self, deg, pivot):
        """Rotate everything about the lateral axis (positive leans forward)."""
        m = R.from_euler("x", deg, degrees=True).as_matrix(); c = self.copy()
        c.W = m @ c.W; c.p = (c.p - pivot) @ m.T + pivot; c.W[:, self.sk.i("Root")] = self.sk.rot[self.sk.i("Root")]  # only the body turns, not the ground it is measured from
        return c

    def locals(self):
        """Local rotations, with twist bones solved."""
        sk = self.sk; W = self.W; L = np.zeros_like(W)
        for i in range(sk.n):
            p = sk.parents[i]
            L[:, i] = W[:, i] if p < 0 else np.swapaxes(W[:, p], 1, 2) @ W[:, i]
        for s in "lr":
            for twist, src, about, gain in (("upperarm_twist_01", "upperarm", "upperarm", -0.85), ("lowerarm_twist_01", "hand", "lowerarm", 0.88)):
                ti, i = sk.i(f"{twist}_{s}"), sk.i(f"{src}_{s}")
                pr = sk.parents[i]; rest = sk.rot[pr].T @ sk.rot[i]
                D = L[:, i] @ rest.T if src == "hand" else rest.T @ L[:, i]  # hand: in the forearm's frame
                q = R.from_matrix(D).as_quat(); a = 2 * np.arctan2(q[:, 1], q[:, 3]); a = (a + np.pi) % (2 * np.pi) - np.pi
                L[:, ti] = R.from_rotvec(np.stack([0 * a, a * gain, 0 * a], 1)).as_matrix()
        return L


class Retarget:
    def __init__(self, sk, src):
        self.sk, self.src = sk, src
        self.M = {}
        si = lambda n: src.idx[n]; SW, SP = src.tpose
        sd = lambda a, b: unit(SP[si(b)] - SP[si(a)])
        common = [n for n in sk.names if n in src.idx and n.lower() != "root"]
        # Elbow hinge in the source, measured from how its arms actually bend.
        hinge = {}
        for s, sgn in (("l", 1), ("r", -1)):
            acc = {"upperarm": 0, "lowerarm": 0}
            for a in list(src.anims)[:40]:
                if any(k in a for k in ("Idle", "Jog", "Sword", "Pistol", "Spell")):
                    W, P = src.sample(a, 6); u = unit(P[:, si("lowerarm_" + s)] - P[:, si("upperarm_" + s)]); l = unit(P[:, si("hand_" + s)] - P[:, si("lowerarm_" + s)])
                    c = np.cross(u, l)
                    for b in acc:
                        loc = np.einsum("nji,nj->ni", W[:, si(f"{b}_{s}")], c); acc[b] = acc[b] + loc.sum(0)
            for b in acc:
                hinge[f"{b}_{s}"] = SW[si(f"{b}_{s}")] @ unit(acc[b])
        for n in common:
            base, s = n.split("_")[0], n[-1]
            Fs = Ft = np.eye(3)
            if base in ("upperarm", "lowerarm"):
                nxt = {"upperarm": "lowerarm_", "lowerarm": "hand_"}[base] + s
                Fs = frame(sd(n, nxt), hinge[n]); Ft = frame(sk.d(n, nxt), np.cross(sk.d("upperarm_" + s, "lowerarm_" + s), sk.d("lowerarm_" + s, "hand_" + s)))
            elif base == "hand":
                Fs = frame(sd(n, "middle_01_" + s), sd("pinky_01_" + s, "index_01_" + s)); Ft = frame(sk.d(n, "middle_01_" + s), sk.d("pinky_01_" + s, "index_01_" + s))
            elif base in FINGERS:
                k = int(n.split("_")[1]); a, b = (n, f"{base}_0{k + 1}_{s}") if k < 3 else (f"{base}_02_{s}", n)
                Fs = frame(sd(a, b), sd("pinky_01_" + s, "index_01_" + s)); Ft = frame(sk.d(a, b), sk.d("pinky_01_" + s, "index_01_" + s))
            elif base in ("thigh", "calf"):
                nxt = {"thigh": "calf_", "calf": "foot_"}[base] + s
                Fs = frame(sd(n, nxt), [1, 0, 0]); Ft = frame(sk.d(n, nxt), [1, 0, 0])
            elif base in ("foot", "ball"):
                f = lambda d: frame(d * [1, 1, 0], [0, 0, 1])
                Fs = f(sd("foot_" + s, "ball_" + s)); Ft = f(sk.d("foot_" + s, "ball_" + s))
            self.M[n] = SW[si(n)].T @ Fs @ Ft.T @ sk.rot[sk.i(n)]
        leg = lambda P, i: np.linalg.norm(P[i("calf_l")] - P[i("thigh_l")]) + np.linalg.norm(P[i("foot_l")] - P[i("calf_l")])
        self.k = leg(sk.pos, sk.i) / leg(SP, si)
        self.src_hip = SP[si("pelvis")]

    def __call__(self, name, loop=False, a=0.0, b=None, speed=1.0, in_place=True, ground=True):
        W, P = self.src.sample(name); sk = self.sk; n = len(W); si = self.src.idx
        out = np.repeat(sk.rot[None], n, 0)
        for k, m in self.M.items():
            out[:, sk.i(k)] = W[:, si[k]] @ m
        for tw, base in (("upperarm_twist_01", "upperarm"), ("lowerarm_twist_01", "lowerarm")):
            for s in "lr":
                out[:, sk.i(f"{tw}_{s}")] = out[:, sk.i(f"{base}_{s}")]
        p = P[:, si["pelvis"]].copy()
        if in_place and "root" in si:
            r = P[:, si["root"]] - P[0, si["root"]]; p[:, :2] -= r[:, :2]
        p = sk.pos[sk.i("pelvis")] + (p - self.src_hip) * self.k
        c = Clip(sk, out, p, loop)
        if a or b is not None or speed != 1.0:
            c = c.slice(a, b, speed)
        if ground:
            c.p[:, 2] -= ground_gap(c)
        return c


def sole_heights(c):
    """Lowest shoe point per frame and side."""
    sk = c.sk; P = sk.fk(c.W, c.p); out = []
    for s in "lr":
        f, b = sk.i("foot_" + s), sk.i("ball_" + s); v = sk.sole[(sk.sole[:, 0] > 0) == (s == "l")]
        toe = v[:, 1] < sk.pos[b][1]; low = v[:, 2] < 0.03
        hf = P[:, f, 2:3] + np.einsum("ni,vi->nv", (c.W[:, f] @ sk.rot[f].T)[:, 2], v[low & ~toe] - sk.pos[f])
        hb = P[:, b, 2:3] + np.einsum("ni,vi->nv", (c.W[:, b] @ sk.rot[b].T)[:, 2], v[low & toe] - sk.pos[b])
        out.append(np.minimum(hf.min(1), hb.min(1)))
    return np.stack(out, 1)


def ground_gap(c):
    return np.percentile(sole_heights(c).min(1), 8)


# -- hand posing ------------------------------------------------------------
X, Y, Z = np.eye(3)
rx = lambda a: R.from_euler("x", a, degrees=True).as_matrix()
ry = lambda a: R.from_euler("y", a, degrees=True).as_matrix()
rz = lambda a: R.from_euler("z", a, degrees=True).as_matrix()


class Poser:
    """Builds a pose from readable numbers.

    Angles are degrees about the character's own axes. Spine numbers are
    (pitch forward, twist left, lean left). Arms are given as directions in chest space
    (x out to that side, y forward, z up). Legs are placed by foot position.
    """

    def __init__(self, sk):
        self.sk = sk

    def __call__(self, pelvis=(0, 0, 0), hips=(0, 0, 0), spine=(0, 0, 0), neck=(0, 0, 0), head=(0, 0, 0), l_arm=None, r_arm=None,
                 l_hand=None, r_hand=None, l_curl=18, r_curl=18, l_thumb=10, r_thumb=10, l_foot=None, r_foot=None, l_leg=None, r_leg=None,
                 clav=(0, 0), space="chest"):
        sk = self.sk; W = sk.rot.copy(); D = {}
        e = lambda t: rz(t[1]) @ rx(t[0]) @ ry(-t[2])
        D["pelvis"] = e(hips); t = np.array(spine, float) / 3
        D["spine_01"] = D["pelvis"] @ e(t); D["spine_02"] = D["spine_01"] @ e(t); D["spine_03"] = D["spine_02"] @ e(t)
        D["neck_01"] = D["spine_03"] @ e(neck); D["head"] = D["neck_01"] @ e(head)
        chest = D["spine_03"]
        for k, v in D.items():
            W[sk.i(k)] = v @ W[sk.i(k)]
        p = sk.pos[sk.i("pelvis")] + np.array(pelvis, float)
        for s, sg, arm, hand, curl, th, cl in (("l", 1, l_arm, l_hand, l_curl, l_thumb, clav[0]), ("r", -1, r_arm, r_hand, r_curl, r_thumb, clav[1])):
            ref = chest if space == "chest" else np.eye(3)
            W[sk.i("clavicle_" + s)] = chest @ ry(-sg * cl) @ sk.rot[sk.i("clavicle_" + s)]
            to = lambda v: ref @ (unit(v) * [sg, -1, 1])
            up, lo = (to(arm[0]), to(arm[1])) if arm is not None else (chest @ sk.d("upperarm_" + s, "lowerarm_" + s), chest @ sk.d("lowerarm_" + s, "hand_" + s))
            hg = np.cross(up, lo)
            if np.linalg.norm(hg) < 0.12:
                hg = hg + (to(arm[2]) if arm is not None and len(arm) > 2 else chest @ np.cross(sk.d("upperarm_" + s, "lowerarm_" + s), sk.d("lowerarm_" + s, "hand_" + s))) * 0.3
            h0 = np.cross(sk.d("upperarm_" + s, "lowerarm_" + s), sk.d("lowerarm_" + s, "hand_" + s))
            for b, nx, d in (("upperarm_", "lowerarm_", up), ("lowerarm_", "hand_", lo)):
                M = frame(d, hg) @ frame(sk.d(b + s, nx + s), h0).T
                W[sk.i(b + s)] = M @ sk.rot[sk.i(b + s)]
            hi = sk.i("hand_" + s); fd = sk.d("hand_" + s, "middle_01_" + s); ac = sk.d("pinky_01_" + s, "index_01_" + s)
            if hand is not None:  # (finger direction, direction from little finger to index)
                M = frame(to(hand[0]), to(hand[1])) @ frame(fd, ac).T
            W[hi] = M @ sk.rot[hi]
            axis = unit(ac - fd * (ac @ fd)); palm = np.cross(axis, fd) * sg
            for f in FINGERS:
                acc = M
                for k in (1, 2, 3):
                    j = sk.i(f"{f}_0{k}_{s}"); a = th if f == "thumb" else curl * (0.8 if k == 1 else 1.1) - (10 if k == 1 else 14)
                    ax = axis * sg if f != "thumb" else unit(np.cross(sk.d(f"thumb_02_{s}", f"thumb_03_{s}"), palm)) * 1
                    acc = acc @ R.from_rotvec(np.radians(a) * ax * (-1 if f != "thumb" else 1)).as_matrix(); W[j] = acc @ sk.rot[j]
        for s, sg, foot, leg in (("l", 1, l_foot, l_leg), ("r", -1, r_foot, r_leg)):
            t, c, f, b = (sk.i(x + s) for x in ("thigh_", "calf_", "foot_", "ball_"))
            hip = p + D["pelvis"] @ (sk.pos[t] - sk.pos[sk.i("pelvis")])
            if foot is not None:  # (x out, y forward, z up of the ankle, toe yaw out, toe pitch down, knee out)
                x, y, z, yaw, tip, ko = (list(foot) + [0] * 6)[:6]
                goal = np.array([x * sg, -y, z + sk.pos[f][2]]); la, lb = np.linalg.norm(sk.pos[c] - sk.pos[t]), np.linalg.norm(sk.pos[f] - sk.pos[c])
                v = goal - hip; L = min(np.linalg.norm(v), (la + lb) * .999); v = unit(v)
                F = rz(sg * yaw); pole = unit(F @ (-Y) + X * sg * ko); pole = unit(pole - v * (pole @ v))
                ca = np.clip((la * la + L * L - lb * lb) / (2 * la * L), -1, 1); knee = hip + v * la * ca + pole * la * np.sqrt(1 - ca * ca)
                td, cd = unit(knee - hip), unit(hip + v * L - knee); hx = unit(np.cross(pole, v)); hx = hx if hx @ (F @ X) > 0 else -hx
                fr = F @ rx(tip)
            else:  # (thigh pitch back, thigh out, knee bend, toe point)
                a, o, k, q = leg; H = D["pelvis"]
                td = H @ ry(-sg * o) @ rx(a) @ np.array([0, 0, -1.0]); cd = H @ ry(-sg * o) @ rx(a + k) @ np.array([0, 0, -1.0]); hx = H @ ry(-sg * o) @ X
                fr = H @ ry(-sg * o) @ rx(a + k + q)
            W[t] = frame(td, hx) @ frame(sk.d("thigh_" + s, "calf_" + s), X).T @ sk.rot[t]
            W[c] = frame(cd, hx) @ frame(sk.d("calf_" + s, "foot_" + s), X).T @ sk.rot[c]
            fy = sk.d("foot_" + s, "ball_" + s) * [1, 1, 0]
            G = fr @ swing(fy, [0, -1, 0]); W[f] = G @ sk.rot[f]; W[b] = G @ sk.rot[b]
        for tw, bs in (("upperarm_twist_01", "upperarm"), ("lowerarm_twist_01", "lowerarm")):
            for s in "lr":
                W[sk.i(f"{tw}_{s}")] = W[sk.i(f"{bs}_{s}")]
        return W, p


def keyed(sk, keys, seconds, loop=False, ease=True):
    """Blend whole poses at key times. keys: (time, (W, pelvis))."""
    ts = np.array([k[0] for k in keys], float); n = int(round(seconds * FPS)) + 1; x = np.arange(n) / FPS
    from scipy.interpolate import PchipInterpolator, CubicSpline
    P = np.array([k[1][1] for k in keys]); Wk = np.array([k[1][0] for k in keys])
    warp = x.copy()
    if ease and len(ts) > 1:
        i = np.clip(np.searchsorted(ts, x, side="right") - 1, 0, len(ts) - 2); u = np.clip((x - ts[i]) / (ts[i + 1] - ts[i]), 0, 1)
        warp = ts[i] + (ts[i + 1] - ts[i]) * (u * u * (3 - 2 * u) * .75 + u * .25)
    warp = np.clip(warp, ts[0], ts[-1]); W = np.zeros((n, sk.n, 3, 3))
    for b in range(sk.n):
        W[:, b] = Slerp(ts, R.from_matrix(Wk[:, b]))(warp).as_matrix()
    p = np.stack([np.interp(warp, ts, P[:, c]) for c in range(3)], 1)
    return Clip(sk, W, p, loop)
