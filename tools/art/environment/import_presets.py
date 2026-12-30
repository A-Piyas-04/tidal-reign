"""Writes Godot import settings for environment textures before Godot sees them.

    python import_presets.py

Everything is VRAM compressed with mipmaps. Files ending in _nor are normal maps.
Existing settings that already match are left alone.
"""
import os
import re

GAME = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", "game"))
FOLDERS = ["assets/textures", "assets/environments", "assets/props"]
SHEETS = {"wave_slopes.png": (8, 8, True), "caustics.png": (8, 4, False)}


def wanted(name):
    if name in SHEETS:
        across, down, fine = SHEETS[name]
        return "2d_array_texture", "CompressedTexture2DArray", {
            "compress/mode": "2", "compress/high_quality": str(fine).lower(), "compress/lossy_quality": "0.7",
            "compress/channel_pack": "1", "mipmaps/generate": "true", "mipmaps/limit": "-1",
            "slices/horizontal": str(across), "slices/vertical": str(down)}
    normal = re.search(r"_nor\.(jpg|png)$", name) is not None
    params = {"compress/mode": "2", "compress/high_quality": "false", "compress/hdr_compression": "1",
              "compress/normal_map": "1" if normal else "2", "mipmaps/generate": "true", "mipmaps/limit": "-1",
              "process/size_limit": "0", "detect_3d/compress_to": "0"}
    if name.endswith(".hdr") or name == "foam.png":
        params["compress/high_quality"] = "true"
    return "texture", "CompressedTexture2D", params


def main():
    changed = 0
    for folder in FOLDERS:
        for root, _, names in os.walk(os.path.join(GAME, folder)):
            for name in names:
                if not name.lower().endswith((".png", ".jpg", ".hdr")):
                    continue
                path = os.path.join(root, name)
                importer, kind, params = wanted(name)
                settings = path + ".import"
                text = open(settings, encoding="utf-8").read() if os.path.exists(settings) else ""
                if f'importer="{importer}"' in text and all(f"{k}={v}\n" in text for k, v in params.items()):
                    continue
                source = "res://" + os.path.relpath(path, GAME).replace("\\", "/")
                uid = re.search(r'uid="[^"]+"\n', text)
                with open(settings, "w", encoding="utf-8", newline="\n") as handle:
                    handle.write(f'[remap]\n\nimporter="{importer}"\ntype="{kind}"\n{uid.group(0) if uid else ""}\n[deps]\n\nsource_file="{source}"\n\n[params]\n\n')
                    handle.writelines(f"{k}={v}\n" for k, v in params.items())
                changed += 1
    print("settings written:", changed)


if __name__ == "__main__":
    main()
