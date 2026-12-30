"""Dress the armed operative: sealed helmet, dive suit, armour plates, compact rifle.

    python build_operative.py <work_dir>
Writes operative_raw.glb and operative_build.pkl. Materials: op_suit, op_armor,
op_polymer (boots, gloves, pouches), op_metal, visor, op_glow.
"""
import sys, os, pickle
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import meshlib as ml
from rig import Body, unit, smooth, laplace
from forms import part, merge, Limb, _faces_in
from build_hero import Hero, _grid, _circ_smooth, INTERP

UV_METRES = 0.25  # hard parts are box mapped: one tile covers 25 cm


def facet(v, f, uv=None, angle=38.0):
    """Split vertices so edges sharper than `angle` stay crisp. Returns v, f, n, uv."""
    v, f = np.asarray(v, float), np.asarray(f)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); ar = np.linalg.norm(fn, axis=1)
    f, fn, ar = f[ar > 1e-12], fn[ar > 1e-12], ar[ar > 1e-12]; un = fn / ar[:, None]
    key = np.unique(np.round(v * 1e5).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1)[f]
    c = np.cos(np.radians(angle)); by = {}
    for t in range(len(f)):
        for k in range(3):
            by.setdefault(key[t, k], []).append(t)
    n = np.zeros((len(f), 3, 3))
    for t in range(len(f)):
        for k in range(3):
            o = np.array(by[key[t, k]]); o = o[un[o] @ un[t] > c]; n[t, k] = fn[o].sum(0)
    n = unit(n).reshape(-1, 3); vv = v[f].reshape(-1, 3)
    if uv is None:
        ax = np.abs(un).argmax(1).repeat(3); uv = np.where((ax == 0)[:, None], vv[:, [1, 2]], np.where((ax == 1)[:, None], vv[:, [0, 2]], vv[:, [0, 1]])) / UV_METRES
    else:
        uv = np.asarray(uv)[f].reshape(-1, 2)
    k = np.round(np.c_[vv * 1e5, n * 50, uv * 1e4]).astype(np.int64); _, i, inv = np.unique(k, axis=0, return_index=True, return_inverse=True)
    return vv[i], inv.reshape(-1, 3), n[i], uv[i]


class Hard:
    """Collects hard-surface pieces in a local frame."""

    def __init__(self, origin=(0, 0, 0), axes=np.eye(3)):
        self.o, self.a, self.items = np.asarray(origin, float), np.asarray(axes, float), []

    def add(self, v, f, material, wear=None, angle=38.0):
        w = self.o + np.asarray(v, float) @ self.a
        vv, ff, n, uv = facet(w, f, angle=angle)
        _, uvl = None, None
        g = np.zeros(len(vv))
        if wear is not None:
            from scipy.spatial import cKDTree
            g = np.asarray(wear, float)[cKDTree(w).query(vv)[1]]
        self.items.append((vv, ff, n, uv, g, material))

    def prism(self, poly, half, bevel, material, at=(0, 0, 0), plane=(0, 1), taper=1.0):
        """A convex outline in `plane` axes, extruded both ways along the third axis with chamfered rims."""
        p = np.asarray(poly, float); a, b = plane; c = 3 - a - b
        area = 0.5 * np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1])
        if area < 0:
            p = p[::-1]
        m = p.mean(0); e = unit(np.roll(p, -1, 0) - p); n = np.stack([e[:, 1], -e[:, 0]], 1)
        d = unit(n + np.roll(n, 1, 0)); k = 1 / np.maximum((d * n).sum(1), .5)
        ins = p - d * (bevel * k)[:, None]; N = len(p); rows = []
        for q, z in ((ins, -half), (p, -half + bevel), (p, half - bevel), (ins, half)):
            r = np.zeros((N, 3)); q = m + (q - m) * (taper if z > 0 else 1); r[:, a], r[:, b], r[:, c] = q[:, 0], q[:, 1], z; rows.append(r)
        v = np.concatenate(rows + [rows[0].mean(0)[None], rows[3].mean(0)[None]]) + np.asarray(at, float); f = []
        for r in range(3):
            for i in range(N):
                j = (i + 1) % N; f += [(r * N + i, r * N + j, (r + 1) * N + j), (r * N + i, (r + 1) * N + j, (r + 1) * N + i)]
        for i in range(N):
            j = (i + 1) % N; f += [(4 * N, j, i), (4 * N + 1, 3 * N + i, 3 * N + j)]
        f = np.array(f); fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        if (fn * (v[f].mean(1) - v.mean(0))).sum() * np.linalg.det(self.a) < 0:
            f = f[:, ::-1]
        wear = np.r_[np.full(4 * N, .8), 0, 0]
        self.add(v, f, material, wear)

    def box(self, lo, hi, bevel, material):
        lo, hi = np.asarray(lo, float), np.asarray(hi, float); c = (lo + hi) / 2; h = (hi - lo) / 2
        self.prism([(-h[0], -h[1]), (h[0], -h[1]), (h[0], h[1]), (-h[0], h[1])], h[2], min(bevel, h.min() * .9), material, at=c)

    def lathe(self, profile, material, at=(0, 0, 0), axis=0, sides=14, angle=38.0):
        """Spin (position, radius) pairs about an axis."""
        pr = np.asarray(profile, float); th = np.linspace(0, 2 * np.pi, sides, endpoint=False); b, c = [i for i in range(3) if i != axis]
        v = np.zeros((len(pr) * sides, 3)); v[:, axis] = np.repeat(pr[:, 0], sides); v[:, b] = (pr[:, 1:2] * np.cos(th)).ravel(); v[:, c] = (pr[:, 1:2] * np.sin(th)).ravel()
        f = []
        for r in range(len(pr) - 1):
            for i in range(sides):
                j = (i + 1) % sides; f += [(r * sides + i, r * sides + j, (r + 1) * sides + j), (r * sides + i, (r + 1) * sides + j, (r + 1) * sides + i)]
        f = np.array(f); fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); out = v[f].mean(1) * (np.arange(3) != axis)
        if (fn * out).sum() * np.linalg.det(self.a) < 0:
            f = f[:, ::-1]
        self.add(v + np.asarray(at, float), f, material, np.repeat(np.r_[.3, np.full(len(pr) - 2, .6), .3], sides), angle=angle)

    def parts(self, weights):
        out = []
        for v, f, n, uv, g, m in self.items:
            col = np.ones((len(v), 4)); col[:, 1] = g
            out.append(part(v, f, uv, m, w=np.repeat(weights[None], len(v), 0), n=n, color=col))
        return out


