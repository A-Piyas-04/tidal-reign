"""Raw body preview export, for tuning specs.py. Body below the neck is one plain tone."""
import sys, os, shutil, glob
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glb import Glb; import meshlib as ml
from specs import HEROES
W = sys.argv[1]
U = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../blender/portable/extensions/.user/user_default/mpfb/data")
for name in sys.argv[2:]:
    d = np.load(f"{W}/{name}_body.npz"); g = Glb(); spec = HEROES[name]
    def surf(tag, mat, keep=None):
        f, uv = d[tag + "_f"], d[tag + "_uv"]
        if keep is not None: f, uv = f[keep(f)], uv[keep(f)]
        t, u = ml.quads_to_tris(f, uv); v = d[tag + "_v"]; n = ml.normals(v, t)
        t2, u2, (v2, n2), _ = ml.split_uv(t, u, v, n)
        return dict(v=v2, n=n2, uv=u2, f=t2, material=mat)
    neck = d["heads"][list(d["bones"]).index("neck_01")][2] + 0.02
    z = d["body_v"][:, 2]
    g.mesh("body", [surf("body", "skin", lambda f: (f.max(1) < 13380) & (z[f].mean(1) > neck)),
                    surf("body", "plain", lambda f: (f.max(1) < 13380) & (z[f].mean(1) <= neck))])
    for p in ("eyes", "eyebrows", "eyelashes"): g.mesh(p, [surf(p, p)])
    g.save(f"{W}/{name}_shape.glb")
    shutil.copy(glob.glob(f"{U}/skins/{spec['skin']}/*.png")[0], f"{W}/{name}_skin_raw.png")
    for p in ("eyebrows", "eyelashes"): shutil.copy(f"{U}/{p}/{spec[p]}/{spec[p]}.png", f"{W}/{name}_{p}_raw.png")
shutil.copy(f"{U}/eyes/materials/lightblue_eye.png", f"{W}/eye_raw.png")
