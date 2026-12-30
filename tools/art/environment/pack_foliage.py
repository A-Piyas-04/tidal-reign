"""Joins the leaf colour and leaf cut-out maps of the plants into one picture with alpha.

    python pack_foliage.py [id ...]

The glTF files from Poly Haven only name colour maps without alpha, so without this
every leaf card is a solid rectangle. For each plant this writes
game/assets/textures/props/<id>/<map>_leaf.png and points temp/env_built/coast/<id>.json at
it. Run it after convert_props.py, then import, then build_kits.gd with "materials".

The colour of the leaves is carried outwards into the empty area, or the background would
bleed in as a dark rim once mipmaps average it. Averaging can also push thin leaves below
the cut, so that plants thin out at a distance. The printed "kept" is the share of leaf
area that is still there at each mipmap step; it should stay close to 100 %.
"""
import json
import os
import re
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
SOURCE = os.path.join(ROOT, "tools", "downloads", "polyhaven", "models")
GAME = os.path.join(ROOT, "game")
BUILT = os.path.join(ROOT, "temp", "env_built", "coast")
PLANTS = ["shrub_02", "shrub_03", "shrub_04", "shrub_sorrel_01", "fern_02", "grass_medium_01", "grass_medium_02", "island_tree_01", "island_tree_02"]
# The same value as alpha_cut in foliage_wind.gdshader.
CUT = 0.4


def read_alpha(path):
    values = np.asarray(Image.open(path)).astype(np.float32)
    values /= 65535.0 if values.max() > 255 else 255.0
    # Faint smears left over from the scan are not leaves.
    return np.clip((values - 0.12) / 0.76, 0.0, 1.0)


def spread(colour, alpha):
    """Fills everything that is not leaf with the nearest leaf colour, softened with distance."""
    solid = ndimage.binary_erosion(alpha > 0.9, iterations=1) | (alpha > 0.995)
    nearest = ndimage.distance_transform_edt(~solid, return_distances=False, return_indices=True)
    filled = colour[nearest[0], nearest[1]]
    soft = np.stack([ndimage.gaussian_filter(filled[..., i], 6.0) for i in range(3)], 2)
    away = np.clip(ndimage.distance_transform_edt(~solid) / 12.0, 0.0, 1.0)[..., None]
    return filled * (1.0 - away) + soft * away


def coverage_kept(alpha):
    """Leaf area left at mipmap steps 1 to 5, as percentages of the full picture's."""
    whole = (alpha > CUT).mean()
    level, kept = alpha, []
    for _ in range(5):
        level = level.reshape(level.shape[0] // 2, 2, level.shape[1] // 2, 2).mean((1, 3))
        kept.append(round(float((level > CUT).mean() / whole) * 100))
    return kept


def pack(asset):
    folder = os.path.join(SOURCE, asset, "textures")
    note = os.path.join(BUILT, asset + ".json")
    info = json.load(open(note)) if os.path.exists(note) else None
    for name in sorted(os.listdir(folder)):
        found = re.fullmatch(r"(.+)_alpha_[124]k\.png", name)
        if not found:
            continue
        base = found.group(1)
        alpha = read_alpha(os.path.join(folder, name))
        source = os.path.join(folder, name.replace("_alpha_", "_diff_").replace(".png", ".jpg"))
        colour = np.asarray(Image.open(source).convert("RGB")).astype(np.float32)
        whole = np.dstack([spread(colour, alpha), alpha * 255.0])
        out = "assets/textures/props/%s/%s_leaf.png" % (asset.lower(), base.lower())
        Image.fromarray(np.clip(whole + 0.5, 0, 255).astype(np.uint8), "RGBA").save(os.path.join(GAME, out), optimize=True)
        leaf = colour[alpha > 0.9].mean(0).round().tolist()
        print("%-24s covers %.0f %%  kept %s  colour %s" % (base, (alpha > CUT).mean() * 100, coverage_kept(alpha), leaf))
        if info and base in info["materials"]:
            info["materials"][base]["albedo"] = "res://" + out
    if info:
        with open(note, "w") as handle:
            json.dump(info, handle, indent=1)


if __name__ == "__main__":
    for plant in sys.argv[1:] or PLANTS:
        pack(plant)
