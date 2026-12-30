"""Step 5: build the shared animation library.

    python build_anims.py <work_dir> [heroes] [operative]
Writes anims_<set>.glb with clip data in anims_<set>.json, and dbg_<body>.glb to look at.
Pelvis positions are stored divided by hip height; Skeleton3D.motion_scale
(hip height) restores them, so one library fits every body.
"""
import sys, os, glob, json, pickle
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scipy.spatial.transform import Rotation as R
from glb import Glb, to_godot, AXES
from motion import *
import acrobatics

DL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../downloads")
TAU = 2 * np.pi


def loop_fix(c, blend=6):
    """Make the last frame equal the first."""
    n = len(c); k = smooth(0, 1, np.linspace(0, 1, blend + 1))[1:]
    for b in range(c.W.shape[1]):
        d = R.from_matrix(c.W[0, b] @ c.W[-1, b].T).as_rotvec()
        for j, a in enumerate(k):
            f = n - blend + j; c.W[f, b] = R.from_rotvec(d * a).as_matrix() @ c.W[f, b]
    d = c.p[0] - c.p[-1]
    c.p[n - blend:] += d * k[:, None]; c.loop = True
    return c


def from_left_foot(c):
    """Start a gait on the left footfall, so gaits stay in step when blended."""
    f = int(round([t for t, n in footsteps(c) if n == "footstep_l"][0] * FPS)); i = np.r_[np.arange(f, len(c) - 1), np.arange(0, f + 1)]
    c.W, c.p = c.W[i], c.p[i]
    return c


def upper(c, keep="pelvis"):
    """The same clip for the upper body only, with the bones up to `keep` at rest so it aims straight over any legs."""
    sk = c.sk; W = c.W.copy(); W[:, sk.i("pelvis")] = sk.rot[sk.i("pelvis")]
    if keep == "spine_01":
        W[:, sk.i(keep)] = sk.rot[sk.i(keep)]
    return Clip(sk, W, np.repeat(sk.pos[sk.i("pelvis")][None], len(W), 0), c.loop)


def turn_bones(c, bones, m):
    """Rotate bones and everything below them by m (n,3,3 or 3,3) in world space."""
    sk = c.sk; roots = {sk.i(b) for b in bones}
    for i in range(sk.n):
        p = i
        while p >= 0 and p not in roots:
            p = sk.parents[p]
        if p >= 0:
            c.W[:, i] = m @ c.W[:, i]
    return c


def build(sk):
    u1 = Retarget(sk, Source(glob.glob(DL + "/ual1/*/Godot/*.glb")[0], UAL1))
    u2 = Retarget(sk, Source(glob.glob(DL + "/ual2/*/Unreal-Godot/UAL2*.glb")[0]))
    P = Poser(sk); A = {}; B = sk.hip

    # -- borrowed ------------------------------------------------------------
    A["idle"] = u1("Idle_Loop", True)
    A["walk"] = u1("Walk_Loop", True); A["jog"] = u1("Jog_Fwd_Loop", True); A["sprint"] = u1("Sprint_Loop", True)
    A["hit"] = u1("Hit_Chest"); A["hit_heavy"] = u2("Hit_Knockback"); A["death"] = u1("Death01"); A["interact"] = u1("Interact", b=1.7, speed=1.2)
    A["dodge_forward"] = u1("Roll", speed=1.7)

    swim_idle = u1("Swim_Idle_Loop", True, ground=False); swim_idle.p += sk.pos[sk.i("pelvis")] - swim_idle.p.mean(0); A["swim_idle"] = swim_idle
    sf = u1("Swim_Fwd_Loop", True, ground=False)
    spine = (sf.W[:, sk.i("spine_02")] @ sk.rot[sk.i("spine_02")].T)[:, :, 2].mean(0)
    lean = np.degrees(np.arctan2(-spine[1], spine[2])); print("swim forward leans", lean.round(1))
    sf = sf.pitch(-lean, sk.pos[sk.i("pelvis")]); sf.p += sk.pos[sk.i("pelvis")] - sf.p.mean(0); A["swim_forward"] = sf

    # -- authored ------------------------------------------------------------
    A["swim_fast"] = dolphin(P, sk)
    A["surf"] = surf(P, sk)
    A["dodge_swim_forward"] = dash_swim(P, sk)
    A.update(casts(P, sk))
    A["menu_idle"] = menu_idle(P, sk)
    acrobatics.add_all(A, P, sk)
    for k in ("walk", "jog", "sprint"):
        A[k] = from_left_foot(A[k])
    for k in ("hydro_shot", "hydro_shot_left", "shield_start", "shield_hold", "shield_end", "grasp_start", "grasp_hold", "hit", "interact"):
        A[k + "_up"] = upper(A[k])
    return A


