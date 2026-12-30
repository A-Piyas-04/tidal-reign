"""Hair: scalp cap, layered lock meshes and the strand texture atlas."""
import numpy as np
from PIL import Image
from scipy import ndimage
import meshlib as ml
from rig import unit, smooth
from forms import part, resample, widths, thin_rows

# Hairline height above the eye line (m) by angle from the front (deg).
LINE_F = [(0, .064), (10, .069), (28, .066), (44, .047), (56, .022), (64, -.012), (72, -.028), (79, .006), (100, .012), (112, -.022), (130, -.052), (150, -.068), (180, -.072)]
LINE_M = [(0, .060), (12, .066), (30, .062), (45, .046), (55, .024), (62, -.012), (69, -.036), (77, .004), (100, .012), (113, -.026), (135, -.062), (180, -.080)]


def centre(b, female):
    e = b.parts["eyes"]["v"]; ez = e[e[:, 0] > 0].mean(0)[2]
    m = (np.abs(b.v[:, 0]) < 1e-3) & (b.v[:, 2] > ez + 0.02); y = b.v[m, 1]
    return np.array([0, (y.min() + y.max()) / 2, ez + 0.02]), ez


def hairline(P, b, female):
    """Signed height above the hairline; positive on the scalp."""
    c, ez = centre(b, female); az = np.degrees(np.arctan2(np.abs(P[:, 0]), -(P[:, 1] - c[1])))
    k = np.array(LINE_F if female else LINE_M)
    return P[:, 2] - ez - np.interp(az, k[:, 0], k[:, 1])


class Head:
    """Spherical coordinates over the scalp: azimuth 0 front, + her left; elevation from the ear line."""

    def __init__(self, b, female):
        from textures import groups
        self.b, self.female = b, female
        self.c, self.ez = centre(b, female)
        t, _ = ml.quads_to_tris(b.f, b.uv); G = groups()["ears"]
        ear = np.zeros(len(b.v), bool); ear[G[G < len(b.v)]] = True
        hd = b.weight("head", "neck") > 0.5
        t = t[hd[t].all(1) & ~ear[t].any(1)]
        s = ml.Surface(b.v, t)
        self.az = np.arange(-180, 180, 6.0); self.el = np.arange(-66, 91, 6.0)
        A, E = np.meshgrid(self.az, self.el, indexing="ij"); d = self.dir(A, E).reshape(-1, 3)
        r, _ = s.raycast(np.repeat(self.c[None], len(d), 0), d); r = r.reshape(A.shape)
        bad = np.isnan(r); _, (i, j) = ndimage.distance_transform_edt(np.pad(bad, ((60, 60), (0, 0)), mode="wrap"), return_indices=True)
        r = np.pad(r, ((60, 60), (0, 0)), mode="wrap")[i, j][60:-60]
        self.r = ndimage.gaussian_filter(r, 0.6, mode=("wrap", "nearest"))

    @staticmethod
    def dir(az, el):
        a, e = np.radians(az), np.radians(el)
        return np.stack([np.sin(a) * np.cos(e), -np.cos(a) * np.cos(e), np.sin(e)], -1)

    def radius(self, d):
        az = np.degrees(np.arctan2(d[..., 0], -d[..., 1])); el = np.degrees(np.arcsin(np.clip(d[..., 2] / np.linalg.norm(d, axis=-1), -1, 1)))
        x = (az + 180) / 6; y = np.clip((el + 66) / 6, 0, len(self.el) - 1)
        return ndimage.map_coordinates(np.pad(self.r, ((2, 2), (0, 0)), mode="wrap"), [np.ravel(x) + 2, np.ravel(y)], order=1, mode="nearest").reshape(np.shape(az))

    def at(self, az, el, off=0.0):
        d = self.dir(np.asarray(az, float), np.asarray(el, float))
        return self.c + d * (self.radius(d) + off)[..., None]

    def el_line(self, az, extra=0.0):
        """Elevation of the hairline at an azimuth."""
        els = np.linspace(-60, 85, 146); p = self.at(np.full(146, az), els)
        h = hairline(p, self.b, self.female); return els[np.argmax(h > extra)]


