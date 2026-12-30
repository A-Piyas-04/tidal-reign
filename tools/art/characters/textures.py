"""Step 3: paint skin and suit textures for a hero.

    python textures.py <work_dir> <out_dir> hero_female|hero_female_tide|hero_male|hero_male_storm|shared

Both of her costumes share the skin; hero_female_tide paints only its own cloth, as does hero_male_storm.

hero_female:head, :body and :suit paint one part only, so the parts can run side by side.
"""
import sys, os, glob, pickle, re
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import meshlib as ml
from raster import rasterise, dilate, attr, noise, normal_map
from rig import Body, smooth, unit

HERE = os.path.dirname(os.path.abspath(__file__))
MPFB = os.path.join(HERE, "../../blender/portable/extensions")
USER = os.path.join(MPFB, ".user/user_default/mpfb/data")


def groups():
    src = open(os.path.join(MPFB, "user_default/mpfb/entities/socketobject/_extra_vertex_groups.py")).read()
    g = {}; exec(src, {"__name__": "x"}, g)
    out = {}
    for k, v in g["vertex_group_information"]["basemesh"].items():
        idx = []
        for x in v:
            idx += list(range(x[0], x[1] + 1)) if isinstance(x, (list, tuple)) else [x]
        out[k] = np.array(idx, int)
    return out


def save(path, a, mode=None):
    a = np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(a, mode).save(path, optimize=False)
    print("wrote", os.path.basename(path), a.shape)


def lerp(a, b, k):
    return a + (np.asarray(b, float) - a) * (k[..., None] if np.ndim(k) and np.ndim(a) > np.ndim(k) else k)


def blur(a, s):
    return ndimage.gaussian_filter(a, (s, s, 0) if a.ndim == 3 else s)


def skin_source(name):
    from specs import HEROES
    f = glob.glob(f"{USER}/skins/{HEROES[name]['skin']}/*.png")[0]
    return np.asarray(Image.open(f).convert("RGB")).astype(np.float32) / 255


def tone(img, name):
    """Fair, even skin: pull the hue together and lift blotches."""
    lum = img @ [0.3, 0.59, 0.11]
    low = blur(img, 40)
    target = np.array([0.90, 0.715, 0.61]) if name == "hero_female" else np.array([0.85, 0.675, 0.575])
    base = 0.62 * target + 0.38 * low
    detail = img - blur(img, 9)
    mid = blur(img, 9) - low
    return np.clip(base + mid * 0.45 + detail * 0.7, 0, 1)


