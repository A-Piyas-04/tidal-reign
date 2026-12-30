"""Downloads CC0 assets from Poly Haven into tools/downloads/polyhaven.

    python fetch_polyhaven.py list models|textures|hdris [filter]
    python fetch_polyhaven.py models 1k id id ...     glTF, textures and .bin, and leaf cut-out (alpha) maps,
                                                      which the glTF leaves out
    python fetch_polyhaven.py textures 2k id id ...   diffuse, normal (GL) and AO/rough/metal
    python fetch_polyhaven.py hdris 8k id id ...
"""
import json, os, sys, urllib.request
sys.stdout.reconfigure(encoding="utf-8")
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "downloads", "polyhaven"))
API = "https://api.polyhaven.com"


def get(url):
    request = urllib.request.Request(url, headers={"User-Agent": "asset-fetch/1.0"})
    with urllib.request.urlopen(request, timeout=120) as response:
        return response.read()


def save(url, path, size):
    if os.path.exists(path) and os.path.getsize(path) == size:
        return
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = get(url)
    with open(path, "wb") as handle:
        handle.write(data)


def jobs_for(kind, res, asset):
    files = json.loads(get(f"{API}/files/{asset}"))
    folder = os.path.join(ROOT, kind, asset)
    if kind == "models":
        entry = files["gltf"][res]["gltf"]
        yield entry["url"], os.path.join(folder, asset + ".gltf"), entry["size"]
        for name, item in entry["include"].items():
            path = os.path.abspath(os.path.join(folder, name))
            if not path.startswith(folder):
                raise ValueError(name)
            yield item["url"], path, item["size"]
        for key, maps in files.items():
            if key.lower().endswith("alpha") and res in maps:
                item = maps[res]["png"]
                yield item["url"], os.path.join(folder, "textures", os.path.basename(item["url"])), item["size"]
    elif kind == "textures":
        for key in ("Diffuse", "nor_gl", "arm", "Displacement"):
            if key in files:
                entry = files[key].get(res, files[key].get("2k", files[key].get("1k")))["jpg"]
                yield entry["url"], os.path.join(folder, key.lower() + ".jpg"), entry["size"]
    else:
        entry = files["hdri"][res]["hdr"]
        yield entry["url"], os.path.join(folder, asset + ".hdr"), entry["size"]


def main():
    if sys.argv[1] == "list":
        found = json.loads(get(f"{API}/assets?type={sys.argv[2]}"))
        wanted = sys.argv[3] if len(sys.argv) > 3 else ""
        for name, info in sorted(found.items()):
            if any(part in name for part in wanted.split(",")):
                print(name, info.get("polycount", ""), info.get("dimensions", ""), ",".join(info.get("authors", {})))
        return
    kind, res, ids = sys.argv[1], sys.argv[2], sys.argv[3:]
    def one(asset):
        try:
            for job in jobs_for(kind, res, asset):
                save(*job)
            return f"ok   {asset}"
        except Exception as error:
            return f"FAIL {asset}: {error!r}"
    with ThreadPoolExecutor(6) as pool:
        for line in pool.map(one, ids):
            print(line, flush=True)


main()
