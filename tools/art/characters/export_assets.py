"""Last step: copy the finished files into the game and set how Godot imports them.

    python export_assets.py <work_dir> textures    then: gd.py import, assemble.gd
    python export_assets.py <work_dir> models      then: gd.py import
    ... <stage> hero_female hero_female_tide       only these owners
    python export_assets.py <work_dir> clips       only the animations; then: gd.py import
Import settings are written once; Godot fills in the rest and keeps them.
"""
import sys, os, json, shutil, glob

WORK, STAGE = sys.argv[1], sys.argv[2]
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))
OUT = os.path.join(ROOT, "game/assets/characters"); RES = "res://assets/characters"
IDS = ("hero_female_tide", "hero_female", "hero_male_storm", "hero_male", "operative")  # longer names first
ONLY = sys.argv[3:] or list(IDS) + ["shared", "clips"]  # further words limit the work to these owners


def place(src, dst, importer, params):
    os.makedirs(os.path.dirname(dst), exist_ok=True); shutil.copyfile(src, dst)
    path = dst + ".import"; head = {}
    if os.path.exists(path):  # keep the uid, so references stay valid
        for line in open(path, encoding="utf-8"):
            if line.startswith("uid="):
                head["uid"] = line.strip()
    kind = {"texture": "CompressedTexture2D", "scene": "PackedScene", "animation_library": "AnimationLibrary"}[importer]
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(f'[remap]\n\nimporter="{importer}"\nimporter_version=1\ntype="{kind}"\n' + (head.get("uid", "") + "\n" if head else ""))
        f.write(f'\n[deps]\n\nsource_file="res://{os.path.relpath(dst, os.path.join(ROOT, "game")).replace(os.sep, "/")}"\n\n[params]\n\n')
        for k, v in params.items():
            f.write(f"{k}={v if isinstance(v, str) else json.dumps(v)}\n")


def texture(name, owner):
    normal = name.endswith("normal.png"); best = "head_albedo" in name or "eye_albedo" in name
    place(f"{WORK}/tex/{name}", f"{OUT}/{owner}/textures/{name}", "texture",
          {"compress/mode": 2, "compress/high_quality": best, "compress/normal_map": 1 if normal else 2, "mipmaps/generate": True, "detect_3d/compress_to": 0})


if STAGE == "textures":
    for path in sorted(glob.glob(f"{WORK}/tex/*.png")):
        name = os.path.basename(path); owner = next((i for i in IDS if name.startswith(i)), "shared")
        if owner in ONLY:
            texture(name, owner)
elif STAGE in ("models", "clips"):
    if "hero_female" in ONLY:
        shutil.copyfile(f"{WORK}/joint_shapes_hero_female.json", f"{OUT}/hero_female/joint_shapes.json")
    for i in [i for i in IDS if i in ONLY] if STAGE == "models" else ():
        mats = {os.path.splitext(os.path.basename(p))[0]: {"use_external/enabled": True, "use_external/path": f"{RES}/{i}/materials/{os.path.basename(p)}", "use_external/fallback_path": f"{RES}/{i}/materials/{os.path.basename(p)}"}
                for p in glob.glob(f"{OUT}/{i}/materials/*.tres")}
        place(f"{WORK}/{i}_raw.glb", f"{OUT}/{i}/{i}.glb", "scene",
              {"meshes/ensure_tangents": True, "meshes/generate_lods": True, "meshes/create_shadow_meshes": True, "meshes/light_baking": 0, "animation/import": False, "_subresources": json.dumps({"materials": mats})})
    for name, target in (("heroes", "shared/hero_animations"), ("operative", "operative/operative_animations")) if "clips" in ONLY else ():
        meta = json.load(open(f"{WORK}/anims_{name}.json"))
        loops = {k: {"settings/loop_mode": 1 if c["loop"] else 0} for k, c in meta["clips"].items()}
        place(f"{WORK}/anims_{name}.glb", f"{OUT}/{target}.glb", "animation_library", {"animation/fps": 30, "animation/remove_immutable_tracks": False, "_subresources": json.dumps({"animations": loops})})
        shutil.copyfile(f"{WORK}/anims_{name}.json", f"{OUT}/{target}.json")
print("exported", STAGE)