def hero(work, out, name):
    name, _, only = name.partition(":")
    female = name == "hero_female"
    b = Body(work, name); d = pickle.load(open(f"{work}/{name}_build.pkl", "rb"))
    G = groups(); src = skin_source(name)
    from forms import seat_brows
    if female:
        import heroine
        heroine.sculpt(b)
    seat_brows(b)
    t, u = ml.quads_to_tris(b.f, b.uv); n = ml.normals(b.v, t)
    lo, sz = d["head_box"]
    from specs import HEROES
    for p in ("eyelashes",):
        a = HEROES[name][p]; im = Image.open(f"{USER}/{p}/{a}/{a}.png").convert("RGBA").resize((512, 512), Image.LANCZOS)
        if p == "eyelashes":  # thinner clumps
            px = np.asarray(im).astype(np.float32); px[..., 3] = 255 * (px[..., 3] / 255) ** (1.3 if female else 2.0); im = Image.fromarray(px.astype(np.uint8), "RGBA")
        im.save(f"{out}/{name}_{p}.png")
    if only in ("", "head"):
        head_maps(work, out, name, b, src, G, lo, sz, t, u, n)
    vg = lambda key: np.bincount(G[key], minlength=len(b.v))[:len(b.v)].clip(0, 1).astype(float)
    if only in ("", "body"):
        # ---- body skin --------------------------------------------------------
        body = tone(src, name)
        tri, bary = rasterise(u, 2048); mask = tri >= 0; P = attr(tri, bary, t, b.v)
        low = blur(body, 30)
        # covered areas carry a flat tone, no anatomy detail
        cov = attr(tri, bary, t, smooth(0.012, 0.025, d["cover"]) * (b.weight("head") < 0.3))
        flat = np.array([0.80, 0.63, 0.55])
        if female:  # the chest beside the neckline: the plain colour of the skin above it
            z = b.v[:, 2] - b.p("clavicle_l")[2]; ax = np.abs(b.v[:, 0]); plain = smooth(-.045, -.075, z) * smooth(-.30, -.26, z) * smooth(.02, -.02, b.v[:, 1]) * (b.weight("lowerarm", "hand") < .1) * smooth(.45, .25, b.weight("upperarm"))
            above = attr(tri, bary, t, ((z > -.05) & (z < -.01) & (b.v[:, 1] < -.03) & (ax < .12)).astype(float)) > .5; plain = attr(tri, bary, t, plain)
            body = lerp(body, np.median(body[above & mask], 0), plain)
        body = lerp(body, flat, cov)
        er = np.zeros(len(b.v)); er[np.where(vg("ears") > 0)[0]] = 1; er = attr(tri, bary, t, er); body = lerp(body, body * [1.02, 0.86, 0.84], er * 0.5)
        nails = attr(tri, bary, t, vg("fingernails")); body = lerp(body, [0.90, 0.70, 0.66], nails * 0.6)
        if female:
            h, tint = body_relief(b, P, mask, noise(2048, 420, 41, 2)); h = h * (1 - cov); tint = tint * (1 - plain); h = h * (1 - plain); h = dilate(h, mask); body = lerp(body, body * [0.86, 0.72, 0.68], tint * (1 - cov))
            save(f"{out}/{name}_body_normal.png", dilate(normal_map(h, 1.0), mask))
        save(f"{out}/{name}_body_albedo.png", dilate(np.clip(body, 0, 1), mask, 8))
    if only not in ("", "suit"):
        return
    if female:
        return suit_only(work, out, name)
    # ---- suit -------------------------------------------------------------
    S = 2048
    suit = [s for s in d["surfaces"] if s["material"] == "suit"][0]
    tri, bary = rasterise(suit["uv"][suit["f"]], S); mask = tri >= 0
    P = attr(tri, bary, suit["f"], suit["v"]); m = P[mask]
    seam = np.full((S, S), 1.0, np.float32); best = np.full(len(m), 1.0)
    for c, w in d["lines"]:
        dd, _ = cKDTree(_dense(c, 0.001)).query(m, distance_upper_bound=0.03)
        best = np.minimum(best, np.where(np.isfinite(dd), dd / max(w, 0.3), 1))
    seam[mask] = best
    trims = np.concatenate([_scatter(s["v"], s["f"], 160000) for s in d["surfaces"] if s["material"] in ("silver", "glow", "glow_swirl")])
    td = np.full((S, S), 1.0, np.float32); td[mask] = np.minimum(cKDTree(trims).query(m)[0], 1)
    # a raised, softly rounded welt with a stitched groove each side
    ridge = np.exp(-(seam / 0.0016) ** 2); groove = np.exp(-((seam - 0.0034) / 0.0010) ** 2)
    px = 0.001  # about one texel in metres
    h = ridge * 1.5 - groove * 0.7
    muscle = (noise(S, 12, 21, 3) - 0.5) * 2.0
    h = blur(h + muscle, 0.7)
    save(f"{out}/{name}_suit_normal.png", dilate(normal_map(h, 1.0), mask))
    ao = 1 - 0.55 * np.exp(-(td / 0.007)) - 0.35 * groove
    # panel shading: darker towards seams' far side gives the tailored two-tone look
    panel = smooth(0.0, 0.030, seam) * 0.5 + 0.5 * noise(S, 10, 5, 3)
    save(f"{out}/{name}_suit_mask.png", dilate(np.stack([np.clip(ao, 0, 1), ridge, np.clip(panel, 0, 1)], -1), mask))


