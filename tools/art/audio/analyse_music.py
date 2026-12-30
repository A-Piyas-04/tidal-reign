"""Figures for each music track, section by section: loudness, tonal balance, width, busyness and main notes."""
import glob
import os
import sys

import numpy as np
from scipy import signal

import dsp

BANDS = (28, 90, 250, 1000, 4000, 14000)
NOTES = ("C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B")


def describe(piece):
    mono = piece.mean(axis=1)
    frequencies, _, power = signal.spectrogram(mono, dsp.RATE, nperseg=8192, noverlap=4096)
    mean = power.mean(axis=1)
    total = mean.sum() + 1e-20
    shares = [10 * np.log10(mean[(frequencies >= a) & (frequencies < b)].sum() / total + 1e-9) for a, b in zip(BANDS, BANDS[1:])]
    chroma = np.zeros(12)
    for f, p in zip(frequencies, np.sqrt(power).mean(axis=1)):
        if 110 < f < 1800:
            chroma[int(round(12 * np.log2(f / 440) + 69)) % 12] += p
    top = [NOTES[i] for i in np.argsort(-chroma)[:6]]
    flux = np.maximum(0, np.diff(np.log(envelope_frames(mono) + 1e-5)))
    hits = np.sum((flux[1:-1] > 0.25) & (flux[1:-1] > flux[:-2]) & (flux[1:-1] >= flux[2:]))
    width = np.corrcoef(piece[:, 0], piece[:, 1])[0, 1]
    return shares, top, hits / (len(mono) / dsp.RATE), width


def envelope_frames(mono, hop=882):
    count = len(mono) // hop
    return np.sqrt((mono[:count * hop].reshape(count, hop) ** 2).mean(axis=1))


for path in sorted(glob.glob(os.path.join(dsp.OUT, "music", "*.ogg"))):
    name = os.path.basename(path)[:-4]
    if sys.argv[1:] and name not in sys.argv[1:]:
        continue
    audio = dsp.decode(path)
    print(f"{name}  {len(audio) / dsp.RATE:.1f}s  {dsp.loudness(audio):.1f} LUFS  peak {dsp.db(dsp.true_peak(audio)):.1f}")
    for i, piece in enumerate(np.array_split(audio, 6)):
        shares, top, busy, width = describe(piece)
        print(f"   {i + 1}: {dsp.loudness(piece):6.1f} LUFS  bands {' '.join(f'{s:5.0f}' for s in shares)}  attacks/s {busy:4.1f}  L/R {width:.2f}  {' '.join(top)}")