# Where the rifle sits in the hands: the grip under the right palm, the fore-end over the left.
FORE_END = (0.245, 0.050)


def rifle():
    """Compact rifle. Local axes: x towards the muzzle, y to its left, z up; origin in the grip."""
    H = Hard(); P = lambda poly, w, m, b=.003, y=0.0: H.prism(poly, w / 2, b, m, plane=(0, 2), at=(0, y, 0))
    P([(-.095, .048), (-.095, .092), (-.080, .104), (.165, .104), (.185, .092), (.185, .050), (.13, .040), (-.02, .040)], .044, "op_metal", .004)
    P([(-.030, .044), (.020, .044), (.006, -.080), (-.046, -.074)], .030, "op_polymer", .006)
    P([(.058, .046), (.122, .046), (.136, -.060), (.076, -.070)], .025, "op_polymer", .003)
    P([(.076, -.066), (.136, -.056), (.152, -.118), (.092, -.134)], .0235, "op_polymer", .003)
    P([(.018, .006), (.070, .004), (.070, -.001), (.018, .001)], .014, "op_metal", .002)
    P([(-.255, .060), (-.255, .094), (-.092, .094), (-.092, .060)], .028, "op_metal", .005)
    P([(-.275, .102), (-.215, .102), (-.205, .062), (-.245, -.010), (-.278, -.016)], .034, "op_polymer", .006)
    P([(-.291, .100), (-.276, .102), (-.279, -.018), (-.292, -.014)], .037, "op_polymer", .004)
    P([(.183, .050), (.183, .098), (.355, .096), (.372, .086), (.372, .062), (.350, .048)], .046, "op_polymer", .008)
    P([(-.070, .102), (-.070, .110), (.350, .110), (.350, .102)], .018, "op_metal", .002)
    for i in range(12):
        x = -.060 + i * .034; P([(x, .108), (x, .1145), (x + .018, .1145), (x + .018, .108)], .021, "op_metal", .0012)
    for y in (.0235, -.0235):  # vents and an amber charge strip
        for i in range(4):
            x = .205 + i * .036; P([(x, .066), (x + .008, .084), (x + .024, .084), (x + .016, .066)], .003, "op_metal", .001, y)
        P([(-.055, .070), (-.050, .076), (.095, .076), (.100, .070)], .0025, "op_glow", .0008, y * .96)
    H.lathe([(.36, .0), (.36, .0105), (.425, .0105), (.425, .0)], "op_metal", at=(0, 0, .074), sides=12)
    H.lathe([(.405, .0), (.405, .0145), (.409, .0172), (.500, .0172), (.505, .0145), (.505, .008), (.494, .008), (.494, .0)], "op_metal", at=(0, 0, .074), sides=16)
    # optic
    P([(-.012, .112), (-.012, .146), (.000, .156), (.078, .156), (.092, .146), (.092, .112)], .036, "op_polymer", .005)
    H.lathe([(.0905, .0), (.0945, .0125), (.098, .0145), (.098, .0115), (.094, .0100), (.0935, .0)], "op_metal", at=(0, 0, .136), sides=14)
    H.lathe([(.0938, .0), (.0955, .0095), (.0952, .0098)], "op_glow", at=(0, 0, .136), sides=14)
    H.lathe([(-.0165, .0), (-.0165, .0105), (-.011, .0125)], "visor", at=(0, 0, .136), sides=12)
    # aiming lamp under the fore-end
    H.lathe([(.265, .0), (.265, .0085), (.270, .0105), (.345, .0105), (.350, .0085), (.346, .0070), (.346, .0)], "op_metal", at=(0, .026, .044), sides=12)
    H.lathe([(.3462, .0), (.3475, .0066)], "op_glow", at=(0, .026, .044), sides=12)
    return H