def head_maps(work, out, name, b, src, G, lo, sz, t, u, n):
    from specs import HEROES
    female = name == "hero_female"; S = 2048
    sel = ((u[:, :, 0] > 0.638) & (u[:, :, 1] > 0.145)).all(1)
    ht, hu = t[sel], (u[sel] - lo) / sz
    tri, bary = rasterise(hu, S); mask = tri >= 0
    P = attr(tri, bary, ht, b.v); N = attr(tri, bary, ht, n)
    crop = Image.fromarray((tone(src, name) * 255).astype(np.uint8)).transform(
        (S, S), Image.EXTENT, (lo[0] * 2048, (1 - lo[1] - sz) * 2048, (lo[0] + sz) * 2048, (1 - lo[1]) * 2048), Image.BICUBIC)
    img = np.asarray(crop).astype(np.float32) / 255
    vg = lambda key: np.bincount(G[key], minlength=len(b.v))[:len(b.v)].clip(0, 1).astype(float)
    lips = attr(tri, bary, ht, vg("lips")); lips = blur(smooth(0.25, 0.75, lips).astype(np.float32), 3)
    m = P[mask]
    dist = lambda pts: _dist(mask, m, pts)
    fine = noise(S, 256, 3, 3); mid = noise(S, 24, 4, 4)
    eyes = b.parts["eyes"]["v"]; lashes = b.parts["eyelashes"]["v"]; brows = b.parts["eyebrows"]["v"]
    # colour zones
    face = smooth(-0.02, -0.07, P[..., 1])
    eyec = [eyes[eyes[:, 0] * s > 0].mean(0) for s in (1, -1)]
    ez = eyec[0][2]; ex = abs(eyec[0][0]); fy = eyes[:, 1].min()
    gauss = lambda c, r: np.exp(-(((P - c) / r) ** 2).sum(-1)) * mask
    blush = gauss([ex * 1.45, fy + 0.02, ez - 0.036], [.020, .05, .015]) + gauss([-ex * 1.45, fy + 0.02, ez - 0.036], [.020, .05, .015])
    nose = gauss([0, fy - 0.028, ez - 0.040], [.013, .022, .012])
    ears_v = np.where(vg("ears") > 0)[0]
    img = lerp(img, img * [1.02, 0.80, 0.79], blush * (0.42 if female else 0.30))
    img = lerp(img, img * [1.02, 0.86, 0.84], nose * 0.5)
    if not female:  # beard shadow
        jaw = smooth(ez - 0.058, ez - 0.080, P[..., 2]) * smooth(0.0, -0.05, P[..., 1]) * smooth(ez - 0.150, ez - 0.125, P[..., 2]) * (1 - lips)
        img = lerp(img, img * [0.90, 0.905, 0.93], jaw * (0.65 + 0.35 * fine))
        img = lerp(img, img * [1.0, 0.93, 0.90], face * 0.35)
    # lips
    lipcol = np.array([0.735, 0.360, 0.335]) if female else np.array([0.76, 0.50, 0.455])
    lum = (img @ [0.3, 0.59, 0.11]); lumn = (lum / np.maximum(blur(lum, 25), 1e-3))[..., None]
    img = lerp(img, lipcol * np.clip(lumn, 0.55, 1.25), lips * (0.74 if female else 0.55))
    # eye make-up: liner on the lash line, shadow above
    up = lashes[lashes[:, 2] > np.interp(np.abs(lashes[:, 0]), [ex - .015, ex + .015], [ez, ez])]
    ld = dist(lashes); above = smooth(ez - 0.004, ez + 0.004, P[..., 2])
    import face as motion
    shift = motion.lids(b, eyes, 1.0 if female else 0.84); drawn = attr(tri, bary, ht, b.v + shift); lid = smooth(0.0008, 0.003, np.linalg.norm(drawn - P, axis=-1)) * mask
    rims = [motion.rim(b, shift, s) for s in (1, -1)]; md = drawn[mask]
    root = dist(np.concatenate([_dense(r[0], 0.0002) for r in rims] + [_lower_rim(lashes, eyes)]))
    # the lid is painted as it looks when shut, so nothing smears when it closes
    root_shut = _dist(mask, md, np.concatenate([_dense(r[1], 0.0002) for r in rims])); line = root * (1 - lid) + root_shut * lid
    even = blur((img * lid[..., None]).astype(np.float32), 14) / np.maximum(blur(lid.astype(np.float32), 14), 1e-3)[..., None]; img = lerp(img, even, lid * 0.8)
    outer = smooth(ex - 0.008, ex + 0.018, np.abs(P[..., 0]))
    if female:
        img = lerp(img, [0.42, 0.20, 0.17], np.exp(-(root / 0.0085) ** 2) * (0.10 + 0.24 * above) * (0.55 + 0.45 * outer))
        img = lerp(img, [0.075, 0.035, 0.035], np.exp(-(line / 0.0014) ** 2) * (0.20 + 0.52 * above))
        for e in eyec:  # a fine wing from the outer corner
            sd = np.sign(e[0]); rim_ = motion.rim(b, shift, sd)[0][-1]; wing = np.linspace(0, 1, 60)[:, None] * np.array([sd * .0085, .004, .0042]) + rim_
            k = np.abs(P[..., 0] - rim_[0]) / .0085; img = lerp(img, [0.075, 0.035, 0.035], np.exp(-(dist(wing) / (0.0022 * np.clip(1.05 - k, .25, 1))) ** 2) * .62 * smooth(1.05, .7, k))
    else:
        img = lerp(img, [0.40, 0.23, 0.20], np.exp(-(root / 0.0065) ** 2) * (0.18 + 0.22 * above))
        img = lerp(img, [0.10, 0.055, 0.05], np.exp(-(line / 0.0013) ** 2) * (0.25 + 0.45 * above))
    # brows and the edge of the hair, painted hair by hair
    import strokes
    from hair import hairline, centre
    pts = _opaque(b.parts["eyebrows"], f"{USER}/eyebrows/{HEROES[name]['eyebrows']}/{HEROES[name]['eyebrows']}.png") * 1000
    front = smooth(eyes[:, 1].mean() + 0.022, eyes[:, 1].mean() + 0.012, P[..., 1]) * mask; hairs = np.zeros((S, S), np.float32)
    for sd in (1, -1):
        c = strokes.brow(np.abs(pts[pts[:, 0] * sd > 0][:, [0, 2]]), female, 20 + sd, (ex * 1000, ez * 1000)); q = (P[..., 0] * sd > 0) * front
        X, Z = P[..., 0] * sd * 1000, P[..., 2] * 1000; cov, und, tn = (c.sample(k, X, Z) * q for k in (c.cover, c.under, c.tone))
        img = lerp(img, img * [0.60, 0.50, 0.50], und)
        img = lerp(img, np.array([0.125, 0.090, 0.095]) + tn[..., None] * [0.085, 0.065, 0.060], cov * 0.92); hairs = np.maximum(hairs, cov)
    edge = hairline(P.reshape(-1, 3), b, female).reshape(S, S); cc, _ = centre(b, female)
    az = np.degrees(np.arctan2(P[..., 0], -(P[..., 1] - cc[1]))); c = strokes.hairline(female)
    q = mask * (np.abs(az) < 124) * smooth(-0.013, -0.010, edge); cov = c.sample(c.cover, az * 1.5, np.clip(edge * 1000, -13.5, 33)) * q
    hl = smooth(0.002, 0.016, edge + (fine - 0.5) * 0.010 + (mid - 0.5) * 0.007) * mask
    img = lerp(img, img * [0.80, 0.74, 0.76], blur(smooth(-0.004, 0.010, edge).astype(np.float32), 5) * mask * (1 - hl) * 0.55)
    hl = np.maximum(blur(hl.astype(np.float32), 2.0), cov * 0.9); img = lerp(img, [0.050, 0.050, 0.082], hl * 0.94)
    save(f"{out}/{name}_head_albedo.png", dilate(np.clip(img, 0, 1), mask))
    # surface detail
    raw = np.asarray(crop).astype(np.float32).mean(2) / 255
    # relief stays quiet: strong bumps show as rash where the light grazes the cheek
    h = (raw - blur(raw, 6)) * (5 if female else 10) + ((fine - 0.5) * 0.55 + (noise(S, 512, 9, 1) - 0.5) * 0.45) * (0.4 if female else 1.0)
    lipline = np.sin(P[..., 0] * (4100 if female else 5200) + noise(S, 64, 8, 2) * (14 if female else 5)) * lips * (0.10 if female else 0.28)
    h = h * (1 - 0.8 * lips) * (1 - hl) * (1 - 0.85 * lid) + lipline * 0.9 + hairs * 0.9
    save(f"{out}/{name}_head_normal.png", dilate(normal_map(h, 0.55), mask))
    # dry, matt skin; only the lips and the inner nose wings keep a little sheen
    rough = 0.66 - 0.04 * gauss([0, fy - 0.028, ez - 0.040], [.010, .02, .010]) + (fine - 0.5) * 0.16 + (mid - 0.5) * 0.08
    rough = lerp(rough, 0.46 if female else 0.54, lips); rough = lerp(rough, 0.78, np.maximum(hl, hairs))
    thin = np.clip(nose * 0.7 + lips * 0.6, 0, 1)
    er = np.zeros(len(b.v)); er[ears_v] = 1; thin = np.maximum(thin, attr(tri, bary, ht, er))
    save(f"{out}/{name}_head_surface.png", dilate(np.stack([rough, thin, 1 - 0.0 * rough], -1), mask))


