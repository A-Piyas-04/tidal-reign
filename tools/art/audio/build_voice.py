"""Cuts the batch recordings into one file per line, picks the better take and gives each speaker a sound.

    python build_voice.py [line id ...]
Needs temp/audio/words.json from transcribe.py. The spoken words are checked against lines.json.
"""
import difflib
import glob
import json
import os
import re
import sys

import numpy as np

import dsp
from dsp import RATE

BATCHES = {
    "voice_mentor_a": "radio_1 radio_3 surf_hint beacon_1 beacon_3 shot_hint razorfins lagoon blade_hint",
    "voice_mentor_b": "rifles facility_in vortex_hint lab_4 grasp_hint valve_1 valve_3 ship_1 mast",
    "voice_mentor_c": "sinking abyss_2 boss_1 boss_2 boss_3 ending_1 ending_3 ending_5 low_health",
    "voice_director": "director_1 lab_1 lab_2 valve_2 flood ship_3 ship_break",
    "voice_operative": "guard_alert_1 guard_alert_2 guard_alert_3 guard_search_1 guard_search_2 guard_search_3",
    "voice_protagonist_female": "wake radio_2 beacon_2 dive shrine razorfins_done outpost_clear lab_3 facility_out ship_2 abyss_1 boss_low freed ending_2 ending_4",
}
BATCHES["voice_protagonist_male"] = BATCHES["voice_protagonist_female"]
NUMBERS = {"9": "nine", "14": "fourteen", "11": "eleven", "6": "six", "3": "three", "1": "one", "2": "two", "metres": "meters"}
LINES = json.load(open(os.path.join(dsp.ROOT, "game", "resources", "dialogue", "lines.json"), encoding="utf8"))
ROOM = dsp.impulse_hall(0.5, seed=21, bright=8000.0, predelay=0.004)
TANNOY = dsp.impulse_hall(1.6, seed=22, bright=3500.0, predelay=0.03)


def words_of(text):
    words = re.sub(r"[^a-z0-9' ]", "", text.lower().replace("-", " ")).split()
    return [NUMBERS.get(w, w).replace("'", "") for w in words]


def locate(ids, heard):
    """For each line: first and last heard word, share of its words found, and how sure the recogniser was."""
    expected = [(w, i) for i, name in enumerate(ids) for w in words_of(LINES[name]["text"])]
    spoken = [(words_of(w[0]) or [""])[0] for w in heard]
    found = {i: [] for i in range(len(ids))}
    for a, b, size in difflib.SequenceMatcher(None, [e[0] for e in expected], spoken, autojunk=False).get_matching_blocks():
        for k in range(size):
            found[expected[a + k][1]].append(b + k)
    result = []
    for i, name in enumerate(ids):
        if not found[i]:
            result.append(None)
            continue
        total = len(words_of(LINES[name]["text"]))
        result.append((min(found[i]), max(found[i]), len(found[i]) / total, float(np.mean([heard[w][3] for w in found[i]]))))
    return result


def slice_line(audio, heard, places, index):
    """Cuts in the middle of the pauses around the line, then trims to the voice."""
    first, last = places[index][0], places[index][1]
    before = heard[first - 1][2] if first else 0.0
    after = heard[last + 1][1] if last + 1 < len(heard) else len(audio) / RATE
    start = max((before + heard[first][1]) / 2, heard[first][1] - 0.45)
    end = min((after + heard[last][2]) / 2, heard[last][2] + 0.7)
    piece = audio[int(start * RATE):int(end * RATE)]
    level = dsp.envelope(piece, 0.02)
    loud = np.nonzero(level > level.max() * dsp.gain(-38))[0]
    piece = piece[max(0, loud[0] - int(0.05 * RATE)):loud[-1] + int(0.12 * RATE)]
    return dsp.fade(piece, 0.02, 0.08)


def steady(audio, threshold=-24.0, ratio=2.5):
    """Evens out loud and quiet words."""
    audio = audio * dsp.gain(-20.0 - dsp.loudness(audio))
    level = 20 * np.log10(np.maximum(dsp.envelope(audio, 0.09), 1e-6))
    over = np.maximum(0.0, level - threshold)
    return audio * dsp.gain_curve(-over * (1 - 1 / ratio))[:, None]


def radio(voice, seed):
    generator = np.random.default_rng(seed)
    voice = steady(dsp.highpass(voice, 90))
    small = dsp.lowpass(dsp.highpass(voice, 330, 3), 3300, 3)
    small = dsp.shelf(dsp.saturate(small * 2.2, 2.0), 1500, 2.5)
    mix = small * dsp.gain(-20.0 - dsp.loudness(small)) + dsp.lowpass(voice, 6500) * 0.16
    lead, close = int(0.09 * RATE), int(0.13 * RATE)
    out = np.zeros((lead + len(mix) + close, 1), dtype=np.float32)
    out[lead:lead + len(mix)] = mix
    static = dsp.lowpass(dsp.highpass(generator.standard_normal((len(out), 1)), 500), 4200)
    crackle = np.zeros((len(out), 1))
    crackle[generator.integers(0, len(out), int(len(out) / RATE * 5))] = generator.uniform(-1, 1)
    bed = static * dsp.gain(-47) + dsp.lowpass(dsp.highpass(crackle, 700), 3500) * dsp.gain(-17)
    # The key going down and coming up again.
    bed[:lead] += static[:lead] * dsp.gain(-32) * np.linspace(1, 0.2, lead)[:, None]
    bed[-close:] += static[-close:] * dsp.gain(-31) * np.linspace(1, 0, close)[:, None] ** 0.5
    return dsp.fade(out + bed, 0.004, 0.02)


