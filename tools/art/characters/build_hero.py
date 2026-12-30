"""Step 2: dress a hero and write the build data for the texture, occlusion and export steps.

    python build_hero.py <work_dir> hero_female|hero_female_tide|hero_male|hero_male_storm

Hero holds the steps every hero shares and his costume; heroine.py holds hers and
storm.py his second one.
"""
import sys, os, pickle
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import meshlib as ml
from rig import Body, unit, smooth, laplace, fair
from forms import *

INTERP = lambda x, *kv: np.interp(x, [k for k, _ in kv], [v for _, v in kv])


class Hero:
    BODY, female, LID = "hero_male", False, 0.84
    LOWER_LASH = 0.8
    BRACER_TOP = [(-180, .30), (-120, .27), (-60, .14), (-22, -.02), (0, -.115), (22, -.02), (60, .13), (120, .26), (180, .30)]
    BRACER_FIT = (0.0065, 0.007, 0.004)  # play, flare at the elbow and at the wrist
    CHEST_FROM = staticmethod(lambda crotch: (crotch + 0.22, crotch + 0.30))

    def __init__(self, work, name):
        self.name, self.b = name, Body(work, self.BODY)
        self.parts, self.lines, self.glow_lines = [], [], []
        b = self.b
        mid = (np.abs(b.v[:, 0]) < 1e-4) & (b.w[:, b.i("pelvis")] > 0.3)
        self.crotch = b.v[mid, 2].min()
        self.neck = b.p("neck_01")[2]
        self.k = b.v[:, 2].max() / (1.776 if self.female else 1.85)
        self.shape_body()
        seat_brows(b)
        self.suit(); first = len(self.parts)
        self.gloves()
        self.boots()
        self.bracers()
        for p in self.parts[first:]:
            p["gear"] = True  # stiff pieces, a mesh of their own without corrective shapes
        self.trim()
        from hair import Hair
        hair = Hair(b, self.female).parts; self.parts += hair
        for p in hair:
            p["gear"] = True
        import face
        self.lids = face.lids(b, b.parts["eyes"]["v"], self.LID)
        self.skin()
        self.face_parts()

    def shape_body(self):
        """Sculpting that the body generator cannot do."""

    # -- cloth ---------------------------------------------------------------
    def field(self, v):
        """Positive inside the suit."""
        x, y, z = v.T; k = self.k
        ang = np.degrees(np.arctan2(np.abs(x), -(y - 0.02)))
        col = INTERP(ang, (0, 1.50), (6, 1.545), (24, 1.648), (60, 1.655), (180, 1.672))
        f = col - z
        xb = INTERP(z, (1.18, 0.30), (1.31, 0.225), (1.345, 0.196), (1.42, 0.158), (1.49, 0.146), (1.55, 0.165), (1.7, 0.19))
        f = np.minimum(f, xb - np.abs(x))
        f = np.minimum(f, z - 0.075)
        return f

    def covered(self, v):
        """Positive where cloth or a boot hides the skin."""
        return self.field(v)

    def always_covered(self, v):
        """The same for every costume of this body, for the shared skin texture."""
        return self.covered(v)

    def near(self, v):
        """The part of the body that raised pieces may sit on."""
        return self.field(v) > -0.05

    def leg_angle(self, v, s):
        c = self.b.p("calf_" + s); a = self.b.p("foot_" + s); t = ((v[:, 2] - c[2]) / (a[2] - c[2]))[:, None]
        d = v - (c + (a - c) * t); lat = 1 if s == "l" else -1
        return np.degrees(np.arctan2(d[:, 0] * lat, -d[:, 1]))

    def suit(self):
        b = self.b
        v0 = b.v.copy(); z = v0[:, 2]
        chest = smooth(*self.CHEST_FROM(self.crotch), z) * smooth(self.neck - 0.10, self.neck - 0.17, z)
        chest *= smooth(0.02, -0.05, v0[:, 1]) * smooth(0.2, 0.15, np.abs(v0[:, 0]))
        low = smooth(self.crotch - 0.05, self.crotch - 0.01, z) * smooth(self.crotch + 0.14, self.crotch + 0.09, z) * smooth(0.09, 0.05, np.abs(v0[:, 0]))
        if self.female:
            v0 = self.bust_cloth(v0)
        else:
            v0 = laplace(v0, b.f, chest, 4, 0.5)
        v0 = laplace(v0, b.f, low, 14, 0.6)
        if self.female and not self.name.endswith("_tide"):  # and over the navel
            v0 = laplace(v0, b.f, np.exp(-((v0[:, 0] / .045) ** 2 + ((z - self.crotch - .258) / .06) ** 2) ** 2) * (v0[:, 1] < -.03), 14, 0.6)
        b.v = v0
        v, f, uv, w = b.subdivided()
        t, u = ml.quads_to_tris(f, uv)
        near = self.near(v)
        head = b.weight("head", w=w) > 0.5
        t0 = near[t].all(1) & ~head[t].any(1); t, u = t[t0], u[t0]
        t, (v, w), _ = ml.compact(t, v, w)
        n = ml.normals(v, t)
        self.cloth = ml.Surface(v + n * 0.0035, t, w)  # everything raised sits on this
        bt, _ = ml.quads_to_tris(b.f, b.uv); self.basesurf = ml.Surface(b.v, bt)
        self.suit_shells(v, t, u, w, n)

    def suit_shells(self, v, t, u, w, n):
        """Cuts the visible cloth and remembers the surface the trim lies on."""
        shell = self.shell_of(self.field, v, t, u, w, n)
        self.show_shell(shell); self.suitsurf = ml.Surface(shell[0], shell[1], shell[4], shell[3])

    def shell_of(self, fn, v, t, u, w, n):
        fv = fn(v)
        v2, t2, u2, (w2, n2), f2 = ml.cut(v, t, u, fv, (w, n))
        keep = (f2[t2] >= -1e-9).all(1) & (f2[t2].max(1) > 0)
        t2, u2 = t2[keep], u2[keep]
        n2 = unit(n2); off = self.cloth_lift(v2)
        p = v2 + n2 * off
        tri, ba, q = self.basesurf.closest(p)
        sn = self.basesurf.normal_at(tri, ba); gap = ((p - q) * sn).sum(1)
        p = p + sn * np.clip(0.0026 - gap, 0, 0.01)[:, None]
        # Weights near a cut hem stay as sampled; normals come from the uncut cloth.
        t3, uv3, (p, n2, w2), _ = ml.split_uv(t2, u2, p, n2, w2)
        # Ease the cut edge into a clean curve; the lip and piping follow it.
        for l, c in self.weld_loops(p, t3):
            if c and len(l) > 12:
                old = p[np.array(l)]; new = smooth_loop(old, 10); d = new - old
                d *= np.minimum(1, 0.004 / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9))
                from scipy.spatial import cKDTree
                reach = .014 if self.female else 1e-6  # her cloth follows the eased edge, so no triangle folds over
                dd, k = cKDTree(old).query(p, distance_upper_bound=reach); m = np.isfinite(dd); p[m] += d[k[m]] * np.clip(1 - dd[m] / reach, 0, 1)[:, None] ** 2
        return p, t3, uv3, n2, w2

    def cloth_lift(self, v):  # the collar stands off the neck
        return 0.0035 + 0.0085 * smooth(self.neck - 0.045, self.neck + 0.06, v[:, 2])[:, None]

    def show_shell(self, shell):
        p, t2, u2, n2, w2 = shell
        self.hems = getattr(self, "hems", []) + [(p[np.array(l)], n2[np.array(l)]) for l, c in self.weld_loops(p, t2) if c and len(l) > 12]
        self.parts.append(part(p, t2, u2, "suit", w=w2, n=n2))
        if self.female:
            self.parts[-1]["color"] = self.stretch(p, t2, u2)
        hp, hn, hw = self.lip(p, t2, n2, w2)
        self.parts += [part(q, qf, np.zeros((len(q), 2)) + 0.002, "suit_lining", w=qw) for q, qf, qw in zip(hp, hn, hw)]

    def stretch(self, p, t, u):
        """Vertex green: 1 where the cloth has its usual size on the map, .5 at twice, 0 at four times."""
        a = np.linalg.norm(np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]]), axis=1); e, f = u[t[:, 1]] - u[t[:, 0]], u[t[:, 2]] - u[t[:, 0]]; c = np.abs(e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0])
        first, tw = self.weld(p, t); A, C = (np.bincount(tw.ravel(), np.repeat(q, 3), len(first)) for q in (a, c))
        for _ in range(10):  # an even change from place to place
            A, C = (np.bincount(tw.ravel(), np.repeat(q[tw].mean(1), 3), len(first)) / np.maximum(np.bincount(tw.ravel(), minlength=len(first)), 1) for q in (A, C))
        s = np.sqrt(A / np.maximum(C, 1e-12)); s = np.log2(s / np.percentile(s, 30)); g = np.ones((len(p), 4)); inv = np.zeros(len(p), int); inv[t.ravel()] = tw.ravel()
        g[:, 1] = 1 - np.clip(s[inv], 0, 1.99) / 2; print("cloth stretch, powers of two:", np.percentile(s, [1, 30, 70, 99]).round(2)); return g

    @staticmethod
    def weld(p, t):
        _, first, inv = np.unique(np.round(p * 1e6).astype(np.int64), axis=0, return_index=True, return_inverse=True)
        return first, inv.reshape(-1)[t]

    def weld_loops(self, p, t):
        first, tw = self.weld(p, t)
        return [(list(first[np.array(l)]), c) for l, c in ml.boundary_loops(tw)]

    def lip(self, p, t, n, w, depth=0.0045):
        vs, fs, ws = [], [], []
        for loop, closed in self.weld_loops(p, t):
            if not closed or len(loop) < 12:
                continue
            L = np.array(loop); m = len(L)
            vs.append(np.concatenate([p[L], p[L] - n[L] * depth])); ws.append(np.concatenate([w[L], w[L]]))
            i = np.arange(m); j = (i + 1) % m
            fs.append(np.concatenate([np.stack([j, i, i + m], 1), np.stack([j, i + m, j + m], 1)]))
        return vs, fs, ws

    def gloves(self):
        b = self.b; self.glove_f = np.full(len(b.v), -1.0)
        for s in "lr":
            hand = b.weight(*[f"{x}_" for x in ("hand", "thumb", "index", "middle", "ring", "pinky")])
            mask = (hand > 0.02) & ((b.v[:, 0] > 0) == (s == "l"))
            f = np.full(len(b.v), 0.05)
            fw = np.stack([b.w[:, [b.i(f"{g}_0{k}_{s}") for k in (1, 2, 3)]].sum(1) for g in ("thumb", "index", "middle", "ring", "pinky")], 1)
            best = fw.argmax(1)
            for gi, g in enumerate(("thumb", "index", "middle", "ring", "pinky")):
                a = b.p(f"{g}_02_{s}" if g == "thumb" else f"{g}_01_{s}"); c = b.p(f"{g}_03_{s}" if g == "thumb" else f"{g}_02_{s}")
                d = unit(c - a); L = np.linalg.norm(c - a); k = 0.35 if g == "thumb" else 0.8
                m = (best == gi) & (fw.max(1) > 0.05)
                f[m] = (L * k - (b.v[m] - a) @ d)
            self.glove_f[mask] = f[mask]
        t, u = ml.quads_to_tris(b.f, b.uv)
        hand = b.weight("hand", "thumb", "index", "middle", "ring", "pinky", "lowerarm")
        ok = (hand[t] > 0.5).all(1)
        # stop at the forearm, under the bracer
        for s in "lr":
            a, c = b.p("lowerarm_" + s), b.p("hand_" + s); d = unit(c - a); L = np.linalg.norm(c - a)
            side = (b.v[:, 0] > 0) == (s == "l")
            ok &= ~(side[t].all(1) & (((b.v[t] - a) @ d) < L * 0.80).any(1))
        t, u = t[ok], u[ok]
        n = ml.normals(b.v, ml.quads_to_tris(b.f, b.uv)[0])
        v2, t2, u2, (w2, n2), f2 = ml.cut(b.v, t, u, self.glove_f, (b.w, n))
        keep = (f2[t2] >= -1e-9).all(1) & (f2[t2].max(1) > 0); t2, u2 = t2[keep], u2[keep]
        n2 = unit(n2)
        t3, uv3, (p, n3, w3), _ = ml.split_uv(t2, u2, v2 + n2 * 0.0016, n2, w2)
        self.parts.append(part(p, t3, uv3, "leather", w=w3, n=n3))
        for q, qf, qw in zip(*self.lip(p, t3, n3, w3, 0.003)):
            self.parts.append(part(q, qf, np.zeros((len(q), 2)) + 0.002, "suit_lining", w=qw))
        self.glovesurf = ml.Surface(p, t3, w3, n3)
        self.glove_hems = [(p[l], n3[l]) for l, c in self.weld_loops(p, t3) if c and len(l) >= 12]
        for l, c in self.weld_loops(p, t3):
            if c and len(l) >= 12 and np.linalg.norm(p[l].max(0) - p[l].min(0)) < 0.04:
                self.pipe(p[l], n3[l], self.glovesurf, 0.0018, "leather")

    def pipe(self, q, n, surf, r, material="silver", step=0.011):
        q = resample(np.concatenate([smooth_loop(q, 2), smooth_loop(q, 2)[:1]]), step=step)[:-1]
        tri, ba, _ = surf.closest(q)
        self.parts.append(ribbon(surf, None, np.array([(0, r * 2), (1, r * 2)]), r, material, PIPE, closed=True,
                                 curve=(q, surf.normal_at(tri, ba))))

    # -- boots ---------------------------------------------------------------
    def boots(self):
        b = self.b; s = b.parts["shoes"]; v, f = s["v"].copy(), s["f"]
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 3]]])
        _, lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(v),) * 2), False)
        cnt = np.bincount(lab); shoe = cnt[lab] > 400
        keep = shoe[f].all(1); f, uv = f[keep], s["uv"][keep]
        for sd in "lr":
            m = shoe & ((v[:, 0] > 0) == (sd == "l")); c = b.p("foot_" + sd)
            fwd = smooth(-0.02, -0.18, v[:, 1] - c[1])
            v[m, 0] = c[0] + (v[m, 0] - c[0]) * ((0.86 if self.female else 0.94) - 0.10 * fwd[m] * self.female)
            v[m, 1] -= 0.012 * smooth(-0.10, -0.2, v[m, 1] - c[1])
        t, u = ml.quads_to_tris(f, uv)
        zmin = v[shoe, 2].min()
        # A sole: everything pushed out below the welt line.
        w = s["w"].copy(); w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
        n = ml.normals(v, t)
        self.shoesurf = ml.Surface(v, t, w, n)
        for h in (0.0235, 0.0105):
            v, t, u, (w, n), _ = ml.cut(v, t, u, v[:, 2] - zmin - h, (w, n))
        cz = v[t].mean(1)[:, 2] - zmin
        for name, sel in (("leather", cz > 0.0235), ("silver", (cz <= 0.0235) & (cz > 0.0105)), ("sole", cz <= 0.0105)):
            t2, (v2, n2, w2), _ = ml.compact(t[sel], v, unit(n), w)
            if name != "leather":
                n2 = ml.normals(v2, t2)
            if name == "silver":  # stand proud of the leather
                v2 = v2 + unit(n2 * [1, 1, 0.2]) * 0.0015
            t3, u3, (v3, n3, w3), _ = ml.split_uv(t2, u[sel], v2, n2, w2)
            if name == "silver":
                u3 = v3[:, [1, 2]] * 1.0
            self.parts.append(part(v3, t3, u3, name, w=w3, n=n3))
        for sd in "lr":
            self.boot_shaft(sd)

    def boot_shaft(self, s):
        """Closed ankle shaft and the pointed silver cuff around it."""
        b = self.b; lat = 1.0 if s == "l" else -1.0
        knee, ank = b.p("calf_" + s), b.p("foot_" + s)
        L = Limb(self._leg_surface(lat), [knee, ank], [0, -1, 0], [lat, 0, 0])
        zt = lambda z: (knee[2] - z) / (knee[2] - ank[2])
        # shaft: rings around ankle and shoe together, so the boot upper is one skin
        st = self.shoesurf.t; st = st[(self.shoesurf.v[st][:, :, 0] * lat > 0).all(1)]
        S = Limb(ml.Surface(self.shoesurf.v, st), [knee, ank * [1, 1, 0]], [0, -1, 0], [lat, 0, 0])
        sz = lambda z: (knee[2] - z) / knee[2]
        nt = 40; th = np.linspace(-180, 180, nt, endpoint=False); rows = []; nr = 10
        low = INTERP(th, (-180, .050), (-110, .052), (-70, .064), (-30, .080), (0, .084), (30, .080), (70, .064), (110, .052), (180, .050))
        for i in range(nr):
            k = i / (nr - 1); z = 0.158 * (1 - k) + low * k
            c, d = S.ray(th, sz(z)); r1 = np.linalg.norm(np.nan_to_num(S.at(th, sz(z)), nan=0) - c, axis=1)
            hit = ~np.isnan(S.at(th, sz(z))).any(1); r1 = np.where(hit, r1 + 0.0022, 0)
            cz = np.maximum(z, 0.100); r0 = np.linalg.norm(L.at(th, zt(cz)) - L.ray(th, zt(cz))[0], axis=1) + 0.0045
            a = 0.012; r = np.maximum(r0, r1) + 0.25 * a * np.exp(-np.abs(r0 - r1) / a)
            q = c + d * _circ_smooth(r, 2)[:, None]
            rows.append(q)
        rows = np.array(rows); rows[1:-1] = (rows[:-2] + 2 * rows[1:-1] + rows[2:]) / 4
        self.shell(rows, "leather", 0.0022, lambda v: self._ankle_weights(v, s))
        # cuff
        nt = 44; th = np.linspace(-180, 180, nt, endpoint=False)
        top = INTERP(th, (-180, .222), (-150, .180), (-100, .160), (-50, .170), (-20, .137), (0, .128), (25, .150), (70, .200), (95, .226), (120, .195), (150, .180), (180, .222))
        bot = INTERP(th, (-180, .118), (-140, .140), (-90, .125), (-40, .110), (0, .074), (30, .108), (80, .140), (130, .128), (180, .118))
        rows = []
        nr = 6
        for i in range(nr):
            k = i / (nr - 1); z = top * (1 - k) + bot * k
            t = zt(np.maximum(z, 0.098)); p = L.at(th, t); c, d = L.ray(th, t)
            r = _circ_smooth(np.linalg.norm(p - c, axis=1), 2) + 0.004
            flare = 0.007 + 0.007 * (1 - k) ** 2 * smooth(0.16, 0.22, top) + 0.010 * k ** 2
            low = np.maximum(0.098 - z, 0) * np.exp(-(th / 50) ** 2)
            q = c + d * (r + flare + 0.55 * low + 0.003 * np.sin(np.pi * k))[:, None]; q[:, 2] = z
            rows.append(q)
        self.shell(np.array(rows), "silver", 0.0035, lambda v: self._ankle_weights(v, s))

    def _ankle_weights(self, v, s):
        b = self.b; w = np.zeros((len(v), len(b.names)))
        k = smooth(0.070, 0.130, v[:, 2])
        w[:, b.i("calf_" + s)] = k; w[:, b.i("foot_" + s)] = 1 - k
        return w

    def shell(self, rows, material, thick, weights, rim=None, uvs=0.0, closed=True):
        """A thick shell from a grid of rings (outer face, rolled rims, inner lip)."""
        rows = np.asarray(rows); g = _grid(rows, closed); n = ml.normals(g["v"], g["f"]).reshape(rows.shape)
        if closed:
            n = unit(n)
        nr = len(rows)
        inn = rows - n * thick
        ext = [inn[min(1, nr - 1)], inn[0], (rows[0] + inn[0]) / 2 + (rows[0] - rows[1]) * 0.08, rows[0]]
        body = list(rows[1:-1])
        tail = [rows[-1], (rows[-1] + inn[-1]) / 2 + (rows[-1] - rows[-2]) * 0.08, inn[-1], inn[max(-2, -nr)]]
        all_rows = np.array(ext + body + tail)
        g = _grid(all_rows, closed)
        p = part(g["v"], g["f"], g["uv"], material, w=weights(g["v"]))
        self.parts.append(p)
        return p

    # -- bracers -------------------------------------------------------------
    def bracers(self):
        b = self.b; self.arm = {}
        full_t, _ = ml.quads_to_tris(b.f, b.uv)
        for s in "lr":
            lat = 1.0 if s == "l" else -1.0
            arm = b.weight(*[f"{x}" for x in ("lowerarm", "upperarm", "hand")])
            sel = (arm[full_t] > 0.5).all(1) & ((b.v[full_t][:, :, 0] * lat) > 0.1).all(1)
            surf = ml.Surface(b.v, full_t[sel], b.w)
            sh, el, wr = b.p("upperarm_" + s), b.p("lowerarm_" + s), b.p("hand_" + s)
            back = unit(unit(sh - el) + unit(wr - el)) * -1  # out of the elbow point
            axd = unit(wr - el)
            dorsal = unit(np.cross(axd, unit(np.cross(axd, back))) * -1)
            out = unit(np.array([lat, 0, 0.6]))
            front = unit(dorsal * 0.65 + out * 0.8)
            side = np.cross(axd, front) * lat
            L = Limb(surf, [el - axd * 0.25 * np.linalg.norm(wr - el), el, wr, wr + axd * 0.3 * np.linalg.norm(wr - el)], front, side)
            L0 = np.linalg.norm(wr - el)
            nt = 44; th = np.linspace(-180, 180, nt, endpoint=False)
            # t in the limb: 1 = elbow, 2 = wrist (the end segments are shorter, see tt)
            tt = lambda x: np.where(x < 0, 1 + x / 0.25, np.where(x > 1, 2 + (x - 1) / 0.3, 1 + x))
            top = INTERP(th, *self.BRACER_TOP)
            bot = INTERP(th, (-180, .985), (-90, .985), (-35, 1.03), (0, 1.10), (35, 1.03), (90, .985), (180, .985))
            rows = []; nr = 15
            for i in range(nr):
                k = i / (nr - 1); x = top * (1 - k) + bot * k
                tx = tt(np.clip(x, 0.02, 1.0)); p = L.at(th, tx); c, d = L.ray(th, tx)
                r = _circ_smooth(np.nan_to_num(np.linalg.norm(p - c, axis=1), nan=0.04), 4)
                rows.append((c, d, r, x))
            R = np.array([r[2] for r in rows])
            for _ in range(2):
                R[1:-1] = (R[:-2] + 2 * R[1:-1] + R[2:]) / 4
            G = []
            for i, (c, d, r, x) in enumerate(rows):
                k = i / (nr - 1)
                off = self.BRACER_FIT[0] + self.BRACER_FIT[1] * (1 - k) ** 4 + 0.011 * np.maximum(0.05 - x, 0) / 0.16 + self.BRACER_FIT[2] * smooth(0.86, 1, k)
                q = c + d * (R[i] + off)[:, None]
                q += axd * ((x - np.clip(x, 0.02, 1.0)) * L0)[:, None]
                G.append(q)
            wt = lambda v, s=s, el=el, axd=axd, L0=L0: self._forearm_weights(v, s, el, axd, L0)
            self.shell(np.array(G), "leather_arm", 0.0035, wt)
            g = _grid(np.array(G), True)
            shell = ml.Surface(g["v"], g["f"], wt(g["v"]))
            self.arm[s] = dict(surf=shell, th=th, L=L, G=np.array(G), at=lambda deg, k, G=np.array(G), th=th: _grid_at(G, th, deg, k))
            self.bracer_trim(s)

    def _forearm_weights(self, v, s, el, axd, L0):
        b = self.b; t = (v - el) @ axd / L0
        w = np.zeros((len(v), len(b.names))); k = smooth(0.25, 0.95, t)
        w[:, b.i(f"lowerarm_twist_01_{s}")] = k; w[:, b.i(f"lowerarm_{s}")] = 1 - k
        return w

    def bracer_trim(self, s):
        A = self.arm[s]; at, sf = A["at"], A["surf"]
        P = lambda *dk: np.array([at(d, k) for d, k in dk])
        R = lambda pts, w, h=0.0032, m="silver", **kw: self.parts.append(ribbon(sf, pts, w, h, m, step=0.0115, **kw))
        # rims
        for row, wd in ((0.02, 0.011), (0.965, 0.024)):
            q = P(*[(d, row) for d in np.linspace(-180, 180, 48, endpoint=False)])
            tri, ba, _ = sf.closest(q)
            prof = (lambda u, wd=wd: wd * (0.75 + 0.9 * np.exp(-((u - 0.5) / 0.13) ** 2)))
            self.parts.append(ribbon(sf, None, prof, 0.003, "silver", closed=True, curve=(q, sf.normal_at(tri, ba))))
        # flame plates: broad waves climbing from the wrist into the point above the elbow
        R(P((0, .004), (10, .10), (30, .24), (32, .42), (12, .60), (2, .80), (0, .98)), [(0, .012), (.12, .030), (.32, .034), (.55, .020), (.8, .022), (1, .036)], .0042)
        R(P((-10, .05), (-32, .18), (-30, .36), (-50, .56), (-38, .78), (-12, .97)), [(0, .004), (.28, .027), (.55, .015), (.8, .018), (1, .028)], .0040)
        R(P((66, .08), (86, .22), (80, .42), (56, .64), (36, .86), (24, .98)), [(0, .001), (.35, .024), (.65, .015), (1, .024)], .0038)
        R(P((-92, .10), (-104, .28), (-84, .52), (-60, .78), (-44, .97)), [(0, .001), (.4, .011), (.8, .007), (1, .012)])
        R(P((150, .30), (128, .52), (104, .76), (90, .97)), [(0, .001), (.5, .007), (1, .009)], 0.0022)
        R(P((12, .30), (-6, .44), (-12, .62), (-10, .80)), [(0, .001), (.45, .0065), (1, .001)], 0.0016, "glow")
        # glove: silver spine and cyan inlay on the back of the hand
        b = self.b; wr, mid = b.p("hand_" + s), b.p("middle_01_" + s); ix, pk = b.p("index_01_" + s), b.p("pinky_01_" + s)
        nrm = unit(np.cross(ix - wr, pk - wr)); dors = A["L"].front
        nrm = nrm if nrm @ dors > 0 else -nrm
        up = lambda p: p + nrm * 0.03
        a = lambda u, v: up(wr + (mid - wr) * u + (pk - ix) * v)
        g = self.glovesurf
        self.parts.append(ribbon(g, [a(.12, -.05), a(.5, .12), a(.95, .33)], [(0, .012), (.5, .007), (1, .001)], .0022, "silver", step=.005))
        self.parts.append(ribbon(g, [a(.12, .15), a(.55, -.10), a(.98, -.30)], [(0, .010), (.5, .006), (1, .001)], .0022, "silver", step=.005))
        self.parts.append(ribbon(g, [a(.25, .02), a(.6, .02), a(.98, .02)], [(0, .001), (.45, .009), (1, .001)], .0014, "glow", step=.005))

    # -- trim ----------------------------------------------------------------
    def limbs(self):
        b = self.b
        self.torso = Limb(self.cloth, [[0, 0.0, self.crotch], [0, 0.0, self.neck]], [0, -1, 0], [1, 0, 0])
        self.leg = {}
        for s, lat in (("l", 1.0), ("r", -1.0)):
            self.leg[s] = Limb(self._leg_surface(lat), [b.p("thigh_" + s), b.p("calf_" + s), b.p("foot_" + s)], [0, -1, 0], [lat, 0, 0])

    def _leg_surface(self, lat):
        c = self.cloth; t = c.t[((c.v[c.t][:, :, 0] * lat) > -0.004).all(1)]
        return ml.Surface(c.v, t, c.w, c.n)

    def band(self, pts, width, height=0.0036, material="silver", **kw):
        if material == "silver":  # broad plates that still end in points
            width = [(u, w * 1.28 if w > 0.004 else w) for u, w in width]
        self.parts.append(ribbon(self.suitsurf, pts, width, height, material, **kw))

    def mirrored(self, pts, *a, **kw):
        pts = np.asarray(pts)
        self.band(pts, *a, **kw); self.band((pts * [-1, 1, 1])[:], *a, **kw)

    def seam(self, pts, both=False, width=1.0):
        pts = np.asarray(pts)
        self.lines.append((on_surface(self.cloth, pts, 0.004)[0], width))
        if both:
            self.lines.append((on_surface(self.cloth, pts * [-1, 1, 1], 0.004)[0], width))

    def hem_pipes(self, r=0.0026):
        for q, n in self.hems:
            if q[:, 2].mean() > 0.12:
                self.pipe(q, n, self.suitsurf, r)

    def trim(self):
        self.limbs(); T = self.torso; M = self.mirrored
        ys = [130, 250, 320, 400, 500, 600, 720, 860, 950, 1050, 1150]
        cs = [487, 487, 487, 487, 487, 491, 496, 507, 517, 532, 550]
        hs = [313, 313, 318, 338, 348, 315, 278, 300, 328, 336, 342]
        def px(x, y):
            s = (x - np.interp(y, ys, cs)) / np.interp(y, ys, hs)
            return T.at(np.degrees(np.arcsin(np.clip(s, -0.995, 0.995))), np.clip((1180 - y) * 0.00054 / (self.neck - self.crotch), 0.02, 0.92))
        F = lambda *p: finite([px(*q) for q in p]); D = lambda *p: T.pts(*p)
        # chest and rib waves
        M(np.concatenate([D((58, .90),), F((715, 165), (735, 215), (768, 262), (776, 318), (712, 380), (632, 420), (590, 482), (571, 552))]),
          [(0, .004), (.14, .021), (.3, .012), (.46, .028), (.62, .020), (.8, .009), (1, .001)], .0044)
        M(np.concatenate([D((104, .74),), F((800, 425), (770, 466), (690, 492), (625, 545), (592, 625), (580, 735))]), [(0, .002), (.22, .026), (.42, .025), (.65, .013), (1, .001)], .0044)
        M(np.concatenate([D((104, .60),), F((800, 545), (760, 578), (688, 602), (640, 665), (616, 760), (600, 875))]), [(0, .002), (.22, .021), (.42, .021), (.65, .011), (1, .001)], .004)
        M(np.concatenate([D((128, .44), (104, .455)), F((752, 738), (694, 768), (650, 825), (606, 916))]), [(0, .001), (.25, .022), (.5, .030), (.75, .015), (1, .001)], .0044)
        # hips to outer thigh
        Lg = self.leg["l"]
        ly, ll, lr = [1022, 1150, 1250, 1400, 1600], [560, 560, 590, 640, 705], [856, 888, 912, 940, 957]
        def lp(x, y):
            a, c = np.interp(y, ly, ll), np.interp(y, ly, lr); s = np.clip((2 * x - a - c) / (c - a), -.995, .995)
            return Lg.at(np.degrees(np.arcsin(s)), (y - 1022) / 902)
        G = lambda *p: np.array([lp(*q) for q in p])
        M(np.concatenate([D((140, .30), (112, .335)), F((786, 832), (742, 868), (722, 925), (738, 990)), G((792, 1062), (858, 1135), (895, 1225), (905, 1320))]),
          [(0, .001), (.18, .020), (.36, .028), (.55, .026), (.75, .012), (1, .001)], .0044)
        M(G((735, 1035), (795, 1125), (852, 1205), (876, 1290), (858, 1395), (820, 1500), (775, 1620)),
          [(0, .001), (.25, .008), (.48, .023), (.7, .012), (1, .001)], .002, "glow")
        M(G((760, 960 + 70), (806, 1090), (850, 1150)), [(0, .001), (.5, .010), (1, .001)], .0014, "glow")
        # calves
        kz, az = self.b.p("calf_l")[2], self.b.p("foot_l")[2]
        M(Lg.pts((98, 1.04), (86, 1.16), (62, 1.32), (42, 1.50), (34, 1.70)), [(0, .001), (.3, .012), (.7, .006), (1, .001)], .0034)
        M(Lg.pts((100, 1.12), (128, 1.28), (156, 1.45), (170, 1.68)), [(0, .001), (.35, .015), (1, .001)], .0034)
        M(Lg.pts((104, .30), (124, .48), (150, .66), (176, .88)), [(0, .001), (.35, .014), (1, .001)], .0034)
        # back
        M(D((120, .955), (134, .885), (152, .80), (170, .71), (177, .60)), [(0, .010), (.25, .034), (.6, .020), (1, .002)], .0044)
        M(D((104, .72), (130, .67), (152, .56), (160, .42)), [(0, .001), (.4, .008), (.7, .008), (1, .001)], .003)
        M(D((104, .58), (130, .54), (150, .46), (160, .37)), [(0, .001), (.45, .009), (1, .001)], .003)
        M(D((100, .46), (128, .45), (150, .40), (163, .32)), [(0, .004), (.4, .020), (1, .001)], .004)
        # emblem: spear star above a trident that runs down the sternum
        E = lambda pts, w, h=.0024: self.band(F(*pts), w, h, "glow", step=.004, section=FLAT)
        c = 487
        E([(c, 610), (c, 520), (c, 430), (c, 340), (c, 285)], [(0, .0005), (.35, .004), (.75, .013), (1, .010)])
        for q in (1, -1):
            E([(c + q * 4, 372), (c + q * 14, 312), (c + q * 48, 262), (c + q * 112, 236), (c + q * 190, 182)], [(0, .004), (.25, .015), (.5, .012), (.75, .006), (1, .0005)])
            E([(c, 205), (c + q * 14, 226), (c + q * 28, 246)], [(0, .003), (.4, .006), (1, .0005)])
        E([(c, 168), (c, 200), (c, 240), (c, 276)], [(0, .0005), (.45, .010), (1, .0005)])
        self.hem_pipes(.0023)
        S = lambda *a, **k: self.seam(*a, both=True, **k)
        self.seam(F((487, 640), (496, 760), (507, 900), (545, 1130)))
        S(F((560, 330), (640, 300), (710, 240)), width=.8)
        S(F((535, 440), (600, 350), (700, 330)), width=.7)
        S(np.concatenate([F((606, 890), (575, 1000)), D((14, .02),)]))
        S(np.concatenate([F((690, 860), (672, 980)), G((720, 1090), (755, 1230), (740, 1420), (715, 1600))]))
        S(Lg.pts((-20, .06), (-40, .3), (-62, .6), (-58, .85)))
        S(Lg.pts((-50, .92), (-38, 1.05), (-10, 1.12), (30, 1.06), (52, .95)))
        S(D((174, .88), (158, .80), (150, .7)), width=.8)
        self.seam(D((180, .94), (180, .6), (180, .3), (180, .04)))
        S(D((135, .33), (150, .16), (140, .02)))
        S(Lg.pts((180, .3), (178, .9), (180, 1.4), (178, 1.8)))

    # -- skin ----------------------------------------------------------------
    def skin(self):
        b = self.b; t, u = ml.quads_to_tris(b.f, b.uv); n = ml.normals(b.v, t)
        cover = self.covered(b.v); inside = cover > 0; self.cover = self.always_covered(b.v)
        inside &= b.weight("head") < 0.3  # ears and jaw are never covered
        inside |= self.glove_f > 0
        edge = np.concatenate([q for q, _ in self.hems + self.glove_hems])
        from scipy.spatial import cKDTree
        dist = cKDTree(edge).query(b.v)[0]
        depth = np.where(inside, dist, 0.0)
        for s in "lr":
            el, wr = b.p("lowerarm_" + s), b.p("hand_" + s); d = unit(wr - el); L = np.linalg.norm(wr - el)
            x = (b.v - el) @ d / L; m = ((b.v[:, 0] > 0) == (s == "l")) & (b.weight("lowerarm", "hand") > 0.5)
            depth = np.where(m & (x < 1.10) & (x > 0.34), 0.05, depth)
        depth = np.where(self.hidden(b.v), 1.0, depth)
        keep = ~(depth[t] > 0.014).all(1); t, u = t[keep], u[keep]
        self.base = (b.v.copy(), b.f, b.w)
        b.v = b.v - n * (0.005 * smooth(0.001, 0.012, depth))[:, None]  # tuck covered skin under the cloth
        for name, sel in (("skin_head", self.head_tris(t, u)),):
            for nm, ss in ((name, sel), ("skin_body", ~sel)):
                t2, (v2, n2, w2, m2), _ = ml.compact(t[ss], b.v, n, b.w, self.lids)
                t3, u3, (v3, n3, w3, m3), _ = ml.split_uv(t2, u[ss], v2, n2, w2, m2)
                if nm == "skin_head":
                    u3 = self.head_uv(u3)
                p = part(v3, t3, u3, nm, w=w3, n=n3)
                if nm == "skin_head":
                    p["morph"] = np.stack([m3, m3 * 0, m3 * 0], 1)
                    p = self.refine_head(p, n) or p
                else:
                    p = self.refine_body(p, n, depth > 0.014) or p
                self.parts.append(p)

    def refine_head(self, p, n):
        """A chance to replace the head surface."""

    def refine_body(self, p, n, gone):
        """The same for the body; gone marks skin nobody sees."""

    def hidden(self, v):
        """Skin that is always inside a boot."""
        return v[:, 2] < 0.09

    HEAD_BOX = (np.array([0.635, 0.135]), 0.70)

    def head_tris(self, t, u):
        """Triangles of the head uv island, which gets its own texture."""
        return ((u[:, :, 0] > 0.638) & (u[:, :, 1] > 0.145)).all(1)

    def head_uv(self, u):
        return (u - self.HEAD_BOX[0]) / self.HEAD_BOX[1]

    def face_parts(self):
        import face
        b = self.b
        for tag in ("eyes", "eyelashes"):  # brows are painted into the skin
            p = b.parts[tag]; t, u = ml.quads_to_tris(p["f"], p["uv"]); n = ml.normals(p["v"], t)
            if tag == "eyes":
                for s in (1, -1):
                    m = p["v"][:, 0] * s > 0; c = p["v"][m].mean(0)
                w = np.zeros_like(p["w"]); w[:, b.i("head")] = 1
            else:
                w = np.zeros_like(p["w"]); w[:, b.i("head")] = 1
            t2, u2, (v2, n2, w2), _ = ml.split_uv(t, u, p["v"], n, w)
            if tag == "eyelashes":
                v2, shut = face.lashes(v2, t2, b, self.lids, self.LOWER_LASH)
            q = part(v2, t2, u2, tag, w=w2, n=n2); q["morph"] = np.zeros((len(v2), 3, 3))
            if tag == "eyes":
                q["morph"][:, 1:] = face.gaze(v2)
            else:
                q["morph"][:, 0] = shut
            self.parts.append(q)