def suit_only(work, out, name):
    """Cloth maps of one costume."""
    S = 2048; d = pickle.load(open(f"{work}/{name}_build.pkl", "rb"))
    suit = [s for s in d["surfaces"] if s["material"] == "suit"][0]
    tri, bary = rasterise(suit["uv"][suit["f"]], S); mask = tri >= 0
    P = attr(tri, bary, suit["f"], suit["v"]); m = P[mask]
    seam = np.full((S, S), 1.0, np.float32); best = np.full(len(m), 1.0); way = np.zeros(len(m))
    for c, w in d["lines"]:
        q = _dense(c, 0.001); dd, ii = cKDTree(q).query(m, distance_upper_bound=0.03); ok = np.isfinite(dd); new = np.where(ok, dd / max(w, 0.3), 1)
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]; way = np.where(new < best, L[np.minimum(ii, len(q) - 1)], way); best = np.minimum(best, new)
    seam[mask] = best; run = np.zeros((S, S), np.float32); run[mask] = way
    trims = np.concatenate([_scatter(s["v"], s["f"], 160000) for s in d["surfaces"] if s["material"] in ("silver", "glow", "glow_swirl")])
    td = np.full((S, S), 1.0, np.float32); td[mask] = np.minimum(cKDTree(trims).query(m)[0], 1)
    # a slim raised cord, a groove each side and a row of stitches beyond it
    ridge = np.exp(-(seam / 0.0013) ** 2); groove = np.exp(-((seam - 0.0029) / 0.0009) ** 2); stitch = np.exp(-((seam - 0.0056) / 0.0009) ** 2) * ((run / 0.0046) % 1 < 0.62)
    # cloth pulled between armour plates forms faint tension folds
    fold = (noise(S, 14, 21, 3) - 0.5) * 2.0 + (noise(S, 60, 22, 2) - 0.5) * 0.5
    h = blur(ridge * 1.5 - groove * 0.8 + stitch * 0.7 + fold, 0.6); save(f"{out}/{name}_suit_normal.png", dilate(normal_map(h, 1.0), mask))
    ao = 1 - 0.60 * np.exp(-(td / 0.006)) - 0.35 * groove; panel = smooth(0.0, 0.030, seam) * 0.45 + 0.55 * noise(S, 10, 5, 3)
    save(f"{out}/{name}_suit_mask.png", dilate(np.stack([np.clip(ao, 0, 1), np.clip(ridge + stitch * 0.55, 0, 1), np.clip(panel, 0, 1)], -1), mask))


