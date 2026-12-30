"""Copies downloaded texture sets into the game as <id>_diff, <id>_nor and <id>_arm.

    python copy_textures.py id id ...
"""
import os
import shutil
import sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SOURCE = os.path.join(HERE, "..", "..", "downloads", "polyhaven", "textures")
OUT = os.path.join(HERE, "..", "..", "..", "game", "assets", "textures")

for name in sys.argv[1:]:
    folder = os.path.join(OUT, name)
    os.makedirs(folder, exist_ok=True)
    for source, suffix in (("diffuse", "diff"), ("nor_gl", "nor"), ("arm", "arm")):
        path = os.path.join(SOURCE, name, source + ".jpg")
        if os.path.exists(path):
            shutil.copyfile(path, os.path.join(folder, f"{name}_{suffix}.jpg"))
        else:
            print("missing", path)
    print(name, Image.open(os.path.join(folder, name + "_diff.jpg")).size)