def dolphin(P, sk):
    """Two full-body kicks in streamline: the wave starts at the chest and whips out through the feet."""
    n = 27; W, p = [], []
    for f in range(n):
        a = TAU * f / (n - 1); w = lambda lag, amp, bias=0: bias + amp * np.sin(a - lag)
        chest = w(0, 10); waist = w(.75, 11); hips = w(1.25, 15)
        thigh = w(2.0, 19, -4); knee = np.clip(w(3.35, 34, 26), 3, None); toe = w(3.9, 14, 58)
        m, q = P(pelvis=(0, .055 * np.sin(a - 1.1), .012 * np.sin(2 * a)), hips=(hips * .55, 0, 0), spine=((chest + waist) * .75, 0, 0), neck=(-13 - chest * .4, 0, 0), head=(-19 - chest * .3, 0, 0),
                 l_arm=((.24, .16 + .10 * np.sin(a - .2), 1), (-.20, .16 + .08 * np.sin(a - .2), 1), (0, -1, 0)), r_arm=((.24, .16 + .10 * np.sin(a - .2), 1), (-.17, .13 + .08 * np.sin(a - .2), 1), (0, -1, 0)),
                 l_hand=((-.05, .06, 1), (-1, .05, 0)), r_hand=((-.05, .02, 1), (-1, .05, 0)), l_curl=6, r_curl=6, l_thumb=0, r_thumb=0, clav=(24, 24),
                 l_leg=(thigh, -5.2, knee, toe), r_leg=(thigh * .97 + 1, -5.2, knee * 1.03, toe))
        W.append(m); p.append(q)
    return Clip(sk, np.array(W), np.array(p), True)


def surf(P, sk):
    """Side-on crouch, left foot leading, arms floating for balance."""
    n = 73; W, p = [], []
    for f in range(n):
        a = TAU * f / (n - 1); s, c = np.sin(a), np.cos(a); s2 = np.sin(2 * a + .6)
        m, q = P(pelvis=(-.015 * s, .02 * c, -.235 + .022 * s2), hips=(14 + 2 * s2, -52, 3 * s), spine=(20 + 3 * s2, 22 + 4 * s, 5 * s), neck=(-10, 16, 0), head=(-14 - 2 * s2, 22 - 3 * s, -3 * s),
                 l_arm=((.62, .72, -.22 + .10 * s), (.30, .95, .10 + .12 * s)), r_arm=((.92, -.42, -.10 - .12 * s), (.78, -.10, .30 - .12 * np.sin(a - .5))),
                 l_hand=((.15, 1, .16 + .1 * s), (-.6, .1, .5)), r_hand=((.80, .05, .25 - .1 * s), (.1, 1, .2)), l_curl=10, r_curl=14, clav=(4, 6),
                 l_foot=(-.02, .33, .0, -38, 0, .15), r_foot=(.05, -.31, .015, 72, 8, .35))
        W.append(m); p.append(q)
    return Clip(sk, np.array(W), np.array(p), True)


def dash_swim(P, sk):
    """Under water: a tight coil, one whip of both legs, then a long arrow."""
    up = lambda x: dict(l_arm=((.24, .16, 1), (-.20, .10 + x, 1), (0, -1, 0)), r_arm=((.24, .16, 1), (-.17, .08 + x, 1), (0, -1, 0)), l_hand=((-.05, .06, 1), (-1, .05, 0)), r_hand=((-.05, .02, 1), (-1, .05, 0)), l_curl=6, r_curl=6, l_thumb=0, r_thumb=0, clav=(24, 24))
    line = P(spine=(-4, 0, 0), neck=(-8, 0, 0), head=(-16, 0, 0), l_leg=(2, -5, 6, 62), r_leg=(3, -5, 7, 62), **up(0))
    coil = P(pelvis=(0, -.06, -.05), hips=(14, 0, 0), spine=(20, 0, 0), neck=(-14, 0, 0), head=(-22, 0, 0), l_leg=(-42, -3, 96, 60), r_leg=(-38, -3, 92, 60), **{**up(0), "l_arm": ((.45, .55, .45), (-.35, .45, .9)), "r_arm": ((.45, .55, .45), (-.32, .42, .9))})
    whip = P(pelvis=(0, .05, .03), hips=(-9, 0, 0), spine=(-15, 0, 0), neck=(-6, 0, 0), head=(-14, 0, 0), l_leg=(17, -5, 2, 66), r_leg=(18, -5, 3, 66), **up(.04))
    arrow = P(spine=(3, 0, 0), neck=(-10, 0, 0), head=(-18, 0, 0), l_leg=(-9, -5, 4, 64), r_leg=(-8, -5, 5, 64), **up(0))
    return keyed(sk, [(0, line), (.10, coil), (.21, whip), (.36, arrow), (.60, line)], .60)