def body_relief(b, P, mask, pores):
    """Painted anatomy of the bare skin: height for the normal map and a tint for the hollows."""
    from heroine import sculpt_lines
    m = P[mask]; out = np.zeros(mask.shape, np.float32); tint = np.zeros(mask.shape, np.float32); h = np.zeros(len(m)); c = np.zeros(len(m)); lines = sculpt_lines(b)
    def near(q):
        d, i = cKDTree(q).query(m); return d, i / max(len(q) - 1, 1), m[:, 2] - q[i, 2]
    bump = lambda d, r: np.exp(-(d / r) ** 2)
    for s in "lr":
        d, u, up = near(lines["clavicle_" + s]); f = smooth(0, .1, u) * smooth(1.0, .7, u)
        h += 5.0 * bump(d, .0075) * f - 3.5 * bump(np.hypot(d - .017, 0), .010) * f; c += .55 * bump(d - .016, .009) * f * (up > 0) + .25 * bump(d - .016, .009) * f * (up < 0)
        d, u, up = near(lines["tendon_" + s]); f = smooth(1, .6, u); h += 2.6 * bump(d, .0065) * f - 1.4 * bump(d - .014, .008) * f; c += .16 * bump(d - .013, .007) * f
        for bone, off, r, dz in (("calf_" + s, -.02, .026, .012),):  # knee cap
            k = b.p(bone); q = np.array([[k[0], b.v[(np.abs(b.v[:, 2] - k[2]) < .01) & (b.v[:, 0] * k[0] > 0)][:, 1].min(), k[2] + dz]]); d, _, up = near(q); h += 2.6 * bump(d - .010, .016) - 2.0 * bump(d - .036, .010); c += .16 * bump(d - .036, .010)
        sh, el = b.p("upperarm_" + s), b.p("lowerarm_" + s); q = np.array([sh + (el - sh) * t + np.array([np.sign(sh[0]) * .035, -.006, .012]) for t in np.linspace(.28, .55, 8)]); d, _, _ = near(q); h -= 1.8 * bump(d - .012, .012)  # below the shoulder muscle
        q = np.array([[np.sign(sh[0]) * x, .10, z] for x, z in ((.055, 1.30), (.062, 1.34), (.070, 1.375), (.085, 1.40))]) * [1, 1, b.v[:, 2].max() / 1.776]; back = m[:, 1] > .02; d, _, _ = near(q); h += 3.0 * bump(np.maximum(d - .035, 0), .010) * back  # shoulder blade
    d, u, _ = near(lines["sternum"]); h -= 2.4 * bump(d, .007) * smooth(1, .4, u); c += .18 * bump(d, .008) * smooth(1, .4, u)
    # spine furrow, stomach middle line and the slope beside it
    z = m[:, 2]; back = smooth(.02, .06, m[:, 1]); k = b.v[:, 2].max() / 1.776; h -= 3.2 * bump(m[:, 0], .009) * back * smooth(1.06, 1.12, z / k) * smooth(1.46, 1.38, z / k); c += .20 * bump(m[:, 0], .010) * back * smooth(1.06, 1.12, z / k) * smooth(1.46, 1.38, z / k)
    front = smooth(-.03, -.07, m[:, 1]) * (np.abs(m[:, 0]) < .14); belly = smooth(1.00, 1.05, z / k) * smooth(1.27, 1.22, z / k) * front; h -= 2.2 * bump(m[:, 0], .0055) * belly; c += .10 * bump(m[:, 0], .006) * belly
    x = np.abs(m[:, 0]); edge = np.interp(z / k, [1.02, 1.10, 1.18, 1.25], [.046, .056, .064, .070]); h -= 1.9 * bump(x - edge, .009) * belly; c += .10 * bump(x - edge, .009) * belly
    out[mask] = h; tint[mask] = np.clip(c, 0, .7)
    out = dilate(out, mask); tint = dilate(tint, mask); return blur(out, 2.0) + (pores - .5) * .22 + (noise(mask.shape[0], 90, 43, 3) - .5) * .25, blur(tint, 2.0)


