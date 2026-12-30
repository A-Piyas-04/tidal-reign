"""Step 4: write the final mesh .glb from a build pickle.

    python export_hero.py <build.pkl> <out.glb>
The face is its own mesh, so only it pays for the blink and gaze shapes.
"""
import sys, os, pickle
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glb import Glb, to_godot, AXES
import meshlib as ml

d = pickle.load(open(sys.argv[1], "rb")); g = Glb()
g.skeleton(d["names"], d["parents"], np.array([AXES @ r for r in d["rot"]]), to_godot(d["pos"]))
face = [s for s in d["surfaces"] if s.get("morph") is not None]
for s in d["surfaces"]:
    if s.get("color") is None:
        s["color"] = np.ones((len(s["v"]), 4))
    if s.get("fix") is not None:
        s["morph"] = s["fix"]
    if s.get("morph") is not None:
        key = np.unique(np.round(s["v"] * 1e6).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1)  # smooth over uv seams
        def normal(v):
            t = s["f"]; fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); a = np.zeros((key.max() + 1, 3))
            for k in range(3):
                np.add.at(a, key[t[:, k]], fn)
            return (a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-12))[key]
        rest = normal(s["v"]); s["morph_n"] = np.stack([normal(s["v"] + s["morph"][:, k]) - rest for k in range(s["morph"].shape[1])], 1)
soft = [s for s in d["surfaces"] if s.get("fix") is not None]
if soft:  # suit, trim and skin follow the corrective shapes
    g.mesh("Body", soft, d["fixes"])
g.mesh("Gear" if soft else "Body", [s for s in d["surfaces"] if s.get("morph") is None])
if face:
    g.mesh("Face", face, d["shapes"])
g.save(sys.argv[2])
print(os.path.basename(sys.argv[2]), sum(len(s["f"]) for s in d["surfaces"]), "tris")