def _span(v, apex, inner=0.040, outer=0.060, ring=0.095):
    """Stretches cloth over a spot: the surface around it is fitted and carried across, so nothing below shows."""
    d = v - apex; r = np.linalg.norm(d, axis=1); front = d[:, 1] < 0.06
    def terms(q):
        x, z = q[:, 0] / ring, q[:, 2] / ring
        return np.stack([np.ones_like(x), x, z, x * x, x * z, z * z, x ** 3, x * x * z, x * z * z, z ** 3, x ** 4, x * x * z * z, z ** 4], 1)
    m = (r > inner * 0.85) & (r < ring) & front
    c = np.linalg.lstsq(terms(d[m]), d[m, 1], rcond=1e-4)[0]
    k = np.where(r < outer)[0]; t = smooth(outer, inner, r[k]); out = v.copy()
    out[k, 1] += (terms(d[k]) @ c - d[k, 1]) * t
    print("cloth spans", len(k), "vertices at", apex.round(3), "moved up to", round(float(np.abs(out[k, 1] - v[k, 1]).max()) * 1000, 1), "mm")
    return out


def _circ_smooth(r, passes):
    for _ in range(passes):
        r = 0.25 * np.roll(r, 1) + 0.5 * r + 0.25 * np.roll(r, -1)
    return r