def _tile_noise(S, f, seed, octaves):
    """Seamless value noise."""
    r = np.random.default_rng(seed); out = np.zeros((S, S)); amp = tot = 1.0; tot = 0.0; x = np.arange(S) / S
    for o in range(octaves):
        n = min(f * 2 ** o, S); g = np.pad(r.random((n, n)), ((0, 1), (0, 1)), mode="wrap"); q = x * n; i = q.astype(int); a = q - i; a = a * a * (3 - 2 * a)
        A = g[i][:, i] * (1 - a)[None] + g[i][:, i + 1] * a[None]; B = g[i + 1][:, i] * (1 - a)[None] + g[i + 1][:, i + 1] * a[None]
        out += (A * (1 - a)[:, None] + B * a[:, None]) * amp; tot += amp; amp *= .5
    return (out / tot).astype(np.float32)


def _dist(mask, m, pts):
    out = np.full(mask.shape, 1.0, np.float32); out[mask] = cKDTree(pts).query(m)[0]
    return out


def _dense(p, step=0.0012):
    if len(p) < 200:
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; s = np.linspace(0, L[-1], max(2, int(L[-1] / step)))
        if step <= 0.001 or len(p) < 100:
            return np.stack([np.interp(s, L, p[:, k]) for k in range(3)], 1)
    return p


