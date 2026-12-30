"""Blender step 1: shape a MakeHuman body per character and dump it as arrays.

    blender -b --python build_body.py -- <out_dir> [character ...] [--preview]
"""
import os, sys, json
import bpy, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from specs import HEROES
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService
from bl_ext.user_default.mpfb.services.locationservice import LocationService

args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]
NAMES = [a for a in args[1:] if not a.startswith("--")] or list(HEROES)
DATA = LocationService.get_user_data()
TARGETS = os.path.join(LocationService.get_mpfb_data("targets"))


def mesh_arrays(obj, bones=None):
    """World-space mesh with shape keys applied and modifiers off."""
    for m in obj.modifiers:
        m.show_viewport = False
    bpy.context.view_layer.update()
    ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    n = len(me.vertices)
    co = np.empty(n * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    mw = np.array(obj.matrix_world); co = co @ mw[:3, :3].T + mw[:3, 3]
    ls = np.empty(len(me.polygons), int); me.polygons.foreach_get("loop_start", ls)
    lt = np.empty(len(me.polygons), int); me.polygons.foreach_get("loop_total", lt)
    lv = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", lv)
    uv = np.zeros(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    quads = np.stack([lv[ls + np.minimum(k, lt - 1)] for k in range(4)], 1)
    quv = np.stack([uv[ls + np.minimum(k, lt - 1)] for k in range(4)], 1)
    out = dict(v=co, f=quads, uv=quv)
    if bones:
        w = np.zeros((n, len(bones)))
        idx = {g.index: bones.index(g.name) for g in obj.vertex_groups if g.name in bones}
        for v in obj.data.vertices:
            for g in v.groups:
                if g.group in idx:
                    w[v.index, idx[g.group]] = g.weight
        s = w.sum(1, keepdims=True); out["w"] = w / np.where(s > 0, s, 1)
    return out


def build(name):
    spec = HEROES[name]
    bpy.ops.wm.read_homefile(use_empty=True)
    human = HumanService.create_human(macro_detail_dict=spec["macro"], detailed_helpers=True)
    for key, weight in spec["targets"].items():
        if "@" in key:
            fn, folder = key.split("@"); key = folder + "/" + fn
        for side in (("l", "r") if "%" in key else ("",)):
            path = os.path.join(TARGETS, key.replace("%", side) + ".target.gz")
            TargetService.load_target(human, path, weight=weight)
    rig = HumanService.add_builtin_rig(human, "game_engine")
    parts = {}
    for sub, folder, asset in (("Eyes", "eyes", "low-poly"), ("Eyebrows", "eyebrows", spec["eyebrows"]),
                               ("Eyelashes", "eyelashes", spec["eyelashes"]),
                               ("Clothes", "clothes", spec["shoes"])):
        f = os.path.join(DATA, folder, asset, asset + ".mhclo")
        parts[sub.lower().replace("clothes", "shoes")] = HumanService.add_mhclo_asset(f, human, asset_type=sub, subdiv_levels=0)
    bones = [b.name for b in rig.data.bones]
    dump = {}
    mw = np.array(rig.matrix_world)
    for tag, ob in {"body": human, **parts}.items():
        for k, a in mesh_arrays(ob, bones).items():
            dump[tag + "_" + k] = a
    dump["bones"] = np.array(bones)
    dump["parents"] = np.array([bones.index(b.parent.name) if b.parent else -1 for b in rig.data.bones])
    dump["heads"] = np.array([mw @ np.append(np.array(b.head_local), 1) for b in rig.data.bones])[:, :3]
    dump["tails"] = np.array([mw @ np.append(np.array(b.tail_local), 1) for b in rig.data.bones])[:, :3]
    v = dump["body_v"][:13380]
    lo, hi = v[:, 2].min(), v[:, 2].max()
    s = spec["height"] / (hi - lo)
    print("BODY", name, "raw height %.3f scale %.3f" % (hi - lo, s))
    for k in list(dump):
        if k.endswith("_v") or k in ("heads", "tails"):
            dump[k] = (dump[k] - [0, 0, lo]) * s
    np.savez_compressed(os.path.join(OUT, name + "_body.npz"), **dump)
    return human, rig, parts


for name in NAMES:
    build(name)
