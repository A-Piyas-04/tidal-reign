"""A small sequencer: notes go onto stems on a looping timeline, and everything that rings past the end wraps round."""
import re

import numpy as np
from scipy import fft

import dsp
import instruments as play

RATE = dsp.RATE
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
# Seats in the orchestra: stereo balance from -1 to 1.
SEATS = {"violin": -0.45, "violin_short": -0.45, "violin_trem": -0.4, "viola": 0.15, "cello": 0.35, "cello_short": 0.35, "cello_trem": 0.3, "cello_pizz": 0.35,
         "bass": 0.4, "horn": -0.3, "horn_short": -0.3, "trumpet": 0.1, "trombone": 0.35, "trombone_short": 0.35, "tuba": 0.25, "tuba_short": 0.25,
         "flute": -0.12, "harp": -0.5, "piano": 0.0, "marimba": 0.3, "glock": 0.4, "timpani": 0.12, "timpani_roll": 0.12, "violin_solo": -0.15}


def note(name):
    """'C#4' to midi, where C4 is 60. Numbers pass through."""
    if not isinstance(name, str):
        return name
    letter, sign, octave = re.fullmatch(r"([A-G])([#b]?)(-?\d)", name).groups()
    return NAMES[letter] + {"#": 1, "b": -1, "": 0}[sign] + 12 * (int(octave) + 1)


def chord(text):
    return [note(n) for n in text.split()]


def line(text):
    """'D4:2 -:1 A4:.5' to [(midi or None, beats)]."""
    return [(None if n.startswith("-") else note(n.split(":")[0]), float(n.split(":")[1])) for n in text.split()]