class Hair:
    def __init__(self, b, female, seed=5):
        self.h = Head(b, female); self.b = b; self.rng = np.random.default_rng(seed); self.parts = []
        self.wh = np.zeros(len(b.names)); self.wh[b.i("head")] = 1
        self.cap()
        (self.updo if female else self.tousled)()

    def add(self, v, f, uv, n, color, material="hair", w=None):
        self.parts.append(part(v, f, uv, material, w=np.repeat(self.wh[None], len(v), 0) if w is None else w(v), n=n, color=color))

    def cap(self):
        """Hair-coloured skin just above the scalp, strands following the comb direction."""
        b, h = self.b, self.h; t, _ = ml.quads_to_tris(b.f, b.uv)
        hl = hairline(b.v, b, h.female); hd = b.weight("head", "neck") > 0.5
        from textures import groups
        G = groups()["ears"]; ear = np.zeros(len(b.v), bool); ear[G[G < len(b.v)]] = True
        fld = np.where(hd, hl - 0.0025, -1.0)  # the painted hairs reach further than the cap
        t = t[hd[t].all(1) & ~ear[t].any(1)]
        v, t, _, (n,), f = ml.cut(b.v, t, np.zeros((len(t), 3, 2)), fld, (ml.normals(b.v, ml.quads_to_tris(b.f, b.uv)[0]),))
        keep = (f[t] >= -1e-9).all(1) & (f[t].max(1) > 0); t, (v, n, f), _ = ml.compact(t[keep], v, n, f)
        lift = 0.0012 + 0.004 * smooth(0, 0.03, f)
        if not h.female:  # a full under-layer: nothing shows through between the lifted locks
            top = smooth(h.c[2] + 0.030, h.c[2] + 0.085, v[:, 2]); lift = lift + smooth(0.012, 0.045, f) * (0.003 + 0.007 * top)
            crown = np.degrees(np.arccos(np.clip(unit(v - h.c) @ unit(h.at(170, 66.0) - h.c), -1, 1))); lift = lift + 0.011 * smooth(48, 20, crown)  # fills the arch below the whorl
        v = v + unit(n) * lift[:, None]
        pole = h.at(180, 34.0) if h.female else h.at(170, 62.0)
        ax = unit(pole - h.c); d = unit(v - h.c); ang = np.arccos(np.clip(d @ ax, -1, 1))
        e1 = unit(np.cross(ax, [1.0, 0, 0])); e2 = np.cross(ax, e1)
        phi = np.arctan2(d @ e2, d @ e1) / (2 * np.pi)
        # split triangles that cross the wrap
        uv = np.stack([phi, ang / np.pi], 1)[t]; w = uv[:, :, 0].max(1) - uv[:, :, 0].min(1) > 0.5
        uv[w, :, 0] = np.where(uv[w, :, 0] < 0, uv[w, :, 0] + 1, uv[w, :, 0])
        uv = np.stack([uv[:, :, 0] * 14, uv[:, :, 1] * 2.2], -1)
        t2, u2, (v2, n2, f2), _ = ml.split_uv(t, uv, v, unit(n), f)
        col = np.tile([0.70, 1.0, 0.8, 0.0], (len(v2), 1)); col[:, 1] = smooth(0.0, 0.020, f2)
        self.parts.append(part(v2, t2, u2, "hair_cap", w=np.repeat(self.wh[None], len(v2), 0), n=n2, color=col))

    # -- locks ---------------------------------------------------------------
    def lock(self, c, width, up=None, lane=None, arch=0.32, shade=1.0, flex=0.0, segs=None, twist=0.0, soft=0.55, n=None, w=None):
        """A curved strip along polyline c. width: profile; up: outward normals."""
        follow = w; segs = segs or max(6, int(np.linalg.norm(np.diff(c, axis=0), axis=1).sum() / 0.0195))
        c = resample(c, segs + 1); s = np.linspace(0, 1, segs + 1)
        d = unit(c - self.h.c) if up is None else (up if len(up) == segs + 1 else resample(up, segs + 1))
        t = unit(np.gradient(c, axis=0)); d = unit(d - t * (d * t).sum(1, keepdims=True)); side = np.cross(t, d)
        if twist:
            a = (twist * s)[:, None]; side, d = side * np.cos(a) + d * np.sin(a), d * np.cos(a) - side * np.sin(a)
        w = widths(segs + 1, width); q = np.linspace(-1, 1, 5)
        v = c[:, None] + side[:, None] * (q[None, :, None] * w[:, None, None] / 2) - d[:, None] * ((q ** 2)[None, :, None] * w[:, None, None] * arch)
        nn = unit(d[:, None] + side[:, None] * (q[None, :, None] * arch * 2.0))
        if soft:
            nn = unit(nn * (1 - soft) + unit(v - self.h.c - [0, 0, 0.0]) * soft)
        lane = self.rng.integers(0, 3) if lane is None else lane
        flip = 1 if self.rng.random() < 0.5 else -1
        u = lane * 0.25 + 0.125 + flip * q * 0.121
        uv = np.stack([np.tile(u, segs + 1), np.repeat(1 - s, 5)], 1)
        tone = 0.8 + 0.4 * self.rng.random()
        rootdark = 0.55 + 0.45 * smooth(0, 0.35, s)
        col = np.stack([np.repeat(shade * rootdark, 5) * np.tile(1 - 0.18 * q ** 2, segs + 1), np.repeat(s, 5), np.full((segs + 1) * 5, tone / 1.25),
                        np.repeat(flex * s ** 1.7, 5)], 1)
        k = thin_rows(v, 0.0011 if flex < .9 else 0.00025); pick = lambda a: a.reshape(segs + 1, 5, -1)[k].reshape(len(k) * 5, -1)
        self.add(pick(v), _strip(len(k), 5), pick(uv), pick(nn), pick(col), w=follow)

    def tube(self, c, rad, frame_up, lane=0, closed=True, shade=1.0, reps=3.0, squash=0.8, sides=6):
        m = len(c); t = unit(np.roll(c, -1, 0) - np.roll(c, 1, 0)) if closed else unit(np.gradient(c, axis=0))
        d = unit(frame_up - t * (frame_up * t).sum(1, keepdims=True)); side = np.cross(t, d)
        a = np.linspace(0, 2 * np.pi, sides + 1); r = np.broadcast_to(rad, (m,))
        k = m + 1 if closed else m; ii = np.arange(k) % m
        off = side[ii][:, None] * np.cos(a)[None, :, None] + d[ii][:, None] * np.sin(a)[None, :, None] * squash
        v = c[ii][:, None] + off * r[ii][:, None, None]; nn = unit(side[ii][:, None] * np.cos(a)[None, :, None] * squash + d[ii][:, None] * np.sin(a)[None, :, None])
        u = lane * 0.25 + 0.125 + (np.abs(np.linspace(-1, 1, sides + 1)) * 2 - 1) * 0.118
        vv = 0.90 - 0.42 * np.abs(((np.arange(k) / (k - 1) * reps) % 2) - 1)
        uv = np.stack([np.tile(u, k), np.repeat(vv, sides + 1)], 1)
        depth = np.tile(0.45 + 0.55 * np.clip(np.sin(a), 0, 1) ** 0.8, k) * shade
        col = np.stack([depth, np.full_like(depth, .35), np.full_like(depth, .8), np.zeros_like(depth)], 1)
        g = v; ids = thin_rows(g, 0.0016); pick = lambda a: a.reshape(k, sides + 1, -1)[ids].reshape(len(ids) * (sides + 1), -1)
        v, nn, uv, col = pick(v), pick(nn), pick(uv), pick(col); f = _strip(len(ids), sides + 1)
        if (np.cross(v.reshape(-1, 3)[f[:, 1]] - v.reshape(-1, 3)[f[:, 0]], v.reshape(-1, 3)[f[:, 2]] - v.reshape(-1, 3)[f[:, 0]]) * nn.reshape(-1, 3)[f[:, 0]]).sum() < 0:
            f = f[:, ::-1]
        self.add(v.reshape(-1, 3), f, uv, nn.reshape(-1, 3), col)

    def path(self, *pts, wave=0.0, waves=1.5):
        """Curve through (azimuth, elevation, offset) points."""
        p = np.array(pts, float); q = self.h.at(p[:, 0], p[:, 1], p[:, 2])
        from forms import spline
        c = spline(q, 60)
        if wave:
            s = np.linspace(0, 1, 60); t = unit(np.gradient(c, axis=0)); side = np.cross(t, unit(c - self.h.c))
            c = c + side * (wave * np.sin(s * waves * 2 * np.pi + self.rng.random() * 6.3) * smooth(0, .3, s))[:, None]
        return c

    def grow(self, az, el, heading, length, off0, off1, curl=0.0, flick=0.0, n=16, wave=0.0):
        """Comb a lock over the head. heading: degrees from straight down, + towards her left.
        curl: degrees of heading change over its length; flick: extra lift at the tip."""
        d = self.h.dir(az, el); out = []; step = length / n; ph = self.rng.random() * 6.28
        for i in range(n + 1):
            s = i / n; off = off0 + (off1 - off0) * smooth(0, 0.6, s) + flick * s ** 3
            r = self.h.radius(d) + off; out.append(self.h.c + d * r)
            down = np.array([0, 0, -1.0]) - d * -d[2]; ln = np.linalg.norm(down)
            down = down / ln if ln > 0.05 else unit(np.array([d[0], d[1], 0]) + [0, 1e-6, 0])
            left = np.cross(d, down)
            a = np.radians(heading + curl * s + wave * np.sin(s * 5.6 + ph)); d = unit(d + (down * np.cos(a) - left * np.sin(a)) * step / r)
        return np.array(out)

    # -- styles --------------------------------------------------------------
    def updo(self):
        from heroine import strand_weights
        h, r = self.h, self.rng; J = lambda k: r.uniform(-k, k)
        base = (180, 35)
        # combed-back layers from the hairline to the bun, low layer first
        for layer, (count, lift, wd) in enumerate(((30, .004, .034), (24, .010, .030), (17, .016, .024))):
            for i in range(count):
                az = -168 + 336 * (i + 0.5 * (layer % 2)) / count + J(3)
                if abs(az) < 26 + layer * 6:
                    continue
                e0 = h.el_line(az) + 3.0 + layer * 5 + J(2.2)
                sgn = np.sign(az); far = abs(az)
                k = np.linspace(0, 1, 5)
                a1 = sgn * (far + (180 - far) * smooth(0, 1, k * 0.96)); top = 34 * np.exp(-((far - 40) / 40) ** 2)
                e1 = e0 + (base[1] - e0) * k + top * np.sin(np.pi * k) + J(3)
                a1[-1] = sgn * 172
                of = lift + np.array([-.002, .004, .006, .006, .004])
                self.lock(self.path(*zip(a1, e1, of)), [(0, wd * .06), (.07, wd * .5), (.3, wd), (.7, wd * .8), (1, wd * .5)], shade=.62 + .19 * layer, flex=0, soft=.45)
        # crown: swept straight back over the top
        for i in range(17):
            a = -64 + 128 * i / 16
            c = h.at(a, h.el_line(a) + 3)
            self.lock(self.path((a, h.el_line(a) + 3, .004), (a * 1.05, 58 + J(3), .017), (a * 1.3 + 0, 78, .020), (180 - a * .55, 70, .019), (180 - a * .35, 49, .014)),
                      [(0, .022), (.3, .032), (.7, .030), (1, .018)], shade=.85, soft=.4)
        # parted swoops framing the forehead
        part_az = 9
        for sd in (1, -1):
            for i in range(9):
                k = i / 8; e0 = 41 + 40 * k
                self.lock(self.path((part_az, e0, .010 + .004 * k), (part_az + sd * (15 + 6 * k), e0 + 3 + J(1), .024), (part_az + sd * (36 + 8 * k), 31 + 30 * k, .024),
                                    (sd * (64 + 6 * k), 11 + 30 * k + J(1.5), .017 + .002 * k), (sd * 100, 16 + 24 * k, .016), (sd * 140, 28 + 18 * k, .014), (sd * 171, 37 + 8 * k, .010)),
                          [(0, .010), (.15, .025), (.5, .030), (.85, .022), (1, .014)], shade=1.0, soft=.35, arch=.38)
            for i in range(5):  # finer strands on top break up the shapes
                k = r.random(); e0 = 42 + 36 * k
                self.lock(self.path((part_az, e0, .012), (part_az + sd * 18, e0 + 4, .0245), (part_az + sd * 42, 34 + 28 * k, .0245), (sd * 72, 14 + 28 * k, .0185), (sd * 125, 27 + 14 * k, .0165), (sd * 168, 37, .010)),
                          [(0, .004), (.3, .010), (.7, .009), (1, .003)], lane=2, shade=1.12, soft=.3)
        for sd in (1, -1):  # rooted along the forehead, swept up and aside
            for i in range(15):
                a0 = part_az + sd * (1.0 + 3.5 * i) + J(.8); e0 = h.el_line(a0) + 2.6 + J(1.6)
                self.lock(self.path((a0, e0, .0008), (a0 + sd * 5, e0 + 7 - .2 * i, .008), (a0 + sd * 20, e0 + 10 - .8 * i, .019), (a0 + sd * 44, max(e0 - 6 - .75 * i, 14), .018), (sd * 104, 19 + .5 * i, .014), (sd * 150, 32, .011)),
                          [(0, .001), (.05, .006), (.16, .017), (.5, .020), (1, .010)], lane=1, shade=.92, soft=.4)
        # loose face-framing strands
        for sd in (1, -1):
            for (a0, e0, wd, ln, o) in ((26, 40, .0074, 0, .0), (33, 38, .0050, -.02, .006), (52, 26, .0058, -.035, .004), (20, 42, .0030, .015, .010), (42, 31, .0034, .010, .002)):
                top = h.at(part_az + sd * 4, 50, .016); a = h.at(sd * a0, e0, .026 + o); bb = h.at(sd * (a0 + 26), 6, .018 + o)
                cc = h.at(sd * (a0 + 32), -18, .012 + o); e = h.ez
                dd = np.array([sd * (.066 + o + J(.004)), cc[1] - .002 + J(.006), e - .088 - ln * .7]); ee = np.array([sd * (.050 + o + J(.008)), dd[1] - .012, e - .122 - ln * .7])
                from forms import spline
                c = spline(np.array([top, a, bb, cc, dd, ee]), 60); s = np.linspace(0, 1, 60)
                c[:, 0] += sd * .006 * np.sin(s * 9 + a0) * s; c[:, 1] += .005 * np.sin(s * 7 + a0 * 2) * s
                up = unit(np.stack([np.full(60, sd * 1.0), np.full(60, -.6), np.zeros(60)], 1))
                self.lock(c, [(0, wd * .5), (.3, wd), (.7, wd * .75), (.9, wd * .3), (1, .0004)], up=up, lane=2, flex=.45, segs=44, soft=.25, twist=J(.5), w=lambda v, sd=sd: strand_weights(self.b, v, sd))
        for i in range(26):  # fine short hair at the nape
            a = 180 + (i - 12.5) * 5.2 + J(3)
            self.lock(self.grow(a, h.el_line(a if a <= 180 else a - 360) + 4, J(22), .016 + r.random() * .020, .0015, .003, J(40), .002), [(0, .0004), (.25, .0030), (.7, .0018), (1, .0003)], lane=2, flex=.8, soft=.2, segs=10)
        self.bun()

    def bun(self):
        h, r = self.h, self.rng
        out = unit(np.array([0, 1, .62])); B = h.at(180, 36, 0.024); e1 = np.array([1.0, 0, 0]); e2 = np.cross(out, e1); e2 = e2 if e2[2] > 0 else -e2
        th = np.linspace(0, 2 * np.pi, 84, endpoint=False)
        def ring(R, depth, amp, bump, m, ph, rad, shade, lane, sy=1.16):
            a = m * th + ph; rr = R + amp * np.sin(a); z = depth + bump * np.sin(2 * a)
            radial = np.cos(th)[:, None] * e1 + np.sin(th)[:, None] * e2 * sy
            c = B + radial * rr[:, None] + out * z[:, None]
            up = unit(radial * .75 + out * .9)
            self.tube(c, rad * (1 + .10 * np.sin(a * 2 + 1)), up, lane=lane, shade=shade, reps=8, squash=.82)
        for k in range(3):  # braided outer coil
            ring(.0450, .008, .0140, .0085, 4, 2 * np.pi * k / 3, .0185, .92, k)
        for k in range(2):  # inner twist
            ring(.0205, .034, .0085, .0070, 3, np.pi * k, .0155, 1.0, k)
        ring(.0050, .047, .002, .001, 2, .6, .0125, 1.05, 1)
        for i in range(12):
            a = 2 * np.pi * i / 12 + r.uniform(-.2, .2); rad = lambda x: np.cos(x) * e1 + np.sin(x) * e2 * 1.16
            c = np.array([B + rad(a) * .070 + out * -.006, B + rad(a + .25) * .070 + out * .020, B + rad(a + .55) * .052 + out * .038, B + rad(a + .95) * .030 + out * .050, B + rad(a + 1.5) * .012 + out * .054])
            from forms import spline
            c = spline(c, 40); self.lock(c, [(0, .006), (.4, .019), (1, .006)], up=unit(c - B + out * .01), lane=i % 3, shade=1.05, soft=0, arch=.42, segs=12)
        for i in range(10):
            a = 2 * np.pi * i / 10 + r.uniform(-.3, .3); rad = lambda x: np.cos(x) * e1 + np.sin(x) * e2 * 1.16
            lift = r.uniform(.004, .014)
            c = np.array([B + rad(a) * .055, B + rad(a + .5) * (.068 + lift) + out * .010, B + rad(a + 1.0) * (.070 + lift) + out * .020, B + rad(a + 1.5) * (.058 + lift * .3) + out * .032])
            from forms import spline
            c = spline(c, 40); self.lock(c, [(0, .002), (.5, .0055), (1, .001)], up=unit(c - B), lane=2, shade=1.1, soft=0, segs=14, flex=.15)

    def tousled(self):
        """Loose wavy layers: swept back over open ears, lapping down to a flicked nape, high top from a side parting."""
        h, r = self.h, self.rng; J = lambda k: r.uniform(-k, k)
        L = lambda az: h.el_line(((az + 180) % 360) - 180); lane = lambda: int(r.integers(0, 2))
        W = lambda w, tip=.05: [(0, w * .10), (.10, w * .55), (.32, w), (.62, w * .76), (.86, w * .34), (1, w * tip)]
        # nape to crown; near the ears the locks run backwards instead of down
        # first number: how far up from the hairline to the crown the row starts
        for row, (up, n, ln, wd, o0, o1, fl, sh, a0) in enumerate(((0, 17, .026, .019, .002, .005, .004, .78, 112), (.06, 17, .040, .024, .004, .010, .012, .84, 110), (.15, 16, .056, .028, .007, .015, .017, .92, 108), (.26, 17, .064, .029, .012, .020, .016, .98, 98),
                                                                   (.38, 16, .070, .030, .016, .024, .015, 1.02, 90), (.51, 15, .070, .031, .019, .027, .015, 1.04, 86), (.65, 13, .068, .031, .022, .030, .015, 1.05, 86), (.79, 11, .066, .031, .024, .032, .014, 1.06, 86))):
            for i in range(n):
                az = a0 + (360 - 2 * a0) * (i + .5 * (row % 2)) / (n - .5) + J(3.5); a = az if az <= 180 else az - 360
                sd = 1 if a > 0 else -1; side = np.clip((158 - abs(a)) / 60, 0, 1); cu = J(1)
                self.lock(self.grow(a, L(a) + up * (78 - L(a)) + J(1.8), -sd * 78 * side ** .8 + J(12) - 16 * cu, ln * r.uniform(.8, 1.2), o0, o1, curl=50 * cu + sd * 16 * side, flick=fl * r.uniform(.3, 1.5), wave=r.uniform(10, 24)),
                          W(wd * r.uniform(.75, 1.15)), lane=lane(), shade=sh * r.uniform(.9, 1.1), flex=.2, soft=.22, arch=.36)
        # finer strands over the back give the eye something to follow
        for i in range(46):
            a = 95 + 170 * r.random(); a = a if a <= 180 else a - 360; sd = 1 if a > 0 else -1; side = np.clip((158 - abs(a)) / 60, 0, 1)
            self.lock(self.grow(a, L(a) + 14 + 48 * r.random(), -sd * 78 * side + J(22), .045 + .03 * r.random(), .014, .024, curl=J(60), flick=.010 + .012 * r.random(), wave=22), [(0, .001), (.3, .0085), (.7, .006), (1, .0006)], lane=2, shade=1.2, flex=.3, soft=.15, arch=.3)
        # sides: from the temple straight back above the ear, tips lifting off
        for sd in (1, -1):
            for row in range(4):
                for i in range(6):
                    a = sd * (47 + 6.2 * i + 3 * (row % 2)) + J(1.5); e0 = max(L(a) + 7, L(sd * 98) + 3) + 8.5 * row; cu = J(1)
                    self.lock(self.grow(a, e0, -sd * (108 - 3 * i) + J(6), (.050 + .008 * row) * r.uniform(.85, 1.2), .003 + .004 * row, .009 + .005 * row, curl=sd * 30 + 16 * cu, flick=.002 + .007 * r.random(), wave=14), W((.015 + .003 * row) * r.uniform(.85, 1.2)), lane=lane(), shade=.84 + .07 * row, flex=.15, soft=.3, arch=.34)
            for i in range(3):  # short sideburn in front of the ear
                a = sd * (62 + 3.6 * i); self.lock(self.grow(a, L(a) + 7, -sd * 14, .022, .0016, .0022), W(.009), lane=1, shade=1.0, soft=.5, arch=.2)
        # crown whorl joining top and back
        for i in range(15):
            a = 92 + 176 * i / 14 + J(5); a = a if a <= 180 else a - 360
            self.lock(self.grow(a, 72 + J(4), J(22) + 10, .078, .022, .029, curl=J(50), flick=.014 + J(.008), wave=18), W(.032), lane=lane(), shade=1.05, flex=.2, soft=.25, arch=.38)
        # top: rooted along a parting on his left, lifted and thrown across to his right
        part_az = 24
        for row in range(5):
            for i in range(5):
                k = i / 4; e0 = 44 + 9 * row; a0 = part_az - 2 - 3 * i
                end = -18 - 62 * k - 5 * row + J(4); drop = 24 - 20 * k + 9 * row + J(3); lift = .032 + .004 * row
                self.lock(self.path((a0, e0 - 4 + 3 * i, .004), (a0 - 8 - 6 * k, min(e0 + 12, 82), lift), (a0 - 24 - 26 * k, min(48 + 7 * row, 80), lift + .005), (end * .80, drop + 14, lift - .002), (end, drop, lift - .011 + J(.003))),
                          [(0, .024), (.3, .044), (.65, .036), (.88, .017), (1, .002)], lane=lane(), shade=.84 + .05 * row, flex=.25, soft=.28, arch=.36)
        # top, swept back towards the crown
        for i in range(8):
            a = part_az + 14 - 13 * i; tgt = -150 + 32 * i if i > 3 else 178 - 12 * i
            tgt = {0: 118, 1: 140, 2: 162, 3: 180, 4: -165, 5: -145, 6: -128, 7: -112}[i]
            p = [h.at(a, 50, .010), h.at(a, 66, .034), h.c + unit(h.at(a, 80, 0) - h.c + (h.at(tgt, 80, 0) - h.c) * .7) * (np.linalg.norm(h.at(a, 82, .038) - h.c)), h.at(tgt, 72, .034), h.at(tgt, 54 + J(5), .028)]
            from forms import spline
            self.lock(spline(np.array(p), 60), [(0, .020), (.35, .048), (.7, .040), (1, .001)], lane=lane(), shade=1.05, flex=.15, soft=.3, arch=.34)
        # short side of the parting
        for row in range(3):
            for i in range(4):
                a0 = part_az + 2 + 3 * i; k = i / 3; e0 = 45 + 11 * row
                self.lock(self.path((a0, e0, .004), (a0 + 9, e0 + 7, .026 + .003 * row), (a0 + 24 + 8 * k, 32 + 9 * row, .026 + .003 * row), (a0 + 38 + 14 * k, 13 + 9 * row - 6 * k + J(3), .016 + .002 * row)),
                          [(0, .020), (.35, .040), (.7, .030), (1, .002)], lane=lane(), shade=.84 + .06 * row, flex=.2, soft=.3, arch=.36)
        # forehead: roots hidden under short upswept hair, then a few locks that fall to the brow
        for i in range(20):
            a0 = part_az + 26 - 4.6 * i + J(.8); e0 = h.el_line(a0) + 2.6 + J(1.8); sd = 1 if a0 > part_az else -1
            self.lock(self.path((a0, e0, .0008), (a0 + sd * 3, e0 + 9, .012), (a0 + sd * 14, e0 + 17, .024), (a0 + sd * 32, e0 + 12, .026)), [(0, .0006), (.10, .0035), (.34, .017), (.8, .020), (1, .004)], lane=1, shade=.80, soft=.4, arch=.3)
        for a1, e1, w in ((-12, 7, .017), (-24, 0, .024), (-37, -4, .024), (-50, -9, .020), (46, 0, .022), (36, 9, .015), (4, 15, .011)):
            sd = np.sign(a1 - part_az); k = .62 if sd > 0 else 1.0
            self.lock(self.path((part_az + sd * 2, 48, .008), (part_az + (a1 - part_az) * .35, 56, .036 * k), (part_az + (a1 - part_az) * .75, 38, .037 * k), (a1, e1 + 11, .028 * k), (a1 + sd * 3, e1, .018 * k)), [(0, .010), (.4, w), (.72, w * .8), (.9, w * .35), (1, .0018)], lane=lane(), shade=1.08, flex=.5, soft=.22, arch=.40)


