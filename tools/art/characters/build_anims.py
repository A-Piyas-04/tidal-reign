"""Step 5: build the shared animation library.

    python build_anims.py <work_dir> <out.glb> [--debug hero_id out_debug.glb]
Pelvis positions are stored divided by hip height; Skeleton3D.motion_scale
(hip height) restores them, so one library fits every body.
"""
import sys, os, glob, json, pickle
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scipy.spatial.transform import Rotation as R
from glb import Glb, to_godot, AXES
from motion import *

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
    A["jump_start"] = u2("NinjaJump_Start", b=.55, speed=1.25); A["jump_loop"] = u2("NinjaJump_Idle_Loop", True, ground=False)
    A["jump_land"] = u2("NinjaJump_Land", b=.9, speed=1.35)
    A["fall_loop"] = u1("Jump_Loop", True, ground=False)
    A["blade_1"] = u2("Sword_Regular_A", speed=1.0); A["blade_2"] = u2("Sword_Regular_B", speed=1.05); A["blade_3"] = u2("Sword_Regular_C", b=1.45, speed=1.45)
    A["hit"] = u1("Hit_Chest"); A["hit_heavy"] = u2("Hit_Knockback"); A["death"] = u1("Death01"); A["interact"] = u1("Interact", b=1.7, speed=1.2)
    A["roll"] = u1("Roll", speed=1.2)
    A["pistol_shoot"] = u1("Pistol_Shoot")
    for k in ("jump_loop", "fall_loop"):
        A[k].p += sk.pos[sk.i("pelvis")] * [1, 1, 1] - A[k].p.mean(0)

    swim_idle = u1("Swim_Idle_Loop", True, ground=False); swim_idle.p += sk.pos[sk.i("pelvis")] - swim_idle.p.mean(0); A["swim_idle"] = swim_idle
    sf = u1("Swim_Fwd_Loop", True, ground=False)
    spine = (sf.W[:, sk.i("spine_02")] @ sk.rot[sk.i("spine_02")].T)[:, :, 2].mean(0)
    lean = np.degrees(np.arctan2(-spine[1], spine[2])); print("swim forward leans", lean.round(1))
    sf = sf.pitch(-lean, sk.pos[sk.i("pelvis")]); sf.p += sk.pos[sk.i("pelvis")] - sf.p.mean(0); A["swim_forward"] = sf

    # -- authored ------------------------------------------------------------
    A["swim_fast"] = dolphin(P, sk)
    A["surf"] = surf(P, sk)
    A["dash"] = dash(P, sk)
    A.update(casts(P, sk))
    A["menu_idle"] = menu_idle(P, sk)
    A.update(operative(P, sk, u1))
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