class Song:
    def __init__(self, bpm, bars, transpose=0, seed=1, beats_per_bar=4):
        self.bpm, self.bars, self.per_bar, self.transpose = bpm, bars, beats_per_bar, transpose
        self.length = int(round(bars * beats_per_bar * 60.0 / bpm * RATE))
        self.stems = {}
        self.random = np.random.default_rng(seed)

    def seconds(self, beats):
        return beats * 60.0 / self.bpm

    # --- Placing sound ---

    def add(self, stem, audio, beat, decibels=0.0, pan=0.0, loose=0.006):
        """Places audio at a beat (counted from the start of the song); it wraps at the end."""
        buffer = self.stems.setdefault(stem, np.zeros((self.length, 2), dtype=np.float32))
        audio = dsp.as_frames(audio)
        if audio.shape[1] == 1:
            audio = np.repeat(audio, 2, axis=1)
        balance = np.array([min(1.0, 1.0 - pan), min(1.0, 1.0 + pan)]) * dsp.gain(decibels)
        at = int(round((self.seconds(beat) + self.random.normal(0, loose)) * RATE)) % self.length
        done = 0
        while done < len(audio):
            count = min(len(audio) - done, self.length - at)
            buffer[at:at + count] += (audio[done:done + count] * balance).astype(np.float32)
            done, at = done + count, 0

    def tone(self, instrument, midi, beat, beats, velocity=0.6, stem=None, **options):
        velocity = float(np.clip(velocity * self.random.normal(1.0, 0.05), 0.05, 1.0))
        audio = play.play(instrument, note(midi) + self.transpose, self.seconds(beats), velocity, **options)
        self.add(stem or instrument, audio, beat, pan=SEATS.get(instrument, 0.0) * 0.6)

    def ring(self, instrument, midi, beat, velocity=0.6, stem=None, seconds=5.0):
        velocity = float(np.clip(velocity * self.random.normal(1.0, 0.07), 0.05, 1.0))
        self.add(stem or instrument, play.ring(instrument, note(midi) + self.transpose, velocity, seconds), beat, pan=SEATS.get(instrument, 0.0) * 0.6)

    def synth(self, function, midi, beat, beats, stem, decibels=0.0, pan=0.0, **options):
        self.add(stem, function(note(midi) + self.transpose, self.seconds(beats), **options), beat, decibels, pan)

    # --- Musical gestures ---

    def melody(self, instrument, text, beat, velocity=0.65, octave=0, stem=None, legato=1.06, attack=0.03, release=0.3, swell=True):
        """A sung line: notes overlap slightly and long ones lean in."""
        for midi, beats in line(text) if isinstance(text, str) else text:
            if midi is not None:
                push = velocity * (1.08 if beats >= 2 and swell else 0.96)
                self.tone(instrument, midi + 12 * octave, beat, beats * legato, push, stem, attack=attack, release=release)
            beat += beats
        return beat

    def struck(self, instrument, text, beat, velocity=0.6, octave=0, stem=None, seconds=5.0):
        for midi, beats in line(text) if isinstance(text, str) else text:
            if midi is not None:
                self.ring(instrument, midi + 12 * octave, beat, velocity, stem, seconds)
            beat += beats
        return beat

    def strings(self, midis, beat, beats, velocity=0.5, stem="strings", attack=0.35, release=0.7):
        """A held chord spread over the string sections by range."""
        for midi in midis:
            sections = ["bass"] if midi < 40 else ["cello"] if midi < 53 else ["viola", "cello"] if midi < 62 else ["viola", "violin"] if midi < 70 else ["violin"]
            for section in sections:
                self.tone(section, midi, beat, beats, velocity * (0.8 if len(sections) > 1 else 1.0), stem, attack=attack, release=release)

    def ostinato(self, instrument, midis, beat, step, count, velocity=0.6, accents=(1.0,), stem=None, length=0.9):
        """Repeats a list of short notes; None is a rest."""
        for i in range(count):
            midi = midis[i % len(midis)]
            if midi is not None:
                self.tone(instrument, midi, beat + i * step, step * length, velocity * accents[i % len(accents)], stem, release=0.12, sustain=False)

    def beats(self, kind, pattern, beat, step, repeats=1, stem="drums", index=(5, 6), velocity=0.9, tune=0.0, decibels=0.0, pan=0.0, seconds=3.0):
        """Drum pattern as text: X loud, x normal, o soft, anything else is silence."""
        strength = {"X": 1.0, "x": 0.68, "o": 0.36}
        for r in range(repeats):
            for i, mark in enumerate(pattern):
                if mark in strength:
                    force = velocity * strength[mark] * self.random.normal(1.0, 0.06)
                    hit = play.drum(kind, index[(i + r) % len(index)], force ** 1.4, tune + self.random.normal(0, 0.12), seconds)
                    if mark == "o":
                        hit = dsp.lowpass(hit, 1800, 1)
                    self.add(stem, hit, beat + (r * len(pattern) + i) * step, decibels, pan)

    def lift(self, beat, beats, decibels=0.0, stem="lifts", low=200.0, high=5000.0):
        """A wave of noise that breaks exactly on the beat after it."""
        self.add(stem, play.swell(self.seconds(beats), low, high, seed=int(beat)), beat, decibels, loose=0)

    # --- Mixing ---

    def mix(self, plan, impulse, target=-18.0, warmth=1.05, air=5.0):
        """plan: stem -> (loudness, reverb send, highpass, lowpass). Loudness is set by measurement, so balance is known.
        air: lift of the top end in dB, because close section samples are darker than a finished orchestral mix."""
        missing = set(self.stems) ^ set(plan)
        if missing:
            raise SystemExit(f"stems and mix plan differ: {missing}")
        dry, send = np.zeros((self.length, 2), dtype=np.float64), np.zeros((self.length, 2), dtype=np.float64)
        for name, (loud, wet, low, high) in plan.items():
            stem = self.stems[name]
            stem = around(stem, lambda a: dsp.lowpass(dsp.highpass(a, low), high))
            stem = stem * dsp.gain(loud - dsp.loudness(stem))
            dry += stem
            send += stem * wet
        room = np.zeros((self.length, 2))
        for start in range(0, len(impulse), self.length):
            piece = impulse[start:start + self.length]
            room[:len(piece)] += piece
        wet = fft.irfft(fft.rfft(send, axis=0) * fft.rfft(room, axis=0), self.length, axis=0)
        wet = around(wet, lambda a: dsp.highpass(a, 130))
        song = around((dry + wet).astype(np.float32), lambda a: dsp.shelf(dsp.shelf(a, 1300, air * 0.5), 4000, air))
        return master(song, target, warmth)


def around(loop, function, margin=4.0):
    """Runs a filter over a loop with its own end in front and its own start behind, so the seam stays invisible."""
    count = min(int(margin * RATE), len(loop))
    return function(np.concatenate([loop[-count:], loop, loop[:count]]))[count:count + len(loop)]


def master(song, target, warmth=1.05):
    """Gentle bus compression, a touch of saturation, loudness and a true-peak ceiling."""
    song = song * dsp.gain(-18.0 - dsp.loudness(song))

    def glue(audio):
        level = dsp.envelope(audio, 0.12)
        over = np.maximum(0.0, 20 * np.log10(np.maximum(level, 1e-6)) + 17.0)
        audio = audio * dsp.gain_curve(-over * 0.4)[:, None]
        audio = np.tanh(audio * warmth) / warmth
        # Deep bass in the middle, where every speaker can carry it.
        low = dsp.lowpass(audio, 110)
        return audio - low + low.mean(axis=1, keepdims=True)

    song = around(song, glue)
    song = song * dsp.gain(target - dsp.loudness(song))
    return around(song, lambda a: dsp.limit(a, -1.6))
