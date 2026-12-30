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
# Never straight out to the sides: in the air that reads as a scarecrow.
WIDE = dict(l_arm=((.72, -.12, -.62), (.52, .42, -.42)), r_arm=((.70, .06, -.62), (.46, .56, -.32)), l_curl=16, r_curl=16)
SOFT = dict(l_arm=((.55, -.34, -.72), (.38, .28, -.68)), r_arm=((.46, .52, -.62), (.12, .80, .22)), l_curl=20, r_curl=20)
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
    # The arm swings forward on the side away from the raised knee, as in a run.
    spring = P(hips=(2, 4, 0), spine=(-3, -5, 0), neck=(1, 3, 0), head=(3, 2, 0), l_arm=((.42, -.55, -.78), (.30, -.05, -.95)), r_arm=((.34, .62, -.70), (.02, .82, .38)), l_curl=26, r_curl=26,
               l_leg=(-48, 2, 62, 42), r_leg=(10, 1, 4, 62))
    def up(a):
        s = np.sin(a)
        return P(hips=(1, 5, 0), spine=(-4 + s, -8, 0), neck=(1, 3, 0), head=(4 + s, 2, 0), l_arm=((.46, -.58, -.70 + .03 * s), (.34, .02, -.90)), r_arm=((.34, .72, -.52 + .03 * s), (.0, .74, .58 + .03 * s)), l_curl=24, r_curl=24,
                 l_leg=(-74 + s, 2, 92 + 2 * s, 46), r_leg=(9 - s, 1, 6, 64))
    def top(a):
        s = np.sin(a)
        return P(hips=(2, 5, 0), spine=(-1, -5, 0), neck=(-1, 2, 0), head=(-2, 0, 0), l_arm=((.55, -.34, -.72 + .03 * s), (.38, .28, -.68 + .04 * s)), r_arm=((.46, .52, -.62 + .03 * s), (.12, .80, .22 + .04 * s)), l_curl=20, r_curl=20,
                 l_leg=(-58 + s, 2, 78, 46), r_leg=(12 - s, 1, 12, 60))
    def down(a):
        s = np.sin(a)
        return P(hips=(4, 4, 0), spine=(3 + s, -2, 0), neck=(-4, 0, 0), head=(-9, 0, 0), l_arm=((.64, -.16, -.62 + .05 * s), (.44, .42, -.22 + .06 * s)), r_arm=((.60, .26, -.60 + .05 * s), (.30, .70, .06 + .06 * s)), l_curl=16, r_curl=16,
                 l_leg=(-30 + 2 * s, 2, 44, 34), r_leg=(8 - 2 * s, 2, 16, 40))
    A["jump_start"] = keyed(sk, [(0, push), (.07, push), (.17, spring), (.30, up(0))], .30)
    A["rising"] = breathe(sk, up, 1.0); A["peak"] = breathe(sk, top, 1.0); A["falling"] = breathe(sk, down, 1.0)
    # A running leap: a long stride in the air, the back leg trailing.
    def leap(a):
        s = np.sin(a)
        return P(hips=(9, 6, 0), spine=(-3, -6, 0), neck=(-3, 0, 0), head=(-3, 0, 0), l_arm=((.40, -.78, -.52 + .03 * s), (.30, -.22, -.88)), r_arm=((.34, .80, -.38 + .03 * s), (-.02, .72, .62)), l_curl=28, r_curl=28,
                 l_leg=(-78 + s, 1, 74, 44), r_leg=(30 + s, 1, 26, 58))
    def leap_top(a):
        s = np.sin(a)
        return P(hips=(9, 5, 0), spine=(0, -4, 0), neck=(-4, 0, 0), head=(-5, 0, 0), l_arm=((.52, -.58, -.60 + .03 * s), (.40, .02, -.82)), r_arm=((.44, .66, -.50 + .03 * s), (.10, .80, .42)), l_curl=24, r_curl=24,
                 l_leg=(-64 + s, 1, 56, 42), r_leg=(30 + s, 1, 34, 58))
    A["leap_rising"] = breathe(sk, leap, 1.0); A["leap_peak"] = breathe(sk, leap_top, 1.0)
    touch = P(pelvis=(0, .0, -.05), hips=(6, 4, 0), spine=(6, 0, 0), neck=(-4, 0, 0), head=(-6, 0, 0), l_arm=((.60, -.02, -.66), (.42, .48, -.34)), r_arm=((.58, .16, -.66), (.34, .64, -.24)), l_foot=(.09, .16, 0, 4, 0, .02), r_foot=(.10, -.14, .05, 8, 24, .02))
    sink = P(pelvis=(0, .02, -.25), hips=(16, 4, 0), spine=(16, 0, 0), neck=(-10, 0, 0), head=(-10, 0, 0), l_arm=((.50, .06, -.78), (.28, .62, -.56)), r_arm=((.48, .18, -.78), (.22, .70, -.48)), l_foot=(.10, .17, 0, 4, 0, .02), r_foot=(.11, -.20, .03, 8, 26, .02))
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
    """Five strikes in one flow: every strike begins in the pose the last one ended in.

    Cut from the right, back-hand up from the left, a round kick from the right, both arms
    sweeping back from the left, then a flip into a slam. Only the last turns right over.
    The water in BladeTrailEffect.path and the times in blade_swing_*.tres go with these.
    """
    A = {}
    rest = P(**READY)
    # 1. Weight back, then a long step and the right arm draws the water across.
    wind = P(pelvis=(0, .04, -.10), hips=(6, -26, 0), spine=(6, -34, 0), neck=(0, 22, 0), head=(0, 22, 0), l_arm=((.45, .75, -.35), (-.1, .9, .05)), r_arm=((.82, -.50, -.18), (.55, -.30, .55)), r_curl=20, l_foot=(.12, .20, .02, 6, 4, .1), r_foot=(.17, -.24, 0, 38, 0, .2))
    across = P(pelvis=(0, -.06, -.17), hips=(10, 2, 0), spine=(8, 4, -3), neck=(-3, 0, 0), head=(-3, 0, 0), l_arm=((.65, .20, -.55), (.35, .60, -.35)), r_arm=((.70, .72, -.02), (.42, .90, .08)), r_curl=6, l_foot=(.13, .30, 0, 6, 0, .1), r_foot=(.18, -.34, .01, 34, 12, .1))
    out = P(pelvis=(0, -.11, -.21), hips=(13, 22, 0), spine=(9, 36, -4), neck=(-4, -18, 0), head=(-4, -22, 0), l_arm=((.62, -.55, -.35), (.50, -.10, -.55)), r_arm=((.22, .92, -.12), (-.62, .76, -.08)), r_curl=8, l_foot=(.14, .32, 0, 8, 0, .1), r_foot=(.19, -.42, .02, 34, 22, .1))
    sunk = P(pelvis=(0, -.09, -.27), hips=(17, 25, 0), spine=(16, 39, 2), neck=(-8, -24, 0), head=(-7, -25, 0), l_arm=((.62, -.55, -.32), (.51, -.10, -.50)), r_arm=((.06, .82, -.44), (-.74, .56, -.30)), r_curl=9, l_foot=(.14, .31, 0, 8, 0, .12), r_foot=(.20, -.39, .02, 34, 23, .12))
    A["blade_1"] = keyed(sk, [(0, rest), (.15, wind), (.24, across), (.33, out), (.48, sunk), (.86, rest)], .86)
    # 2. Sinks into the coil it already has and comes up out of it, the right foot stepping through.
    low = P(pelvis=(0, -.08, -.29), hips=(18, 26, 0), spine=(20, 40, 5), neck=(-10, -26, 0), head=(-8, -26, 0), l_arm=((.62, -.55, -.30), (.52, -.10, -.45)), r_arm=((-.05, .72, -.70), (-.78, .40, -.50)), r_curl=10, l_foot=(.14, .30, 0, 8, 0, .15), r_foot=(.20, -.36, .02, 34, 24, .15))
    lift = P(pelvis=(0, -.12, -.15), hips=(6, 0, 0), spine=(4, 2, 0), neck=(-2, 0, 0), head=(-2, 0, 0), l_arm=((.60, -.10, -.70), (.40, .45, -.60)), r_arm=((.42, .90, -.05), (.18, .92, .32)), r_curl=6, l_foot=(.14, .14, 0, 10, 0, .1), r_foot=(.13, .04, .07, 10, 12, .1))
    rise = P(pelvis=(0, -.13, -.08), hips=(-2, -22, 0), spine=(-10, -34, -4), neck=(3, 22, 0), head=(2, 24, 0), l_arm=((.55, .30, -.75), (.15, .75, -.45)), r_arm=((.80, .05, .58), (.66, -.12, .82)), r_curl=8, l_foot=(.15, -.22, .02, 24, 20, .1), r_foot=(.14, .26, 0, 8, 0, .1))
    lead = P(pelvis=(0, -.06, -.09), hips=(2, -20, -4), spine=(-3, -24, -4), neck=(2, 18, 2), head=(1, 19, 2), l_arm=((.53, .45, -.62), (.0, .82, -.05)), r_arm=((.78, .06, .05), (.52, .22, .62)), l_curl=22, r_curl=22, l_foot=(.10, -.06, .01, 22, 10, .1), r_foot=(.14, .02, .03, 14, 10, .1))
    A["blade_2"] = keyed(sk, [(0, sunk), (.10, low), (.24, lift), (.35, rise), (.46, lead), (.86, rest)], .86)
    # 3. The turn it is in carries the right leg round, level with the chest.
    chamber = P(pelvis=(0, .0, -.08), hips=(4, -14, -8), spine=(4, -8, -4), neck=(0, 12, 4), head=(0, 12, 4), l_arm=((.50, .62, -.45), (-.15, .85, .35)), r_arm=((.62, .10, -.70), (.12, .75, .10)), l_curl=46, r_curl=46, l_foot=(.04, .02, 0, 20, 0, .1), r_leg=(-46, 42, 104, 48))
    kick = P(pelvis=(.05, .0, -.03), hips=(-4, 0, -34), spine=(-4, -12, -16), neck=(0, 14, 14), head=(0, 16, 14), l_arm=((.55, .55, -.35), (-.05, .85, .35)), r_arm=((.62, -.55, -.52), (.42, -.30, -.70)), l_curl=46, r_curl=46, l_foot=(.02, .02, .01, 40, 10, .05), r_leg=(-16, 66, 5, 58))
    drawn = P(pelvis=(.01, -.02, -.10), hips=(6, 4, -10), spine=(6, 12, -4), neck=(-2, -4, 4), head=(-2, -6, 4), l_arm=((.62, -.10, -.62), (.40, .50, -.30)), r_arm=((.45, .62, -.55), (-.15, .85, .15)), l_curl=34, r_curl=34, l_foot=(.05, .0, 0, 24, 4, .1), r_leg=(-52, 30, 84, 48))
    c = keyed(sk, [(0, lead), (.13, chamber), (.27, kick), (.39, kick), (.52, drawn), (.88, rest)], .88)
    A["blade_3"] = tumble(c, [(0, 0, 0, 0), (.13, 0, -28, 0), (.27, 0, 22, 0), (.39, 0, 74, 0), (.52, 0, 58, 0), (.72, 0, 16, 0), (.88, 0, 0, 0)], [(0, 0), (.15, .01), (.31, .05), (.44, .01), (.52, 0)])
    # 4. The leg comes down in front and both arms sweep back across, low to high.
    coil4 = P(pelvis=(0, -.10, -.25), hips=(16, 14, 0), spine=(15, 40, 4), neck=(-8, -24, 0), head=(-6, -24, 0), l_arm=((.80, -.42, -.28), (.72, -.35, .05)), r_arm=((.05, .90, -.30), (-.75, .55, -.18)), l_curl=12, r_curl=12, l_foot=(.17, -.34, .02, 34, 22, .1), r_foot=(.15, .28, 0, 8, 0, .15))
    front4 = P(pelvis=(0, -.15, -.20), hips=(10, -2, 0), spine=(6, -2, 0), neck=(-4, 0, 0), head=(-4, 0, 0), l_arm=((.40, .90, -.05), (.14, .96, .10)), r_arm=((.55, .82, .02), (.34, .92, .12)), l_curl=6, r_curl=6, l_foot=(.17, -.36, .02, 34, 24, .1), r_foot=(.15, .31, 0, 8, 0, .1))
    open4 = P(pelvis=(0, -.16, -.16), hips=(4, -22, 0), spine=(-3, -38, -3), neck=(0, 24, 0), head=(0, 26, 0), l_arm=((.10, .94, .06), (-.60, .78, .12)), r_arm=((.86, -.22, .16), (.74, -.34, .42)), l_curl=8, r_curl=8, l_foot=(.17, -.36, .02, 34, 26, .1), r_foot=(.15, .31, 0, 8, 0, .1))
    c = keyed(sk, [(0, drawn), (.16, coil4), (.24, coil4), (.33, front4), (.42, open4), (.56, open4), (.92, rest)], .92)
    A["blade_4"] = tumble(c, [(0, 0, 58, 0), (.18, 0, 34, 0), (.40, 0, -14, 0), (.56, 0, -10, 0), (.92, 0, 0, 0)])
    # 5. The one full turn: a front flip into a two-handed slam on one knee.
    load = P(pelvis=(0, -.02, -.27), hips=(24, -10, 0), spine=(22, -10, 0), neck=(-14, 8, 0), head=(-10, 8, 0), l_arm=((.50, -.45, -.72), (.40, -.20, -.80)), r_arm=((.55, -.55, -.60), (.45, -.35, -.65)), l_foot=(.13, -.14, 0, 16, 6, .1), r_foot=(.13, .16, 0, 8, 0, .1))
    raise_ = P(hips=(-6, 0, 0), spine=(-18, 0, 0), neck=(6, 0, 0), head=(4, 0, 0), **OVERHEAD, l_leg=(-30, 3, 50, 50), r_leg=(20, 3, 40, 58))
    ball = P(hips=(8, 0, 0), spine=(26, 0, 0), neck=(8, 0, 0), head=(6, 0, 0), l_arm=((.35, .7, .65), (-.15, .6, .8)), r_arm=((.35, .7, .65), (-.15, .6, .8)), l_curl=20, r_curl=20, l_leg=(-88, 4, 100, 48), r_leg=(-58, 4, 96, 50))
    slam = P(pelvis=(0, -.10, -.50), hips=(24, 0, 0), spine=(36, 10, 0), neck=(-16, -6, 0), head=(-18, -4, 0), l_arm=((.55, -.55, -.35), (.55, -.50, -.05)), r_arm=((.12, .72, -.70), (-.05, .55, -.85)), r_curl=2, l_foot=(.17, .30, 0, 12, 0, .3), r_foot=(.14, -.42, .05, 8, 50, .1))
    c = keyed(sk, [(0, open4), (.17, load), (.28, raise_), (.38, ball), (.47, ball), (.57, slam), (.82, slam), (1.22, rest)], 1.22)
    A["blade_5"] = tumble(c, [(0, 0, -10, 0), (.17, -6, 0, 0), (.27, 20, 0, 0), (.39, 172, 0, 0), (.49, 312, 0, 0), (.57, 360, 0, 0)], [(0, 0), (.18, 0), (.29, .52), (.38, .74), (.48, .44), (.57, 0)])
    # Under water there is no ground to push from: corkscrews and a fluke-like flip kick.
    long = dict(l_leg=(8, -2, 10, 62), r_leg=(2, -2, 16, 62))
    coil = P(hips=(8, -20, 0), spine=(12, -34, 0), neck=(-4, 22, 0), head=(-2, 22, 0), l_arm=((.5, .8, .0), (-.4, .8, .3)), r_arm=((.8, -.6, -.1), (.6, -.6, .3)), l_leg=(-34, 2, 66, 58), r_leg=(-6, 2, 50, 60))
    sweep = P(hips=(-2, 0, 0), spine=(-8, 24, 0), neck=(0, -10, 0), head=(-2, -10, 0), l_arm=((.9, -.4, .15), (.9, -.2, .2)), r_arm=((.95, .35, .0), (.85, .6, .0)), r_curl=4, **long)
    float_ = P(hips=(2, -8, 0), spine=(3, 6, 0), neck=(-3, 0, 0), head=(-3, 0, 0), **SLOT, l_leg=(-16, 3, 30, 50), r_leg=(6, 3, 26, 54))
    c = keyed(sk, [(0, float_), (.15, coil), (.31, sweep), (.44, sweep), (.80, float_)], .80)
    A["blade_swim_1"] = tumble(c, [(0, 0, 0, 0), (.15, 0, -34, 0), (.33, 6, 62, 8), (.46, 4, 56, 6), (.80, 0, 0, 0)]); A["blade_swim_2"] = mirror(A["blade_swim_1"])
    curl = P(hips=(8, 0, 0), spine=(24, 0, 0), neck=(-6, 0, 0), head=(-8, 0, 0), **TUCKED, l_leg=(-80, 2, 104, 56), r_leg=(-72, 2, 100, 56))
    fluke = P(hips=(-12, 0, 0), spine=(-22, 0, 0), neck=(-4, 0, 0), head=(-6, 0, 0), **WIDE, l_leg=(-8, -3, 4, 64), r_leg=(-6, -3, 5, 64))
    c = keyed(sk, [(0, float_), (.17, curl), (.32, fluke), (.46, fluke), (.86, float_)], .86)
    A["blade_swim_3"] = tumble(c, [(0, 0, 0, 0), (.16, 22, 0, 0), (.34, -46, 0, 0), (.48, -38, 0, 0), (.86, 0, 0, 0)])
    c = keyed(sk, [(0, float_), (.20, curl), (.42, curl), (.55, fluke), (.74, fluke), (1.16, float_)], 1.16)
    A["blade_swim_5"] = tumble(c, [(0, 0, 0, 0), (.18, 16, 0, 0), (.40, 196, 0, 0), (.56, 344, 0, 0), (.72, 360, 0, 0)])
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
    # Grasp throw: drawn back over the shoulder against the weight, then hurled with a step.
    hold = P(pelvis=(0, .0, -.12), hips=(4, -14, 0), spine=(2, 20, 0), neck=(-2, -8, 0), head=(-4, -10, 0), r_arm=((.26, .92, .20), (-.04, .80, .60)), r_curl=44, l_arm=((.5, .55, -.35), (.05, .85, .35)), l_curl=36, l_foot=(.15, .20, 0, 8, 0, .1), r_foot=(.17, -.22, 0, 32, 0, .2))
    haul = P(pelvis=(0, .10, -.17), hips=(-2, -30, 0), spine=(-8, -30, 5), neck=(2, 26, 0), head=(0, 26, 0), l_arm=((.40, .90, .05), (.05, .95, .25)), r_arm=((.80, -.35, .30), (.30, -.20, .95)), l_curl=24, r_curl=46, l_foot=(.13, .24, .03, 4, -8, .1), r_foot=(.18, -.26, 0, 40, 0, .25))
    hurl = P(pelvis=(0, -.14, -.22), hips=(16, 16, 0), spine=(20, 30, 0), neck=(-12, -18, 0), head=(-10, -16, 0), l_arm=((.55, -.55, -.40), (.42, -.20, -.60)), r_arm=((.05, .98, .06), (-.12, .98, -.10), (0, 0, -1)), r_curl=2, l_foot=(.14, .32, 0, 8, 0, .1), r_foot=(.17, -.44, .03, 30, 28, .1))
    follow = P(pelvis=(0, -.13, -.20), hips=(14, 22, 0), spine=(18, 38, 0), neck=(-10, -22, 0), head=(-8, -20, 0), l_arm=((.55, -.45, -.50), (.42, -.05, -.70)), r_arm=((-.05, .85, -.35), (-.55, .65, -.45)), r_curl=10, l_foot=(.14, .32, 0, 8, 0, .1), r_foot=(.17, -.44, .03, 30, 28, .1))
    A["grasp_throw"] = keyed(sk, [(0, hold), (.20, haul), (.26, haul), (.36, hurl), (.50, follow), (.92, rest)], .92)
    # Leviathan surge: the sea is drawn in low, lifted overhead and sent off with both palms.
    draw = P(pelvis=(0, .06, -.34), hips=(18, -30, 0), spine=(20, -34, 0), neck=(-10, 24, 0), head=(-10, 24, 0), l_arm=((.10, .70, -.70), (-.70, .30, -.55)), r_arm=((.70, -.55, -.50), (.60, -.40, -.20)), l_curl=22, r_curl=22, l_foot=(.15, .22, 0, 10, 0, .2), r_foot=(.18, -.26, 0, 36, 0, .3))
    heave = P(pelvis=(0, .04, -.03), hips=(-6, -8, 0), spine=(-20, -8, 0), neck=(4, 6, 0), head=(4, 6, 0), l_arm=((.45, .15, .90), (.05, -.10, 1)), r_arm=((.45, .05, .90), (.05, -.20, 1)), l_curl=16, r_curl=16, clav=(16, 16), l_foot=(.13, .16, .04, 8, 0, .1), r_foot=(.16, -.24, .01, 30, 14, .15))
    send = P(pelvis=(0, -.18, -.28), hips=(16, 0, 0), spine=(18, 0, 0), neck=(-12, 0, 0), head=(-14, 0, 0), l_arm=((.18, .98, .02), (-.12, 1, .08), (0, 0, -1)), r_arm=((.18, .98, .02), (-.12, 1, .08), (0, 0, -1)), l_hand=((-.05, .3, 1), (-1, 0, .1)), r_hand=((-.05, .3, 1), (-1, 0, .1)), l_curl=2, r_curl=2, l_foot=(.14, .36, 0, 6, 0, .1), r_foot=(.16, -.50, .03, 28, 28, .1))
    A["surge_cast"] = keyed(sk, [(0, rest), (.22, draw), (.32, draw), (.50, heave), (.62, send), (.98, send), (1.40, rest)], 1.40)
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
    float_ = P(hips=(2, 5, 0), spine=(-2, -3, 0), neck=(-1, 0, 0), head=(-2, 0, 0), **SOFT, l_leg=(-58, 2, 78, 46), r_leg=(12, 1, 12, 60))
    A["air_flip"] = tumble(keyed(sk, [(0, base), (.12, up), (.28, tuck), (.50, tuck), (.66, lay), (.90, float_)], .90), [(0, 0, 0, 0), (.12, -18, 0, 0), (.30, -130, 0, 0), (.52, -290, 0, 0), (.70, -360, 0, 0)])
    A["air_spin"] = tumble(keyed(sk, [(0, base), (.14, up), (.26, P(spine=(-6, 0, 0), l_arm=((.35, .7, .1), (-.8, .4, .1)), r_arm=((.35, .7, .0), (-.8, .4, .0)), l_curl=40, r_curl=40, l_leg=(-6, -2, 14, 62), r_leg=(8, -2, 10, 62))), (.60, lay), (.90, float_)], .90), [(0, 0, 0, 0), (.14, 0, -30, 0), (.42, 10, 420, 6), (.70, 0, 720, 0)])
    # Super jump: coiled under water, trembling; then out into the sky, turning and opening.
    def bow(a):
        s, q = np.sin(a), .8 * np.sin(5 * a)
        return P(pelvis=(0, .02, -.04 + .01 * s), hips=(16 + q, 0, 0), spine=(24 + 2 * s, 0, q), neck=(-18, 0, 0), head=(-30 - s, 0, 0), l_arm=((.46, -.50, -.72 + .03 * s), (.36, -.12, -.92)), r_arm=((.46, -.50, -.72 + .03 * s), (.36, -.12, -.92)), l_curl=62, r_curl=62,
                 l_leg=(-84 + 2 * s, 7, 120 + q, 34), r_leg=(-62 + 2 * s, 7, 112 + q, 44))
    A["super_charge"] = breathe(sk, bow, 1.2)
    reach = P(hips=(0, 0, 0), spine=(-8, 0, 0), neck=(2, 0, 0), head=(4, 0, 0), l_arm=((.24, .16, 1), (-.20, .10, 1), (0, -1, 0)), r_arm=((.24, .16, 1), (-.17, .08, 1), (0, -1, 0)), l_curl=6, r_curl=6, clav=(24, 24), l_leg=(6, -3, 6, 64), r_leg=(8, -3, 8, 64))
    wrap = P(spine=(-6, 0, 0), l_arm=((.35, .7, -.1), (-.8, .4, .1)), r_arm=((.35, .7, -.2), (-.8, .4, .0)), l_curl=40, r_curl=40, l_leg=(-10, -2, 20, 62), r_leg=(8, -2, 12, 62))
    proud = P(hips=(-6, 4, 0), spine=(-20, -4, 0), neck=(2, 2, 0), head=(6, 0, 0), l_arm=((.58, -.60, -.42), (.52, -.45, -.40)), r_arm=((.56, -.62, -.42), (.50, -.48, -.40)), l_curl=8, r_curl=8, l_leg=(-62, 3, 88, 52), r_leg=(16, 2, 14, 64))
    A["super_breach"] = tumble(keyed(sk, [(0, reach), (.22, reach), (.42, wrap), (.80, wrap), (1.06, proud), (1.70, proud), (2.10, float_)], 2.10), [(0, 0, 0, 0), (.20, 0, -20, 0), (.60, -4, 380, 0), (1.05, -6, 720, 0), (2.10, 0, 720, 0)])
    def spear(a):
        s = np.sin(a)
        return P(hips=(0, 0, 0), spine=(-6 + s, 0, 0), neck=(-4, 0, 0), head=(-10, 0, 0), l_arm=((.24, .16, 1), (-.20, .10, 1), (0, -1, 0)), r_arm=((.24, .16, 1), (-.17, .08, 1), (0, -1, 0)), l_hand=((-.05, .06, 1), (-1, .05, 0)), r_hand=((-.05, .02, 1), (-1, .05, 0)), l_curl=6, r_curl=6, clav=(24, 24), l_leg=(4, -5, 4 + s, 64), r_leg=(6, -5, 5 - s, 64))
    A["dive"] = breathe(sk, spear, 1.0)
    return A


def add_all(A, P, sk):
    for part in (jumps(P, sk), dodges(P, sk), blades(P, sk), powers(P, sk, A), tricks(P, sk)):
        A.update(part)
