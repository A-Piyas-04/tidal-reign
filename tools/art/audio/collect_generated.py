"""Downloads finished generations listed in saved status replies.

    python tools/art/audio/collect_generated.py <folder of status replies>

Names each take <key>_<n>.mp3 in temp/audio/raw by matching its prompt in
sfx_prompts.json, and records prompt and generation id in generated.json.
"""
import glob
import json
import os
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
RAW = os.path.join(ROOT, "temp", "audio", "raw")
HERO_VOICES = {"EXAVITQu4vr4xnSDxMaL": "voice_protagonist_female", "bIHbv24MWmeRgasZH58o": "voice_protagonist_male"}


def key_for(prompts, generation, media):
    prompt = generation.get("prompt") or ""
    for key, start in prompts.items():
        if start and prompt.startswith(start):
            return key
    text = json.dumps(generation) + json.dumps(media)
    for voice, key in HERO_VOICES.items():
        if voice in text:
            return key
    return None


def main():
    with open(os.path.join(HERE, "sfx_prompts.json"), encoding="utf-8") as handle:
        prompts = json.load(handle)
    record_path = os.path.join(HERE, "generated.json")
    record = json.load(open(record_path, encoding="utf-8")) if os.path.exists(record_path) else {}
    os.makedirs(RAW, exist_ok=True)
    found = {}
    for path in glob.glob(os.path.join(sys.argv[1], "*.txt")):
        with open(path, encoding="utf-8") as handle:
            text = handle.read()
        if not text.startswith('{"generation_links"'):
            continue
        reply = json.loads(text)
        media = {m["generation_id"]: m for m in reply.get("media", [])}
        for item in reply["generations"]:
            if item["status"] == "completed":
                found[item["id"]] = (item, media.get(item["id"], {}))
    jobs = []
    for identity, (item, medium) in sorted(found.items(), key=lambda pair: pair[1][0]["created_at_unix_ms"]):
        key = key_for(prompts, item, medium)
        if key is None:
            print("no key for", identity, (item.get("prompt") or "")[:60], [k for k in item])
            continue
        takes = record.setdefault(key, {"prompt": item["prompt"], "model": item["model_id"], "takes": []})["takes"]
        if identity not in takes:
            takes.append(identity)
        jobs.append((os.path.join(RAW, f"{key}_{takes.index(identity) + 1}.mp3"), item["content_url"]))

    def fetch(job):
        for _attempt in range(6):
            if os.path.exists(job[0]):
                return
            try:
                with urllib.request.urlopen(job[1], timeout=20) as reply:
                    data = reply.read()
            except OSError:
                continue
            with open(job[0], "wb") as handle:
                handle.write(data)
        print("failed", job[0])

    with ThreadPoolExecutor(6) as pool:
        list(pool.map(fetch, jobs))
    with open(record_path, "w", encoding="utf-8") as handle:
        json.dump(record, handle, indent=1)
    print(len(jobs), "takes;", "missing:", [k for k in prompts if k not in record])


if __name__ == "__main__":
    main()