def _scatter(v, t, n, seed=0):
    """Even random points on a mesh."""
    r = np.random.default_rng(seed); a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1); i = r.choice(len(t), n, p=area / area.sum())
    x, y = r.random((2, n)); f = x + y > 1; x[f], y[f] = 1 - x[f], 1 - y[f]
    return a[i] + (b[i] - a[i]) * x[:, None] + (c[i] - a[i]) * y[:, None]


def _opaque(p, image):
    """Points on a card mesh where its texture is solid."""
    a = np.asarray(Image.open(image).convert("RGBA"))[:, :, 3]; r = np.random.default_rng(3); n = 60000
    t, u = ml.quads_to_tris(p["f"], p["uv"]); i = r.integers(0, len(t), n); x, y = r.random((2, n)); f = x + y > 1; x[f], y[f] = 1 - x[f], 1 - y[f]
    w = np.stack([1 - x - y, x, y], 1); uv = np.einsum("ij,ijk->ik", w, u[i]); q = np.einsum("ij,ijk->ik", w, p["v"][t[i]])
    px = np.clip((uv[:, 0] * a.shape[1]).astype(int), 0, a.shape[1] - 1); py = np.clip(((1 - uv[:, 1]) * a.shape[0]).astype(int), 0, a.shape[0] - 1)
    return q[a[py, px] > 110]


def _lower_rim(lashes, eyes):
    """Smooth line where the lower lashes grow, both eyes."""
    out = []
    for s in (1, -1):
        e = eyes[eyes[:, 0] * s > 0]; c = (e.min(0) + e.max(0)) / 2; l = lashes[lashes[:, 0] * s > 0]; l = l[(l[:, 2] < c[2] - 0.0035)]
        far = np.linalg.norm(l - c, axis=1); l = l[far < np.percentile(far, 40)]; x = np.linspace(l[:, 0].min(), l[:, 0].max(), 160)
        out.append(np.stack([x] + [np.polyval(np.polyfit(l[:, 0], l[:, i], 3), x) for i in (1, 2)], 1))
    return np.concatenate(out)


