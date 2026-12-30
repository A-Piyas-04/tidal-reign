"""Her body details, soft-body bones and both costumes.

hero_female       the wave guardian suit (primary)
hero_female_tide  the same armour with a flowing cut-out at the waist

The armour follows the design sheet in temp/prompt: every wave is written down
as centre points (x, y, width) in sheet pixels and laid on the body from the
front or the back. Sheet scale: 1 pixel is 1.47 mm.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator
import meshlib as ml
from rig import unit, smooth, fair
from forms import *
from build_hero import Hero, INTERP, _grid, _circ_smooth

PX = 0.00147
SIDES = (("l", 1.0), ("r", -1.0))

# Outline of the figure on the sheet: y, left edge, right edge.
TORSO_F = [(335, 201, 375), (345, 200, 378), (360, 200, 380), (380, 206, 377), (400, 214, 368), (420, 221, 359), (440, 227, 352), (460, 227, 351), (480, 217, 358),
           (500, 205, 372), (520, 194, 385), (540, 186, 394), (560, 177, 401), (580, 170, 407), (600, 166, 411), (620, 163, 414), (640, 162, 416)]
TORSO_B = [(335, 829, 992), (370, 829, 992), (380, 829, 990), (400, 836, 984), (420, 844, 976), (440, 850, 971), (450, 851, 970), (460, 851, 971), (480, 843, 980), (500, 832, 990),
           (520, 815, 1002), (540, 805, 1012), (560, 798, 1019), (580, 792, 1026), (600, 786, 1032), (620, 783, 1036), (640, 781, 1038)]
LEG_F = [(640, 162, 284), (660, 162, 281), (680, 163, 277), (700, 164, 271), (720, 165, 266), (740, 167, 261), (760, 169, 257), (780, 171, 252), (800, 172, 247), (820, 172, 243), (840, 170, 238),
         (860, 168, 233), (880, 163, 226), (900, 156, 218), (920, 149, 215), (940, 143, 214), (960, 139, 213), (980, 137, 210), (1000, 137, 205)]
LEG_B = [(640, 919, 1037), (660, 921, 1037), (680, 924, 1037), (700, 929, 1036), (720, 933, 1035), (740, 938, 1033), (760, 943, 1031), (780, 948, 1029), (800, 953, 1027), (820, 958, 1026), (840, 961, 1027),
         (860, 966, 1030), (880, 973, 1035), (900, 980, 1040), (920, 983, 1047), (940, 984, 1052), (960, 985, 1057), (980, 989, 1060), (1000, 994, 1062), (1020, 998, 1064)]
BOOT_F = [(990, 136, 204), (1020, 136, 201), (1050, 138, 189), (1100, 140, 181), (1150, 140, 179), (1175, 138, 177)]
# The back of a boot is drawn on her left leg; mirrored here so that every boot point means her right leg.
BOOT_B = [(990, 754, 825), (1020, 755, 822), (1050, 757, 815), (1100, 759, 804), (1150, 757, 803), (1175, 753, 803)]


class Sheet:
    """Lays points of the design sheet on the body."""

    def __init__(self, hero, waist, armpit):
        self.h = hero
        self.z = PchipInterpolator(*zip(*sorted([(1245, 0.0), (1165, .112), (1000, .354), (870, hero.b.p("calf_r")[2]), (640, hero.crotch), (450, waist), (335, armpit), (253, armpit + .124), (200, armpit + .205)])))
        self.zone = {}

    def add(self, name, front, back, surf, mirror_back=False):
        """A part of the figure with its outline on the sheet and its surface in 3D."""
        zz = np.linspace(surf.v[surf.t][:, :, 2].min(), surf.v[surf.t][:, :, 2].max(), 160)[1:-1]
        lo, hi = np.array([_slice(surf, z) for z in zz]).T; ok = np.isfinite(lo)
        self.zone[name] = (np.array(front, float), np.array(back, float), surf, zz[ok], lo[ok], hi[ok], mirror_back)

    def at(self, zone, view, x, y):
        """Surface points for sheet points of one zone. view: F or B."""
        front, back, surf, zz, lo, hi, flip = self.zone[zone]
        x, y = np.asarray(x, float), np.asarray(y, float); z = self.z(y); o = front if view == "F" else back
        a, b = np.interp(y, o[:, 0], o[:, 1]), np.interp(y, o[:, 0], o[:, 2]); s = np.clip((2 * x - a - b) / (b - a), -.985, .985)
        if view == "B" and not flip:
            s = -s
        if zone == "torso":  # above the armpits the outline is hidden by the arms
            z0 = np.clip(z, None, self.z(337))
        else:
            z0 = z
        l, r = np.interp(z0, zz, lo), np.interp(z0, zz, hi); X = (l + r) / 2 + s * (r - l) / 2
        if zone == "torso":  # shoulder and strap: true to scale from the middle line
            X = X + ((x - 288 if view == "F" else 911 - x) * PX * self.h.k - X) * smooth(345, 312, y)
        d = 1.0 if view == "F" else -1.0
        t, _ = surf.raycast(np.stack([X, np.full_like(X, -d), z], 1), np.tile([0, d, 0.0], (len(X), 1)), last=False)
        return np.stack([X, -d + d * t, z], 1)

    def path(self, zone, **views):
        """Joined points and widths. Each view holds (x, y, width in pixels); F comes first unless written second."""
        pts, w = [], []
        for view, seq in views.items():
            q = np.array(seq, float); p = self.at(zone, view[0], q[:, 0], q[:, 1]); ok = np.isfinite(p).all(1); pts.append(p[ok]); w.append(q[ok, 2] * PX)
        return np.concatenate(pts), np.concatenate(w)


def _slice(surf, z):
    a = surf.v[surf.t]; out = []
    for i, j in ((0, 1), (1, 2), (2, 0)):
        p, q = a[:, i], a[:, j]; m = (p[:, 2] - z) * (q[:, 2] - z) < 0
        k = (z - p[m, 2]) / (q[m, 2] - p[m, 2]); out.append(p[m, 0] + (q[m, 0] - p[m, 0]) * k)
    out = np.concatenate(out); return (out.min(), out.max()) if len(out) else (np.nan, np.nan)


def sculpt_lines(b):
    """Anatomy lines on the skin: name -> polyline. Used for sculpting and for the painted relief."""
    from rig import NBODY  # noqa: F401  (the body mesh only)
    t, _ = ml.quads_to_tris(b.f, b.uv); ok = b.weight("upperarm", "lowerarm", "hand", "head") < 0.75; s = ml.Surface(b.v, t[ok[t].all(1)])
    def lay(pts, d=(0, 1, 0)):
        p = np.array(pts, float); d = unit(np.array(d, float)); h, _ = s.raycast(p - d, np.tile(d, (len(p), 1)), last=False); q = p - d + d * h[:, None]
        return spline(finite(q), step=.004)
    c, sh = b.p("clavicle_l"), b.p("upperarm_l"); out = {}
    for sd in (1, -1):
        tag = "l" if sd > 0 else "r"; x = np.array([.017, .040, .065, .090, .115, .138]); z = c[2] + np.array([.014, .018, .019, .023, .028, .028])
        out["clavicle_" + tag] = lay(np.stack([x * sd, np.full(6, -.055), z], 1), (0, 1, -.35))
        # the neck tendon runs from behind the ear to the notch
        n = b.p("neck_01")[2]; out["tendon_" + tag] = lay(np.stack([np.array([.012, .021, .034, .047]) * sd, np.full(4, -.045), [c[2] + .018, n - .025, n + .020, n + .058]], 1), (-sd * .2, 1, 0))
    m = np.array([[0, 0, z] for z in np.linspace(c[2] - .02, c[2] - .10, 5)]); out["sternum"] = lay(m)
    return out


def shape_skin(b):
    """Collar bones, notch and hollows, pressed gently into the body mesh."""
    from scipy.spatial import cKDTree
    t, _ = ml.quads_to_tris(b.f, b.uv); n = ml.normals(b.v, t); lines = sculpt_lines(b); d = np.zeros(len(b.v))
    ok = (b.weight("head") < .3) & (b.v[:, 1] < .03)
    for tag in "lr":
        c = lines["clavicle_" + tag]; k, i = cKDTree(c).query(b.v); s = np.linspace(0, 1, len(c))[i]; fade = smooth(0, .08, s) * smooth(1.0, .75, s)
        up = b.v[:, 2] - c[i, 2]
        d += .0045 * np.exp(-(k / .0095) ** 2) * fade
        d -= .0050 * np.exp(-((up - .021) / .011) ** 2 - ((k - .021) / .016) ** 2) * fade * (up > 0)
        d -= .0022 * np.exp(-((up + .022) / .012) ** 2 - ((k - .022) / .016) ** 2) * fade * (up < 0)
    notch = np.array([0, lines["sternum"][0][1], b.p("clavicle_l")[2] + .016]); d -= .0045 * np.exp(-(np.linalg.norm(b.v - notch, axis=1) / .012) ** 2)
    b.v = b.v + n * (d * ok * 1.25)[:, None]


def shape_nose(b):
    """A soft, rounded tip and a full strip between the nostrils instead of a keel."""
    from rig import laplace
    e = b.parts["eyes"]["v"]; ez = e[:, 2].mean(); v = b.v; mid = np.where((np.abs(v[:, 0]) < 1e-3) & (v[:, 2] < ez - .015) & (v[:, 2] > ez - .062) & (v[:, 1] < e[:, 1].min() + .02))[0]
    tip = v[mid[v[mid, 1].argmin()]]; lip = mid[v[mid, 2] < tip[2] - .004]; foot = v[lip[v[lip, 1].argmax()]]  # where the septum meets the lip
    d = v - (tip + foot) / 2; w = np.exp(-(d[:, 0] / .0065) ** 2 - (d[:, 1] / .013) ** 2 - (d[:, 2] / .010) ** 2) * (b.weight("head") > .5)
    v = laplace(v, b.f, w, 7, .55); v[:, 0] *= 1 + .30 * np.exp(-(d[:, 0] / .006) ** 2 - ((v[:, 1] - foot[1] + .005) / .009) ** 2 - ((v[:, 2] - foot[2] - .002) / .007) ** 2); b.v = v
    print("nose tip", tip.round(4), "foot", foot.round(4))


# Half-seen from the front she is an hourglass: height over the crotch and full width in cm.
FIGURE = [(-.16, 36.2), (-.12, 37.7), (-.06, 40.0), (-.01, 41.6), (.03, 42.2), (.07, 41.7), (.10, 40.2), (.13, 37.9), (.16, 34.6), (.19, 31.0), (.22, 27.3), (.25, 24.2), (.275, 22.6), (.29, 22.3), (.305, 22.6), (.33, 24.3),
          (.36, 28.4), (.39, 31.6), (.42, 33.4), (.45, 33.9), (.48, 32.6)]


def shape_figure(b, crotch):
    """One flowing curve from the ribs over a short waist to round hips; the middle of the body stays where it is."""
    arm = b.weight("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky"); t, _ = ml.quads_to_tris(b.f, b.uv); s = ml.Surface(b.v, t[(arm < .25)[t].all(1)])
    h, w = np.array(FIGURE).T; now = np.array([_slice(s, crotch + q) for q in h]); half = (now[:, 1] - now[:, 0]) / 2; q = np.clip(b.v[:, 2] - crotch, h[0], h[-1])
    H = PchipInterpolator(h, half)(q); W = PchipInterpolator(h, w / 200)(q); z = b.v[:, 2] - crotch
    on = smooth(-.30, -.15, z) * smooth(.53, .47, z) * smooth(.45, .10, arm); x = np.abs(b.v[:, 0]) / H
    b.v = b.v.copy(); b.v[:, 0] *= 1 + (W / H - 1) * on * smooth(.10, .85, x)


# Her seat: middle of each side (sideways, height over the crotch), reach sideways, up and down, and how much rounder than the scan.
SEAT = dict(x=.078, z=.052, wide=.080, high=.090, low=.072, out=.017)


def shape_seat(b, crotch):
    """Round from the side against a slimmer back of the thigh, with a soft fold between the two."""
    g = SEAT; v = b.v; t, _ = ml.quads_to_tris(b.f, b.uv); n = ml.normals(v, t); z = v[:, 2] - crotch - g["z"]; x = np.abs(v[:, 0]) - g["x"]; back = smooth(.0, .45, n[:, 1]) * (b.weight("hand", "lowerarm") < .1)
    dome = np.clip(1 - (x / g["wide"]) ** 2 - (z / np.where(z > 0, g["high"], g["low"])) ** 2, 0, 1) ** 1.3
    thigh = np.exp(-((z + .150) / .055) ** 2 - (x / .070) ** 2)
    b.v = v + np.array([0, 1.0, .12]) * (back * (g["out"] * dome - .007 * thigh))[:, None]
    print("seat out %.1f mm, thigh in %.1f mm" % (1000 * (back * dome).max() * g["out"], 7 * (back * thigh).max()))


# Her chest: middle on the rib wall (sideways, height over the crotch), reach inwards, outwards, down and up, and how far it stands out.
BUST = dict(x=.083, z=.412, inner=.080, outer=.066, low=.075, high=.110, out=.080, turn=.16)


def shape_bust(b, crotch):
    """High, evenly round forms: the ribs are laid bare as a calm surface and a dome is set on each side of them."""
    g = BUST; v = b.v.copy(); arm = b.weight("upperarm", "lowerarm", "hand"); z = v[:, 2] - crotch; ax = np.abs(v[:, 0]); front = v[:, 1] < -.005
    on = smooth(.300, .325, z) * smooth(.555, .510, z) * smooth(.168, .150, ax) * smooth(-.005, -.030, v[:, 1]) * (arm < .30) * smooth(-.004, .012, ax)
    wall = fair(v, b.f, on, 1e-7); t, _ = ml.quads_to_tris(b.f, b.uv); s = ml.Surface(wall, t[((arm < .5) & (v[:, 1] < .06))[t].all(1)]); new = wall.copy()
    def at(x, h):  # the rib wall seen from the front
        d, _ = s.raycast(np.stack([x, np.full(len(x), -.5), h + crotch], 1), np.tile([0, 1.0, 0], (len(x), 1)), last=False); q = np.stack([x, d - .5, h + crotch], 1); m = ~np.isfinite(d)
        if m.any():  # past the edge, on her side
            q[m] = s.closest(np.stack([x[m], np.full(m.sum(), -.06), h[m] + crotch], 1))[2]
        return q
    for sd in (1, -1):
        dx, dz = wall[:, 0] * sd - g["x"], wall[:, 2] - crotch - g["z"]; rx, rz = np.where(dx > 0, g["outer"], g["inner"]), np.where(dz > 0, g["high"], g["low"])
        rho = np.hypot(dx / rx, dz / rz); i = np.where((rho < 1) & front & (on > 0))[0]; r = np.maximum(rho[i], 1e-6); p0 = at(np.array([g["x"] * sd]), np.array([g["z"]]))[0]
        rim = at((g["x"] + dx[i] / r) * sd, g["z"] + dz[i] / r); th = r * np.pi / 2; axis = np.array([np.sin(g["turn"]) * sd, -np.cos(g["turn"]), .06]); under = smooth(.1, .95, -dz[i] / r / g["low"])
        dome = p0 + (rim - p0) * np.sin(th)[:, None] + axis * (g["out"] * np.cos(th) ** (1.75 - .75 * under))[:, None]; new[i] = dome
        print("bust", len(i), "vertices, fullest point", dome[dome[:, 1].argmin()].round(3), "rib wall", p0.round(3))
    b.v = fair(new, b.f, on, .8)


def close_lips(b):
    """Lips that rest on each other: the slit between them is measured from the front and shut."""
    e = b.parts["eyes"]["v"]; ez = e[:, 2].mean(); t, _ = ml.quads_to_tris(b.f, b.uv); head = b.weight("head") > .5
    for turn in range(3):
        v = b.v; s = ml.Surface(v, t[(head & (v[:, 2] > ez - .12) & (v[:, 2] < ez - .03))[t].all(1)]); xs = np.linspace(-.030, .030, 41); zs = np.linspace(ez - .085, ez - .060, 101); X, Z = np.meshgrid(xs, zs)
        d, _ = s.raycast(np.stack([X.ravel(), np.full(X.size, -.4), Z.ravel()], 1), np.tile([0, 1.0, 0], (X.size, 1)), last=False); y = np.where(np.isfinite(d), d - .4, .2).reshape(X.shape)
        front = np.minimum(np.minimum.accumulate(y, 0), np.minimum.accumulate(y[::-1], 0)[::-1]); deep = y - np.maximum(np.minimum.accumulate(y, 0), np.minimum.accumulate(y[::-1], 0)[::-1])
        ok = deep > .0045; has = ok.any(0); lo = np.where(has, zs[ok.argmax(0)], np.nan); hi = np.where(has, zs[len(zs) - 1 - ok[::-1].argmax(0)], np.nan)
        print("lip slit", int(has.sum()), "columns, widest %.1f mm" % (np.nanmax(hi - lo) * 1000 if has.any() else 0))
        if not has.any():
            break
        top, low = np.interp(v[:, 0], xs[has], hi[has], left=np.nan, right=np.nan), np.interp(v[:, 0], xs[has], lo[has], left=np.nan, right=np.nan); mid = (top + low) / 2; gap = (top - low) / 2 + .0002
        near = head & np.isfinite(mid) & (v[:, 1] < np.nanmin(front) + .022); up = near & (v[:, 2] >= mid); dn = near & (v[:, 2] < mid); v = v.copy()
        v[up, 2] -= gap[up] * np.exp(-(np.maximum(v[up, 2] - top[up], 0) / .006) ** 2); v[dn, 2] += gap[dn] * np.exp(-(np.maximum(low[dn] - v[dn, 2], 0) / .008) ** 2); b.v = v


def sculpt(b):
    """All sculpting of her body, in order; the costume and the texture step both use it."""
    m = (np.abs(b.v[:, 0]) < 1e-4) & (b.w[:, b.i("pelvis")] > 0.3); low = b.v[m, 2].min(); shape_figure(b, low); shape_seat(b, low); shape_bust(b, low); shape_nose(b); close_lips(b); shape_skin(b)


# -- soft-body bones ---------------------------------------------------------
def add_bone(b, name, parent, pos, way):
    """Appends a bone; existing bones and clips keep their places."""
    y = unit(way); x = unit(np.array([1.0, 0, 0]) - y * y[0]) if abs(y[0]) < .9 else unit(np.array([0, 1.0, 0]) - y * y[1])
    b.names.append(name); b.parents.append(b.i(parent)); b.rot = np.concatenate([b.rot, np.stack([x, y, np.cross(x, y)], 1)[None]]); b.pos = np.concatenate([b.pos, np.asarray(pos, float)[None]])
    b.w = np.c_[b.w, np.zeros(len(b.w))]
    for p in b.parts.values():
        p["w"] = np.c_[p["w"], np.zeros(len(p["w"]))]
    return b.i(name)


def soft_bones(b):
    """Bust, seat and thighs follow small spring-driven bones; each only takes weight from the bone it hangs on."""
    v = b.v
    for s, sd in SIDES:
        x = v[:, 0] * sd
        m = np.where((x > .05) & (x < .13) & (v[:, 2] > b.p("spine_03")[2]) & (v[:, 2] < b.p("clavicle_l")[2] - .06) & (b.weight("upperarm") < .1))[0]; a = v[m[v[m, 1].argmin()]]
        i = add_bone(b, "breast_" + s, "spine_03", a + [0, .085, .012], [0, -1, -.1])
        q = (v - a) / [.074, .092, .080]; g = .88 * np.clip(1 - (q ** 2).sum(1), 0, 1) ** .8 * smooth(.004, .030, x); _take(b, i, ("spine",), g)
        m = np.where((x > .05) & (x < .12) & (v[:, 2] > b.p("pelvis")[2] - .08) & (v[:, 2] < b.p("pelvis")[2] + .05) & (b.weight("hand", "lowerarm") < .1))[0]; a = v[m[v[m, 1].argmax()]]
        i = add_bone(b, "glute_" + s, "pelvis", a + [0, -.095, .02], [0, 1, -.1])
        q = (v - a) / [.100, .100, .105]; g = .75 * np.clip(1 - (q ** 2).sum(1), 0, 1) ** .8 * smooth(.0, .035, x); _take(b, i, ("pelvis",), g)
        h, k = b.p("thigh_" + s), b.p("calf_" + s); c = h + (k - h) * .30
        i = add_bone(b, "thigh_soft_" + s, "thigh_" + s, c, unit(k - h)); d = v - c; al = d @ unit(k - h)
        _take(b, i, ("thigh_" + s,), .55 * np.clip(1 - (al / .17) ** 2, 0, 1) * smooth(-.01, .06, np.abs(d[:, 1]) + np.maximum(-d[:, 0] * sd, 0)))


def strand_bones(b):
    """Three joints down each group of loose strands beside the face."""
    from hair import Head
    h = Head(b, True)
    for s, sd in SIDES:
        a, c = h.at(sd * 58, 6, .020), h.at(sd * 63, -18, .013); p = [a, c, np.array([sd * .067, c[1] - .002, h.ez - .088]), np.array([sd * .054, c[1] - .013, h.ez - .124])]
        for k in range(3):
            add_bone(b, f"strand_{k + 1:02d}_{s}", "head" if k == 0 else f"strand_{k:02d}_{s}", p[k], p[k + 1] - p[k])


def strand_weights(b, v, sd):
    """Weights of a loose strand: the head at its root, joint after joint towards the tip."""
    s = "l" if sd > 0 else "r"; p = np.array([b.p(f"strand_{k:02d}_{s}") for k in (1, 2, 3)]); z = np.r_[p[:, 2], p[2, 2] - .036]
    q = np.interp(-v[:, 2], -z, np.arange(4.0)); w = np.zeros((len(v), len(b.names))); g = [1 - smooth(-.02, .45, q) * (v[:, 2] < z[0])] + [None] * 3
    a, c = smooth(.65, 1.35, q), smooth(1.65, 2.35, q); on = 1 - g[0]; w[:, b.i("head")] = g[0]
    for k, x in ((1, on * (1 - a)), (2, on * a * (1 - c)), (3, on * a * c)):
        w[:, b.i(f"strand_{k:02d}_{s}")] = x
    return w


def _take(b, i, prefixes, share):
    k = [j for j, n in enumerate(b.names) if n.startswith(prefixes) and j != i and "soft" not in n]
    got = b.w[:, k] * share[:, None]; b.w[:, k] -= got; b.w[:, i] += got.sum(1)


class Heroine(Hero):
    BODY, female, LID, LOWER_LASH = "hero_female", True, 1.0, 0.32
    BRACER_FIT = (.0040, .0030, .0020)
    CHEST_FROM = staticmethod(lambda crotch: (crotch + 0.335, crotch + 0.385))  # cloth is tight over the stomach
    BOOT_TOP = [(-180, .324), (-130, .334), (-90, .347), (-55, .362), (-40, .356), (-18, .326), (0, .306), (18, .326), (40, .357), (58, .366), (90, .362), (130, .342), (180, .324)]

    @property
    def tide(self):
        return self.name.endswith("_tide")

    def shape_body(self):
        b = self.b; sculpt(b); soft_bones(b); strand_bones(b)
        z = np.arange(self.crotch + .20, self.crotch + .42, .004); t, _ = ml.quads_to_tris(b.f, b.uv); ok = b.weight("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky") < .25
        self.trunk = ml.Surface(b.v, t[ok[t].all(1)]); w = [np.ptp(_slice(self.trunk, q)) for q in z]
        self.waist = float(z[int(np.argmin(w))]); self.sheet = Sheet(self, self.waist, 1.335 * self.k)

    # -- cloth ---------------------------------------------------------------
    def field(self, v):
        """Positive inside the suit: one shoulder, one long leg."""
        x, y, z = v.T; k = self.k
        front = INTERP(x, (-0.30, 1.335), (-0.17, 1.350), (-0.13, 1.360), (-0.10, 1.370), (-0.07, 1.382), (0.0, 1.407), (0.035, 1.43), (0.052, 1.47), (0.06, 1.53), (0.08, 1.75)) * k
        back = INTERP(x, (-0.30, 1.32), (-0.17, 1.326), (-0.12, 1.315), (-0.075, 1.310), (-0.045, 1.311), (-0.02, 1.322), (0.0, 1.346), (0.018, 1.376), (0.037, 1.412), (0.055, 1.455), (0.068, 1.50), (0.085, 1.75)) * k
        f = (front + (back - front) * smooth(-0.03, 0.03, y) - z) * 0.8
        xb = INTERP(z, (1.18, 0.26), (1.27, 0.22), (1.30, 0.182), (1.325, 0.160), (1.35, 0.143), (1.39, 0.124), (1.43, 0.115), (1.6, 0.12))
        f = np.minimum(f, xb - np.abs(x))
        hem = 0.842 + 0.43 * np.clip(x, 0, 0.3) + 0.012 * smooth(-0.02, 0.08, y)
        f = np.minimum(f, z - hem + 20 * np.maximum(0.004 - x, 0))
        return np.minimum(f, z - 0.262)  # the leg ends inside the boot

    # cut-out of the second costume: height of its two edges by angle (0 front, -90 her right side, -180 back)
    OPEN_TOP = [(-190, 456), (-178, 456), (-160, 443), (-135, 435), (-90, 432), (-45, 436), (-20, 440), (0, 441), (18, 442), (40, 445), (62, 452), (80, 455)]
    OPEN_LOW = [(-190, 456), (-178, 456), (-160, 470), (-135, 484), (-90, 498), (-60, 509), (-35, 522), (-12, 529), (4, 526), (18, 513), (34, 488), (48, 465), (62, 452), (80, 455)]

    def angle(self, v):
        a = np.degrees(np.arctan2(v[:, 0], -(v[:, 1] - 0.0))); return np.where(a > 100, a - 360, a)

    def bust_cloth(self, v):
        """Firm cloth over the chest: one round, even form each side, bridging the crease below and the hollow between."""
        z = v[:, 2] - self.crotch; on = smooth(.300, .345, z) * smooth(self.neck - .085, self.neck - .15, v[:, 2]) * smooth(.045, -.005, v[:, 1]) * (self.b.weight("upperarm", "lowerarm") < .3)
        out = fair(v, self.b.f, on, .075); d = np.linalg.norm(out - v, axis=1) * 1000
        print("bust cloth moved: mean %.1f, most %.1f mm" % (d[on > .5].mean(), d.max())); return out

    def opening(self, v):
        """Positive inside the cut-out."""
        a = self.angle(v); top, low = (self.sheet.z(PchipInterpolator(*zip(*c))(np.clip(a, -190, 80))) for c in (self.OPEN_TOP, self.OPEN_LOW))
        return np.minimum(top - v[:, 2], v[:, 2] - low)

    def shown(self, v):
        return np.minimum(self.field(v), -self.opening(v)) if self.tide else self.field(v)

    def cloth_lift(self, v):
        return np.full((len(v), 1), 0.0035)

    def near(self, v):
        return (self.field(v) > -0.05) | (v[:, 2] < 0.47)

    def covered(self, v):
        return self.shown(v)

    def always_covered(self, v):
        return np.minimum(self.field(v), -self.opening(v))

    def boot_edge(self, v):
        out = np.zeros(len(v))
        for s, lat in SIDES:
            m = v[:, 0] * lat > 0; out[m] = INTERP(self.leg_angle(v[m], s), *self.BOOT_TOP)
        return out

    def hidden(self, v):
        return (v[:, 2] < self.boot_edge(v) - 0.045) & (v[:, 2] < 0.40)

    def suit_shells(self, v, t, u, w, n):
        full = self.shell_of(self.field, v, t, u, w, n)
        self.show_shell(self.shell_of(self.shown, v, t, u, w, n) if self.tide else full)
        self.suitsurf = ml.Surface(full[0], full[1], full[4], full[3])  # the armour keeps its place across the opening

    def refine_body(self, p, n, gone):
        """Bare shoulders, arms and leg without corners, and occlusion that follows the hems closely."""
        b = self.b; f, uv = b.f, b.uv; ok = ~((uv[:, :, 0] > 0.638) & (uv[:, :, 1] > 0.145)).all(1) & ~gone[f].all(1); return self.refine(ok, p, n, lambda u: u, "skin_body")

    def pipe(self, q, n, surf, r, material="silver", step=0.008):
        """Hems of the suit get a round cord that wraps the edge of the cloth and hides the lining."""
        if surf is not self.suitsurf:
            return super().pipe(q, n, surf, r, material)
        q = resample(np.concatenate([smooth_loop(q, 3), smooth_loop(q, 3)[:1]]), step=step)[:-1]; tri, ba, on = surf.closest(q); n = surf.normal_at(tri, ba); m = len(q)
        for _ in range(4):
            n = unit(np.roll(n, 1, 0) + 2 * n + np.roll(n, -1, 0))
        t = unit(np.roll(q, -1, 0) - np.roll(q, 1, 0)); out = unit(np.cross(t, n)); far = [np.linalg.norm(surf.closest(q + out * s * .006)[2] - q - out * s * .006, axis=1).mean() for s in (1, -1)]; out = out if far[0] > far[1] else -out
        c = q - n * (r * .42) + out * (r * .20); k = 8; a = np.arange(k + 1) / k * 2 * np.pi; rows = c[:, None] + r * 1.08 * (np.cos(a)[None, :, None] * n[:, None] + np.sin(a)[None, :, None] * out[:, None])
        rows = np.concatenate([rows, rows[:1]]); L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.concatenate([q, q[:1]]), axis=0), axis=1))]; i, j = (x.ravel() for x in np.meshgrid(np.arange(m), np.arange(k), indexing="ij")); w = k + 1
        f = np.concatenate([np.stack([i * w + j, (i + 1) * w + j, (i + 1) * w + j + 1], 1), np.stack([i * w + j, (i + 1) * w + j + 1, i * w + j + 1], 1)]); v = rows.reshape(-1, 3); mid = np.repeat(np.concatenate([c, c[:1]]), w, 0)
        if (np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * (v - mid)[f[:, 0]]).sum() < 0:
            f = f[:, ::-1]
        uv = np.stack([np.repeat(L, w), np.tile((a / np.pi - 1) * r, m + 1)], 1); self.parts.append(part(v, f, uv, material, surf, uv2=np.stack([np.repeat(L / L[-1], w), np.tile(a / 2 / np.pi, m + 1)], 1), n=unit(v - mid)))

    def refine_head(self, p, n):
        """Round lips, nose and jaw. Lids and the neck seam keep their exact place."""
        uv = self.b.uv; return self.refine(((uv[:, :, 0] > 0.638) & (uv[:, :, 1] > 0.145)).all(1), p, n, self.head_uv, "skin_head")

    def refine(self, ok, p, n, place, name):
        """Four times the detail for a part of the skin; its outer edge keeps its exact place."""
        from rig import catmull
        b = self.b; f, uv = b.f, b.uv; head = name == "skin_head"
        used = np.unique(f[ok]); m = np.full(len(b.v), -1); m[used] = np.arange(len(used)); f, uv = m[f[ok]], uv[ok]; v = b.v[used]; nw = len(b.names)
        e = b.parts["eyes"]["v"]; keep = np.zeros(len(v))
        for s in (1, -1):
            q = e[e[:, 0] * s > 0]; keep = np.maximum(keep, smooth(.024, .017, np.linalg.norm(v - (q.min(0) + q.max(0)) / 2, axis=1)))
        ed = np.sort(np.concatenate([f[:, [k, (k + 1) % 4]] for k in range(4)]), 1); ue, cnt = np.unique(ed, axis=0, return_counts=True); rim = np.zeros(len(v)); rim[ue[cnt == 1]] = 1
        info = np.c_[b.w[used], self.lids[used], np.maximum(keep, rim), n[used]]; V, F, U, W = catmull(v, f, uv, info)
        ue2 = np.unique(ed, axis=0); flat = np.concatenate([v, v[ue2].mean(1), v[f].mean(1)]); info2 = np.concatenate([info, info[ue2].mean(1), info[f].mean(1)]); k = info2[:, nw + 3, None]; k = np.where(np.r_[rim, (rim[ue2].min(1)), np.zeros(len(f))][:, None] > .5, 1, k)
        V = V * (1 - k) + flat * k; tq, uq = ml.quads_to_tris(F, U); N = ml.normals(V, tq) if head else unit(W[:, nw + 4:nw + 7]); edge = np.r_[rim, rim[ue2].min(1), np.zeros(len(f))] > .5; N[edge] = unit(info2[edge, nw + 4:nw + 7])
        t3, u3, (v3, n3, w3, m3), _ = ml.split_uv(tq, uq, V, N, info2[:, :nw], info2[:, nw:nw + 3]); q = part(v3, t3, place(u3), name, w=w3, n=n3)
        if head:
            q["morph"] = np.stack([m3, m3 * 0, m3 * 0], 1)
        return q

    # -- boots ---------------------------------------------------------------
    # half widths (inner, outer), middle line and height of the foot, by distance behind the toes (sheet of a last)
    LAST = np.array([  # y, middle |x| offset from .190, inner, outer, top
        (.044, .000, .004, .004, .060), (.038, .000, .019, .019, .085), (.026, .000, .028, .028, .110), (.005, .000, .0335, .0335, .125), (-.030, .001, .0350, .0355, .130), (-.060, .001, .0365, .0385, .128),
        (-.085, .000, .0400, .0430, .108), (-.110, -.001, .0440, .0475, .091), (-.135, -.003, .0468, .0490, .080), (-.160, -.005, .0455, .0468, .073), (-.180, -.007, .0405, .0405, .067), (-.196, -.009, .0310, .0300, .059), (-.207, -.010, .0190, .0180, .050), (-.213, -.010, .004, .004, .042)])
    PIVOT = np.array([-.098, .138]); FLOOR = .023

    def boots(self):
        """One right boot, lofted from the top edge round the heel to the toes, then mirrored."""
        self.limbs(); first = len(self.parts); b = self.b
        knee, ank = b.p("calf_r"), b.p("foot_r"); self.cx = abs(ank[0]) + .004
        L = Limb(self._leg_surface(-1.0), [knee, ank], [0, -1, 0], [-1, 0, 0]); zt = lambda z: (knee[2] - z) / (knee[2] - ank[2])
        nt = 44; th = np.linspace(-180, 180, nt, endpoint=False); zz = np.arange(.095, .40, .0125)
        C = np.array([L.ray(th, zt(z))[0] for z in zz]); D = np.array([L.ray(th, zt(z))[1] for z in zz]); R = np.linalg.norm(np.array([L.at(th, zt(z)) for z in zz]) - C, axis=2)
        R = np.array([_circ_smooth(r, 3) for r in R]); R[1:-1] = (R[:-2] + 2 * R[1:-1] + R[2:]) / 4
        R = R + .0066 + .0018 * smooth(.26, .36, zz)[:, None] + .0035 * smooth(.16, .10, zz)[:, None]
        def tube(z):  # ring of the shaft at a height per angle
            z = np.broadcast_to(z, (nt,)); k = np.clip((z - zz[0]) / .0125, 0, len(zz) - 1.001); i = k.astype(int); f = (k - i)[:, None]; j = np.arange(nt)
            c = C[i, j] * (1 - f) + C[i + 1, j] * f; d = unit(D[i, j] * (1 - f) + D[i + 1, j] * f); r = R[i, j][:, None] * (1 - f) + R[i + 1, j][:, None] * f
            q = c + d * r; q[:, 2] = z; return q
        ring = np.array([tube(z) for z in zz]); cc = ring.mean(1); rr = np.linalg.norm(ring[:, :, :2] - cc[:, None, :2], axis=2); ang = np.degrees(np.arctan2(-(ring[:, :, 0] - cc[:, None, 0]), -(ring[:, :, 1] - cc[:, None, 1])))
        def shaft(p):  # roughly the distance to the shaft; negative inside
            k = np.clip((p[:, 2] - zz[0]) / .0125, 0, len(zz) - 1.001); i = k.astype(int); f = k - i; out = np.zeros(len(p))
            for a, wt in ((i, 1 - f), (i + 1, f)):
                q = p[:, :2] - cc[a, :2]; an = np.degrees(np.arctan2(-q[:, 0], -q[:, 1])); r = np.zeros(len(p))
                for h in np.unique(a):
                    m = a == h; o = np.argsort(ang[h]); r[m] = np.interp(an[m], ang[h][o], rr[h][o], period=360)
                out += wt * (np.linalg.norm(q, axis=1) - r)
            return np.maximum(out, .062 - p[:, 2])
        la = self.LAST[::-1]; col = lambda y, k: PchipInterpolator(la[:, 0], la[:, k])(np.clip(y, la[0, 0], la[-1, 0]))
        def foot(p):
            y = p[:, 1]; X = -p[:, 0] - self.cx - col(y, 1); w = np.where(X < 0, col(y, 2), col(y, 3)); T = col(y, 4) - self.FLOOR; h = np.maximum(p[:, 2] - self.FLOOR, 0) / T
            f = ((np.abs(X) / w) ** 2.5 + h ** 2.3) ** (1 / 2.4) - 1; past = np.maximum(la[0, 0] - y, y - la[-1, 0])
            return np.maximum(np.maximum(f * np.minimum(w, T), self.FLOOR - p[:, 2]), past)
        def solid(p):
            a, c = shaft(p), foot(p); k = .016; h = np.clip(.5 + .5 * (c - a) / k, 0, 1); return c * (1 - h) + a * h - k * h * (1 - h)
        def cast(c, d, far=.17):  # first way out of the solid
            s = np.linspace(0, far, 130); f = solid((c[:, None] + d[:, None] * s[None, :, None]).reshape(-1, 3)).reshape(len(c), -1); out = f > 0; out[:, -1] = True; i = np.maximum(out.argmax(1), 1); j = np.arange(len(c))
            a, e = f[j, i - 1], f[j, i]; return s[i - 1] + (s[i] - s[i - 1]) * np.clip(-a / np.where(np.abs(e - a) < 1e-9, 1, e - a), 0, 1)
        top = INTERP(th, *self.BOOT_TOP); rows = [tube(top * (1 - k) + self.PIVOT[1] * k) for k in np.linspace(0, 1, 13) ** .9]
        lat = np.array([-1.0, 0, 0]); a = np.radians(th)
        def slab(mid, e):  # one closed ring in the plane of e and the sideways axis
            for _ in range(3):
                f, bk, l, r = cast(np.repeat(mid[None], 4, 0), np.array([e, -e, lat, -lat])); mid = mid + e * (f - bk) / 2 + lat * (l - r) / 2
            d = np.cos(a)[:, None] * e + np.sin(a)[:, None] * lat; return mid + d * cast(np.repeat(mid[None], nt, 0), d)[:, None]
        mid = rows[-1].mean(0)
        for phi in np.radians(np.linspace(0, 90, 15)[1:]):
            e = np.array([0, -np.cos(phi), np.sin(phi)]); P = np.array([mid[0], *self.PIVOT]); o = P - e * np.linspace(0, .2, 200)[:, None]; m = solid(o) < 0; rows.append(slab(o[m].mean(0), e))
        for y in (-.112, -.127, -.142, -.156, -.169, -.181, -.191, -.199, -.205, -.2095):
            rows.append(slab(np.array([-self.cx - col(y, 1), y, self.FLOOR + (col(y, 4) - self.FLOOR) * .45]), np.array([0, 0, 1.0])))
        rows = np.array(rows)
        for _ in range(2):  # even the change from ring to ring
            rows[2:-2] = (rows[1:-3] + 2 * rows[2:-2] + rows[3:-1]) / 4
        tip = np.repeat((rows[-1].mean(0) + [0, -.0035, 0])[None], nt, 0); g = _grid(np.concatenate([rows, tip[None]]), True); n = ml.normals(g["v"], g["f"])
        surf = self.bootsurf = ml.Surface(g["v"], g["f"], self.boot_weights(g["v"]), n); N = n.reshape(-1, nt, 3)
        lip = np.array([rows[1] - N[1] * .0035, rows[0] - N[0] * .0035, rows[0] - N[0] * .0015 + [0, 0, .0012]]); g2 = _grid(np.concatenate([lip, rows, tip[None]]), True)
        self.parts.append(part(g2["v"], g2["f"], g2["uv"], "leather", w=self.boot_weights(g2["v"])))
        self.boot_trim(rows, N, th); self.sole(col)
        made = self.parts[first:]; swap = [b.i(n[:-2] + ("_l" if n.endswith("_r") else "_r")) if n.endswith(("_l", "_r")) else i for i, n in enumerate(b.names)]
        for p in made:
            q = dict(p); q["v"], q["n"], q["f"], q["w"] = p["v"] * [-1, 1, 1], p["n"] * [-1, 1, 1], p["f"][:, ::-1], p["w"][:, swap]; self.parts.append(q)

    def boot_weights(self, v):
        b = self.b; q = v[:, 1:] - self.PIVOT; phi = np.degrees(np.arctan2(np.maximum(-q[:, 1], 0), np.maximum(q[:, 0], 0) + 1e-9)); phi = np.where(q[:, 1] > 0, 0, phi)
        foot = smooth(8, 58, phi); toe = smooth(-.112, -.156, v[:, 1]) * foot; w = np.zeros((len(v), len(b.names)))
        w[:, b.i("calf_r")], w[:, b.i("foot_r")], w[:, b.i("ball_r")] = 1 - foot, foot - toe, toe; return w

    def boot_trim(self, rows, N, th):
        s = self.bootsurf; S = self.sheet; keep = (s.v[s.t][:, :, 2] > .10).all(1); S.add("boot", BOOT_F, BOOT_B, ml.Surface(s.v, s.t[keep], s.w), mirror_back=True)
        def band(w_pts, height, material="silver", section=None, **kw):
            p, w = w_pts; self.parts.append(ribbon(s, p, _profile(p, w), height, material, section=section if section is not None else WAVE, step=.009, cap=True, **kw))
        # rolled silver edge of the opening
        self.pipe(rows[0] + N[0] * .0004, N[0], s, .0036, step=.007)
        # shin plate: a V that narrows to the ankle, with a crisp ridge
        t = np.linspace(0, 1, 15); u = np.array([-1, -.97, -.82, -.5, -.15, .02, .10, .18, .45, .82, .97, 1.0]); a0 = .08
        ly = np.array([(994, 146), (1010, 147.5), (1040, 152), (1070, 157.5), (1100, 161.5), (1125, 163), (1143, 163.4)]); ry = np.array([(998, 201), (1010, 198), (1040, 188), (1065, 178), (1090, 171.5), (1120, 168), (1143, 166.6)])
        P, H = [], []
        for k in t:
            yl, yr = 994 + (1143 - 994) * k, 998 + (1143 - 998) * k; xl, xr = np.interp(yl, ly[:, 0], ly[:, 1]), np.interp(yr, ry[:, 0], ry[:, 1]); q = (u + 1) / 2
            dip = 40 * (1 - np.abs((u - a0) / np.where(u < a0, 1 + a0, 1 - a0)) ** 1.15) * (1 - k) ** 1.6
            P.append(S.at("boot", "F", xl + (xr - xl) * q, yl + (yr - yl) * q + dip)); ridge = np.exp(-((u - a0) / .16) ** 2)
            H.append(np.select([np.abs(u) == 1, np.abs(u) > .9], [-.002, .0036], .0040 + .0040 * ridge + .0012 * (np.abs(u) > .7)))
        self.plate(np.array(P), np.array(H), s, "silver")
        # energy channels, each with a fine silver rail
        band(S.path("boot", F=[(138, 1030, 1), (140, 1046, 3), (145, 1064, 5), (150, 1082, 6.5), (155, 1102, 6.5), (158, 1122, 5.5), (159, 1142, 4)]), .0022, "glow", FLAT)
        band(S.path("boot", F=[(136.8, 1036, 1), (138.5, 1056, 2.2), (143, 1076, 2.6), (148.5, 1096, 2.6), (153, 1116, 2.2), (155.5, 1136, 1.4)]), .0026, section=BEVEL)
        band(S.path("boot", F=[(184, 1040, 1), (178, 1058, 2.6), (173.5, 1078, 3.2), (171, 1098, 2.6), (170, 1118, 1)]), .0020, "glow", FLAT)
        # outer wave sweeping round to the heel
        band(S.path("boot", B=[(755.5, 1012, 3), (757, 1036, 7), (763, 1058, 13), (772, 1080, 18), (781, 1103, 15), (787, 1125, 9), (790, 1146, 3)]), .0044)
        band(S.path("boot", B=[(818, 1034, 1), (812, 1056, 5), (806, 1082, 7), (800, 1108, 5), (795, 1132, 1.5)]), .0034)
        # layered ankle guard
        L = Limb(ml.Surface(s.v, s.t[(s.v[s.t][:, :, 2] > .055).all(1)], s.w), [self.b.p("calf_r"), self.b.p("foot_r") * [1, 1, 0] + [0, 0, .02]], [0, -1, 0], [-1, 0, 0]); kn, lo = L.axis[0][2], .02; zt = lambda z: (kn - z) / (kn - lo)
        nt = 52; a = np.linspace(-180, 180, nt, endpoint=False)
        for lift, up, dn in ((.0042, [(-180, .139), (-150, .152), (-118, .176), (-88, .190), (-60, .172), (-32, .154), (-9, .142), (0, .134), (9, .143), (36, .158), (62, .188), (88, .218), (116, .194), (150, .160), (180, .139)],
                              [(-180, .121), (-140, .117), (-95, .124), (-55, .117), (-24, .1035), (-8, .110), (0, .117), (8, .110), (24, .1035), (55, .116), (95, .122), (140, .116), (180, .121)]),):
            top, bot = INTERP(a, *up), INTERP(a, *dn); G = []; m = 9
            top, bot = _circ_smooth(top, 1), _circ_smooth(bot, 1)
            for i in range(m):
                k = i / (m - 1); z = top * (1 - k) + bot * k; p = L.at(a, zt(z)); c, d = L.ray(a, zt(z)); r = _circ_smooth(np.linalg.norm(p - c, axis=1), 2)
                bead = np.exp(-(k / .10) ** 2) + np.exp(-((1 - k) / .10) ** 2); fold = np.exp(-(a / 6.5) ** 2) + .8 * np.exp(-((np.abs(a) - 180) / 7) ** 2)
                q = c + d * (r + lift + .0032 * np.sin(np.pi * k) + .0016 * bead + .0030 * k ** 2 - .0030 * fold + .0035 * (1 - k) ** 3 * smooth(.165, .215, top))[:, None]; q[:, 2] = z; G.append(q)
            self.shell(np.array(G), "silver", .0032, self.boot_weights)
        self.parts.append(ribbon(s, L.pts(*[(d, zt(z)) for d, z in ((-104, .160), (-120, .150), (-142, .138), (-160, .130))]), [(0, .001), (.4, .006), (1, .001)], .0100, "glow", section=FLAT, step=.008))
        # toe cap: a second layer of hide with a silver seam
        first = next(i for i in range(len(rows)) if rows[i][:, 1].max() < -.150); arc = lambda t: .013 * np.cos(np.radians(t))
        cap = [r + n * h for r, n, h in zip(rows[first - 1:], N[first - 1:], [-.001] + [.0024] * 40)]; tip = np.repeat((cap[-1].mean(0) + [0, -.0052, 0])[None], len(th), 0)
        g = _grid(np.concatenate([np.array(cap), tip[None]]), True); self.parts.append(part(g["v"], g["f"], g["uv"], "leather_arm", w=self.boot_weights(g["v"])))
        k = np.abs(th) < 100; q = rows[first] + N[first] * .0022; self.parts.append(ribbon(s, None, [(0, .003), (.5, .0042), (1, .003)], .0040, "silver", PIPE, curve=(q[k], N[first][k])))
        # welted seams over the instep and round the heel
        side = [(-.050, .118), (-.070, .098), (-.082, .078), (-.088, .056), (-.088, .034)]
        for sg in (1, -1):
            o = np.array([[-self.cx - sg * .10, y, z] for y, z in side]); d = np.tile([sg * 1.0, 0, 0], (len(o), 1)); h, _ = s.raycast(o, d, last=False); self.parts.append(ribbon(s, finite(o + d * h[:, None]), .0036, .0014, "leather", PIPE, step=.010))
            o = np.array([[-self.cx - sg * .10, y, z] for y, z in ((.030, .098), (.006, .092), (-.012, .074), (-.020, .052), (-.022, .034))]); h, _ = s.raycast(o, d, last=False); self.parts.append(ribbon(s, finite(o + d * h[:, None]), .0036, .0014, "leather", PIPE, step=.010))

    def plate(self, P, H, surf, material):
        """A thin sculpted sheet: grid of surface points raised by H."""
        ok = np.isfinite(P); P = np.where(ok, P, 0)
        for i, j in zip(*np.where(~ok.all(2))):
            P[i, j] = P[i - 1, j] if i else P[i, j - 1]
        P = np.concatenate([P[:1], P, P[-1:]]); H = np.concatenate([np.full((1, H.shape[1]), -.002), H, np.full((1, H.shape[1]), -.002)])
        tri, ba, q = surf.closest(P.reshape(-1, 3)); n = surf.normal_at(tri, ba); v = q + n * H.reshape(-1, 1); g = _grid(v.reshape(P.shape), False); f = g["f"]
        if (np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * n[f[:, 0]]).sum() < 0:
            f = f[:, ::-1]
        ok = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1) > 1e-10
        self.parts.append(part(v, f[ok], np.stack([v[:, 2], v[:, 0]], 1), material, w=self.boot_weights(v)))

    def sole(self, col):
        """Two-tier silver welt with a raised toe guard over a lugged rubber tread."""
        y0, y1 = self.LAST[-1, 0], self.LAST[0, 0]; m = 34; yy = (y0 + y1) / 2 + (y1 - y0) / 2 * np.cos(np.linspace(0, np.pi, m)); mid = -self.cx - col(yy, 1)
        o = np.concatenate([np.stack([mid - col(yy, 3), yy], 1), np.stack([mid + col(yy, 2), yy], 1)[::-1][1:-1]]); o = resample(np.concatenate([o, o[:1]]), 97)[:-1]
        nr = unit(np.stack([-(np.roll(o, -1, 0) - np.roll(o, 1, 0))[:, 1], (np.roll(o, -1, 0) - np.roll(o, 1, 0))[:, 0]], 1)); nr = nr if (nr * (o - o.mean(0))).sum() > 0 else -nr
        rise = .013 * smooth(-.170, -.207, o[:, 1]) + .006 * smooth(.015, .040, o[:, 1]); K = len(o)
        def ring(off, z, lift=1.0):
            return np.c_[o + nr * np.broadcast_to(off, (K,))[:, None], np.broadcast_to(z, (K,)) + rise * lift]
        rim = np.array([ring(-.017, .0240), ring(-.006, .0285), ring(.0022, .0290), ring(.0052, .0268), ring(.0062, .0225, .6), ring(.0048, .0200, .45), ring(.0062, .0180, .35), ring(.0066, .0135, .15), ring(.0050, .0112, 0)])
        lug = .0022 * (np.arange(K) % 4 < 2); tread = np.array([ring(.0050, .0112, 0), ring(.0046, .0100, 0), ring(.0052 - lug, .0090, 0), ring(.0044 - lug, .0015, 0), ring(.0024 - lug, .0000, 0)])
        for rows, mat in ((rim, "silver"), (tread, "sole")):
            g = _grid(rows, True); uv = g["uv"]
            self.parts.append(part(g["v"], g["f"], uv if mat == "sole" else uv, mat, w=self.boot_weights(g["v"])))
        # the underside: chevron bars, with a gap in front of the heel
        n, c = 46, 9; ys = np.linspace(y0 + .006, y1 - .004, n); u = np.linspace(-1, 1, c); X = np.stack([-self.cx - col(ys, 1) - np.where(u[:, None] < 0, col(ys, 2), col(ys, 3)) * u[:, None] * .97 for _ in (0,)][0], 0).T
        bar = ((ys[:, None] + .006 * np.abs(u)[None]) / .0145) % 1 < .55; z = np.where(bar, .0002, .0036) + .0035 * np.exp(-((ys[:, None] + .035) / .012) ** 2)
        v = np.stack([X, np.repeat(ys[:, None], c, 1), z], -1); g = _grid(v, False); f = g["f"]; fn = np.cross(g["v"][f[:, 1]] - g["v"][f[:, 0]], g["v"][f[:, 2]] - g["v"][f[:, 0]])
        self.parts.append(part(g["v"], f if fn[:, 2].sum() < 0 else f[:, ::-1], g["uv"], "sole", w=self.boot_weights(g["v"] + [0, 0, .01])))

    # -- bracers -------------------------------------------------------------
    BRACER_TOP = [(-180, .27), (-120, .25), (-70, .13), (-34, -.03), (-14, -.17), (0, -.235), (14, -.17), (34, -.03), (70, .13), (120, .25), (180, .27)]

    def bracer_trim(self, s):
        A = self.arm[s]; at, sf = A["at"], A["surf"]; P = lambda *dk: np.array([at(d, k) for d, k in dk])
        def R(pts, w, h=.0036, m="silver", **kw):
            kw.setdefault("section", WAVE if m == "silver" else FLAT); self.parts.append(ribbon(sf, pts, w, h, m, step=.0105, cap=True, **kw))
        for row, wd in ((0.02, .0085), (0.965, .021)):  # rolled top edge, broad wrist band
            q = P(*[(d, row) for d in np.linspace(-180, 180, 52, endpoint=False)]); tri, ba, _ = sf.closest(q)
            prof = lambda u, wd=wd: wd * (0.85 + (.75 if wd < .01 else .15) * np.exp(-((u - 0.5) / 0.10) ** 2)); self.parts.append(ribbon(sf, None, prof, .0036, "silver", closed=True, curve=(q, sf.normal_at(tri, ba)), section=WAVE))
        R(P((0, .02), (1, .12), (3, .26), (6, .42), (5, .60), (3, .78), (2, .96)), [(0, .022), (.16, .031), (.34, .027), (.52, .014), (.75, .009), (1, .011)], .0050)
        for g in (1, -1):
            R(P((g * 20, .06), (g * 38, .16), (g * 52, .30), (g * 50, .45), (g * 34, .62), (g * 22, .80), (g * 20, .96)), [(0, .001), (.18, .012), (.38, .022), (.55, .017), (.8, .010), (1, .012)], .0044)
            R(P((g * 100, .34), (g * 84, .50), (g * 62, .68), (g * 46, .84), (g * 42, .96)), [(0, .0006), (.4, .006), (.8, .011), (1, .012)], .0036)
        R(P((24, .22), (29, .32), (27, .46), (16, .62), (11, .80), (10, .92)), [(0, .001), (.35, .0055), (.7, .0035), (1, .001)], .0018, "glow")
        R(P((-24, .22), (-29, .32), (-27, .46), (-16, .62), (-11, .80), (-10, .92)), [(0, .001), (.35, .0055), (.7, .0035), (1, .001)], .0018, "glow")
        b = self.b; wr, mid = b.p("hand_" + s), b.p("middle_01_" + s); ix, pk = b.p("index_01_" + s), b.p("pinky_01_" + s); nrm = unit(np.cross(ix - wr, pk - wr)); nrm = nrm if nrm @ A["L"].front > 0 else -nrm
        a = lambda u, v: wr + (mid - wr) * u + (pk - ix) * v + nrm * .03; g = self.glovesurf
        self.parts.append(ribbon(g, [a(.12, -.05), a(.5, .12), a(.95, .33)], [(0, .012), (.5, .007), (1, .001)], .0022, "silver", step=.005))
        self.parts.append(ribbon(g, [a(.12, .15), a(.55, -.10), a(.98, -.30)], [(0, .010), (.5, .006), (1, .001)], .0022, "silver", step=.005))
        self.parts.append(ribbon(g, [a(.25, .02), a(.6, .02), a(.98, .02)], [(0, .001), (.45, .009), (1, .001)], .0014, "glow", step=.005))

    # -- armour waves on the suit ----------------------------------------------
    def wave(self, zone, height=.0046, material="silver", section=None, step=.0095, **views):
        p, w = self.sheet.path(zone, **views)
        if section is None:
            section = (WAVE if w.max() > .008 else BEVEL) if material == "silver" else FLAT
        self.parts.append(ribbon(self.suitsurf, p, _profile(p, w), height, material, section=section, step=step, cap=True, even=8))

    def line(self, zone, width=1.0, **views):
        self.lines.append((on_surface(self.cloth, self.sheet.path(zone, **{k: [(x, y, 1) for x, y in v] for k, v in views.items()})[0], .004)[0], width))

    def trim(self):
        S, W, T = self.sheet, self.wave, self.tide; S.add("torso", TORSO_F, TORSO_B, self.trunk); S.add("leg", LEG_F, LEG_B, self._leg_surface(-1.0))
        # neckline wave and the hook under it
        W("torso", F=[(359, 303, 12), (350, 307.5, 18), (340, 312, 20), (320, 318, 18), (300, 322, 15), (280, 324.5, 11), (260, 327, 8), (240, 332, 5), (224, 339, 3.5), (210, 348, 2)])
        hook = [(325, 329, 2), (330, 337, 7), (327, 347, 10), (314, 355.5, 10), (300, 362, 10), (285, 370, 11), (270, 379, 11), (258, 388, 9), (248, 396, 7), (243, 403, 4.5)]
        W("torso", F=hook + ([(242.5, 410, 2), (244, 417, 1)] if T else [(242.5, 412, 3), (246, 426, 2.8), (249, 438, 2.4), (252, 452, 1.2)]), height=.0042)
        # living water in its cradle
        water = [(366, 347, 5), (363, 353, 15), (353, 362, 24), (338, 370, 25), (320, 374, 22), (300, 379, 18), (282, 386, 15), (268, 394, 13), (258, 405, 9.5)]
        W("torso", F=water + ([(255, 414, 4), (254, 420, 1)] if T else [(254.5, 420, 6), (253.5, 440, 3), (251, 465, 3), (243, 486, 3.6), (228, 499, 3), (206, 508, 1)]), material="glow_swirl", section=WIDE, height=.0030, step=.0085)
        cradle = [(373, 370, 4), (366, 377, 11), (353, 386, 14), (335, 390, 10), (315, 391.5, 9), (298, 395.5, 8), (283, 403, 8), (271, 415, 8), (264, 430, 6.5)]
        W("torso", F=cradle + ([(261, 440, 1)] if T else [(261, 446, 6), (259, 461, 5.5), (254, 479, 5), (244, 492, 3.6), (232, 499, 1.5)]), height=.0044)
        # long wave from her left ribs to her right hip; it carries on round the back
        big = 1.55 if T else 1.0; grow = lambda seq: [(x, y, w * (1 + (big - 1) * float(smooth(405, 425, y) * smooth(575, 520, y)))) for x, y, w in seq]
        W("torso", B=[(913.5, 476, 1), (910, 460, 6), (904, 446, 9), (895, 434, 10), (882, 424, 11), (866, 417, 12), (850, 412, 13), (838, 405, 12)],
          F=grow([(366, 399, 11), (350, 403, 11), (335, 406, 11), (318, 410, 11), (304, 417, 11), (292, 427, 10), (284, 440, 9), (278, 455, 8.5), (271, 470, 8), (262, 483, 7), (250, 494, 6), (235, 504, 5.5), (218, 513, 5), (203, 524, 4.5), (192, 537, 4), (181, 555, 3), (174, 572, 1.2)]))
        if not T:
            W("torso", F=[(215, 403, 3), (228, 407, 7), (238, 416, 8), (246, 430, 7), (250, 445, 5), (252, 458, 1.2)], height=.0040)
        # great hip wave running into the thigh
        p1, w1 = S.path("torso", F=([(292, 530, 2)] if T else [(316, 474, 1), (303, 491, 4), (290, 506, 9)]) + [(275, 522 + 10 * T, 16), (258, 539, 27), (243, 551, 31), (228, 564, 31), (210, 580, 28), (193, 603, 19), (182, 622, 11)]); p2, w2 = S.path("leg", F=[(174, 645, 7), (169.5, 664, 5), (166, 686, 2)])
        p, w = np.concatenate([p1, p2]), np.concatenate([w1, w2]); self.parts.append(ribbon(self.suitsurf, p, _profile(p, w), .0052, "silver", section=WAVE, step=.0095, cap=True))
        # her left hip: two waves that meet the back
        W("torso", B=[(916, 534, 1), (911, 523, 3.5), (903, 511, 6), (891, 499, 7), (877, 489, 8), (862, 481, 9), (849, 475, 12)], F=[(356, 474, 14), (345, 482, 12), (330, 492, 11), (317, 505, 10), (308, 520, 8.5), (302, 535, 7), (299, 550, 5.5), (298, 568, 3.5), (297.5, 587, 1)])
        W("torso", B=[(911, 570, 1), (908, 562, 4), (902, 550, 9), (892, 536, 13), (880, 524, 16), (866, 515, 17), (850, 511, 18), (835, 512, 22), (823, 516, 27)], F=[(382, 517, 28), (368, 531, 21), (352, 546, 17), (340, 560, 14), (330, 575, 12), (322, 592, 9), (317, 606, 6), (312, 627, 1)], height=.0052)
        # back
        W("torso", B=[(836, 270, 1.5), (843, 287, 4), (851, 306, 8), (862, 326, 13), (876, 343, 16), (892, 357, 17), (910, 367, 17), (928, 373, 14), (944, 377, 9), (958, 378, 4), (968, 377, 1)])
        T or W("torso", B=[(936, 386, 3), (952, 389, 9), (965, 397, 12), (972, 410, 9), (974, 422, 5), (973, 432, 1)], height=.0040)
        W("torso", B=[(857, 352, 1), (864, 367, 2.4), (876, 382, 2.7), (890, 393, 2.7), (903, 403, 2.7), (913, 415, 2.7), (917, 428, 2.2), (918, 441, 1)], material="glow", height=.0020)
        T or W("torso", B=[(913, 428, 2), (917, 445, 6), (926, 459, 9), (940, 471, 10), (956, 479, 10), (972, 487, 9), (985, 495, 7), (995, 506, 4.5), (1001, 519, 1.2)])
        W("torso", B=[(912, 486, 1.5), (920, 497, 5), (935, 506, 7), (950, 511, 8), (966, 517, 9), (981, 526, 10), (995, 538, 10), (1007, 553, 9), (1016, 569, 6.5), (1023, 586, 1.5)])
        # long leg
        W("leg", F=[(186, 640, 1), (192, 656, 10), (203, 672, 15), (217, 689, 19), (232, 706, 19), (244, 724, 17), (251, 742, 13), (254.5, 760, 6), (254, 778, 1.2)], height=.0042)
        W("leg", B=[(956, 822, 1.2), (955.5, 798, 6), (960, 778, 11), (970, 760, 15), (985, 743, 18), (1003, 726, 20), (1020, 712, 25), (1034, 703, 30)], F=[(166, 706, 30), (176, 712.5, 25), (190, 722, 21), (205, 731, 20), (220, 742, 20), (233, 755, 19), (243, 769, 17), (249, 786, 13), (249, 803, 8), (245, 820, 1.2)], height=.0052)
        W("leg", F=[(185.5, 655, 1), (189, 675, 6), (196, 695, 9.5), (205, 713, 12), (213, 725, 8), (221, 736, 1)], material="glow", height=.0018)
        W("leg", F=[(232, 772, 2), (234, 785, 3.6), (231, 800, 3.6), (223, 815, 3.4), (210, 829, 3.2), (195, 843, 3.2), (183, 855, 3.2), (177, 870, 3.2), (175, 888, 3), (176.5, 907, 2.8), (176, 930, 2.8), (178, 950, 2.6), (182, 970, 2.2), (187, 990, 1)], material="glow", height=.0018)
        W("leg", B=[(1034, 723, 1), (1022, 738, 2.4), (1009, 757, 2.8), (999, 780, 3), (995, 805, 3.2), (998, 828, 3.2), (1008, 850, 3), (1021, 871, 2.6), (1036, 891, 1.2)], material="glow", height=.0018)
        W("leg", F=[(160, 890, 2), (151, 908, 5), (147.5, 925, 7), (146.5, 942, 11), (151, 958, 14), (159, 975, 17), (168, 993, 20), (177, 1010, 21), (186, 1030, 20), (191, 1042, 18)], height=.0034)
        W("leg", B=[(1039, 893, 2), (1045, 910, 6), (1046, 930, 9), (1042, 950, 13), (1034, 970, 16), (1026, 990, 19), (1019, 1008, 20), (1012, 1030, 19), (1009, 1042, 17)], height=.0034)
        if T:
            self.opening_edges()
        # edges: silver at the neck, arm and cut-out, plain cord round the short leg
        for q, n in self.hems:
            z = q[:, 2].mean()
            if z > .5:
                short = z < self.crotch + .09; self.pipe(q, n, self.suitsurf, .0022 if short else .0029, "leather_arm" if short else "silver")
        self.panel_lines()

    def opening_edges(self):
        """Two waves that frame the cut-out and tie the upper piece to the lower one."""
        z = lambda c, a: self.sheet.z(PchipInterpolator(*zip(*c))(a)); L = Limb(self.trunk, [[0, 0, self.crotch], [0, 0, self.neck]], [0, -1, 0], [1, 0, 0]); t = lambda q: (q - self.crotch) / (self.neck - self.crotch)
        for c, up, wd in ((self.OPEN_TOP, 1, [(0, .001), (.12, .007), (.35, .013), (.6, .017), (.82, .011), (1, .001)]), (self.OPEN_LOW, -1, [(0, .001), (.14, .009), (.4, .017), (.62, .024), (.84, .013), (1, .001)])):
            a = np.linspace(-176, 58, 30); u = np.linspace(0, 1, 30); w = widths(30, wd); p = L.at(a, t(z(c, a) + up * (w * .34 + .0005)))
            self.parts.append(ribbon(self.suitsurf, finite(p), wd, .0050, "silver", section=WAVE, step=.0095, cap=True))
        a = np.linspace(-158, 26, 24); self.parts.append(ribbon(self.suitsurf, finite(L.at(a, t(z(self.OPEN_LOW, a) - .030 - .006 * np.sin(np.radians(a * 2))))), [(0, .001), (.5, .0042), (1, .001)], .0018, "glow", section=FLAT, step=.0095))

    def panel_lines(self):
        S = self.line
        S("torso", F=[(352, 427), (335, 450), (318, 473), (300, 505), (282, 535), (262, 562)]); S("torso", F=[(262, 562), (275, 595), (287, 626)]); S("torso", F=[(247, 574), (236, 600), (232, 636)]); S("leg", F=[(232, 642), (234, 672), (240, 706)])
        S("torso", F=[(362, 486), (348, 500), (338, 522), (334, 545), (336, 562)]);
        S("leg", F=[(170, 737), (183, 760), (192, 785), (194, 805), (189, 828), (180, 845), (173, 857)]); S("leg", F=[(222, 850), (216, 890), (208, 930), (200, 985)], width=.8)
        S("torso", B=[(913, 482), (913, 520), (912, 560), (911, 600), (910, 630)]); S("torso", B=[(916, 505), (935, 518), (958, 529), (975, 543), (988, 562), (997, 590), (999, 612), (997, 636)]); S("leg", B=[(996, 645), (985, 670), (968, 700), (952, 730), (944, 760)])
        S("torso", B=[(852, 527), (838, 560), (830, 590), (829, 620), (838, 648)]); S("torso", B=[(880, 300), (893, 330), (906, 352)], width=.7); S("leg", B=[(1000, 860), (1008, 900), (1010, 950), (1006, 1000)], width=.8)


def _profile(p, w):
    """Width table over the length of a path."""
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; s = s / s[-1]; k = np.r_[True, np.diff(s) > 1e-6]
    return list(zip(s[k], np.maximum(w[k], .0004)))