def _grid(rows, closed):
    nr, nt = rows.shape[:2]
    v = rows.reshape(-1, 3); f = []
    m = nt if closed else nt - 1
    i, j = np.meshgrid(np.arange(nr - 1), np.arange(m), indexing="ij"); i, j = i.ravel(), j.ravel(); k = (j + 1) % nt
    f = np.concatenate([np.stack([i * nt + j, (i + 1) * nt + j, (i + 1) * nt + k], 1), np.stack([i * nt + j, (i + 1) * nt + k, i * nt + k], 1)])
    c = rows.mean(1); fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    out = v[f[:, 0]] - c[f[:, 0] // nt]
    if (fn * out).sum() < 0:
        f = f[:, ::-1]
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(rows, axis=0), axis=2).mean(1))]
    ang = np.abs(np.linspace(-1, 1, nt, endpoint=False)); per = np.linalg.norm(np.roll(rows, -1, 1) - rows, axis=2).sum(1).mean()
    uv = np.stack([np.tile(ang * per / 2, nr), np.repeat(L, nt)], 1)
    return dict(v=v, f=f, uv=uv)


def _grid_at(G, th, deg, k):
    nr, nt = G.shape[:2]; x = (deg - th[0]) / 360 * nt; j = int(np.floor(x)); a = x - j
    y = np.clip(k, 0, 1) * (nr - 1); i = min(int(y), nr - 2); c = y - i
    r = lambda i: G[i, j % nt] * (1 - a) + G[i, (j + 1) % nt] * a
    return r(i) * (1 - c) + r(i + 1) * c