STANCE = dict(l_foot=(.13, .17, 0, 6, 0, .05), r_foot=(.15, -.19, 0, 30, 0, .15), pelvis=(0, 0, -.045), hips=(3, -22, 0))


def casts(P, sk):
    """Ability gestures. All start and end near the relaxed fighting stance."""
    S = STANCE; out = {}
    ready = P(**S, spine=(5, 14, 0), neck=(-2, 6, 0), l_arm=((.40, .15, -1), (.10, .75, -.65)), r_arm=((.42, .05, -1), (.10, .8, -.5)), l_curl=28, r_curl=28)
    # hydro shot: right palm snaps out from the hip, the left braces the wrist
    wind = P(**{**S, "pelvis": (0, -.03, -.07)}, spine=(4, -26, 0), neck=(0, 16, 0), head=(0, 12, 0), l_arm=((.30, .80, -.45), (-.45, .85, .15)), r_arm=((.55, -.75, -.55), (.05, .85, -.05)), r_hand=((0, .6, .8), (-.6, .2, .4)), r_curl=48, l_curl=26, clav=(2, 8))
    fire = P(**{**S, "pelvis": (0, .07, -.075)}, spine=(9, 38, 0), neck=(-2, -14, 0), head=(-2, -14, 0), l_arm=((.42, -.30, -.90), (.10, .55, -.70)), r_arm=((.05, 1, .02), (-.10, 1, .07), (0, 0, -1)), r_hand=((-.02, .35, 1), (-1, 0, .15)), r_curl=2, r_thumb=-8, l_curl=48, clav=(0, -4))
    kick = P(**{**S, "pelvis": (0, .02, -.055)}, spine=(1, 32, 0), neck=(0, -12, 0), head=(0, -10, 0), l_arm=((.42, -.20, -.90), (.10, .6, -.65)), r_arm=((.18, .90, .22), (-.12, .88, .50)), r_hand=((-.02, .05, 1), (-1, 0, .1)), r_curl=8, l_curl=40)
    out["hydro_shot"] = keyed(sk, [(0, ready), (.09, wind), (.17, fire), (.24, kick), (.32, fire), (.60, ready)], .60)
    # shield: left forearm sweeps across and locks, right hand feeds it
    guard = dict(spine=(12, -10, 0), neck=(-6, 6, 0), head=(-3, 4, 0), l_arm=((.42, .86, -.18), (-.55, .62, .62)), l_hand=((-.35, .15, 1), (-.75, .2, -.3)), l_curl=8, l_thumb=-5,
                 r_arm=((.35, .60, -.70), (-.30, .90, .30)), r_hand=((-.25, .45, .85), (-.9, .1, -.2)), r_curl=12, clav=(6, 2))
    cross = P(**S, spine=(8, 22, 0), neck=(-2, -4, 0), l_arm=((-.05, .80, -.55), (-.85, .35, -.20)), r_arm=((.35, .55, -.75), (-.6, .6, .1)), l_curl=40, r_curl=40)
    low = {**S, "pelvis": (0, 0, -.10)}
    up = P(**low, **guard)
    out["shield_start"] = keyed(sk, [(0, ready), (.10, cross), (.24, up), (.34, up)], .34)
    fr = []
    for f in range(61):
        a = TAU * f / 60; g = dict(guard); g["spine"] = (12 + 1.2 * np.sin(a), -10, 0)
        g["l_arm"] = ((.42, .86, -.18 + .02 * np.sin(a)), (-.55, .62, .62 + .03 * np.sin(a - .4)))
        fr.append((f / 30, P(**{**low, "pelvis": (0, 0, -.10 + .006 * np.sin(a))}, **g)))
    out["shield_hold"] = Clip(sk, np.array([x[1][0] for x in fr]), np.array([x[1][1] for x in fr]), True)
    out["shield_end"] = keyed(sk, [(0, up), (.12, P(**S, spine=(4, -2, 0), l_arm=((.65, .55, -.55), (.35, .85, .05)), r_arm=((.42, .35, -.9), (.0, .85, -.4)), l_curl=16)), (.34, ready)], .34)
    # grasp: reach, clench and hold
    reach = P(**{**S, "pelvis": (0, .05, -.07)}, spine=(8, 32, 0), neck=(-2, -12, 0), head=(-3, -12, 0), r_arm=((.12, .98, .10), (.0, .95, .28), (0, 0, -1)), r_hand=((0, .75, .6), (-.95, 0, .2)), r_curl=6, r_thumb=-6, l_arm=((.50, -.10, -.9), (.10, .70, -.55)), l_curl=30)
    def hold(a):
        return P(**{**S, "pelvis": (0, .0, -.075 + .005 * np.sin(a))}, spine=(4 + np.sin(a), 24, 0), neck=(-2, -8, 0), head=(-4, -10, 0), r_arm=((.26, .92, .16 + .03 * np.sin(a)), (-.04, .80, .60 + .03 * np.sin(a - .5))), r_hand=((-.1, .75, .55 + .05 * np.sin(a - 1)), (-.95, 0, .2)), r_curl=44, r_thumb=14, l_arm=((.55, .20, -.8), (.05, .85, -.25 + .03 * np.sin(a))), l_curl=36)
    out["grasp_start"] = keyed(sk, [(0, ready), (.14, reach), (.36, hold(0))], .36)
    h = [hold(TAU * f / 60) for f in range(61)]
    out["grasp_hold"] = Clip(sk, np.array([x[0] for x in h]), np.array([x[1] for x in h]), True)
    out["stance"] = Clip(sk, np.repeat(ready[0][None], 2, 0), np.repeat(ready[1][None], 2, 0), True)
    return out