def _strip(rows, cols):
    i, j = np.meshgrid(np.arange(rows - 1), np.arange(cols - 1), indexing="ij"); a = (i * cols + j).ravel()
    return np.concatenate([np.stack([a, a + 1, a + cols + 1], 1), np.stack([a, a + cols + 1, a + cols], 1)])


def atlas(out, S=1024):
    """Four lanes of strands, root at the top. R strand brightness, G strand id, B depth, A coverage."""
    ss = 2; W = S * ss; H = S; lane = W // 4
    rng = np.random.default_rng(4)
    hgt = np.zeros((H, W)); bri = np.zeros((H, W)); ids = np.zeros((H, W)); cov = np.zeros((H, W))
    y = np.arange(H) / (H - 1)  # 0 root, 1 tip
    for l in range(4):
        n = (190, 170, 95, 26)[l]; layers = 3 if l < 2 else 2
        for layer in range(layers):
            depth = (layer + 1) / layers
            for i in range(n):
                x0 = rng.uniform(-.97, .97); tip = rng.uniform(.60, 1.0) if l < 2 else rng.uniform(.70, 1.0)
                if layer == 0 and l < 2:
                    tip = rng.uniform(.55, .82)
                conv = (1 - .58 * smooth(.35, 1.0, y) * (1 if l < 3 else .3)); wob = .012 * np.sin(y * rng.uniform(4, 11) + rng.uniform(0, 6)) + .006 * np.sin(y * rng.uniform(15, 30) + rng.uniform(0, 6))
                x = (l + .5 + .485 * np.clip(x0 * conv + wob, -1, 1)) * lane
                rad = rng.uniform(1.6, 3.6) * (1 if l < 3 else .8) * np.clip((tip - y) / .22, 0, 1) ** .7
                b = np.clip(rng.normal(.55, .2), .1, 1) * (.55 + .45 * depth); sid = rng.random()
                for o in range(-4, 5):
                    xi = np.round(x).astype(int) + o; q = (xi - x) / np.maximum(rad, 1e-3)
                    ok = (np.abs(q) < 1) & (rad > .35) & (xi >= l * lane) & (xi < (l + 1) * lane)
                    zz = depth * 3 + np.sqrt(np.clip(1 - q ** 2, 0, 1)) * 1.4 + sid * .8
                    r_ = np.where(ok)[0]; c_ = xi[ok]; up = zz[ok] > hgt[r_, c_]
                    r_, c_ = r_[up], c_[up]
                    hgt[r_, c_] = zz[ok][up]; bri[r_, c_] = b * (.6 + .4 * np.sqrt(np.clip(1 - q[ok][up] ** 2, 0, 1))); ids[r_, c_] = sid; cov[r_, c_] = 1
    dn = lambda a: a.reshape(H, S, ss).mean(2)
    from raster import normal_map
    c = dn(cov); k = np.maximum(c, 1e-3)
    d, (iy, ix) = ndimage.distance_transform_edt(cov < .5, return_indices=True)
    bri, ids, hf = bri[iy, ix], ids[iy, ix], hgt[iy, ix]
    img = np.stack([dn(bri), dn(ids), dn(hf) / hf.max(), c], -1)
    Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(f"{out}/hair_strands.png")
    nm = normal_map(ndimage.gaussian_filter(dn(hf), (1.5, .5)), .9); nm[..., 1] = .5 + (nm[..., 1] - .5) * .3
    Image.fromarray((np.clip(nm, 0, 1) * 255 + .5).astype(np.uint8)).save(f"{out}/hair_normal.png")
    print("wrote hair atlas")