def dash(P, sk):
    """Coil, then a spear-straight burst with the trailing arms swept back."""
    rest = P(l_arm=((.35, .1, -1), (.2, .45, -1)), r_arm=((.35, .1, -1), (.2, .45, -1)), l_foot=(.13, .06, 0, 8), r_foot=(.13, -.1, 0, 10))
    coil = P(pelvis=(0, -.02, -.20), hips=(28, 0, 0), spine=(30, 8, 0), neck=(-18, 0, 0), head=(-16, -6, 0), l_arm=((.55, -.5, -.7), (.1, .4, -1)), r_arm=((.45, .75, -.5), (-.3, .8, .5)),
             l_foot=(.10, .16, 0, 0, 0), r_foot=(.12, -.24, .05, 10, 28), l_curl=55, r_curl=55)
    burst = P(pelvis=(0, -.06, -.06), hips=(34, 0, 0), spine=(16, -10, 0), neck=(-18, 4, 0), head=(-20, 6, 0), l_arm=((.42, -.85, -.55), (.18, -.9, -.6)), r_arm=((.42, -.85, -.55), (.18, -.9, -.6)),
              l_hand=((.1, -.9, -.5), (-.5, .3, -.6)), r_hand=((.1, -.9, -.5), (-.5, .3, -.6)), l_leg=(22, 3, 14, 48), r_leg=(-26, 3, 62, 34), l_curl=12, r_curl=12)
    glide = P(pelvis=(0, -.04, -.04), hips=(26, 0, 0), spine=(12, -4, 0), neck=(-14, 0, 0), head=(-16, 2, 0), l_arm=((.55, -.62, -.7), (.35, -.4, -.9)), r_arm=((.55, -.62, -.7), (.35, -.4, -.9)),
              l_leg=(16, 4, 20, 40), r_leg=(-18, 3, 44, 26), l_curl=16, r_curl=16)
    return keyed(sk, [(0, rest), (.07, coil), (.17, burst), (.38, glide), (.60, rest)], .60)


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
    out["shield_loop"] = Clip(sk, np.array([x[1][0] for x in fr]), np.array([x[1][1] for x in fr]), True)
    out["shield_end"] = keyed(sk, [(0, up), (.12, P(**S, spine=(4, -2, 0), l_arm=((.65, .55, -.55), (.35, .85, .05)), r_arm=((.42, .35, -.9), (.0, .85, -.4)), l_curl=16)), (.34, ready)], .34)
    # vortex: both hands gather low, circle and rise, then press the whirl out
    gather = P(**{**S, "pelvis": (0, -.02, -.15)}, spine=(24, 16, 0), neck=(-12, -4, 0), head=(-10, -4, 0), l_arm=((.55, .35, -.80), (-.15, .75, -.55)), r_arm=((.55, .15, -.90), (-.15, .75, -.60)), l_hand=((-.3, .9, .1), (-.2, .2, 1)), r_hand=((-.3, .9, .1), (-.2, .2, 1)), l_curl=24, r_curl=24)
    lift = P(**{**S, "pelvis": (0, .01, -.03)}, spine=(-10, -4, 0), neck=(4, 4, 0), head=(-4, 2, 0), l_arm=((.62, .45, .62), (.05, .45, .95)), r_arm=((.62, .35, .66), (.0, .55, .9)), l_hand=((-.1, .4, 1), (-.8, .5, 0)), r_hand=((-.1, .4, 1), (-.8, .5, 0)), l_curl=16, r_curl=16, clav=(16, 16))
    press = P(**{**S, "pelvis": (0, .06, -.13)}, spine=(24, 6, 0), neck=(-12, -4, 0), head=(-8, -2, 0), l_arm=((.30, .95, -.10), (-.10, .98, -.18), (0, 0, -1)), r_arm=((.30, .95, -.10), (-.10, .98, -.18), (0, 0, -1)), l_hand=((.05, .55, .9), (-1, 0, 0)), r_hand=((.05, .55, .9), (-1, 0, 0)), l_curl=4, r_curl=4)
    out["vortex"] = keyed(sk, [(0, ready), (.18, gather), (.42, lift), (.58, press), (.82, press), (1.10, ready)], 1.10)
    # grasp: reach, clench and hold; throw whips over the shoulder
    reach = P(**{**S, "pelvis": (0, .05, -.07)}, spine=(8, 32, 0), neck=(-2, -12, 0), head=(-3, -12, 0), r_arm=((.12, .98, .10), (.0, .95, .28), (0, 0, -1)), r_hand=((0, .75, .6), (-.95, 0, .2)), r_curl=6, r_thumb=-6, l_arm=((.50, -.10, -.9), (.10, .70, -.55)), l_curl=30)
    def hold(a):
        return P(**{**S, "pelvis": (0, .0, -.075 + .005 * np.sin(a))}, spine=(4 + np.sin(a), 24, 0), neck=(-2, -8, 0), head=(-4, -10, 0), r_arm=((.26, .92, .16 + .03 * np.sin(a)), (-.04, .80, .60 + .03 * np.sin(a - .5))), r_hand=((-.1, .75, .55 + .05 * np.sin(a - 1)), (-.95, 0, .2)), r_curl=44, r_thumb=14, l_arm=((.55, .20, -.8), (.05, .85, -.25 + .03 * np.sin(a))), l_curl=36)
    out["grasp_start"] = keyed(sk, [(0, ready), (.14, reach), (.36, hold(0))], .36)
    h = [hold(TAU * f / 60) for f in range(61)]
    out["grasp_hold"] = Clip(sk, np.array([x[0] for x in h]), np.array([x[1] for x in h]), True)
    back = P(**{**S, "pelvis": (0, -.06, -.06)}, spine=(-8, -34, 0), neck=(2, 20, 0), head=(0, 16, 0), r_arm=((.80, -.40, .45), (.25, -.35, .95)), r_curl=46, l_arm=((.40, .85, .05), (.05, .95, .15)), l_curl=16, clav=(2, 10))
    throw = P(**{**S, "pelvis": (0, .09, -.10)}, spine=(24, 40, 0), neck=(-10, -16, 0), head=(-8, -14, 0), r_arm=((.05, .98, .12), (-.12, .98, -.05), (0, 0, -1)), r_hand=((-.1, 1, -.1), (-.95, 0, .3)), r_curl=2, l_arm=((.50, -.55, -.65), (.20, .25, -.95)), l_curl=40)
    follow = P(**{**S, "pelvis": (0, .07, -.10)}, spine=(26, 46, 0), neck=(-10, -20, 0), head=(-8, -16, 0), r_arm=((-.10, .75, -.60), (-.45, .60, -.70)), r_curl=16, l_arm=((.50, -.50, -.7), (.20, .3, -.9)), l_curl=36)
    out["grasp_throw"] = keyed(sk, [(0, hold(0)), (.16, back), (.27, throw), (.40, follow), (.74, ready)], .74)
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