def menu_idle(P, sk):
    """The reference stance: weight set, chin up, looking past the viewer."""
    n = 181; W, p = [], []
    for f in range(n):
        a = TAU * f / (n - 1); b = np.sin(a * 2); s = np.sin(a)
        m, q = P(pelvis=(.022 + .006 * s, .0, -.018), hips=(-1, 5, 2.5 + .6 * s), spine=(-5 - 1.6 * b, -4, -3.5 - .5 * s), neck=(1, -5 + 1.5 * s, 0), head=(-6 + .8 * b, -13 + 4 * s, -1.5),
                 l_arm=((.36 + .01 * b, -.04, -.95), (.24, .20, -.95)), r_arm=((.38 + .01 * b, -.06, -.93), (.22, .22, -.95)), l_hand=((.10, .22, -1), (-.10, .98, .2)), r_hand=((.10, .24, -1), (-.12, .98, .2)),
                 l_curl=34, r_curl=36, clav=(-2 + .8 * b, -2 + .8 * b), l_foot=(.20, .02, 0, 16, 0, .05), r_foot=(.17, .05, 0, 14, 0, .05))
        W.append(m); p.append(q)
    return Clip(sk, np.array(W), np.array(p), True)


# -- the operative -----------------------------------------------------------
# Rifle frames are (grip position, rows: muzzle direction, left, up).
def aimed(fwd=(0, -1, 0), roll=0.0):
    f = unit(np.array(fwd, float)); l = unit(np.cross([0, 0, 1.0], f)); u = np.cross(f, l)
    a = np.radians(roll); return np.array([f, l * np.cos(a) + u * np.sin(a), u * np.cos(a) - l * np.sin(a)])