# Shape error allowed per material, in metres.
SLIM = dict(suit=0.0005, leather=0.0004, leather_arm=0.0004, silver=0.0005, skin_body=0.0004, suit_lining=0.0004, sole=0.0005, hair_cap=0.0006, cape=0.0006)

if __name__ == "__main__":
    from slim import slim
    work, name = sys.argv[1:3]
    if name.startswith("hero_female"):
        from heroine import Heroine as Hero
    elif name == "hero_male_storm":
        from storm import Storm as Hero
    h = Hero(work, name); b = h.b
    soft = [p for p in h.parts if not p.get("gear")] if h.female else h.parts; stiff = [p for p in h.parts if p.get("gear")] if h.female else []
    surfaces = merge(soft) + [dict(s, gear=True) for s in merge(stiff)]; full = surfaces; surfaces = []
    for s in full:
        q = slim(s, SLIM[s["material"]]) if s["material"] in SLIM else s; surfaces.append(q)
        print("%-14s %6d tris, was %6d" % (s["material"], len(q["f"]), len(s["f"])))
    print("total", sum(len(s["f"]) for s in surfaces))
    pickle.dump(dict(base=h.base, cover=h.cover, names=b.names, parents=b.parents, rot=b.rot, pos=b.pos, lines=h.lines, head_box=h.HEAD_BOX, shapes=("blink", "look_x", "look_y"), surfaces=surfaces, suit=(h.suitsurf.v, h.suitsurf.t)), open(f"{work}/{name}_build.pkl", "wb"))
