"""Step 4: write the final mesh .glb from a build pickle.

    python export_hero.py <build.pkl> <out.glb>
"""
import sys, os, pickle
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glb import Glb, to_godot, AXES

d = pickle.load(open(sys.argv[1], "rb")); g = Glb()
g.skeleton(d["names"], d["parents"], np.array([AXES @ r for r in d["rot"]]), to_godot(d["pos"]))
for s in d["surfaces"]:
    if s.get("color") is None:
        s["color"] = np.ones((len(s["v"]), 4))
g.mesh("Body", d["surfaces"])
g.save(sys.argv[2])
print(os.path.basename(sys.argv[2]), sum(len(s["f"]) for s in d["surfaces"]), "tris")