def carry(P, sk, G, A, left=(.245, .050), l_free=None, **kw):
    """Pose both hands on the rifle: a two-bone solve from shoulders to grip and fore-end."""
    G = np.asarray(G, float); W, p = P(**kw); J = sk.fk(W[None], p[None])[0]; i3 = sk.i("spine_03"); ref = W[i3] @ sk.rot[i3].T
    fr = unit(A[0] * .97 - A[2] * .10); wr = G - A[0] * .010 - A[2] * .016 - fr * .078 - A[1] * .026
    fl = unit(A[0] * .50 - A[1] * .82 + A[2] * .20); palm = G + A[0] * left[0] + A[2] * (left[1] - .016); wl = palm - fl * .074 - A[2] * .024; al = A[0]
    if l_free is not None:  # (palm position, finger direction, across)
        fl, al = unit(np.array(l_free[1], float)), np.array(l_free[2], float); wl = np.array(l_free[0], float) - fl * .074
    arg = {}
    for s, sg, goal, pole, fd, ac in (("r", -1, wr, [-.75, .15, -.8], fr, unit(A[2] - A[0] * .12)), ("l", 1, wl, [.55, .0, -.9], fl, al)):
        S = J[sk.i("upperarm_" + s)]; la = np.linalg.norm(sk.pos[sk.i("lowerarm_" + s)] - sk.pos[sk.i("upperarm_" + s)]); lb = np.linalg.norm(sk.pos[sk.i("hand_" + s)] - sk.pos[sk.i("lowerarm_" + s)])
        v = goal - S; L = min(np.linalg.norm(v), (la + lb) * .995); v = unit(v); q = np.array(pole, float); q = unit(q - v * (q @ v)); ca = np.clip((la * la + L * L - lb * lb) / (2 * la * L), -1, 1)
        el = S + v * la * ca + q * la * np.sqrt(1 - ca * ca); back = lambda d: tuple((ref.T @ unit(d)) * [sg, -1, 1])
        arg[s + "_arm"] = (back(el - S), back(S + v * L - el)); arg[s + "_hand"] = (back(fd), back(ac))
    return P(**{**kw, **arg})


AIM = dict(pelvis=(0, 0, -.075), hips=(4, -26, 0), spine=(10, -22, 0), neck=(4, 14, -5), head=(5, 14, -9), clav=(4, 6), r_curl=72, r_thumb=26, l_curl=52, l_thumb=14, l_foot=(.13, .20, 0, 4, 0, .05), r_foot=(.16, -.20, 0, 34, 0, .15))
LOW = dict(pelvis=(0, 0, -.03), hips=(1, -10, 0), spine=(4, -6, 0), neck=(-1, 5, 0), head=(0, 5, 0), clav=(2, 2), r_curl=72, r_thumb=26, l_curl=52, l_thumb=14, l_foot=(.13, .10, 0, 8), r_foot=(.14, -.10, 0, 18))
AIM_AT = np.array([-.118, -.285, 1.425])


def aim_pose(P, sk, a=0.0, rec=0.0):
    k = dict(AIM); k["spine"] = (10 - 5 * rec + .7 * np.sin(a), -22 - 3 * rec, 0); k["pelvis"] = (0, .0 - .018 * rec, -.075 + .003 * np.sin(a))
    return carry(P, sk, AIM_AT + [0, .022 * rec, .004 * np.sin(a) + .006 * rec], aimed((0, -1, .055 * rec + .004 * np.sin(a - .6))), **k)


def low_pose(P, sk, a=0.0, look=0.0, **over):
    k = dict(LOW); k["spine"] = (4 + 1.1 * np.sin(2 * a), -6, 0); k["pelvis"] = (.008 * np.sin(a), 0, -.03 + .002 * np.sin(2 * a)); k["head"] = (0, 5 + look, 0); k.update(over)
    return carry(P, sk, [-.150, -.245, 1.165 + .003 * np.sin(2 * a)], aimed((.52, -.68, -.50), -8), **k)


def rifle_in_hand(sk):
    """The rifle's grip position and axes in the rest pose, taken from how it is held when aiming."""
    P = Poser(sk); W, p = aim_pose(P, sk); J = sk.fk(W[None], p[None])[0]; h = sk.i("hand_r"); T = sk.rot[h] @ W[h].T
    return sk.pos[h] + T @ (AIM_AT - J[h]), aimed() @ T.T


def yaw_legs(c, deg):
    """Turn hips and legs while the chest keeps facing forward: a side-step."""
    sk = c.sk; m = rz(deg)
    for i, n in enumerate(sk.names):
        if n.startswith(("pelvis", "thigh", "calf", "foot", "ball")):
            c.W[:, i] = m @ c.W[:, i]
    q = sk.pos[sk.i("pelvis")] * [1, 1, 0]; c.p = (c.p - q) @ m.T + q
    return c


def loop_of(sk, f, n):
    k = [f(TAU * i / n) for i in range(n + 1)]
    return Clip(sk, np.array([x[0] for x in k]), np.array([x[1] for x in k]), True)