def loudspeaker(voice, _seed):
    voice = steady(dsp.highpass(voice, 100))
    horn = dsp.lowpass(dsp.highpass(voice, 260, 2), 4200, 2)
    horn = horn + dsp.lowpass(dsp.highpass(horn, 900), 1700) * 0.6
    horn = dsp.saturate(horn * 1.6, 1.5)
    horn = horn * dsp.gain(-20.0 - dsp.loudness(horn)) + voice * 0.2
    echo = dsp.layer((horn, 0, 0), (dsp.lowpass(horn, 2400), -15, 0.11), (dsp.lowpass(horn, 1700), -21, 0.23))
    return dsp.fade(dsp.reverb(echo, TANNOY, 0.13).mean(axis=1, keepdims=True), 0.0, 0.4)


def tape(voice, seed):
    generator = np.random.default_rng(seed)
    voice = steady(dsp.highpass(voice, 100))
    time = np.arange(len(voice)) / RATE
    # Slightly uneven motor.
    drift = 0.0011 * np.sin(2 * np.pi * 0.7 * time) + 0.00012 * np.sin(2 * np.pi * 7.3 * time)
    voice = np.interp(time + drift, time, voice[:, 0])[:, None]
    worn = dsp.saturate(dsp.lowpass(dsp.highpass(voice, 170), 5200) * 1.6, 1.6)
    worn = worn * dsp.gain(-20.0 - dsp.loudness(worn))
    hiss = dsp.highpass(generator.standard_normal((len(worn), 1)), 1500) * dsp.gain(-54)
    return dsp.fade(dsp.reverb(worn + hiss, ROOM, 0.12).mean(axis=1, keepdims=True), 0.01, 0.15)


def headset(voice, _seed):
    voice = steady(dsp.highpass(voice, 160))
    close = dsp.saturate(dsp.lowpass(voice, 6500) * 1.4, 1.5)
    return dsp.fade(dsp.reverb(close, ROOM, 0.18).mean(axis=1, keepdims=True), 0.002, 0.12)


def natural(voice, _seed):
    voice = steady(dsp.highpass(voice, 75), ratio=2.0)
    voice = dsp.shelf(dsp.shelf(voice, 160, 1.0, False), 5000, 1.0)
    return dsp.fade(dsp.reverb(voice, ROOM, 0.07).mean(axis=1, keepdims=True), 0.002, 0.1)


SOUND = {"mentor": radio, "director": loudspeaker, "operative": headset, "protagonist": natural}


def main():
    words = json.load(open(os.path.join(dsp.ROOT, "temp", "audio", "words.json"), encoding="utf8"))
    folder, weak = os.path.join(dsp.OUT, "voice"), []
    for batch, ids in BATCHES.items():
        ids = ids.split()
        takes = []
        for path in sorted(glob.glob(os.path.join(dsp.RAW, batch + "_[0-9].mp3"))):
            heard = words[os.path.basename(path)[:-4]]
            takes.append((dsp.decode(path, 1), heard, locate(ids, heard), os.path.basename(path)[-5]))
        for index, name in enumerate(ids):
            if sys.argv[1:] and name not in sys.argv[1:]:
                continue
            usable = [t for t in takes if t[2][index]]
            if not usable:
                weak.append(f"{batch} {name}: not found")
                continue
            audio, heard, places, number = max(usable, key=lambda t: round(t[2][index][2], 2) + 0.3 * t[2][index][3])
            share = places[index][2]
            if share < 0.9:
                weak.append(f"{batch} {name}: {share:.0%} of the words, heard '{' '.join(w[0] for w in heard[places[index][0]:places[index][1] + 1])}'")
            effect = tape if name.startswith("lab_") and LINES[name]["speaker"] == "director" else SOUND[LINES[name]["speaker"]]
            line = effect(slice_line(audio, heard, places, index), index + 50)
            line = dsp.limit(line * dsp.gain(-18.0 - dsp.loudness(line)), -1.6)
            suffix = "__" + batch[6:] if "protagonist" in batch else ""
            dsp.encode(os.path.join(folder, name + suffix + ".ogg"), line, 5)
            print(f"{name + suffix:36} take {number} {len(line) / RATE:5.2f}s match {share:.2f} {dsp.loudness(line):.1f} LUFS", flush=True)
    print("CHECK:", weak or "all lines complete")


if __name__ == "__main__":
    main()
