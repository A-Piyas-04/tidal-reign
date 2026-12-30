"""Prints level, length, onset and spectrum figures for every raw take."""
import glob
import os
import sys

import dsp


def main():
    pattern = sys.argv[1] if len(sys.argv) > 1 else "*"
    for path in sorted(glob.glob(os.path.join(dsp.RAW, pattern + ".mp3"))):
        audio = dsp.decode(path)
        mono = audio.mean(axis=1)
        start, end = dsp.active_range(mono)
        low, mid, high = dsp.band_share(mono)
        name = os.path.basename(path)[:-4]
        print(f"{name:26} len {len(mono) / dsp.RATE:5.2f} active {start / dsp.RATE:5.2f}-{end / dsp.RATE:5.2f} "
              f"peak {dsp.db(abs(audio).max()):6.1f} lufs {dsp.loudness(audio):6.1f} onsets {len(dsp.onsets(mono)):2d} "
              f"cent {dsp.centroid(mono):6.0f} low/mid/high {low:.2f}/{mid:.2f}/{high:.2f}")


if __name__ == "__main__":
    main()
