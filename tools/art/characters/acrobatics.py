"""Jumps, dodges, the blade combo, the vortex and surf tricks: whole-body moves posed by hand.

A move is posed upright first; tumble() then turns the whole body about the hips, so a
flip is a few poses plus one angle curve. Angles in degrees. Pitch is forward, yaw is
to the left, roll tips the head to the character's left.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation as R
from motion import Clip, FPS, keyed, rx, ry, rz

# Arms: (upper arm, forearm) directions in chest space: out, forward, up.
WIDE = dict(l_arm=((1, -.10, -.02), (1, .22, -.22)), r_arm=((1, -.10, -.02), (1, .22, -.22)), l_curl=12, r_curl=12)
WIDE_HIGH = dict(l_arm=((1, -.05, .30), (1, .15, .22)), r_arm=((1, -.05, .30), (1, .15, .22)), l_curl=10, r_curl=10)
TUCKED = dict(l_arm=((.35, .80, -.55), (-.35, .75, -.60)), r_arm=((.35, .80, -.55), (-.35, .75, -.60)), l_curl=50, r_curl=50)
SLOT = dict(l_arm=((.45, .10, -1), (.05, .80, -.35)), r_arm=((.45, .10, -1), (.05, .80, -.35)), l_curl=34, r_curl=34)
OVERHEAD = dict(l_arm=((.28, .20, 1), (-.05, .25, 1)), r_arm=((.28, .20, 1), (-.05, .25, 1)), l_curl=8, r_curl=8, clav=(20, 20))
READY = dict(l_foot=(.13, .17, 0, 6, 0, .05), r_foot=(.15, -.19, 0, 30, 0, .15), pelvis=(0, 0, -.045), hips=(3, -22, 0), spine=(5, 14, 0), neck=(-2, 6, 0),
             l_arm=((.40, .15, -1), (.10, .75, -.65)), r_arm=((.42, .05, -1), (.10, .8, -.5)), l_curl=28, r_curl=28)


def tumble(c, turns, lift=()):
    """Turn the whole body about the hips. turns: (time, pitch, yaw, roll); lift: (time, metres)."""
    x = np.arange(len(c)) / FPS; k = np.array(turns, float); a = np.stack([PchipInterpolator(k[:, 0], k[:, i])(np.clip(x, k[0, 0], k[-1, 0])) for i in (1, 2, 3)], 1)
    c = c.copy(); root = c.sk.i("Root")
    for f in range(len(c)):
        c.W[f] = rz(a[f, 1]) @ rx(a[f, 0]) @ ry(a[f, 2]) @ c.W[f]
    c.W[:, root] = c.sk.rot[root]
    if len(lift):
        k = np.array(lift, float); c.p[:, 2] += PchipInterpolator(k[:, 0], k[:, 1])(np.clip(x, k[0, 0], k[-1, 0]))
    return c


def mirror(c):
    """The same clip with left and right swapped."""
    sk = c.sk; M = np.diag([-1.0, 1, 1]); W = c.W.copy()
    for i, n in enumerate(sk.names):
        o = n[:-2] + {"_l": "_r", "_r": "_l"}[n[-2:]] if n[-2:] in ("_l", "_r") else n
        j = sk.i(o) if o in sk.names else i
        W[:, j] = M @ (c.W[:, i] @ sk.rot[i].T) @ M @ sk.rot[j]
    p = c.p.copy(); p[:, 0] = 2 * sk.pos[sk.i("pelvis")][0] - p[:, 0]
    return Clip(sk, W, p, c.loop, c.events)


def breathe(sk, make, seconds, loop=True):
    n = int(round(seconds * FPS)); k = [make(2 * np.pi * i / n) for i in range(n + 1)]
    return Clip(sk, np.array([x[0] for x in k]), np.array([x[1] for x in k]), loop)


def jumps(P, sk):
    """One knee drawn up, the other leg long under the body, chest open. Never a squat."""
    A = {}
    push = P(pelvis=(0, -.02, -.10), hips=(6, 0, 0), spine=(10, 0, 0), neck=(-6, 0, 0), head=(-4, 0, 0), l_arm=((.45, -.35, -1), (.35, .15, -1)), r_arm=((.45, -.35, -1), (.35, .15, -1)),
             l_foot=(.10, .10, 0, 4, 0, .02), r_foot=(.10, -.16, .02, 8, 14, .02))
    spring = P(hips=(2, 4, 0), spine=(-3, 0, 0), neck=(1, 0, 0), head=(3, 0, 0), l_arm=((.85, .30, -.35), (.8, .5, .05)), r_arm=((.85, .25, -.40), (.8, .45, .0)), l_curl=16, r_curl=16,
               l_leg=(-48, 2, 62, 42), r_leg=(10, 1, 4, 62))
    def up(a):
        s = np.sin(a)
        return P(hips=(1, 5, 0), spine=(-5 + s, -3, 0), neck=(1, 0, 0), head=(4 + s, 0, 0), **{**WIDE, "l_arm": ((1, -.12, -.20 + .03 * s), (.90, .36, -.34 + .04 * s)), "r_arm": ((1, .10, -.12 + .03 * s), (.80, .55, -.12 + .04 * s))},
                 l_leg=(-74 + s, 2, 92 + 2 * s, 46), r_leg=(9 - s, 1, 6, 64))
    def top(a):
        s = np.sin(a)
        return P(hips=(2, 5, 0), spine=(-2, -3, 0), neck=(-1, 0, 0), head=(-2, 0, 0), **{**WIDE_HIGH, "l_arm": ((1, -.10, -.02 + .03 * s), (.92, .30, -.20 + .04 * s)), "r_arm": ((1, .05, .04 + .03 * s), (.85, .45, .02 + .04 * s))},
                 l_leg=(-58 + s, 2, 78, 46), r_leg=(12 - s, 1, 12, 60))
    def down(a):
        s = np.sin(a)
        return P(hips=(4, 4, 0), spine=(2 + s, -2, 0), neck=(-4, 0, 0), head=(-9, 0, 0), **{**WIDE_HIGH, "l_arm": ((1, -.08, .14 + .04 * s), (.85, .22, .46 + .05 * s)), "r_arm": ((1, .02, .20 + .04 * s), (.80, .30, .55 + .05 * s))},
                 l_leg=(-30 + 2 * s, 2, 44, 34), r_leg=(8 - 2 * s, 2, 16, 40))
    A["jump_start"] = keyed(sk, [(0, push), (.07, push), (.17, spring), (.30, up(0))], .30)
    A["rising"] = breathe(sk, up, 1.0); A["peak"] = breathe(sk, top, 1.0); A["falling"] = breathe(sk, down, 1.0)
    # A running leap: a long stride in the air, the back leg trailing.
    def leap(a):
        s = np.sin(a)
        return P(hips=(9, 6, 0), spine=(-3, -6, 0), neck=(-3, 0, 0), head=(-3, 0, 0), l_arm=((.75, -.65, -.05 + .03 * s), (.75, -.35, -.10)), r_arm=((.70, .70, .10 + .03 * s), (.55, .85, .10)), l_curl=16, r_curl=16,
                 l_leg=(-78 + s, 1, 74, 44), r_leg=(30 + s, 1, 26, 58))
    def leap_top(a):
        s = np.sin(a)
        return P(hips=(9, 5, 0), spine=(0, -4, 0), neck=(-4, 0, 0), head=(-5, 0, 0), l_arm=((.90, -.35, .10 + .03 * s), (.9, -.05, .05)), r_arm=((.88, .42, .15 + .03 * s), (.8, .55, .12)), l_curl=14, r_curl=14,
                 l_leg=(-64 + s, 1, 56, 42), r_leg=(30 + s, 1, 34, 58))
    A["leap_rising"] = breathe(sk, leap, 1.0); A["leap_peak"] = breathe(sk, leap_top, 1.0)
    touch = P(pelvis=(0, .0, -.05), hips=(6, 4, 0), spine=(6, 0, 0), neck=(-4, 0, 0), head=(-6, 0, 0), l_arm=((.95, .0, .05), (.9, .3, -.05)), r_arm=((.95, .0, .05), (.9, .3, -.05)), l_foot=(.09, .16, 0, 4, 0, .02), r_foot=(.10, -.14, .05, 8, 24, .02))
    sink = P(pelvis=(0, .02, -.25), hips=(16, 4, 0), spine=(16, 0, 0), neck=(-10, 0, 0), head=(-10, 0, 0), l_arm=((.70, .10, -.60), (.55, .55, -.50)), r_arm=((.70, .10, -.60), (.55, .55, -.50)), l_foot=(.10, .17, 0, 4, 0, .02), r_foot=(.11, -.20, .03, 8, 26, .02))
    stand = P(pelvis=(0, 0, -.02), spine=(2, 0, 0), l_arm=((.34, .0, -1), (.22, .28, -1)), r_arm=((.34, .0, -1), (.22, .28, -1)), l_foot=(.10, .05, 0, 6), r_foot=(.11, -.06, 0, 10))
    A["jump_land"] = keyed(sk, [(0, touch), (.10, sink), (.18, sink), (.46, stand)], .46)
    return A


def dodges(P, sk):
    A = {}
    rest = P(**READY)
    # Backflip: sit back, throw the arms up, tuck, open and land.
    sit = P(pelvis=(0, .10, -.24), hips=(26, 0, 0), spine=(14, 0, 0), neck=(-14, 0, 0), head=(-10, 0, 0), l_arm=((.35, -.70, -.65), (.30, -.35, -.9)), r_arm=((.35, -.70, -.65), (.30, -.35, -.9)), l_foot=(.11, .05, 0, 4), r_foot=(.11, .02, 0, 4))
    whip = P(hips=(-10, 0, 0), spine=(-22, 0, 0), neck=(-6, 0, 0), head=(-14, 0, 0), **OVERHEAD, l_leg=(8, 2, 8, 62), r_leg=(12, 2, 14, 62))
    tuck = P(hips=(6, 0, 0), spine=(24, 0, 0), neck=(6, 0, 0), head=(4, 0, 0), **TUCKED, l_leg=(-98, 4, 112, 48), r_leg=(-84, 4, 104, 48))
    open_ = P(hips=(6, 0, 0), spine=(4, 0, 0), neck=(-8, 0, 0), head=(-12, 0, 0), **WIDE, l_leg=(-40, 3, 40, 30), r_leg=(-6, 3, 24, 36))
    land = P(pelvis=(0, .03, -.22), hips=(16, -10, 0), spine=(14, 8, 0), neck=(-10, 0, 0), head=(-12, 0, 0), l_arm=((.75, .15, -.55), (.6, .65, -.35)), r_arm=((.75, -.10, -.55), (.6, .50, -.45)), l_foot=(.13, .19, 0, 6, 0, .05), r_foot=(.14, -.22, .02, 24, 22, .1))
    c = keyed(sk, [(0, rest), (.07, sit), (.16, whip), (.27, tuck), (.37, tuck), (.46, open_), (.54, land), (.72, rest)], .72)
    A["dodge_back"] = tumble(c, [(0, 0, 0, 0), (.09, -8, 0, 0), (.17, -62, 0, 0), (.32, -212, 0, 0), (.44, -330, 0, 0), (.52, -360, 0, 0)], [(0, 0), (.09, 0), (.20, .34), (.31, .50), (.42, .26), (.52, 0)])
    # Side aerial: the hips pass over the head without the hands touching down.
    lean = P(pelvis=(.05, 0, -.20), hips=(12, 0, 0), spine=(12, 0, 0), neck=(-8, 0, 0), l_arm=((.9, .2, .25), (.6, .5, .5)), r_arm=((.6, .2, -.8), (.2, .7, -.5)), l_foot=(.22, .02, 0, 30, 0, .3), r_foot=(.20, .0, .02, 10, 20, .1))
    star = P(hips=(4, 0, 0), spine=(-6, 0, 0), neck=(-2, 0, 0), l_arm=((.9, .25, -.35), (.4, .8, -.4)), r_arm=((.9, .25, -.35), (.4, .8, -.4)), l_curl=20, r_curl=20, l_leg=(-14, 26, 20, 58), r_leg=(8, 40, 6, 62))
    c = keyed(sk, [(0, rest), (.08, lean), (.20, star), (.36, star), (.50, land), (.68, rest)], .68)
    left = tumble(c, [(0, 0, 0, 0), (.08, 0, 0, 14), (.19, 0, 0, 92), (.34, 0, 0, 268), (.48, 0, 0, 360)], [(0, 0), (.08, -.02), (.18, .22), (.28, .34), (.38, .20), (.48, 0)])
    A["dodge_left"] = left; A["dodge_right"] = mirror(left)
    # Underwater: a corkscrew to either side and a tight loop backwards.
    line = P(spine=(-4, 0, 0), neck=(-8, 0, 0), head=(-14, 0, 0), l_arm=((.24, .16, 1), (-.20, .10, 1), (0, -1, 0)), r_arm=((.24, .16, 1), (-.17, .08, 1), (0, -1, 0)), l_curl=6, r_curl=6, clav=(24, 24), l_leg=(2, -5, 6, 62), r_leg=(3, -5, 7, 62))
    furl = P(pelvis=(0, -.03, 0), hips=(8, 0, 0), spine=(14, 0, 0), neck=(-10, 0, 0), head=(-10, 0, 0), l_arm=((.30, .60, -.65), (-.75, .45, .2)), r_arm=((.30, .60, -.65), (-.75, .45, .1)), l_curl=30, r_curl=30, l_leg=(-22, -3, 44, 60), r_leg=(-10, -3, 30, 60))
    flare = P(spine=(-12, 0, 0), neck=(-4, 0, 0), head=(-8, 0, 0), l_arm=((.9, -.25, .1), (.9, -.05, .0)), r_arm=((.9, -.25, .1), (.9, -.05, .0)), l_leg=(16, 6, 10, 64), r_leg=(4, 6, 20, 64))
    c = keyed(sk, [(0, line), (.10, furl), (.32, furl), (.44, flare), (.62, line)], .62)
    A["dodge_swim_left"] = tumble(c, [(0, 0, 0, 0), (.08, 0, 14, 0), (.36, 0, 330, 0), (.46, 0, 360, 0)]); A["dodge_swim_right"] = tumble(c, [(0, 0, 0, 0), (.08, 0, -14, 0), (.36, 0, -330, 0), (.46, 0, -360, 0)])
    A["dodge_swim_back"] = tumble(keyed(sk, [(0, line), (.12, tuck), (.30, tuck), (.42, flare), (.62, line)], .62), [(0, 0, 0, 0), (.08, -20, 0, 0), (.38, -335, 0, 0), (.48, -360, 0, 0)])
    return A


def blades(P, sk):
    """Five strikes that use everything: hands, a kick, a twist and a flip."""
    A = {}
    rest = P(**READY)
    # 1. A full turn, the right arm drawing the water around the waist.
    wind = P(pelvis=(0, .02, -.16), hips=(10, -34, 0), spine=(10, -34, 0), neck=(0, 26, 0), head=(0, 24, 0), l_arm=((.55, .75, -.10), (-.1, .9, .2)), r_arm=((.8, -.6, -.35), (.6, -.5, .1)), r_curl=20, l_foot=(.12, .16, 0, 10, 0, .1), r_foot=(.18, -.24, 0, 40, 0, .2))
    turn = P(pelvis=(0, -.02, -.12), hips=(8, 0, 0), spine=(6, 10, -4), neck=(-2, -6, 0), l_arm=((.75, -.45, -.25), (.75, -.15, .1)), r_arm=((1, .25, -.10), (.95, .45, -.05)), r_curl=4, l_foot=(.06, .02, 0, 10, 8, .1), r_leg=(18, 24, 52, 44))
    out = P(pelvis=(0, -.12, -.24), hips=(14, 22, 0), spine=(8, 34, -4), neck=(-4, -16, 0), head=(-4, -20, 0), l_arm=((.70, -.65, .10), (.75, -.45, .35)), r_arm=((.55, .85, -.05), (-.35, .95, .05)), r_curl=4, l_foot=(.14, .30, 0, 8, 0, .1), r_foot=(.20, -.46, .02, 34, 24, .1))
    c = keyed(sk, [(0, rest), (.09, wind), (.16, turn), (.27, turn), (.36, out), (.46, out), (.66, rest)], .66)
    A["blade_1"] = tumble(c, [(0, 0, 0, 0), (.09, 0, -18, 0), (.18, 4, 90, 6), (.28, 4, 270, 6), (.36, 0, 360, 0)])
    # 2. Rising back-hand: up out of the lunge, the free leg swinging through.
    low = P(pelvis=(0, -.04, -.32), hips=(20, 26, 0), spine=(22, 40, 6), neck=(-10, -26, 0), head=(-10, -26, 0), l_arm=((.6, -.6, .1), (.6, -.5, .5)), r_arm=((-.15, .70, -.75), (-.75, .35, -.60)), r_curl=8, l_foot=(.14, .28, 0, 8, 0, .15), r_foot=(.20, -.42, .02, 34, 26, .15))
    rise = P(pelvis=(0, -.12, .03), hips=(-4, -24, 0), spine=(-16, -36, -6), neck=(4, 22, 0), head=(2, 24, 0), l_arm=((.80, .10, -.75), (.45, .6, -.6)), r_arm=((.85, .15, .75), (.75, -.05, .95)), r_curl=4, l_foot=(.06, .06, .04, 8, 24, .05), r_leg=(-62, 6, 74, 48))
    c = keyed(sk, [(0, rest), (.09, low), (.13, low), (.27, rise), (.38, rise), (.62, rest)], .62)
    A["blade_2"] = tumble(c, [(0, 0, 0, 0), (.10, 0, 24, 0), (.24, 0, -100, 0), (.36, 0, -330, 0), (.44, 0, -360, 0)], [(0, 0), (.14, 0), (.26, .14), (.36, .10), (.45, 0)])
    # 3. Roundhouse: pivot on the left foot, the right leg cutting level with the chest.
    chamber = P(pelvis=(0, .0, -.10), hips=(6, -20, 0), spine=(6, -10, 0), neck=(0, 14, 0), head=(0, 14, 0), l_arm=((.6, .7, -.2), (-.2, .8, .5)), r_arm=((.7, .2, -.6), (.1, .8, .3)), l_curl=46, r_curl=46, l_foot=(.04, .02, 0, 20, 0, .1), r_leg=(-46, 44, 104, 48))
    kick = P(pelvis=(.05, .0, -.03), hips=(-4, 0, -34), spine=(-6, -14, -16), neck=(0, 16, 14), head=(0, 18, 14), l_arm=((.7, .45, .15), (.0, .8, .5)), r_arm=((.85, -.55, -.35), (.7, -.5, -.3)), l_curl=46, r_curl=46, l_foot=(.02, .02, .01, 40, 10, .05), r_leg=(-16, 66, 5, 58))
    c = keyed(sk, [(0, rest), (.11, chamber), (.19, kick), (.33, kick), (.43, chamber), (.70, rest)], .70)
    A["blade_3"] = tumble(c, [(0, 0, 0, 0), (.10, 0, -40, 0), (.19, 0, 30, 0), (.33, 0, 230, 0), (.44, 0, 342, 0), (.52, 0, 360, 0)], [(0, 0), (.12, .02), (.22, .10), (.34, .06), (.44, 0)])
    # 4. Butterfly twist: laid out in the air, turning around the arms.
    load = P(pelvis=(0, -.02, -.26), hips=(26, -20, 0), spine=(22, -20, 0), neck=(-14, 10, 0), head=(-10, 14, 0), l_arm=((.8, .3, -.3), (.3, .8, .1)), r_arm=((.8, -.5, -.2), (.7, -.4, .3)), l_foot=(.12, .20, 0, 10, 0, .1), r_foot=(.20, -.22, 0, 40, 6, .2))
    fly = P(hips=(-6, 0, 0), spine=(-14, 10, 0), neck=(-6, 0, 0), head=(-10, 0, 0), l_arm=((.95, .10, .15), (.9, .35, .25)), r_arm=((.95, .15, .20), (.85, .45, .25)), l_curl=6, r_curl=6, l_leg=(14, 16, 10, 62), r_leg=(26, 14, 26, 60))
    down = P(pelvis=(0, -.03, -.24), hips=(16, 16, 0), spine=(14, 22, 0), neck=(-10, -14, 0), head=(-8, -14, 0), l_arm=((.8, -.5, .0), (.8, -.3, .3)), r_arm=((.4, .85, -.3), (-.4, .85, -.2)), r_curl=6, l_foot=(.14, .22, 0, 8, 0, .1), r_foot=(.20, -.30, .02, 34, 22, .1))
    c = keyed(sk, [(0, rest), (.10, load), (.21, fly), (.42, fly), (.54, down), (.78, rest)], .78)
    A["blade_4"] = tumble(c, [(0, 0, 0, 0), (.11, 16, -20, 0), (.22, 58, 70, 0), (.34, 66, 210, 0), (.46, 40, 322, 0), (.54, 0, 360, 0)], [(0, 0), (.11, 0), (.24, .46), (.33, .56), (.44, .34), (.54, 0)])
    # 5. Front flip into a two-handed slam on one knee.
    raise_ = P(hips=(-6, 0, 0), spine=(-20, 0, 0), neck=(6, 0, 0), head=(4, 0, 0), **OVERHEAD, l_leg=(-30, 3, 50, 50), r_leg=(20, 3, 40, 58))
    ball = P(hips=(8, 0, 0), spine=(26, 0, 0), neck=(8, 0, 0), head=(6, 0, 0), l_arm=((.35, .7, .65), (-.15, .6, .8)), r_arm=((.35, .7, .65), (-.15, .6, .8)), l_curl=20, r_curl=20, l_leg=(-88, 4, 100, 48), r_leg=(-58, 4, 96, 50))
    slam = P(pelvis=(0, -.10, -.50), hips=(24, 0, 0), spine=(36, 10, 0), neck=(-16, -6, 0), head=(-18, -4, 0), l_arm=((.55, -.55, -.10), (.65, -.55, .30)), r_arm=((.12, .72, -.70), (-.05, .55, -.85)), r_curl=2, l_foot=(.17, .30, 0, 12, 0, .3), r_foot=(.14, -.42, .05, 8, 50, .1))
    c = keyed(sk, [(0, rest), (.10, load), (.19, raise_), (.31, ball), (.41, ball), (.52, slam), (.72, slam), (1.02, rest)], 1.02)
    A["blade_5"] = tumble(c, [(0, 0, 0, 0), (.12, -8, 0, 0), (.20, 24, 0, 0), (.33, 176, 0, 0), (.45, 318, 0, 0), (.52, 360, 0, 0)], [(0, 0), (.11, 0), (.23, .56), (.34, .78), (.44, .46), (.52, 0)])
    # Under water there is no ground to push from: corkscrews and a fluke-like flip kick.
    long = dict(l_leg=(8, -2, 10, 62), r_leg=(2, -2, 16, 62))
    coil = P(hips=(8, -20, 0), spine=(12, -34, 0), neck=(-4, 22, 0), head=(-2, 22, 0), l_arm=((.5, .8, .0), (-.4, .8, .3)), r_arm=((.8, -.6, -.1), (.6, -.6, .3)), l_leg=(-34, 2, 66, 58), r_leg=(-6, 2, 50, 60))
    sweep = P(hips=(-2, 0, 0), spine=(-8, 24, 0), neck=(0, -10, 0), head=(-2, -10, 0), l_arm=((.9, -.4, .15), (.9, -.2, .2)), r_arm=((.95, .35, .0), (.85, .6, .0)), r_curl=4, **long)
    float_ = P(hips=(2, -8, 0), spine=(3, 6, 0), neck=(-3, 0, 0), head=(-3, 0, 0), **SLOT, l_leg=(-16, 3, 30, 50), r_leg=(6, 3, 26, 54))
    c = keyed(sk, [(0, float_), (.09, coil), (.20, sweep), (.34, sweep), (.62, float_)], .62)
    A["blade_swim_1"] = tumble(c, [(0, 0, 0, 0), (.09, 0, -24, 0), (.32, 10, 342, 0), (.42, 0, 360, 0)]); A["blade_swim_2"] = mirror(A["blade_swim_1"])
    curl = P(hips=(8, 0, 0), spine=(24, 0, 0), neck=(-6, 0, 0), head=(-8, 0, 0), **TUCKED, l_leg=(-80, 2, 104, 56), r_leg=(-72, 2, 100, 56))
    fluke = P(hips=(-12, 0, 0), spine=(-22, 0, 0), neck=(-4, 0, 0), head=(-6, 0, 0), **WIDE, l_leg=(-8, -3, 4, 64), r_leg=(-6, -3, 5, 64))
    c = keyed(sk, [(0, float_), (.12, curl), (.24, fluke), (.38, fluke), (.68, float_)], .68)
    A["blade_swim_3"] = tumble(c, [(0, 0, 0, 0), (.10, -14, 0, 0), (.26, -190, 0, 0), (.40, -332, 0, 0), (.50, -360, 0, 0)])
    return A


def powers(P, sk, casts):
    """The other powers, each with the whole body behind it."""
    A = {}
    rest = P(**READY)
    A["hydro_shot_left"] = mirror(casts["hydro_shot"])
    # Third shot: a full turn that ends with both palms driving forward.
    gather = P(pelvis=(0, .02, -.16), hips=(8, -30, 0), spine=(10, -30, 0), neck=(0, 24, 0), head=(0, 22, 0), l_arm=((.2, .7, -.6), (-.7, .3, .1)), r_arm=((.6, -.4, -.7), (.0, .7, .2)), l_curl=40, r_curl=40, l_foot=(.10, .12, 0, 10, 0, .1), r_foot=(.14, -.18, 0, 34, 6, .15))
    push = P(pelvis=(0, -.13, -.20), hips=(12, 0, 0), spine=(14, 0, 0), neck=(-10, 0, 0), head=(-10, 0, 0), l_arm=((.18, .98, .0), (-.15, 1, .06), (0, 0, -1)), r_arm=((.18, .98, .0), (-.15, 1, .06), (0, 0, -1)), l_hand=((-.05, .3, 1), (-1, 0, .1)), r_hand=((-.05, .3, 1), (-1, 0, .1)), l_curl=2, r_curl=2, l_foot=(.13, .30, 0, 6, 0, .1), r_foot=(.15, -.44, .02, 26, 24, .1))
    recoil = P(pelvis=(0, -.05, -.15), hips=(4, 0, 0), spine=(2, 0, 0), neck=(-6, 0, 0), head=(-6, 0, 0), l_arm=((.30, .90, .20), (-.05, .80, .55)), r_arm=((.30, .90, .20), (-.05, .80, .55)), l_curl=8, r_curl=8, l_foot=(.13, .30, 0, 6, 0, .1), r_foot=(.15, -.44, .02, 26, 24, .1))
    c = keyed(sk, [(0, rest), (.07, gather), (.17, gather), (.24, push), (.32, recoil), (.40, push), (.66, rest)], .66)
    A["hydro_shot_spin"] = tumble(c, [(0, 0, 0, 0), (.05, 0, -10, 0), (.20, 0, 335, 0), (.25, 0, 360, 0)], [(0, 0), (.06, 0), (.13, .10), (.22, 0)])
    # Perfect block: both arms fling the shield outwards.
    cross = P(pelvis=(0, .02, -.18), hips=(10, 0, 0), spine=(20, 0, 0), neck=(-12, 0, 0), l_arm=((.0, .85, -.2), (-.8, .4, .5)), r_arm=((.0, .85, -.3), (-.8, .4, .4)), l_curl=44, r_curl=44, l_foot=(.16, .16, 0, 10, 0, .15), r_foot=(.18, -.20, 0, 24, 0, .2))
    fling = P(pelvis=(0, -.05, -.14), hips=(-2, 0, 0), spine=(-16, 0, 0), neck=(0, 0, 0), head=(4, 0, 0), l_arm=((1, .15, .05), (1, .30, .20)), r_arm=((1, .15, .05), (1, .30, .20)), l_curl=2, r_curl=2, l_foot=(.20, .24, 0, 14, 0, .2), r_foot=(.22, -.26, 0, 28, 0, .25))
    A["shield_wave"] = keyed(sk, [(0, cross), (.07, cross), (.15, fling), (.28, fling), (.52, rest)], .52)
    A["shield_burst"] = keyed(sk, [(0, rest), (.09, cross), (.17, fling), (.26, fling), (.40, P(**{**READY, "pelvis": (0, 0, -.10)}, ))], .40)
    # Grasp throw: the whole body winds round like a hammer thrower.
    hold = P(pelvis=(0, .0, -.12), hips=(4, -14, 0), spine=(2, 20, 0), neck=(-2, -8, 0), head=(-4, -10, 0), r_arm=((.26, .92, .20), (-.04, .80, .60)), r_curl=44, l_arm=((.6, .55, -.1), (.1, .85, .45)), l_curl=36, l_foot=(.15, .20, 0, 8, 0, .1), r_foot=(.17, -.22, 0, 32, 0, .2))
    swing = P(pelvis=(0, .0, -.18), hips=(8, 0, 0), spine=(-4, -16, 0), neck=(0, 10, 0), l_arm=((.55, .8, .1), (.2, .9, .3)), r_arm=((.75, .6, .15), (.5, .8, .3)), l_curl=30, r_curl=40, l_foot=(.06, .04, 0, 10, 10, .1), r_leg=(10, 20, 60, 44))
    hurl = P(pelvis=(0, -.14, -.24), hips=(18, 16, 0), spine=(24, 30, 0), neck=(-12, -18, 0), head=(-10, -16, 0), l_arm=((.6, -.6, .0), (.5, -.5, .4)), r_arm=((.05, .98, .10), (-.12, .98, -.05), (0, 0, -1)), r_curl=2, l_foot=(.14, .32, 0, 8, 0, .1), r_foot=(.17, -.46, .03, 30, 28, .1))
    c = keyed(sk, [(0, hold), (.10, swing), (.24, swing), (.32, hurl), (.46, hurl), (.76, rest)], .76)
    A["grasp_throw"] = tumble(c, [(0, 0, 0, 0), (.06, 0, -16, 0), (.26, 0, 325, 0), (.33, 0, 360, 0)])
    # Vortex: gather low, spin up off the ground, hang in its eye with open arms, then bring it down.
    low = P(pelvis=(0, .0, -.42), hips=(26, 0, 0), spine=(30, 0, 0), neck=(-10, 0, 0), head=(-6, 0, 0), l_arm=((.55, .45, -.80), (-.35, .60, -.70)), r_arm=((.55, .45, -.80), (-.35, .60, -.70)), l_curl=26, r_curl=26, l_foot=(.15, .16, 0, 12, 0, .3), r_foot=(.16, -.26, .04, 14, 34, .2))
    reel = P(hips=(0, 0, 0), spine=(-8, 0, 0), neck=(2, 0, 0), head=(6, 0, 0), l_arm=((.55, .35, .75), (.15, .30, 1)), r_arm=((.55, .35, .75), (.15, .30, 1)), l_curl=12, r_curl=12, clav=(16, 16), l_leg=(-30, 2, 58, 56), r_leg=(8, 2, 14, 62))
    def eye(a):
        s, k = np.sin(a), np.cos(a)
        return P(pelvis=(.012 * k, .01 * s, .34 + .045 * s), hips=(-2, 0, 2 * k), spine=(-12 + 2 * s, 5 * k, 2 * k), neck=(2, -3 * k, 0), head=(8 - 2 * s, -4 * k, 0), l_arm=((1, .05 + .08 * k, .42 + .10 * s), (.85, .20, .75 + .12 * s)), r_arm=((1, .05 - .08 * k, .42 - .08 * s), (.85, .20, .75 - .10 * s)),
                 l_hand=((.5, .35, .9), (-.5, .8, .1)), r_hand=((.5, .35, .9), (-.5, .8, .1)), l_curl=16 + 6 * s, r_curl=16 - 6 * s, clav=(6, 6), l_leg=(-30 + 3 * s, 3, 56 + 4 * s, 54), r_leg=(10 - 2 * s, 2, 12 + 3 * k, 62))
    A["vortex_cast"] = tumble(keyed(sk, [(0, rest), (.18, low), (.30, low), (.48, reel), (.60, reel), (.80, eye(0))], .80), [(0, 0, 0, 0), (.26, 0, -30, 0), (.50, 0, 300, 0), (.68, 0, 690, 0), (.80, 0, 720, 0)], [(0, 0), (.30, 0), (.50, .30), (.66, .36), (.80, 0)])
    A["vortex_hold"] = breathe(sk, eye, 2.4)
    slam = P(pelvis=(0, -.04, -.48), hips=(22, 0, 0), spine=(34, 0, 0), neck=(-16, 0, 0), head=(-16, 0, 0), l_arm=((.60, .40, -.75), (.35, .45, -.85)), r_arm=((.60, .40, -.75), (.35, .45, -.85)), l_curl=2, r_curl=2, l_foot=(.17, .26, 0, 14, 0, .3), r_foot=(.15, -.36, .05, 10, 46, .15))
    top = P(pelvis=(0, 0, .52), hips=(-8, 0, 0), spine=(-22, 0, 0), neck=(6, 0, 0), head=(8, 0, 0), **OVERHEAD, l_leg=(-40, 3, 76, 56), r_leg=(14, 3, 34, 60))
    A["vortex_end"] = keyed(sk, [(0, eye(0)), (.16, top), (.24, top), (.35, slam), (.56, slam), (.90, rest)], .90)
    return A


def tricks(P, sk):
    """Surfing and diving."""
    A = {}
    def ride(low, turn, a):
        s, c = np.sin(a), np.cos(a)
        return P(pelvis=(-.015 * s, .02 * c, -.20 - .22 * low + .02 * np.sin(2 * a + .6)), hips=(12 + 10 * low, -52, 3 * s), spine=(18 + 14 * low, 22 + 4 * s, 5 * s), neck=(-10, 16, 0), head=(-14 - 12 * low, 22 - 3 * s, -3 * s),
                 l_arm=((.62, .72, -.22 + .10 * s), (.30, .95, .10 + .12 * s)), r_arm=((.92, -.42, -.10 - .12 * s + .35 * low), (.78, -.10, .30 - .12 * np.sin(a - .5))), l_curl=10, r_curl=14, clav=(4, 6),
                 l_foot=(-.02, .33 + .05 * low, .0, -38, 0, .15), r_foot=(.05, -.31 - .07 * low, .015, 72, 8, .35))
    A["surf_low"] = breathe(sk, lambda a: ride(1.0, 0, a), 2.4)
    base = ride(0.2, 0, 0)
    # A cut: drop low and spin once around the board of water.
    drag = P(pelvis=(0, 0, -.46), hips=(20, -40, 6), spine=(26, 10, 14), neck=(-12, 12, -6), head=(-12, 14, -6), l_arm=((.95, .1, .3), (.9, .1, .45)), r_arm=((.85, .15, -.75), (.75, .25, -.8)), l_curl=8, r_curl=4, l_foot=(.02, .34, 0, -30, 0, .2), r_foot=(.08, -.36, .015, 70, 8, .35))
    c = keyed(sk, [(0, base), (.10, drag), (.34, drag), (.60, base)], .60)
    A["surf_cut_left"] = tumble(c, [(0, 0, 0, 0), (.08, 0, -12, 0), (.36, 0, 340, 8), (.48, 0, 360, 0)]); A["surf_cut_right"] = tumble(c, [(0, 0, 0, 0), (.08, 0, 12, 0), (.36, 0, -340, 8), (.48, 0, -360, 0)])
    up = P(hips=(-4, 0, 0), spine=(-18, 0, 0), neck=(4, 0, 0), **OVERHEAD, l_leg=(-22, 3, 34, 54), r_leg=(14, 3, 20, 60))
    tuck = P(hips=(8, 0, 0), spine=(24, 0, 0), neck=(6, 0, 0), **TUCKED, l_leg=(-96, 5, 112, 48), r_leg=(-88, 5, 106, 48))
    lay = P(hips=(-6, 0, 0), spine=(-14, 0, 0), neck=(-4, 0, 0), head=(-8, 0, 0), **WIDE, l_leg=(-6, 3, 10, 60), r_leg=(12, 3, 16, 62))
    float_ = P(hips=(2, 5, 0), spine=(-2, -3, 0), neck=(-1, 0, 0), head=(-2, 0, 0), **WIDE_HIGH, l_leg=(-58, 2, 78, 46), r_leg=(12, 1, 12, 60))
    A["air_flip"] = tumble(keyed(sk, [(0, base), (.12, up), (.28, tuck), (.50, tuck), (.66, lay), (.90, float_)], .90), [(0, 0, 0, 0), (.12, -18, 0, 0), (.30, -130, 0, 0), (.52, -290, 0, 0), (.70, -360, 0, 0)])
    A["air_spin"] = tumble(keyed(sk, [(0, base), (.14, up), (.26, P(spine=(-6, 0, 0), l_arm=((.35, .7, .1), (-.8, .4, .1)), r_arm=((.35, .7, .0), (-.8, .4, .0)), l_curl=40, r_curl=40, l_leg=(-6, -2, 14, 62), r_leg=(8, -2, 10, 62))), (.60, lay), (.90, float_)], .90), [(0, 0, 0, 0), (.14, 0, -30, 0), (.42, 10, 420, 6), (.70, 0, 720, 0)])
    def spear(a):
        s = np.sin(a)
        return P(hips=(0, 0, 0), spine=(-6 + s, 0, 0), neck=(-4, 0, 0), head=(-10, 0, 0), l_arm=((.24, .16, 1), (-.20, .10, 1), (0, -1, 0)), r_arm=((.24, .16, 1), (-.17, .08, 1), (0, -1, 0)), l_hand=((-.05, .06, 1), (-1, .05, 0)), r_hand=((-.05, .02, 1), (-1, .05, 0)), l_curl=6, r_curl=6, clav=(24, 24), l_leg=(4, -5, 4 + s, 64), r_leg=(6, -5, 5 - s, 64))
    A["dive"] = breathe(sk, spear, 1.0)
    return A


def add_all(A, P, sk):
    for part in (jumps(P, sk), dodges(P, sk), blades(P, sk), powers(P, sk, A), tricks(P, sk)):
        A.update(part)
