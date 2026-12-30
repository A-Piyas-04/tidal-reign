"""Finds the real pitch, attack and length of every downloaded instrument sample and writes samples.json.

File names give the note name, but their octave numbers follow different conventions, so the octave and the fine
tuning are measured from the sound.
"""
import glob
import json
import os
import re
import sys

import numpy as np
from scipy import signal

import dsp

LIBRARY = os.path.join(dsp.ROOT, "tools", "downloads", "vsco2ce")
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
# instrument: (folder, file pattern, lowest and highest plausible midi note)
SETS = {
    "horn": ("Brass/F Horn/sus", "*", 30, 80), "horn_short": ("Brass/F Horn/stac", "*", 30, 80),
    "trombone": ("Brass/Tenor Trombone/sus", "*", 30, 75), "trombone_short": ("Brass/Tenor Trombone/stac", "*", 30, 75),
    "trumpet": ("Brass/Trumpet/sus", "*", 50, 90),
    "tuba": ("Brass/Tuba/sus", "*", 20, 65), "tuba_short": ("Brass/Tuba/stac", "*", 20, 65),
    "glock": ("Percussion/Glock", "*", 72, 110), "marimba": ("Percussion/Marimba", "*", 36, 100),
    "timpani": ("Percussion/Timpani", "*", 34, 62), "timpani_roll": ("Percussion/Timpani/Rolls", "*", 34, 62),
    "cello_pizz": ("Strings/Cello Section/pizzT", "*", 34, 80), "cello_short": ("Strings/Cello Section/spic", "*", 34, 80),
    "cello": ("Strings/Cello Section/susvib", "*", 34, 80), "cello_trem": ("Strings/Cello Section/trem", "*", 34, 80),
    "harp": ("Strings/Harp", "*", 22, 108), "bass": ("Strings/Solo Contrabass/SusVib", "*", 24, 60),
    "violin_solo": ("Strings/Solo Violin/Arco Vib", "*", 54, 90), "viola": ("Strings/Viola Section/susvib", "*", 46, 90),
    "violin_short": ("Strings/Violin Section/Spic", "*", 54, 100), "violin_trem": ("Strings/Violin Section/Trem", "*", 54, 100),
    "violin": ("Strings/Violin Section/susVib", "*", 54, 100), "flute": ("Woodwinds/Flute/susvib", "*", 58, 100),
    "piano": ("Keys/Upright Piano", "Player_*", 20, 109),
}
DRUMS = {
    "bass_drum": ("VSCO 1 Percussion/drums/bass", "*"), "giant_mallet": ("VSCO 1 Percussion/drums/other/ethnic/giant/mallet", "*"),
    "giant_stick": ("VSCO 1 Percussion/drums/other/ethnic/giant/sticks", "*"), "tenor": ("VSCO 1 Percussion/drums/tenor/tenor_lower", "*"),
    "cymbal": ("VSCO 1 Percussion/varMetal/Cymbals/susp", "*"), "gong": ("VSCO 1 Percussion/varMetal/Gong", "*"),
    "bells": ("Miscellania Raw/Misc 2/NepaleseBells", "*"),
}


def pitch_strength(mono, midi_values):
    """How well the spectrum fits a harmonic series on each candidate note."""
    size = 1 << 16
    start = int(np.argmax(np.abs(mono)))
    piece = mono[start:start + size]
    spectrum = np.abs(np.fft.rfft(piece * np.hanning(len(piece)), size * 2))
    spectrum = np.sqrt(spectrum / spectrum.max())
    step = dsp.RATE / (size * 2)
    scores = []
    for midi in midi_values:
        f0 = 440.0 * 2 ** ((midi - 69) / 12)
        score = 0.0
        for harmonic in range(1, 9):
            hit = f0 * harmonic / step
            if hit < len(spectrum) - 4:
                score += spectrum[int(hit) - 1:int(hit) + 3].max() / harmonic ** 0.6
                # Energy half way between the partials means the true note is an octave lower.
                between = f0 * (harmonic - 0.5) / step
                score -= 0.75 * spectrum[int(between) - 1:int(between) + 3].max() / harmonic ** 0.6
        scores.append(score)
    return np.array(scores)


def measure(path, low, high):
    audio = dsp.decode(path)
    mono = audio.mean(axis=1)
    level = dsp.envelope(mono, 0.01)
    start = int(np.nonzero(level > level.max() * dsp.gain(-26))[0][0])
    name = os.path.basename(path)
    note = re.search(r"_([A-G])(#?)-?\d_", name) or re.search(r"_([A-G])(#?)-?\d\.wav", name)
    index = re.search(r"dyn\d_rr\d_(\d+)", name)
    if note:
        pitch_class = (NAMES[note.group(1)] + (1 if note.group(2) else 0)) % 12
        candidates = [m for m in range(low, high + 1) if m % 12 == pitch_class]
    elif index:
        candidates = [21 + int(index.group(1)) * 2] if high > 100 else list(range(low, high + 1))
    else:
        candidates = list(range(low, high + 1))
    best = candidates[int(np.argmax(pitch_strength(mono, candidates)))]
    fine = np.arange(best - 0.6, best + 0.61, 0.02)
    tuned = float(fine[int(np.argmax(pitch_strength(mono, fine)))])
    layer = re.search(r"_v(\d)", name) or re.search(r"dyn(\d)", name)
    return {"file": os.path.relpath(path, LIBRARY).replace("\\", "/"), "midi": best, "tuned": round(tuned, 2),
            "layer": int(layer.group(1)) if layer else 1, "start": start, "length": round(len(mono) / dsp.RATE, 2),
            "loudness": round(dsp.peak_loudness(audio), 1)}


def main():
    table = {}
    for name, (folder, pattern, low, high) in SETS.items():
        files = sorted(glob.glob(os.path.join(LIBRARY, folder, pattern + ".wav")))
        table[name] = [measure(path, low, high) for path in files]
        print(name, " ".join(f"{s['midi']}{s['tuned'] - s['midi']:+.1f}/{s['length']:.0f}s" for s in table[name] if s["layer"] < 3)[:420], flush=True)
    for name, (folder, pattern) in DRUMS.items():
        table[name] = []
        for path in sorted(glob.glob(os.path.join(LIBRARY, folder, pattern + ".wav"))):
            audio = dsp.decode(path)
            level = dsp.envelope(audio, 0.005)
            table[name].append({"file": os.path.relpath(path, LIBRARY).replace("\\", "/"), "loudness": round(dsp.peak_loudness(audio), 1),
                                "start": int(np.nonzero(level > level.max() * dsp.gain(-26))[0][0]), "length": round(len(audio) / dsp.RATE, 2)})
        print(name, [(os.path.basename(s["file"])[-14:], s["loudness"], s["length"]) for s in table[name]], flush=True)
    with open(os.path.join(dsp.HERE, "samples.json"), "w") as file:
        json.dump(table, file, indent=0)


if __name__ == "__main__":
    main()
