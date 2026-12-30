"""His second costume, "Stormbreaker": black cloth, a manta wing over the left shoulder, a split half-cape and segmented armour.

The body, hair, face and gloves are those of build_hero.Hero; only what he wears is made here.
"""
import numpy as np
import meshlib as ml
from rig import unit, smooth
from forms import *
from build_hero import Hero, INTERP, _circ_smooth
from heroine import add_bone

SIDES = (("l", 1.0), ("r", -1.0))
# Height of the joints of the cape: it hangs from the shoulder blades and ends above the knee.
CAPE = (1.455, 1.185, .925, .665)
CAPE_X = dict(l=.165, r=-.035)


def sheet(rows, thick, keep=(0, 0, 0, 0)):
    """A closed plate from a grid of points: full thickness in the middle, a fine edge all round."""
    rows = np.asarray(rows); nr, nc = rows.shape[:2]; i, j = np.meshgrid(np.arange(nr - 1), np.arange(nc - 1), indexing="ij"); a = (i * nc + j).ravel(); f = np.concatenate([np.stack([a, a + nc, a + nc + 1], 1), np.stack([a, a + nc + 1, a + 1], 1)])
    v = rows.reshape(-1, 3); n = ml.normals(v, f)
    r, c = np.linspace(0, 1, nr)[:, None], np.linspace(0, 1, nc)[None]; edge = np.minimum(np.minimum(r, 1 - r) * nr, np.minimum(c, 1 - c) * nc); t = (thick * np.clip(edge / 1.5, .04, 1)).reshape(-1, 1)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(rows, axis=0), axis=2).mean(1))]; e = np.r_[0, np.cumsum(np.linalg.norm(np.diff(rows, axis=1), axis=2).mean(0))]
    uv = np.stack([np.repeat(d, nc), np.tile(e, nr)], 1)
    return v, n, f, t, uv