def operative(sk):
    """Everything the armed operative plays."""
    P = Poser(sk); A = {}; u1 = Retarget(sk, Source(glob.glob(DL + "/ual1/*/Godot/*.glb")[0], UAL1))
    A["rifle_idle"] = loop_of(sk, lambda a: low_pose(P, sk, a, 16 * np.sin(a)), 150); A["rifle_aim"] = loop_of(sk, lambda a: aim_pose(P, sk, a), 60)
    aim, low = aim_pose(P, sk), low_pose(P, sk)
    A["rifle_fire"] = keyed(sk, [(0, aim), (.035, aim_pose(P, sk, 0, 1)), (.08, aim_pose(P, sk, 0, .45)), (.17, aim)], .17)
    A["rifle_alert"] = keyed(sk, [(0, low), (.16, low_pose(P, sk, 0, 26, pelvis=(0, -.02, -.01), hips=(-2, 0, 0))), (.50, aim)], .50)
    k = {**AIM, "l_curl": 60}; tip = aimed((.12, -1, .22), 14); g = AIM_AT + [0, .01, -.04]; mag = g + tip[0] * .115 + tip[2] * -.10
    pull = carry(P, sk, g, tip, l_free=(mag, (-.2, -.5, .75), (.2, -.8, -.4)), **k); belt = carry(P, sk, g, tip, l_free=((.17, -.16, .98), (-.1, -.55, -.7), (.5, -.6, .3)), **k)
    A["rifle_reload"] = keyed(sk, [(0, aim), (.25, pull), (.60, belt), (1.0, pull), (1.12, pull), (1.5, aim)], 1.5)
    wind = carry(P, sk, [-.19, -.10, 1.34], aimed((.35, -1, .25), 20), **{**AIM, "spine": (2, -42, 0), "pelvis": (0, -.05, -.07), "head": (2, 26, 0)})
    jab = carry(P, sk, [-.06, -.46, 1.42], aimed((.10, -1, .10), -10), **{**AIM, "spine": (22, 12, 0), "pelvis": (0, .12, -.12), "head": (-6, -10, 0), "neck": (-6, -6, 0)})
    A["rifle_melee"] = keyed(sk, [(0, aim), (.14, wind), (.25, jab), (.36, jab), (.70, aim)], .70)
    for n, src in (("walk", "Walk_Loop"), ("run", "Jog_Fwd_Loop")):
        A[n] = u1(src, True)
    A["walk_left"] = yaw_legs(u1("Walk_Loop", True), 62); A["walk_right"] = yaw_legs(u1("Walk_Loop", True), -62)
    c = u1("Walk_Loop", True); A["walk_back"] = Clip(sk, c.W[::-1].copy(), c.p[::-1].copy(), True)
    for k in ("walk", "run", "walk_left", "walk_right", "walk_back"):
        A[k] = from_left_foot(A[k])
    W, p = aim; W = W.copy(); W[sk.i("spine_01")] = sk.rot[sk.i("spine_01")]; A["stand"] = Clip(sk, np.repeat(W[None], 2, 0), np.repeat(p[None], 2, 0), True)
    kn = carry(P, sk, AIM_AT + [-.03, .13, -.05], aimed((.22, -1, .22), 12), **{**AIM, "spine": (-12, -8, -6), "pelvis": (0, -.05, -.06), "head": (12, 20, -6)})
    A["hit"] = keyed(sk, [(0, aim), (.07, kn), (.16, kn), (.40, aim)], .40)
    reel = carry(P, sk, AIM_AT + [-.10, .22, -.16], aimed((.50, -1, .55), 25), **{**AIM, "spine": (-20, 14, -9), "pelvis": (0, -.16, -.10), "hips": (-10, -14, 0), "head": (18, -8, -8), "l_foot": (.15, .16, .05, 8, -14, .1), "r_foot": (.20, -.42, 0, 40, 10, .2)})
    fold = carry(P, sk, AIM_AT + [-.05, .06, -.30], aimed((.30, -1, -.25), 10), **{**AIM, "spine": (26, 4, 5), "pelvis": (0, -.12, -.20), "hips": (12, -18, 0), "head": (4, 4, 4), "l_foot": (.15, .12, 0, 8, 0, .1), "r_foot": (.20, -.42, 0, 40, 24, .2)})
    A["stagger"] = keyed(sk, [(0, aim), (.13, reel), (.26, reel), (.55, fold), (1.0, aim)], 1.0)
    for k in ("rifle_idle", "rifle_aim", "rifle_fire", "rifle_alert", "rifle_reload", "rifle_melee", "hit"):
        A[k] = upper(A[k], "spine_01")
    A["death"] = u1("Death01")
    return A