def operative(P, sk, u1):
    """Rifle carriage: right hand on the grip at the shoulder, left under the fore-end."""
    out = {}
    aim = dict(spine=(8, -24, 0), neck=(2, 14, 4), head=(3, 10, 6), r_arm=((.62, .42, -.62), (-.52, .72, .40)), r_hand=((-.24, 1, .06), (0, .05, 1)), r_curl=52, r_thumb=20,
               l_arm=((.22, .90, -.30), (-.52, .80, .28)), l_hand=((-.40, .95, .22), (.55, .10, .85)), l_curl=40, l_thumb=16, clav=(6, 8))
    st = dict(l_foot=(.13, .20, 0, 4, 0, .05), r_foot=(.16, -.20, 0, 34, 0, .15), hips=(4, -26, 0))
    def f_aim(a, rec=0.0):
        d = dict(aim); d["spine"] = (8 - 9 * rec + .8 * np.sin(a), -24 - 5 * rec, 0)
        return P(pelvis=(0, -.025 * rec, -.07 + .004 * np.sin(a)), **st, **d)
    k = [f_aim(TAU * f / 60) for f in range(61)]
    out["rifle_aim"] = Clip(sk, np.array([x[0] for x in k]), np.array([x[1] for x in k]), True)
    out["rifle_fire"] = keyed(sk, [(0, f_aim(0)), (.04, f_aim(0, 1)), (.10, f_aim(0, .35)), (.20, f_aim(0))], .20)
    low = dict(aim); low.update(spine=(4, -8, 0), neck=(-1, 4, 0), head=(0, 4, 0), r_arm=((.42, .10, -.92), (-.30, .82, -.30)), r_hand=((-.45, .85, -.55), (.1, .5, .8)), l_arm=((.30, .55, -.80), (-.50, .75, -.12)), l_hand=((-.60, .75, -.25), (.35, .5, .75)))
    def f_low(a):
        d = dict(low); d["spine"] = (4 + 1.4 * np.sin(a), -8 + 2 * np.sin(a * .5) * 0, 0); d["head"] = (0, 4 + 14 * np.sin(a), 0)
        return P(pelvis=(.01 * np.sin(a), 0, -.03 + .003 * np.sin(2 * a)), l_foot=(.13, .10, 0, 8), r_foot=(.14, -.10, 0, 18), hips=(1, -8, 0), **d)
    k = [f_low(TAU * f / 120) for f in range(121)]
    out["rifle_idle"] = Clip(sk, np.array([x[0] for x in k]), np.array([x[1] for x in k]), True)
    mag = dict(aim); mag.update(spine=(12, -18, 0), head=(16, -10, 0), l_arm=((.35, .55, -.75), (-.45, .75, -.35)), l_curl=60)
    sh = P(pelvis=(0, 0, -.08), **st, **mag); mag2 = dict(mag); mag2.update(l_arm=((.55, .05, -.9), (-.05, .5, -.8))); dn = P(pelvis=(0, 0, -.09), **st, **mag2)
    out["rifle_reload"] = keyed(sk, [(0, f_aim(0)), (.25, sh), (.55, dn), (.95, sh), (1.15, sh), (1.5, f_aim(0))], 1.5)
    al = dict(low); al.update(head=(-6, 26, 0), spine=(-2, 4, 0))
    out["rifle_alert"] = keyed(sk, [(0, f_low(0)), (.18, P(pelvis=(0, -.02, -.02), l_foot=(.13, .10, 0, 8), r_foot=(.14, -.10, 0, 18), hips=(-2, 4, 0), **al)), (.55, f_aim(0))], .55)
    return out