def shared(work, out):
    # woven scale cloth: staggered chevrons, tileable
    S = 512; y, x = np.mgrid[0:S, 0:S] / S; n = 16
    a = (x * n + 0.5 * (np.floor(y * n * 2) % 2)) % 1; r = (y * n * 2) % 1
    chev = np.abs(a - 0.5) * 2
    k = (r + chev * 0.55) % 1
    h = np.sin(np.pi * np.clip(k, 0, 1)) ** 0.6 * (1 - 0.25 * chev)
    thread = 0.5 + 0.5 * np.sin((x * n * 8 + y * n * 6) * 2 * np.pi)
    h = blur((h * 3.2 + thread * 0.22).astype(np.float32), 0.8)
    nm = normal_map(h, 1.0); hh = (h - h.min()) / (h.max() - h.min())
    save(f"{out}/weave_normal.png", nm); save(f"{out}/weave_height.png", hh)
    # leather: cells
    rng = np.random.default_rng(2); p = rng.random((900, 2)); q = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    d, _ = cKDTree(q).query(np.stack([x, y], -1).reshape(-1, 2), k=2); c = np.clip((d[:, 1] - d[:, 0]).reshape(S, S) * 45, 0, 1)
    save(f"{out}/leather_normal.png", normal_map(blur((c * 1.6 + noise(S, 64, 5, 2) * 0.8).astype(np.float32), 0.8), 1.0))
    save(f"{out}/leather_height.png", np.clip(0.55 + 0.45 * c, 0, 1))
    # painted armour: scratches, blotches, fine grain
    r = np.random.default_rng(11); D = 1024; sc = np.zeros((D, D), np.float32); from PIL import ImageDraw
    im = Image.new("L", (D * 3, D * 3)); dr = ImageDraw.Draw(im)
    for _ in range(520):
        x, y = r.uniform(0, D, 2); a = r.normal(.6, .5); ln = r.exponential(46) + 8; g = int(r.uniform(90, 255)); w = 1 if r.random() < .85 else 2
        for ox in range(3):
            for oy in range(3):
                dr.line([(x + ox * D, y + oy * D), (x + ox * D + np.cos(a) * ln, y + oy * D + np.sin(a) * ln)], fill=g, width=w)
    sc = np.asarray(im.crop((D, D, 2 * D, 2 * D))).astype(np.float32) / 255; tl = lambda f, seed, o: _tile_noise(D, f, seed, o)
    chips = smooth(.62, .74, tl(48, 5, 4)) * .8; bl = tl(5, 6, 5); fine = tl(256, 7, 1)
    scr = np.clip(np.maximum(blur(sc, .6), chips) * .85 + tl(64, 8, 3) * .35, 0, 1)
    save(f"{out}/armor_detail.png", np.stack([scr, np.clip((bl - .5) * 1.6 + .5, 0, 1), fine], -1))
    save(f"{out}/armor_normal.png", normal_map((fine - .5) * .5 - blur(sc, .7) * 1.4 - chips * .8 + tl(90, 9, 2) * .7, .8))
    # brushed metal: long streaks along u
    rng = np.random.default_rng(7); base = rng.random((S, S))
    streak = np.zeros((S, S))
    for w, amp in ((90, 1.0), (30, 0.5), (200, 1.0)):
        streak += amp * ndimage.uniform_filter1d(ndimage.gaussian_filter1d(base, 0.6 if w < 100 else 1.6, axis=0, mode="wrap"), w, axis=1, mode="wrap") * w ** 0.5
        base = np.roll(base, 77, 0)
    streak = (streak - streak.mean()) / streak.std()
    streak = np.clip(0.5 + streak * 0.17, 0, 1); ding = noise(S, 8, 31, 4)
    save(f"{out}/brushed.png", np.stack([streak, ding, streak * 0], -1))
    save(f"{out}/brushed_normal.png", normal_map(streak * 1.5, 1.0))
    # flowing water light for the inlays
    w1, w2, w3 = noise(S, 5, 11, 5), noise(S, 7, 12, 5), noise(S, 11, 13, 4)
    fil = lambda q: np.exp(-(np.abs(q - 0.5) / 0.035) ** 1.0)
    save(f"{out}/water_light.png", np.stack([np.clip(fil(w1) + 0.7 * fil(w2), 0, 1), w3, w2], -1))
    # skin grain: pits of different depth joined by faint creases, tileable
    r = np.random.default_rng(12); q = r.random((1150, 2)) * S; tile = np.concatenate([q + [i * S, j * S] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    dd, ii = cKDTree(tile).query(np.stack(np.mgrid[0:S, 0:S], -1).reshape(-1, 2) + .5, k=2); amp = r.uniform(.3, 1, 1150)[ii[:, 0] % 1150]
    pit = (-np.exp(-(dd[:, 0] / 2.1) ** 2) * amp - .30 * np.exp(-((dd[:, 1] - dd[:, 0]) / 1.5) ** 2)).reshape(S, S)
    save(f"{out}/skin_grain_normal.png", normal_map(ndimage.gaussian_filter(pit, .8, mode="wrap") + _tile_noise(S, 40, 5, 2) * .5, 1.0))
    # irises: clear blue with a dark rim
    e = np.asarray(Image.open(f"{USER}/eyes/materials/lightblue_eye.png").convert("RGB")).astype(np.float32) / 255
    sat = e.max(-1) - e.min(-1); iris = smooth(0.10, 0.22, blur(((e[..., 2] - e[..., 0]) > 0.06).astype(np.float32), 2))
    lum = e @ [0.3, 0.59, 0.11]
    blue = np.stack([lum ** 1.5 * 0.36, lum ** 1.2 * 0.53, lum ** 1.0 * 0.74], -1)
    sclera = lerp(np.repeat(blur(e, 3).mean(-1)[..., None], 3, -1) * [1.12, 1.07, 1.05], e, np.full(lum.shape, 0.35))
    save(f"{out}/eye_albedo.png", np.clip(lerp(sclera, blue, iris), 0, 1))
    from hair import atlas
    atlas(out)


if __name__ == "__main__":
    work, out = sys.argv[1:3]
    os.makedirs(out, exist_ok=True)
    for a in sys.argv[3:]:
        shared(work, out) if a == "shared" else suit_only(work, out, a) if a in ("hero_female_tide", "hero_male_storm") else hero(work, out, a)