# When things happen inside clips, in seconds.
EVENTS = {}


def footsteps(c):
    """The frame where each foot first lands after its highest point: one event per foot per cycle."""
    h = sole_heights(c); ev = []
    for i, s in enumerate("lr"):
        x = h[:-1, i]; n = len(x); f = int(x.argmax())
        while x[f % n] > x.min() + .022:
            f += 1
        ev.append((round((f % n) / FPS, 4), "footstep_" + s))
    return sorted(ev)


def ground_speed(c):
    """Speed at which a planted foot slides back: the clip's natural travel speed (at hip height 1)."""
    sk = c.sk; P = sk.fk(c.W, c.p); h = sole_heights(c); v = []
    for i, s in enumerate("lr"):
        b = P[:, sk.i("ball_" + s)]; d = np.diff(b[:, 1]) * FPS; pl = (h[:-1, i] < h[:, i].min() + .02) & (h[1:, i] < h[:, i].min() + .02)
        v += list(d[pl & (d > 0)])
    return float(np.percentile(v, 80)) if v else 0.0


def write(path, sk, body, clips, mesh=None, scale=1.0):
    """One .glb with the skeleton, the clips and optionally a mesh to look at them on."""
    g = Glb(); g.skeleton(body.names, body.parents, np.array([AXES @ r for r in body.rot]), to_godot(body.pos))
    if mesh:
        for s in mesh:
            if s.get("color") is None:
                s["color"] = np.ones((len(s["v"]), 4))
        g.mesh("Body", [{k: v for k, v in s.items() if not k.startswith("morph")} for s in mesh])
    for k, c in clips.items():
        L = c.locals(); q = R.from_matrix(L.reshape(-1, 3, 3)).as_quat().reshape(L.shape[0], L.shape[1], 4)
        for f in range(1, len(q)):
            q[f] *= np.where((q[f] * q[f - 1]).sum(-1, keepdims=True) < 0, -1, 1)
        # the root bone rests on world axes, so only its rotation carries the axis change
        q[:, sk.i("Root")] = R.from_matrix(AXES @ c.W[:, sk.i("Root")]).as_quat()
        root = to_godot(body.pos[sk.i("Root")]); RR = AXES @ body.rot[sk.i("Root")]
        g.animation(k, np.arange(len(c)) / FPS, q, sk.i("pelvis"), (to_godot(c.p) / sk.hip * scale - root * bool(mesh)) @ RR)
    g.save(path)


def describe(clips, gaits):
    meta = dict(clips={}, strides={})
    for k, c in clips.items():
        ev = list(EVENTS.get(k, []))
        if k in gaits:
            ev = footsteps(c); meta["strides"][k] = round(ground_speed(c) / c.sk.hip * (len(c) - 1) / FPS, 3)  # metres per cycle at hip height 1
        meta["clips"][k] = dict(loop=bool(c.loop), length=round((len(c) - 1) / FPS, 4), events=ev)
    return meta


if __name__ == "__main__":
    work = sys.argv[1]; which = sys.argv[2:] or ["heroes", "operative"]
    for name, bodies, make, gaits in (("heroes", "hero_male", build, ("walk", "jog", "sprint")), ("operative", "operative", operative, ("walk", "run", "walk_left", "walk_right", "walk_back"))):
        if name not in which:
            continue
        sk = Skeleton(work, bodies); A = make(sk); b = Body(work, bodies); write(f"{work}/anims_{name}.glb", sk, b, A)
        meta = describe(A, gaits); json.dump(meta, open(f"{work}/anims_{name}.json", "w"), indent=1); print(name, len(A), meta["strides"])
        for n in (("hero_male", "hero_female") if name == "heroes" else ("operative",)):  # previews with a body
            try:
                d = pickle.load(open(f"{work}/{n}_build.pkl", "rb"))
            except FileNotFoundError:
                continue
            b = Body(work, n); write(f"{work}/dbg_{n}.glb", sk, b, A, d["surfaces"], b.pos[b.i("pelvis")][2])
