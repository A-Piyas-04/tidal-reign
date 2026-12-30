"""Write the visual scenes. Run once after the models are exported.

    python write_scenes.py <work_dir>
"""
import sys, os, pickle
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../game")); RES = "res://assets/characters"

SCENE = '''[gd_scene format=3]

[ext_resource type="Script" path="{script}" id="1"]
[ext_resource type="PackedScene" path="{model}" id="2"]
[ext_resource type="AnimationLibrary" path="{clips}.glb" id="3"]
[ext_resource type="JSON" path="{clips}.json" id="4"]
{more}[node name="{name}" type="Node3D" node_paths=PackedStringArray("model")]
script = ExtResource("1")
model = NodePath("Model")
clips = ExtResource("3")
clip_data = ExtResource("4")
hip_height = {hip}
{extra}
[node name="Model" parent="." instance=ExtResource("2")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.9, 0)
'''
for i, path, script, clips in (("hero_female", "scenes/player/hero_female_visual.tscn", "res://scripts/player/animated_character_visual.gd", f"{RES}/shared/hero_animations"),
                               ("hero_female_tide", "scenes/player/hero_female_tide_visual.tscn", "res://scripts/player/animated_character_visual.gd", f"{RES}/shared/hero_animations"),
                               ("hero_male", "scenes/player/hero_male_visual.tscn", "res://scripts/player/animated_character_visual.gd", f"{RES}/shared/hero_animations"),
                               ("hero_male_storm", "scenes/player/hero_male_storm_visual.tscn", "res://scripts/player/animated_character_visual.gd", f"{RES}/shared/hero_animations"),
                               ("operative", "scenes/enemies/operative_visual.tscn", f"{RES}/operative/operative_visual.gd", f"{RES}/operative/operative_animations")):
    d = pickle.load(open(f"{sys.argv[1]}/{i}_build.pkl", "rb")); hip = float(d["pos"][d["names"].index("pelvis")][2])
    extra = "muzzle_offset = Vector3(%.4f, %.4f, %.4f)\n" % tuple(d["muzzle"]) if "muzzle" in d else ""
    more = "\n"
    if i.startswith("hero_female"):
        more = '[ext_resource type="Resource" path="res://resources/characters/soft_motion.tres" id="5"]\n[ext_resource type="JSON" path="' + RES + '/hero_female/joint_shapes.json" id="6"]\n\n'
        extra += 'soft_motion = ExtResource("5")\njoint_shapes = ExtResource("6")\n'
    if i == "hero_male_storm":
        more = '[ext_resource type="Resource" path="res://resources/characters/cape_motion.tres" id="5"]\n\n'
        extra += 'soft_motion = ExtResource("5")\n'
    name = "".join(w.capitalize() for w in i.split("_")) + "Visual"
    open(os.path.join(ROOT, path), "w", newline="\n").write(SCENE.format(script=script, model=f"{RES}/{i}/{i}.glb", clips=clips, name=name, more=more, hip=round(hip, 4), extra=extra)); print(path, round(hip, 4))