# When things happen inside clips, in seconds.
EVENTS = {
    "blade_1": [(.10, "blade_active_start"), (.30, "blade_active_end")], "blade_2": [(.10, "blade_active_start"), (.32, "blade_active_end")],
    "blade_3": [(.30, "blade_active_start"), (.62, "blade_active_end")],
}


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


if __name__ == "__main__":
    work, out = sys.argv[1:3]; sk = Skeleton(work); A = build(sk); meta = {}
    B = Body(work, "hero_male")
    def write(path, mesh=None, body=None, hip=1.0, only=None):
        g = Glb(); b = body or B
        g.skeleton(b.names, b.parents, np.array([AXES @ r for r in b.rot]), to_godot(b.pos))
        if mesh:
            for s in mesh:
                if s.get("color") is None: s["color"] = np.ones((len(s["v"]), 4))
            g.mesh("Body", mesh)
        for k, c in A.items():
            if only and k not in only: continue
            L = c.locals(); Lg = np.einsum("nbij->nbij", L)
            q = R.from_matrix(L.reshape(-1, 3, 3)).as_quat().reshape(L.shape[0], L.shape[1], 4)
            for f in range(1, len(q)):
                q[f] *= np.where((q[f] * q[f - 1]).sum(-1, keepdims=True) < 0, -1, 1)
            # the root bone rests on world axes, so only its rotation carries the axis change
            W0 = AXES @ c.W[:, sk.i("Root")]; q[:, sk.i("Root")] = R.from_matrix(W0).as_quat()
            rootpos = to_godot(b.pos[sk.i("Root")]); RR = AXES @ b.rot[sk.i("Root")]
            pel = (to_godot(c.p) / sk.hip * hip - rootpos * (1 if mesh else 0)) @ RR
            g.animation(k, np.arange(len(c)) / FPS, q, sk.i("pelvis"), pel)
        g.save(path)
    write(out)
    for k, c in A.items():
        ev = list(EVENTS.get(k, []))
        if k in ("walk", "jog", "sprint"):
            ev = footsteps(c); meta.setdefault("speeds", {})[k] = ground_speed(c) / sk.hip
        meta.setdefault("clips", {})[k] = dict(loop=bool(c.loop), length=round((len(c) - 1) / FPS, 4), events=ev)
    json.dump(meta, open(os.path.splitext(out)[0] + ".json", "w"), indent=1)
    print({k: (v["length"], len(v["events"])) for k, v in meta["clips"].items()}); print(meta["speeds"])
    if "--debug" in sys.argv:
        n, p = sys.argv[sys.argv.index("--debug") + 1:][:2]; b = Body(work, n); d = pickle.load(open(f"{work}/{n}_build.pkl", "rb"))
        write(p, d["surfaces"], b, b.pos[b.i("pelvis")][2])