class Storm(Hero):
    BRACER_FIT = (.0075, .009, .005)

    def shape_body(self):
        b = self.b
        for s, x in CAPE_X.items():
            p = [np.array([x, .150 + .012 * k, z]) for k, z in enumerate(CAPE)]
            for k in range(3):
                add_bone(b, f"cape_{k + 1:02d}_{s}", "spine_03" if k == 0 else f"cape_{k:02d}_{s}", p[k], p[k + 1] - p[k])

    def plate(self, rows, material, thick, weights, out):
        """Adds a plate and returns its outer face, for trim to lie on."""
        v, n, f, t, uv = sheet(rows, thick)
        if (n * out).sum() < 0:
            f, n = f[:, ::-1], -n
        w = weights(v); m = len(v); V = np.concatenate([v, v - n * t]); F = np.concatenate([f, f[:, ::-1] + m])
        self.parts.append(part(V, F, np.concatenate([uv, uv]), material, w=np.concatenate([w, w]), n=np.concatenate([n, -n])))
        return ml.Surface(v, f, w, n)

    def mix(self, v, **shares):
        w = np.zeros((len(v), len(self.b.names)))
        for name, x in shares.items():
            w[:, self.b.i(name)] = x
        return w

    # -- the manta wing ------------------------------------------------------
    def wing(self, s, lat, layers):
        """Overlapping plates over a shoulder. Each: tilt, height, length, half chord, sweep back, lift of the tip, share of the arm, material."""
        S = self.b.p("upperarm_" + s) + np.array([-.012 * lat, .004, .004]); nu, nv = 26, 21; u = np.linspace(0, 1, nu)[None]; q = np.linspace(-1, 1, nv)[:, None]
        for tilt, high, long, chord, sweep, lift, arm, material, line in layers:
            nrm = np.array([np.sin(tilt) * lat, 0, np.cos(tilt)]); out = np.array([np.cos(tilt) * lat, 0, -np.sin(tilt)])
            # A ray seen from above: full at the root, a hollow trailing edge, a point that sweeps back.
            half = chord * (np.clip(1 - u, 0, 1) ** .62) * (1 + .22 * np.exp(-((u - .22) / .20) ** 2)); back = sweep * u ** 1.7
            y = half * q * np.where(q > 0, 1 - .28 * np.sin(np.pi * u), 1.0) + back
            h = high - .062 * np.abs(q * half / chord) ** 2.1 - .020 * np.exp(-((u - 0) / .16) ** 2) + lift * u ** 2.2 + .010 * np.exp(-(q / .10) ** 2) * (1 - u) ** .5
            rows = S + nrm * h[..., None] + out * (-.085 + long * u)[..., None] * np.ones_like(q)[..., None] + np.array([0, 1.0, 0]) * y[..., None]
            surf = self.plate(rows, material, .0055, lambda v: self.mix(v, **{"clavicle_" + s: 1 - arm, "upperarm_" + s: arm}), nrm)
            at = lambda *k: np.array([rows[int(round((b + 1) / 2 * (nv - 1))), int(round(a * (nu - 1)))] for a, b in k])
            if line:
                self.parts.append(ribbon(surf, at((.05, -.80), (.35, -.80), (.65, -.80), (.92, -.70)), [(0, .004), (.4, .013), (1, .001)], .0026, "glow", step=.008))
                self.parts.append(ribbon(surf, at((.08, 0), (.4, 0), (.75, 0), (.97, 0)), [(0, .012), (.5, .008), (1, .001)], .0040, "silver", step=.008))
                self.parts.append(ribbon(surf, at((.05, .70), (.35, .70), (.65, .70), (.92, .60)), [(0, .003), (.4, .009), (1, .001)], .0024, "glow", step=.008))

    # -- the cape ------------------------------------------------------------
    def cape(self):
        nz, nx = 42, 33; z = np.linspace(1.500, CAPE[-1], nz); T = self.torso.surf
        left = np.interp(z, [.66, 1.0, 1.35, 1.50], [.305, .275, .235, .195]); right = np.interp(z, [.66, 1.0, 1.35, 1.50], [-.165, -.140, -.118, -.110])
        c = np.linspace(0, 1, nx); split = .5 * (left + right); gap = .034 * smooth(1.06, .70, z) ** 1.2
        for tag, side in (("r", 0), ("l", 1)):  # two cloths that lie on each other above the split
            a, b = (right, split - gap + .012 * smooth(1.0, 1.1, z)) if side == 0 else (split + gap - .012 * smooth(1.0, 1.1, z), left)
            x = a[:, None] * (1 - c) + b[:, None] * c
            Z = z[:, None] + (.078 - .36 * np.clip(np.abs(x) - .06, 0, None)) * smooth(1.33, 1.50, z)[:, None]  # up to the collar and along the shoulders
            o = np.stack([x, np.full(x.shape, .6), Z], -1).reshape(-1, 3); d, _ = T.raycast(o, np.tile([0, -1.0, 0], (len(o), 1)), last=False); y = (.6 - d).reshape(x.shape)
            y = np.where(np.isfinite(y), y, -1); y = np.maximum.accumulate(np.maximum(y, .03), 0)  # falls straight from what stands out most
            for _ in range(10):
                y[:, 1:-1] = np.maximum(y[:, 1:-1], .5 * y[:, 1:-1] + .25 * (y[:, :-2] + y[:, 2:])); y[1:-1] = .25 * y[:-2] + .5 * y[1:-1] + .25 * y[2:]
            low = smooth(1.45, .75, z)[:, None]; fold = np.sin((x * 46) + 1.1 * side) * .012 + np.sin(x * 23 + 2) * .008
            y = y + .012 + .052 * low + fold * (.18 + .82 * low) + .004 * side
            hem = -.075 * np.abs(2 * c - 1)[None] ** 1.6 * smooth(.95, .67, z)[:, None] * -1  # each tail ends in a point
            rows = np.stack([x, y, Z + hem], -1)
            surf = self.plate(rows, "cape", .0032, lambda v, tag=tag: self.cape_weights(v, tag), np.array([0, 1.0, 0]))
            for k in ((0, 1) if side == 0 else (1, 0)):
                e = rows[2:, 1 if k == 0 else nx - 2]
                self.parts.append(ribbon(surf, e[::3], [(0, .004), (.5, .010), (1, .002)], .0018, "silver" if k != 1 - side else "glow", step=.022, section=FLAT))
            top = rows[1:3].mean(0)[1:-1:3]; self.parts.append(ribbon(surf, top, [(0, .016), (.5, .022), (1, .016)], .0050, "silver", step=.012, section=WAVE))  # the bar it hangs from

    def cape_weights(self, v, s):
        q = np.interp(-v[:, 2], -np.array(CAPE), np.arange(4.0)); on = smooth(-.20, .35, q + (CAPE[0] - v[:, 2] < 0) * -.2); a, c = smooth(.65, 1.35, q), smooth(1.65, 2.35, q)
        o = "r" if s == "l" else "l"; share = .5 * smooth(1.10, 1.30, v[:, 2])  # one cloth above the split
        w = self.mix(v, spine_03=1 - on)
        for tag, part_ in ((s, 1 - share), (o, share)):
            for k, x in ((1, on * (1 - a)), (2, on * a * (1 - c)), (3, on * a * c)):
                w[:, self.b.i(f"cape_{k:02d}_{tag}")] += x * part_
        return w

    # -- segments ------------------------------------------------------------
    def segment(self, at, ray, th, ks, off, flare, material, thick, weights, point=0.0):
        """One ring of layered armour around a limb; it stands off more at its lower edge and dips to a point in front."""
        rows = []
        for i, k in enumerate(np.linspace(0, 1, 6)):
            t = ks[0] + (ks[1] - ks[0]) * k + point * np.exp(-(th / 42) ** 2) * (k - .35); p, (c, d) = at(th, t), ray(th, t)
            r = _circ_smooth(np.nan_to_num(np.linalg.norm(p - c, axis=1), nan=.05), 4); rows.append(c + d * (r + off + flare * k ** 1.6 + .004 * np.exp(-(th / 14) ** 2))[:, None])
        rows = np.array(rows); self.shell(rows, material, thick, weights); return rows

    def rim(self, rows, weights, i=-1, width=.007, material="silver"):
        g = __import__("build_hero")._grid(rows, True); n = ml.normals(g["v"], g["f"]).reshape(rows.shape)
        self.parts.append(ribbon(ml.Surface(g["v"], g["f"], weights(g["v"])), None, lambda u: np.full(np.shape(u), width), .0024, material, closed=True, curve=(rows[i] + (rows[i - 1] - rows[i]) * .35 if i < 0 else rows[i], unit(n[i]))))

    def boot_shaft(self, s):
        super().boot_shaft(s); b = self.b; lat = 1.0 if s == "l" else -1.0; first = len(self.parts)
        L = Limb(self._leg_surface(lat), [b.p("calf_" + s), b.p("foot_" + s)], [0, -1, 0], [lat, 0, 0]); th = np.linspace(-180, 180, 44, endpoint=False)
        w = lambda v: self.mix(v, **{"calf_" + s: 1.0})
        for ks, off, m in (((.50, .72), .011, "leather"), ((.30, .54), .014, "silver"), ((.10, .35), .017, "leather")):
            rows = self.segment(L.at, L.ray, th, ks, off, .012, m, .0042, w, .055); self.rim(rows, w, material="silver" if m == "leather" else "glow", width=.006 if m == "leather" else .0035)
        # knee: a keeled plate that ends in a point above the joint
        nu, nv = 17, 15; rows = []
        for k in np.linspace(0, 1, nu):
            t = -.17 + .33 * k; half = 58 * np.sin(np.pi * np.clip(.04 + .90 * k, 0, 1)) ** .8; a = np.linspace(-half, half, nv); p, (c, d) = L.at(a, max(t, .001)), L.ray(a, max(t, .001)); r = np.linalg.norm(p - c, axis=1); r = np.nan_to_num(r, nan=.06)
            q = c + d * (r + .020 + .012 * np.exp(-((k - .45) / .25) ** 2) + .010 * np.exp(-(a / 9) ** 2))[:, None]; q[:, 2] += (max(t, .001) - t) * np.linalg.norm(b.p("calf_" + s) - b.p("foot_" + s)); rows.append(q)
        surf = self.plate(rows, "silver", .005, lambda v: self.mix(v, **{"calf_" + s: .62, "thigh_" + s: .38}), np.array([0, -1.0, 0])); m = np.array([r[nv // 2] for r in rows])
        self.parts.append(ribbon(surf, m[2:-2:3], [(0, .001), (.5, .010), (1, .001)], .0024, "glow", step=.008))

    def bracer_trim(self, s):
        A = self.arm[s]; b = self.b; el, wr = b.p("lowerarm_" + s), b.p("hand_" + s); axd = unit(wr - el); L0 = np.linalg.norm(wr - el); th = A["th"]; G = A["G"]
        w = lambda v: self._forearm_weights(v, s, el, axd, L0); at = lambda deg, k: np.array([A["at"](d, x) for d, x in zip(deg, np.broadcast_to(k, len(deg)))])
        for k0, k1, m, off in ((.62, .93, "leather", .004), (.36, .70, "silver", .007), (.10, .44, "leather", .010)):
            rows = []
            for k in np.linspace(0, 1, 6):
                x = np.clip(k0 + (k1 - k0) * k + .07 * np.exp(-(th / 40) ** 2) * (k - .3), 0, 1); p = at(th, x); c = el + axd * (((p - el) @ axd)[:, None]); d = unit(p - c); rows.append(p + d * (off + .011 * k ** 1.6 + .004 * np.exp(-(th / 14) ** 2))[:, None])
            rows = np.array(rows); self.shell(rows, m, .004, w); self.rim(rows, w, material="silver" if m == "leather" else "glow", width=.006 if m == "leather" else .0032)
        # a fin along the outer edge of the forearm, like the tail of a ray
        nu, nv = 22, 9; k = np.linspace(.90, .02, nu); root = at(np.full(nu, 62.0), k); c = el + axd * (((root - el) @ axd)[:, None]); d = unit(root - c); tall = .066 * np.sin(np.pi * np.linspace(.02, .80, nu)) ** 1.2 / np.sin(np.pi * .5)
        fin = np.stack([root + d * (tall * q - .002)[:, None] - axd * (.050 * q * np.linspace(.2, 1, nu))[:, None] for q in np.linspace(0, 1, nv)], 1); side = unit(np.cross(axd, d.mean(0)))
        self.plate(fin, "silver", .0036, w, side)
        sf = A["surf"]
        for row, wd in ((.02, .012), (.965, .020)):
            q = at(np.linspace(-180, 180, 48, endpoint=False), row); tri, ba, _ = sf.closest(q); self.parts.append(ribbon(sf, None, lambda u, wd=wd: np.full(np.shape(u), wd), .003, "silver", closed=True, curve=(q, sf.normal_at(tri, ba))))
        # back of the hand: one plate that points to the middle finger, with a line of light
        mid, ix, pk = b.p("middle_01_" + s), b.p("index_01_" + s), b.p("pinky_01_" + s); nrm = unit(np.cross(ix - wr, pk - wr)); nrm = nrm if nrm @ A["L"].front > 0 else -nrm; a = lambda u, v: wr + (mid - wr) * u + (pk - ix) * v + nrm * .03; g = self.glovesurf
        self.parts.append(ribbon(g, [a(.08, .02), a(.5, .02), a(1.0, .02)], [(0, .034), (.45, .040), (1, .004)], .0045, "silver", step=.006)); self.parts.append(ribbon(g, [a(.2, .02), a(.6, .02), a(.95, .02)], [(0, .001), (.4, .007), (1, .001)], .0062, "glow", step=.005))

    # -- trim ----------------------------------------------------------------
    def trim(self):
        self.limbs(); T = self.torso; M = self.mirrored; D = lambda *p: T.pts(*p); Lg = self.leg["l"]; G = lambda *p: Lg.pts(*p); W = WAVE
        # breast plates: broad, angular, meeting in a spearhead; ribs like the gills of a ray
        M(D((78, .905), (52, .845), (30, .770), (8, .690)), [(0, .010), (.25, .052), (.62, .060), (1, .010)], .0085, section=W)
        M(D((96, .790), (66, .735), (40, .665), (14, .590)), [(0, .004), (.3, .034), (.7, .036), (1, .003)], .0070, section=W)
        for k, t in enumerate((.60, .515, .43)):
            M(D((100, t + .05), (72, t + .015), (44, t - .035), (20, t - .095)), [(0, .001), (.35, .026 - .003 * k), (.75, .018), (1, .001)], .0055)
        # chest lines: a bolt from each collar bone into a core over the sternum, and down to the belt
        E = lambda pts, w, h=.0050: self.band(pts, w, h, "glow", step=.005, section=FLAT)
        for q in (1, -1):
            E(D((q * 40, .935), (q * 26, .885), (q * 21, .800), (q * 9, .735), (q * 3, .660)), [(0, .001), (.25, .009), (.6, .013), (1, .010)], .0098)
            E(D((q * 62, .800), (q * 46, .762), (q * 27, .700), (q * 9, .625)), [(0, .001), (.4, .007), (.8, .009), (1, .004)], .0104)
            E(D((q * 6, .560), (q * 13, .455), (q * 10, .350), (q * 19, .235)), [(0, .004), (.4, .007), (1, .001)], .0030)
        E(D((0, .800), (0, .735), (0, .660), (0, .575)), [(0, .001), (.4, .026), (.65, .022), (1, .001)], .0110)
        # belt: a heavy band that dips in front, with a plate over each hip
        self.band(D((-90, .285), (-45, .255), (0, .215), (45, .255), (90, .285)), [(0, .034), (.5, .046), (1, .034)], .0075, section=W); self.band(D((90, .285), (135, .30), (180, .305), (225, .30), (270, .285)), [(0, .034), (.5, .034), (1, .034)], .0070, section=W)
        E(D((0, .245), (0, .215), (0, .180)), [(0, .001), (.5, .024), (1, .001)], .0110)
        M(G((74, .02), (80, .16), (70, .34), (52, .50)), [(0, .030), (.3, .066), (.7, .044), (1, .002)], .0085, section=W); M(G((112, .06), (118, .22), (108, .40)), [(0, .004), (.4, .038), (1, .002)], .0065)
        M(G((74, .06), (80, .20), (70, .36)), [(0, .001), (.4, .009), (1, .001)], .0102, "glow", section=FLAT); M(G((52, .55), (66, .70), (60, .88)), [(0, .001), (.5, .016), (1, .001)], .0045)
        # back: a spine of short plates and a blade over each shoulder blade
        for t in np.linspace(.40, .80, 5):
            self.band(D((172, t + .035), (180, t), (188, t + .035)), [(0, .002), (.5, .030), (1, .002)], .0060)
        M(D((112, .80), (138, .74), (160, .62)), [(0, .002), (.4, .034), (1, .002)], .0055); M(D((104, .58), (132, .53), (160, .43)), [(0, .002), (.4, .020), (1, .001)], .0045)
        self.hem_pipes(.0030)
        S = lambda *a, **k: self.seam(*a, both=True, **k)
        S(D((26, .60), (24, .45), (30, .30), (24, .10))); S(D((60, .60), (62, .45), (66, .33))); self.seam(D((180, .94), (180, .6), (180, .3), (180, .04)))
        S(G((-20, .06), (-40, .3), (-55, .6), (-50, .85))); S(G((20, .08), (30, .4), (22, .8))); S(G((180, .3), (178, .9))); S(D((135, .27), (150, .16), (140, .02)))
        first = len(self.parts)
        self.cape()
        self.wing("l", 1.0, ((1.02, .080, .200, .098, .030, .006, 1.0, "leather", False), (.60, .093, .232, .116, .052, .018, .75, "silver", False), (.14, .104, .290, .138, .105, .078, .35, "leather", True)))
        self.wing("r", -1.0, ((.78, .080, .175, .088, .020, .004, .9, "leather", False), (.32, .088, .180, .098, .035, .012, .55, "silver", False)))
        for p in self.parts[first:]:
            p["gear"] = True
