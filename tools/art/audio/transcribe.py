"""Writes the words heard in audio files, with their times, to a JSON file.

    python transcribe.py <out.json> <model> <audio files or globs...>
Run with temp/audio/venv (needs faster-whisper).
"""
import glob
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
os.environ.setdefault("HF_HOME", os.path.join(ROOT, "temp", "audio", "huggingface"))
os.environ.setdefault("HF_HUB_DISABLE_SYMLINKS_WARNING", "1")

from faster_whisper import WhisperModel

import dsp


def main():
    out, name, patterns = sys.argv[1], sys.argv[2], sys.argv[3:]
    model = WhisperModel(name, device="cpu", compute_type="int8", cpu_threads=3)
    heard = json.load(open(out, encoding="utf8")) if os.path.exists(out) else {}
    for path in sorted(p for pattern in patterns for p in glob.glob(pattern)):
        key = os.path.splitext(os.path.basename(path))[0]
        if key in heard:
            continue
        segments, _ = model.transcribe(dsp.decode(path, 1, 16000)[:, 0], language="en", word_timestamps=True, beam_size=4, condition_on_previous_text=False)
        heard[key] = [[w.word.strip(), round(w.start, 3), round(w.end, 3), round(w.probability, 3)] for s in segments for w in s.words]
        with open(out, "w", encoding="utf8") as file:
            json.dump(heard, file)
        print(key, " ".join(w[0] for w in heard[key]), flush=True)


if __name__ == "__main__":
    main()
