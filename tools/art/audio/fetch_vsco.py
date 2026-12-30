"""Downloads the parts of VSCO 2 Community Edition (CC0) that the music uses.

    python tools/art/audio/fetch_vsco.py

Files land in tools/downloads/vsco2ce. Existing files are kept.
"""
import json
import os
import re
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
TARGET = os.path.join(ROOT, "tools", "downloads", "vsco2ce")
TREE = "https://api.github.com/repos/sgossner/VSCO-2-CE/git/trees/master?recursive=1"
RAW = "https://raw.githubusercontent.com/sgossner/VSCO-2-CE/master/"
# In order of importance: the music is composed from these.
WANTED = [
    r"(LICENSE|README\.md|Readme\.txt)",
    r"Strings/Cello Section/susvib/.*_v1_1\.wav",
    r"Strings/Violin Section/susVib/.*_v1\.wav",
    r"Strings/Cello Section/spic/.*_v2_RR.\.wav",
    r"Strings/Violin Section/Spic/.*_v2_rr.\.wav",
    r"Strings/Harp/.*",
    r"Strings/Solo Contrabass/SusVib/.*_v1_rr1\.wav",
    r"Percussion/Glock/.*",
    r"VSCO 1 Percussion/drums/bass/bdrum_(f|ff|fff|mp|p|pp)_\d\.wav",
    r"VSCO 1 Percussion/drums/other/ethnic/giant/(mallet|sticks)/.*",
    r"VSCO 1 Percussion/drums/tenor/tenor_lower/tenor_(mf|ff|fff|pp)_.\.wav",
    r"Percussion/Timpani/Timpani\d_Hit_v[34]_rr1_Sum\.wav",
    r"Brass/F Horn/sus/.*",
    r"Brass/Tenor Trombone/sus/.*_v[23]_1\.wav",
    r"Brass/Tuba/sus/.*_v2_rr1_Mid\.wav",
    r"Woodwinds/Flute/susvib/.*_1\.wav",
    r"Strings/Solo Violin/Arco Vib/.*(3|4|5)_p\.wav",
    r"VSCO 1 Percussion/varMetal/Cymbals/susp/susp_hit_softmall_(roll2_cresc|mp|ff|roll5_long_p)\.wav",
    r"VSCO 1 Percussion/varMetal/Gong/gong_hit_(mf|p|ff)\.wav",
    r"Percussion/Timpani/Rolls/Timpani[24]_Roll_v3_rr1_Sum\.wav",
    r"Strings/Viola Section/susvib/.*_v1_1\.wav",
    r"Strings/Cello Section/trem/.*_v2_1\.wav",
    r"Strings/Violin Section/Trem/.*_v2\.wav",
    r"Percussion/Marimba/.*",
    r"Strings/Cello Section/pizzT/.*_v2_RR1\.wav",
]


def fetch(entry):
    path, size = entry
    local = os.path.join(TARGET, *path.split("/"))
    if os.path.exists(local) and os.path.getsize(local) == size:
        return 0
    os.makedirs(os.path.dirname(local), exist_ok=True)
    for attempt in range(6):
        try:
            with urllib.request.urlopen(RAW + urllib.parse.quote(path), timeout=25) as reply:
                data = reply.read()
            with open(local, "wb") as handle:
                handle.write(data)
            return len(data)
        except OSError as error:
            last = error
    print("failed", path, last)
    return 0


def main():
    with urllib.request.urlopen(TREE, timeout=60) as reply:
        tree = json.load(reply)["tree"]
    files = [(f["path"], f["size"]) for f in tree if f["type"] == "blob"]
    wanted = [f for pattern in WANTED for f in files if re.fullmatch(pattern, f[0])]
    print(len(wanted), "files,", sum(f[1] for f in wanted) // 1_000_000, "MB wanted", flush=True)
    with ThreadPoolExecutor(8) as pool:
        done = sum(pool.map(fetch, wanted))
    print(len(wanted), "files,", done // 1_000_000, "MB downloaded")


if __name__ == "__main__":
    main()
