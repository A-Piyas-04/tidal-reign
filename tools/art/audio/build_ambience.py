"""Joins the ambience takes into long stereo beds that loop without a seam."""
import os
import sys

import numpy as np

import build_sfx as sfx
import dsp


def far_song(audio, number, at, semitones, decibels):
    """A distant creature, placed so that it does not cross the loop point."""
    call = dsp.lowpass(dsp.pitch(sfx.raw("boss_freed", number), semitones), 1400)
    call = dsp.reverb(dsp.fade(call, 0.4, 1.0), sfx.HALL, 0.8, 0.4) * dsp.gain(decibels)
    start = int(at * dsp.RATE)
    audio[start:start + len(call)] += call[:len(audio) - start]
    return audio


def beds():
    richer = lambda a: dsp.layer((a, 0, 0), (sfx.grit(a, 3.0, 200, 2500), -8, 0))
    yield "amb_beach", sfx.chain("amb_beach", (1, 2, 3), 5.0, True)
    yield "amb_open_sea", sfx.chain("amb_open_sea", (1, 2, 3), 5.0, True)
    # A steady deep bed under the crackle of the reef.
    reef = dsp.layer((sfx.chain("amb_underwater_reef", (1, 2, 3), 5.0, True), 0, 0), (sfx.looped(sfx.chain("amb_abyss", (1, 2, 1), 5.0, True), richer), -3, 0))
    yield "amb_underwater_reef", far_song(reef, 2, 40, 6, -22)
    yield "amb_cave", sfx.chain("amb_cave", (1, 3, 2), 5.0, True)
    yield "amb_facility", sfx.looped(sfx.chain("amb_facility", (1, 3, 2), 5.0, True), richer)
    yield "amb_facility_flooded", sfx.chain("amb_facility_flooded", (1, 2, 3), 5.0, True)
    yield "amb_storm", sfx.chain("amb_storm", (1, 3, 2), 5.0, True)
    abyss = sfx.looped(sfx.chain("amb_abyss", (1, 2), 5.0, True), richer)
    yield "amb_abyss", far_song(far_song(abyss, 1, 8, 4, -14), 3, 30, 0, -16)


def main():
    for name, audio in beds():
        if sys.argv[1:] and name not in sys.argv[1:]:
            continue
        audio = sfx.looped(audio, lambda a: dsp.highpass(a, 30))
        audio = audio * dsp.gain(-26.0 - dsp.loudness(audio))
        three = np.concatenate([audio[-dsp.RATE:], audio, audio[:dsp.RATE]])
        audio = dsp.limit(three, -3.0)[dsp.RATE:-dsp.RATE]
        dsp.encode(os.path.join(dsp.OUT, "ambience", name + ".ogg"), audio, 5)
        print(f"{name:22} {len(audio) / dsp.RATE:5.1f}s {dsp.loudness(audio):.1f} LUFS peak {dsp.db(dsp.true_peak(audio)):.1f} seam {dsp.loop_step(audio):.2f} "
              f"cent {dsp.centroid(audio):.0f}", flush=True)


if __name__ == "__main__":
    main()