class Operative(Hero):
    def __init__(self, work):
        self.name, self.b, self.female = "operative", Body(work, "operative"), False
        self.parts, self.lines, self.hems = [], [], []
        b = self.b; mid = (np.abs(b.v[:, 0]) < 1e-4) & (b.w[:, b.i("pelvis")] > 0.3)
        self.crotch, self.neck, self.k = b.v[mid, 2].min(), b.p("neck_01")[2], 1.0
        self.suit(); self.boots(); self.helmet(); self.torso_armor(); self.arm_armor(); self.leg_armor(); self.weapon(work)
        for p in self.parts:
            if p.get("color") is None:  # green is edge wear
                p["color"] = np.tile([1.0, 0, 1, 1], (len(p["v"]), 1))
            p["material"] = {"leather": "op_polymer", "silver": "op_polymer", "sole": "op_polymer"}.get(p["material"], p["material"])

    def bone(self, name):
        w = np.zeros(len(self.b.names)); w[self.b.i(name)] = 1
        return w

    def field(self, v):
        return np.ones(len(v))

    def suit(self):
        """Thick neoprene over the whole body, anatomy softened."""
        b = self.b; v = b.v.copy(); hands = b.weight("hand", "thumb", "index", "middle", "ring", "pinky"); trunk = b.weight("spine", "pelvis", "clavicle", "neck")
        v = laplace(v, b.f, np.clip(trunk, 0, 1) * (1 - hands), 14, .5); v = laplace(v, b.f, 1 - hands, 3, .4)
        t, u = ml.quads_to_tris(b.f, b.uv); n = ml.normals(v, t)
        v = v + n * (0.0045 * (1 - hands) + 0.0022 * hands)[:, None]
        ez = b.parts["eyes"]["v"].mean(0)[2]
        drop = (b.weight("head") > .5) & (v[:, 2] > ez - .125) | (v[:, 2] < .085)
        keep = ~drop[t].all(1); t, u = t[keep], u[keep]
        self.cloth = ml.Surface(v, t, b.w, n)
        arm = b.weight("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky") > .5
        core = t[~arm[t].any(1) & (v[t][:, :, 2] > self.crotch - .06).all(1)]; self.core = ml.Surface(v, core, b.w, n)
        gl = (hands[t] > .5).all(1)
        for m, sel in (("op_suit", ~gl), ("op_polymer", gl)):
            t2, (p, n2, w2), _ = ml.compact(t[sel], v, n, b.w); t3, u3, (p, n2, w2), _ = ml.split_uv(t2, u[sel], p, n2, w2)
            col = np.ones((len(p), 4)); col[:, 1] = 0; self.parts.append(part(p, t3, u3 * 4 if m == "op_polymer" else u3, m, w=w2, n=n2, color=col))

    def boot_shaft(self, s):
        """A plain laced shaft with a strap, instead of the heroes' winged cuff."""
        b = self.b; lat = 1.0 if s == "l" else -1.0; knee, ank = b.p("calf_" + s), b.p("foot_" + s); L = Limb(self._leg_surface(lat), [knee, ank], [0, -1, 0], [lat, 0, 0])
        zt = lambda z: (knee[2] - z) / (knee[2] - ank[2]); st = self.shoesurf.t; st = st[(self.shoesurf.v[st][:, :, 0] * lat > 0).all(1)]
        S = Limb(ml.Surface(self.shoesurf.v, st), [knee, ank * [1, 1, 0]], [0, -1, 0], [lat, 0, 0]); th = np.linspace(-180, 180, 28, endpoint=False); rows = []
        low = INTERP(th, (-180, .050), (-70, .064), (0, .084), (70, .064), (180, .050))
        for i in range(10):
            k = i / 9; z = .235 * (1 - k) + low * k; tz = (knee[2] - z) / knee[2]; c, d = S.ray(th, tz); p = S.at(th, tz); r1 = np.nan_to_num(np.linalg.norm(p - c, axis=1), nan=0) + .002
            cz = np.maximum(z, .10); r0 = np.linalg.norm(L.at(th, zt(cz)) - L.ray(th, zt(cz))[0], axis=1) + .008 + .004 * (1 - k) ** 4
            rows.append(c + d * _circ_smooth(np.maximum(r0, r1), 2)[:, None])
        rows = np.array(rows); rows[1:-1] = (rows[:-2] + 2 * rows[1:-1] + rows[2:]) / 4
        self.shell(rows, "op_polymer", .004, lambda v: self._ankle_weights(v, s))

    # -- plates ---------------------------------------------------------------
    def patch(self, L, rows, lift, weights, material="op_armor", nu=10, nv=8, edge=.0065, blur=6, ridge=0.0, ridge_at=.5):
        """A bevelled plate over a limb. rows: (t, deg from, deg to) from top to bottom."""
        k = np.array(rows, float); from scipy.interpolate import PchipInterpolator as I
        s = np.linspace(0, 1, len(k)); f = lambda x: np.stack([I(s, k[:, c])(x) if len(k) > 2 else np.interp(x, s, k[:, c]) for c in range(3)], -1)
        W = np.linalg.norm(L.at(np.array([k[:, 1].min()]), k[len(k) // 2, 0]) - L.at(np.array([k[:, 2].max()]), k[len(k) // 2, 0])) + 1e-3
        H = abs(k[-1, 0] - k[0, 0]) * np.linalg.norm(L.axis[1] - L.axis[0]) + 1e-3
        eu, ev = min(edge / W, .2), min(edge / H, .2)
        ug = np.r_[0, eu, np.linspace(eu, 1 - eu, nu)[1:-1], 1 - eu, 1]; vg = np.r_[0, ev, np.linspace(ev, 1 - ev, nv)[1:-1], 1 - ev, 1]
        G = np.zeros((len(vg), len(ug), 3))
        for i, x in enumerate(vg):
            t, a, b = f(x); G[i] = L.at(a + (b - a) * ug, np.full(len(ug), t))
        bad = ~np.isfinite(G).all(-1)
        if bad.any():
            from scipy.ndimage import distance_transform_edt
            ii = distance_transform_edt(bad, return_distances=False, return_indices=True); G = G[ii[0], ii[1]]
        base = G.copy()
        for _ in range(blur):  # plates are stiff: they bridge the small bumps below
            G[1:-1, 1:-1] = (G[1:-1, 1:-1] * 2 + G[:-2, 1:-1] + G[2:, 1:-1] + G[1:-1, :-2] + G[1:-1, 2:]) / 6
        nr, nc = G.shape[:2]; i, j = np.meshgrid(np.arange(nr - 1), np.arange(nc - 1), indexing="ij"); a = (i * nc + j).ravel()
        F = np.concatenate([np.stack([a, a + nc, a + nc + 1], 1), np.stack([a, a + nc + 1, a + 1], 1)])
        n = ml.normals(G.reshape(-1, 3), F).reshape(G.shape); c, _ = L.centre(np.full(1, k[len(k) // 2, 0]))
        if (n * (G - c)).sum() < 0:
            F, n = F[:, ::-1], -n
        hu, hv = np.ones(nc), np.ones(nr); hu[[0, -1]] = 0; hv[[0, -1]] = 0; h = np.minimum(hu[None], hv[:, None])
        h = lift * (h * 1.0 + (1 - h) * .25) + ridge * np.exp(-((ug - ridge_at) / .10) ** 2)[None] * h
        v = G + n * h[..., None]; border = np.r_[np.arange(nc), np.arange(1, nr) * nc + nc - 1, (nr - 1) * nc + np.arange(nc - 2, -1, -1), np.arange(nr - 2, 0, -1) * nc]
        V = v.reshape(-1, 3); sk = base.reshape(-1, 3)[border] - n.reshape(-1, 3)[border] * .004; m = len(border); o = len(V); q = np.arange(m); r = (q + 1) % m
        S = np.concatenate([np.stack([border[q], o + q, o + r], 1), np.stack([border[q], o + r, border[r]], 1)])
        VV = np.concatenate([V, sk]); fn = np.cross(VV[S[:, 1]] - VV[S[:, 0]], VV[S[:, 2]] - VV[S[:, 0]])
        if (fn * (VV[S].mean(1) - V.mean(0))).sum() < 0:
            S = S[:, ::-1]
        wear = np.zeros(len(VV)); e = np.zeros((nr, nc)); e[:, [1, -2]] = 1; e[[1, -2]] = 1; wear[:len(V)] = e.ravel()
        hd = Hard(); hd.add(VV, np.concatenate([F, S]), material, wear, angle=32); self.parts += hd.parts(weights)

    def torso_armor(self):
        T = Limb(self.core, [[0, 0, self.crotch], [0, 0, self.neck]], [0, -1, 0], [1, 0, 0]); s3, s2, s1, pv = (self.bone(x) for x in ("spine_03", "spine_02", "spine_01", "pelvis"))
        self.torso = T
        for q in (1, -1):  # paired chest plates with a channel between them
            self.patch(T, [(.90, 5 * q, 24 * q), (.86, 3.5 * q, 44 * q), (.74, 3 * q, 58 * q), (.64, 4 * q, 54 * q), (.60, 10 * q, 40 * q)], .020, s3, nu=9, nv=8)
            self.patch(T, [(.88, 176 * q, 146 * q), (.74, 176 * q, 122 * q), (.60, 176 * q, 126 * q), (.54, 172 * q, 146 * q)], .016, s3, nu=7, nv=7)
            self.patch(T, [(.55, 62 * q, 108 * q), (.44, 60 * q, 112 * q), (.36, 66 * q, 104 * q)], .011, s2, nu=6, nv=4)
        self.patch(T, [(.575, -30, 30), (.50, -46, 46), (.475, -44, 44)], .014, s2, nu=10, nv=4)
        self.patch(T, [(.465, -44, 44), (.40, -42, 42), (.375, -38, 38)], .013, s2, nu=10, nv=4)
        self.patch(T, [(.365, -38, 38), (.30, -34, 34), (.275, -24, 24)], .012, s1, nu=10, nv=4)
        # belt, buckle, pouches
        th = np.linspace(-180, 180, 40, endpoint=False); rows = []
        for z, o in ((.262, .009), (.258, .013), (.212, .013), (.208, .009)):
            p = T.at(th, z); c, d = T.ray(th, z); r = _circ_smooth(np.nan_to_num(np.linalg.norm(p - c, axis=1), nan=.15), 4); rows.append(c + d * (r + o)[:, None])
        self.shell(np.array(rows), "op_polymer", .004, lambda v: np.repeat(pv[None], len(v), 0))
        def frame_at(deg, t, lift):
            p = T.at(np.array([deg]), t)[0]; _, d = T.ray(np.array([deg]), t); out = unit(d[0] * [1, 1, 0]); side = np.cross([0, 0, 1.0], out)
            return p + out * lift, np.stack([side, np.array([0, 0, 1.0]), out])  # local x sideways, y up, z out
        def pouch(deg, t, w, h, d, m="op_polymer", flap=True, wt=pv):
            o, A = frame_at(deg, t, .010); H = Hard(o, A); H.prism([(-w, -h), (w, -h), (w, h), (-w, h)], d / 2, .005, m, at=(0, 0, d / 2))
            if flap:
                H.prism([(-w - .002, h * .15), (w + .002, h * .15), (w + .002, h + .003), (-w - .002, h + .003)], .004, .002, m, at=(0, 0, d)); H.prism([(-.007, h * .05), (.007, h * .05), (.007, h * .4), (-.007, h * .4)], .002, .001, "op_metal", at=(0, 0, d + .005))
            self.parts += H.parts(wt)
        pouch(0, .235, .026, .020, .010, "op_metal", False)
        for deg in (42, 66, -42, 108, -108, 152, -152):
            pouch(deg, .205, .029, .040, .034)
        for q in (1, -1):  # magazines on the vest
            pouch(22 * q, .50, .020, .044, .022, wt=s2)
        # chest lamp and shoulder accents
        o, A = frame_at(0, .70, .012); H = Hard(o, A); H.prism([(0, -.040), (.011, -.026), (.011, .026), (0, .040), (-.011, .026), (-.011, -.026)], .010, .003, "op_metal", at=(0, 0, .004)); H.prism([(0, -.028), (.005, -.020), (.005, .020), (0, .028), (-.005, .020), (-.005, -.020)], .002, .001, "op_glow", at=(0, 0, .0145)); self.parts += H.parts(s3)
        # closed-circuit rebreather
        o, A = frame_at(180, .70, .012); H = Hard(o, A)
        H.prism([(-.105, -.150), (.105, -.150), (.125, -.110), (.118, .110), (.085, .150), (-.085, .150), (-.118, .110), (-.125, -.110)], .040, .014, "op_armor", at=(0, 0, .034), taper=.90)
        H.prism([(-.050, -.105), (.050, -.105), (.058, .085), (-.058, .085)], .008, .005, "op_polymer", at=(0, 0, .080)); H.prism([(-.032, .098), (.032, .098), (.028, .108), (-.028, .108)], .003, .001, "op_glow", at=(0, 0, .0745))
        for q in (1, -1):
            H.lathe([(-.150, 0), (-.150, .016), (-.138, .027), (.098, .027), (.112, .018), (.126, .012), (.126, 0)], "op_metal", at=(.098 * q, 0, .046), axis=1, sides=14)
            H.lathe([(-.045, .0285), (-.045, .0295), (-.030, .0295), (-.030, .0285)], "op_glow", at=(.098 * q, 0, .046), axis=1, sides=14)
        self.parts += H.parts(s3)
        # ribbed gaiter closing the gap under the helmet
        rows = []; a = np.radians(np.linspace(-180, 180, 28, endpoint=False)); cy = self.b.p("neck_01")[1]
        for i in range(17):
            z = self.neck - .035 + i * .0085; r = .072 + (.0022 if i % 2 else -.0012) + .012 * smooth(.6, 1, i / 16)
            rows.append(np.stack([np.sin(a) * r * .95, cy - .004 - .020 * i / 16 - np.cos(a) * r * 1.05, np.full(28, z)], 1))
        g = _grid(np.array(rows)[::-1], True); nk = smooth(self.neck - .02, self.neck + .09, g["v"][:, 2])[:, None]
        self.parts.append(part(g["v"], g["f"], g["uv"] * 4, "op_polymer", w=s3 * (1 - nk) * .6 + self.bone("neck_01") * (.6 * (1 - nk) + .4 * nk + .0) + self.bone("head") * nk * .6 + s3 * 0))
        # neck ring that the helmet locks into
        zc = self.neck + .010; rows = []
        for z, r, y in ((-.030, .098, .0), (-.022, .102, .0), (.018, .090, -.002), (.026, .084, -.004)):
            a = np.radians(np.linspace(-180, 180, 32, endpoint=False)); cy = self.b.p("neck_01")[1] - .006 + y
            rows.append(np.stack([np.sin(a) * r * .94, cy - np.cos(a) * r * 1.02, np.full(32, zc + z) - .014 * np.cos(a)], 1))
        self.shell(np.array(rows)[::-1], "op_armor", .006, lambda v: np.repeat((s3 * .5 + self.bone("neck_01") * .5)[None], len(v), 0))

    def arm_armor(self):
        b = self.b; ft, _ = ml.quads_to_tris(b.f, b.uv); arm = b.weight("lowerarm", "upperarm", "hand", "clavicle")
        for s, lat in (("l", 1.0), ("r", -1.0)):
            c = self.cloth; sel = (arm[c.t] > .5).all(1) & (c.v[c.t][:, :, 0] * lat > .1).all(1); surf = ml.Surface(c.v, c.t[sel], b.w)
            sh, el, wr = b.p("upperarm_" + s), b.p("lowerarm_" + s), b.p("hand_" + s); ax = unit(el - sh); out = np.array([lat * .75, 0, .66]); front = np.array([0, -1.0, 0])
            U = Limb(surf, [sh, el], out, front); up = self.bone(f"upperarm_{s}"); tw = self.bone(f"upperarm_twist_01_{s}")
            self.patch(U, [(-.06, -34, 34), (.06, -62, 62), (.24, -70, 70), (.36, -58, 58), (.42, -26, 26)], .020, up * .35 + tw * .65, nu=10, nv=8, ridge=.004)
            self.patch(U, [(.46, -46, 46), (.62, -52, 52), (.70, -30, 30)], .010, up, nu=7, nv=5)
            F = Limb(surf, [el, wr], out, front); lo = self.bone(f"lowerarm_{s}") * .45 + self.bone(f"lowerarm_twist_01_{s}") * .55
            self.patch(F, [(.16, -50, 50), (.30, -96, 96), (.75, -100, 100), (.95, -84, 84)], .013, lo, nu=13, nv=8, ridge=.004)
            self.patch(F, [(.38, -14, 14), (.80, -9, 9)], .0215, lo, "op_glow", nu=3, nv=5, edge=.003)
            back = unit(unit(sh - el) + unit(wr - el)) * -1; A = np.stack([np.cross(ax, back), ax, back])
            hit, _ = surf.raycast(el[None], back[None], True); o = el + back * (float(hit[0]) + .006); H = Hard(o, A)  # seated on the sleeve, moving with it
            ti, ba, _ = surf.closest(o[None]); tip = surf.sample(ti, ba, surf.w)[0]
            H.lathe([(-.016, .036), (-.002, .032), (.008, .020), (.012, .0)], "op_armor", axis=2, sides=14, angle=50); self.parts += H.parts(tip)
            # knuckle guard
            hd, mid, ix, pk = b.p("hand_" + s), b.p("middle_01_" + s), b.p("index_01_" + s), b.p("pinky_01_" + s); d = unit(mid - hd); n = unit(np.cross(ix - hd, pk - hd)); n = n if n @ (out + [0, 0, .5]) > 0 else -n; H = Hard(hd + n * .018, np.stack([d, unit(pk - ix - d * (d @ (pk - ix))), n]))
            H.prism([(.022, -.026), (.070, -.036), (.090, -.030), (.086, .030), (.060, .034), (.022, .024)], .005, .003, "op_armor", at=(0, 0, .004)); self.parts += H.parts(self.bone("hand_" + s))

    def leg_armor(self):
        b = self.b
        for s, lat in (("l", 1.0), ("r", -1.0)):
            surf = self._leg_surface(lat); L = Limb(surf, [b.p("thigh_" + s), b.p("calf_" + s), b.p("foot_" + s)], [0, -1, 0], [lat, 0, 0]); th, ca = self.bone("thigh_" + s), self.bone("calf_" + s)
            self.patch(L, [(.28, 14, 86), (.36, -14, 104), (.62, -30, 92), (.76, -26, 60), (.80, -12, 30)], .015, th, nu=10, nv=8)
            self.patch(L, [(.885, -34, 34), (.94, -58, 58), (1.05, -58, 58), (1.10, -34, 34)], .021, th * .45 + ca * .55, nu=8, nv=6, blur=10, ridge=.004)
            self.patch(L, [(1.15, -36, 36), (1.22, -74, 74), (1.45, -66, 66), (1.66, -48, 48)], .014, ca, nu=10, nv=8, ridge=.007)
            self.patch(L, [(1.24, -5, 5), (1.44, -3, 3)], .0235, ca, "op_glow", nu=3, nv=4, edge=.002)
            for t, w in ((.44, th), (.68, th)):  # straps
                a = np.linspace(-180, 180, 26, endpoint=False); rows = []
                for dt, o in ((-.022, .003), (-.018, .006), (.018, .006), (.022, .003)):
                    p = L.at(a, t + dt); c, d = L.ray(a, t + dt); r = _circ_smooth(np.nan_to_num(np.linalg.norm(p - c, axis=1), nan=.07), 3); rows.append(c + d * (r + o)[:, None])
                self.shell(np.array(rows), "op_polymer", .003, lambda v, w=w: np.repeat(w[None], len(v), 0))
        # sidearm on the right thigh
        L = Limb(self._leg_surface(-1.0), [b.p("thigh_r"), b.p("calf_r"), b.p("foot_r")], [0, -1, 0], [-1.0, 0, 0]); p = L.at(np.array([112.]), .50)[0]; H = Hard(p + [-.006, 0, 0], np.array([[0, -1.0, 0], [0, 0, 1.0], [-1.0, 0, 0]]))
        H.prism([(-.040, .070), (.045, .070), (.040, -.090), (-.018, -.105)], .017, .006, "op_polymer", at=(0, 0, .016)); H.prism([(-.075, .065), (-.030, .080), (-.022, .118), (-.066, .128)], .013, .004, "op_polymer", at=(0, 0, .016)); H.prism([(-.040, .088), (.050, .080), (.050, .066), (-.040, .066)], .013, .003, "op_metal", at=(0, 0, .016)); self.parts += H.parts(self.bone("thigh_r"))

    # -- helmet ---------------------------------------------------------------
    def helmet(self):
        """One sealed shell: crown, brow, wide amber visor, breather mask."""
        b = self.b; from hair import centre
        c, ez = centre(b, False); hd = self.bone("head"); c = np.array([0, c[1] + .002, ez + .012]); nt = 64; az = np.linspace(-180, 180, nt, endpoint=False); aa = np.abs(az)
        vb = INTERP(aa, (0, -17), (14, -19), (34, -13), (62, -5), (80, 3), (180, 3)); vt = INTERP(aa, (0, 13), (30, 14), (60, 12), (80, 5), (180, 5)); lo = INTERP(aa, (0, -50), (25, -50), (55, -47), (95, -44), (140, -44), (180, -42))
        on = smooth(82, 70, aa)
        def radius(a, e):
            d = np.stack([np.sin(np.radians(a)) * np.cos(np.radians(e)), -np.cos(np.radians(a)) * np.cos(np.radians(e)), np.sin(np.radians(e))], -1)
            ay = np.where(d[:, 1] < 0, .127, .125); az_ = np.where(d[:, 2] > 0, .142, .172)
            r = (np.abs(d[:, 0] / .101) ** 2.5 + np.abs(d[:, 1] / ay) ** 2.5 + np.abs(d[:, 2] / az_) ** 2.5) ** (-1 / 2.5); return r, d
        rows, tag = [], []
        def ring(e, off, m):
            r, d = radius(az, e); q = c + d * (r + off)[:, None]
            x = np.abs(q[:, 0]); up = smooth(20, 34, e)
            q += d * (.0065 * smooth(.020, .013, x) * up)[:, None]                                   # crest
            low = smooth(-18, -28, e) * smooth(-10, -16, e)
            q += d * (.018 * smooth(30, 16, aa) * smooth(-19, -27, e) * smooth(-50, -40, e))[:, None]  # breather
            q += d * (.0060 * smooth(34, 42, aa) * smooth(92, 80, aa) * smooth(-10, -18, e) * smooth(-48, -42, e))[:, None]  # cheek guards
            q += d * (.0050 * smooth(96, 104, aa) * smooth(-2, 6, e) * smooth(44, 34, e))[:, None]    # rear band
            rows.append(q); tag.append(m)
        o = np.ones(nt)
        ring(lo + 3, -.012 * o, "op_polymer"); ring(lo, -.004 * o, "op_armor"); ring(lo + 1, .0 * o, "op_armor")
        for k in np.linspace(0, 1, 11)[1:-1]:
            ring(lo + 1 + (vb - 2.0 - lo - 1) * k, 0 * o, "op_armor")
        ring(vb - 2.0 * on, .0035 * on, "op_armor"); ring(vb - .6 * on, .0035 * on, "op_armor"); ring(vb, -.0045 * on, "visor")
        for k in (.18, .4, .6, .82):
            ring(vb + (vt - vb) * k, (-.0045 + .004 * np.sin(np.pi * k)) * on, "visor")
        ring(vt, -.0045 * on, "op_armor"); ring(vt + .6 * on, .0070 * on, "op_armor"); ring(vt + 5 * on, .0060 * on, "op_armor"); ring(vt + 7 * on + .5, .0 * on, "op_armor")
        for k in np.linspace(0, 1, 11)[1:]:
            ring((vt + 7 * on + .5) * (1 - k) + 88 * k, 0 * o, "op_armor")
        V = np.array(rows); nr = len(V); v = np.concatenate([V.reshape(-1, 3), V[-1].mean(0)[None]]); mats = {}
        for i in range(nr - 1):
            m = tag[i]
            for j in range(nt):
                k = (j + 1) % nt; mm = m if m != "visor" or min(aa[j], aa[k]) < 80 else "op_armor"
                mats.setdefault(mm, []).extend([(i * nt + j, i * nt + k, (i + 1) * nt + k), (i * nt + j, (i + 1) * nt + k, (i + 1) * nt + j)])
        for j in range(nt):
            mats["op_armor"].append(((nr - 1) * nt + j, (nr - 1) * nt + (j + 1) % nt, len(v) - 1))
        wear = np.zeros(len(v)); 
        for i, m in enumerate(tag):
            if i and (tag[i - 1] != m or i in (1, 2)): wear[i * nt:(i + 1) * nt] = .9 * np.maximum(on, .3)
        H = Hard()
        for m, f in mats.items():
            f = np.array(f); fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
            if (fn * (v[f].mean(1) - c)).sum() < 0:
                f = f[:, ::-1]
            H.add(v, f, m, wear, angle=30 if m != "visor" else 60)
        self.parts += H.parts(hd)
        at = lambda a, e, off: c + radius(np.array([a]), np.array([e]))[1][0] * (radius(np.array([a]), np.array([e]))[0][0] + off)
        for q in (1, -1):
            # filter canisters
            o1 = at(33 * q, -39, .010); z = unit(np.array([.62 * q, -.74, -.30])); x = unit(np.cross([0, 0, 1.0], z)); H = Hard(o1, np.stack([x, np.cross(z, x), z]))
            H.lathe([(-.022, .026), (.010, .026), (.013, .0285), (.030, .0285), (.034, .025), (.034, .020), (.031, .018), (.031, 0)], "op_polymer", axis=2, sides=18); H.lathe([(.0315, .0165), (.0335, .0150), (.0335, .0120), (.0315, .0105)], "op_glow", axis=2, sides=18); self.parts += H.parts(hd)
            # ear modules
            o2 = at(97 * q, -8, -.004); H = Hard(o2, np.stack([[0, 1.0, 0], [0, 0, 1.0], [q, 0, 0]]))
            H.prism([(-.030, -.030), (.022, -.036), (.036, -.006), (.028, .034), (-.022, .038), (-.036, .008)], .011, .004, "op_polymer", at=(0, 0, .006)); H.lathe([(.016, .018), (.019, .016), (.019, .0)], "op_metal", axis=2, sides=16); H.prism([(-.024, .020), (.018, .017), (.018, .021), (-.024, .024)], .0015, .0006, "op_glow", at=(0, 0, .0175)); self.parts += H.parts(hd)
            # brow lamps
            o3 = at(40 * q, 24, .001); z = unit(o3 - c); x = unit(np.cross([0, 0, 1.0], z)); H = Hard(o3, np.stack([x, np.cross(z, x), z])); H.prism([(-.020, -.006), (.020, -.006), (.016, .007), (-.016, .007)], .005, .002, "op_metal", at=(0, 0, .002)); H.prism([(-.014, -.0025), (.014, -.0025), (.011, .0035), (-.011, .0035)], .0015, .0006, "op_glow", at=(0, 0, .0075)); self.parts += H.parts(hd)

    # -- rifle ----------------------------------------------------------------
    def weapon(self, work):
        from motion import Skeleton
        from build_anims import rifle_in_hand
        o, A = rifle_in_hand(Skeleton(work, "operative")); H = rifle()
        base = len(self.parts); H2 = Hard(o, A)
        for v, f, n, uv, g, m in H.items:
            col = np.ones((len(v), 4)); col[:, 1] = g; f = f if np.linalg.det(A) > 0 else f[:, ::-1]
            self.parts.append(part(o + v @ A, f, uv, m, w=np.repeat(self.bone("hand_r")[None], len(v), 0), n=n @ A, color=col))
        self.muzzle = o + np.array([.512, 0, .074]) @ A; self.barrel = A[0]


if __name__ == "__main__":
    from glb import Glb, to_godot, AXES
    work = sys.argv[1]; h = Operative(work); b = h.b; S = merge(h.parts)
    for s in S:
        print("%-12s %6d tris" % (s["material"], len(s["f"])))
    print("total", sum(len(s["f"]) for s in S))
    g = Glb(); g.skeleton(b.names, b.parents, np.array([AXES @ r for r in b.rot]), to_godot(b.pos)); g.mesh("Body", S); g.save(f"{work}/operative_raw.glb")
    R = b.rot[b.i("hand_r")]; loc = R.T @ (h.muzzle - b.p("hand_r")); print("muzzle in hand_r", loc.round(4).tolist(), "forward", (R.T @ h.barrel).round(4).tolist())
    pickle.dump(dict(names=b.names, parents=b.parents, rot=b.rot, pos=b.pos, lines=[], head_box=None, surfaces=S, muzzle=loc), open(f"{work}/operative_build.pkl", "wb"))
