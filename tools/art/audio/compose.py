"""Composes and renders the ten music tracks.

    python compose.py [track ...]
One theme runs through all of them: a rising fifth that falls back like a wave (D A, C B A, G A F, E). It is whole on
the menu, scattered while exploring, slowed under water, hammered in fights, broken by the leviathan and finally
resolved in D major at the end.
"""
import os
import sys

import numpy as np

import dsp
import instruments as play
from score import SEATS, Song, chord, line, note

RATE = dsp.RATE
THEME_1 = "D4:2 A4:2 C5:1 B4:1 A4:2 G4:1.5 A4:.5 F4:2 E4:4"
THEME_2 = "D4:2 A4:2 D5:1 C5:1 A4:2 B4:1.5 C5:.5 B4:1 G4:1 A4:4"
BRIDGE_1 = "F4:1 G4:1 A4:2 C5:1.5 Bb4:.5 A4:2 G4:1 A4:1 Bb4:1 G4:1 A4:4"
BRIDGE_2 = "F4:1 G4:1 A4:2 C5:1 D5:1 E5:2 D5:1.5 C5:.5 A4:1 G4:1 D4:4"
CHORDS_1 = ["D2 A2 D3 F3 A3 E4", "F2 C3 A3 C4 E4", "C2 G2 E3 G3 C4", "A2 E3 A3 C4 E4"]
CHORDS_2 = ["D2 A2 F3 A3 D4", "Bb1 F2 D3 F3 A3 D4", "G2 D3 G3 B3 D4", "A2 E3 A3 D4 E4"]
CHORDS_3 = ["F2 C3 F3 A3 C4", "F2 A2 E3 A3 C4", "G2 D3 G3 Bb3 D4", "A2 E3 G3 C#4 E4"]
CHORDS_4 = ["Bb1 F2 D3 F3 A3", "C2 G2 E3 G3 C4", "Bb1 F2 D3 G3 Bb3", "D2 A2 F3 A3 D4"]
MAJOR_1 = "D4:2 A4:2 C#5:1 B4:1 A4:2 G4:1.5 A4:.5 F#4:2 E4:4"
MAJOR_2 = "D4:2 A4:2 D5:1 C#5:1 A4:2 B4:1.5 C#5:.5 B4:1 G4:1 A4:4"
MAJOR_CHORDS_1 = ["D2 A2 F#3 A3 D4", "F#2 C#3 A3 C#4 E4", "G2 D3 B3 D4 F#4", "A2 E3 A3 D4 E4"]
MAJOR_CHORDS_2 = ["D2 A2 F#3 A3 D4", "B1 F#2 D3 F#3 A3 D4", "G2 D3 G3 B3 D4", "A2 E3 A3 C#4 E4"]
MAJOR_CHORDS_3 = ["G2 D3 B3 D4 F#4", "D2 A2 F#3 A3 D4", "E2 B2 G3 B3 D4", "A2 E3 G3 C#4 E4"]
MAJOR_CHORDS_4 = ["B1 F#2 D3 F#3 A3", "G2 D3 G3 B3 D4", "A2 E3 A3 C#4 E4", "D2 A2 D3 F#3 A3 D4"]

HALL = dsp.impulse_hall(3.0, seed=11)
CATHEDRAL = dsp.impulse_hall(5.2, seed=12, bright=4200.0, predelay=0.035)
STAGE = dsp.impulse_hall(1.7, seed=13, bright=6500.0, predelay=0.012)


def crash(song, beat, level=0.0):
    """A suspended cymbal that grows and breaks on the beat."""
    roll = play.drum("cymbal", 2, 0.9, seconds=10.0)
    top = int(np.argmax(dsp.envelope(roll, 0.1)))
    song.add("cymbals", roll, beat - top / RATE * song.bpm / 60.0, level, loose=0)


def hit(song, beat, level=0.0):
    song.add("cymbals", play.drum("cymbal", 3, 0.9, seconds=8.0), beat, level)


def gong(song, beat, level=0.0, tune=0.0):
    song.add("cymbals", play.drum("gong", 2, 0.8, tune, seconds=10.0), beat, level)


def rolling(song, instrument, bars, start, pattern=(0, 1, 2, 3, 4, 3, 2, 1), step=0.5, velocity=0.45, octave=0, stem=None):
    """Broken chords; each bar is a chord."""
    for b, text in enumerate(bars):
        tones = [m for m in chord(text) if m >= 45] or chord(text)
        while len(tones) < 5:
            tones.append(tones[len(tones) - 3] + 12)
        for i in range(int(song.per_bar / step)):
            index = pattern[i % len(pattern)]
            if index is not None:
                song.ring(instrument, tones[index % len(tones)] + 12 * octave, start + b * song.per_bar + i * step, velocity * (1.15 if i == 0 else 0.92), stem)


def held(song, bars, start, velocity=0.45, stem="strings", beats=None):
    for b, text in enumerate(bars):
        song.strings(chord(text), start + b * song.per_bar, beats or song.per_bar, velocity, stem)


def low_pulse(song, bars, start, pattern="x...x...", step=0.5, velocity=0.6, stem="low"):
    for b, text in enumerate(bars):
        root = chord(text)[0]
        root = root + 12 if root < 34 else root
        for i, mark in enumerate(pattern):
            if mark != ".":
                song.tone("cello_short", root, start + b * song.per_bar + i * step, step, velocity * (1.2 if mark == "X" else 1.0), stem, release=0.2, sustain=False)
                song.tone("bass", root, start + b * song.per_bar + i * step, step * 0.9, velocity * 0.8, stem, release=0.15)


def texture(song, key, number, decibels, stem="water"):
    """A recorded ambience woven through the music, looped to its length."""
    audio = dsp.seamless(dsp.decode(os.path.join(dsp.RAW, f"{key}_{number}.mp3")), 3.0)
    turns = max(1, round(song.length / len(audio)))
    ring = np.zeros((song.length, 2), dtype=np.float32)
    span = song.length // turns
    fade = int(3.0 * RATE)
    source = np.concatenate([audio, audio, audio])[:span + fade]
    ramp = np.sin(np.linspace(0, np.pi / 2, fade))[:, None]
    source[:fade] *= ramp
    source[-fade:] *= ramp[::-1]
    for t in range(turns):
        np.add.at(ring, np.arange(t * span, t * span + len(source)) % song.length, source)
    song.add(stem, ring, 0, decibels, loose=0)


# --- Tracks -----------------------------------------------------------------

def mus_menu():
    """The whole theme, wide and lonely: glass and piano, then cello, then everyone, and the sea again."""
    song = Song(66, 32, seed=2)
    everything = CHORDS_1 + CHORDS_2 + CHORDS_3 + CHORDS_4 + CHORDS_1 + CHORDS_2
    opening = ["D2 A2 D3 A3 E4", "D2 A2 D3 G3 D4"] * 2
    bars = opening + everything + opening
    for b, text in enumerate(bars):
        full = chord(text)
        song.synth(play.sub, full[0] + (12 if full[0] < 36 else 0), b * 4, 3.7, "sub", attack=0.4, release=0.8, drive=1.2)
        for m in full[2:4]:
            song.synth(play.pad, m, b * 4, 4, "pad", attack=1.4, release=2.2, brightness=0.3)
        song.synth(play.glass, full[-1] + 12, b * 4, 3.0, "glass", pan=0.4 * (-1) ** b)
    rolling(song, "piano", opening + CHORDS_1 + CHORDS_2, 0, (0, 2, 3, 4, 3, 2, 3, 1), velocity=0.32)
    rolling(song, "harp", CHORDS_3 + CHORDS_4 + CHORDS_1 + CHORDS_2 + opening, 48, (0, 1, 2, 3, 4, 3, 2, 1), velocity=0.45)
    # First time: piano alone, with a flute answering.
    song.struck("piano", THEME_1 + " " + THEME_2, 16, 0.55, 1, "lead")
    song.melody("flute", "-:12 E5:1 D5:1 C5:2 -:12 A5:1.5 G5:.5 E5:2", 16, 0.4, 0, "air")
    held(song, CHORDS_1 + CHORDS_2, 16, 0.3)
    # Bridge: cello and horn carry it.
    song.melody("cello", BRIDGE_1 + " " + BRIDGE_2, 48, 0.7, -1, "lead", attack=0.06)
    song.melody("viola", BRIDGE_1 + " " + BRIDGE_2, 48, 0.45, 0, "lead", attack=0.1)
    held(song, CHORDS_3 + CHORDS_4, 48, 0.42)
    song.melody("horn", "C4:4 C4:4 D4:4 E4:4 D4:4 E4:4 D4:4 F4:2 E4:2", 48, 0.4, 0, "brass", attack=0.2)
    # Full statement.
    crash(song, 80, -3)
    crash(song, 96, -9)
    for beat in (80, 88, 96, 104):
        song.beats("bass_drum", "X", beat, 1, index=(8, 9), seconds=6)
    song.melody("violin", THEME_1 + " " + THEME_2, 80, 0.75, 1, "lead", attack=0.05)
    song.melody("horn", THEME_1 + " " + THEME_2, 80, 0.6, 0, "brass", attack=0.06)
    held(song, CHORDS_1 + CHORDS_2, 80, 0.62)
    for b, text in enumerate(CHORDS_1 + CHORDS_2):
        for m in chord(text)[-3:]:
            song.synth(play.choir, m + 12, 80 + b * 4, 4, "choir", vowel="oo", to_vowel="ah", singers=6)
    for b, text in enumerate(CHORDS_1 + CHORDS_2):
        root = chord(text)[0]
        song.tone("tuba", root if root > 28 else root + 12, 80 + b * 4, 3.8, 0.4, "brass", attack=0.15, release=0.6)
    # Coda.
    song.struck("piano", "D5:2 A5:2 G5:4 D5:2 A5:2 E5:4", 112, 0.35, 0, "lead")
    held(song, opening, 112, 0.3)
    texture(song, "amb_open_sea", 1, 0)
    return song.mix({"sub": (-30, 0.0, 28, 400), "pad": (-28, 0.35, 90, 5000), "glass": (-34, 0.7, 300, 9000), "piano": (-27, 0.35, 60, 9000),
                     "harp": (-27, 0.4, 70, 11000), "lead": (-21, 0.4, 70, 12000), "air": (-27, 0.6, 250, 10000), "strings": (-24, 0.45, 40, 10000),
                     "brass": (-25, 0.5, 40, 7000), "choir": (-27, 0.6, 180, 8000), "cymbals": (-31, 0.5, 250, 12000), "drums": (-27, 0.4, 28, 4000),
                     "water": (-38, 0.1, 150, 9000)}, CATHEDRAL)


def mus_explore():
    """Curious and light: harp ripples in changing patterns, scraps of the theme passed between soloists."""
    song = Song(88, 44, seed=3)
    a = ["D2 A2 D3 F3 A3 E4", "F2 C3 F3 A3 E4", "G2 D3 G3 B3 D4", "D2 A2 E3 A3 D4"]
    b = ["Bb1 F2 D3 F3 A3", "C2 G2 E3 G3 D4", "A2 E3 G3 C4 E4", "D2 A2 F3 A3 E4"]
    plan = a * 2 + a + b + a * 2 + b * 2 + CHORDS_3 + CHORDS_4 + a
    ripple = (0, 2, 4, 3, 1, 3, 4, 2)
    rolling(song, "harp", plan, 0, ripple, 0.5, 0.45)
    rolling(song, "marimba", a * 2 + b + a, 32, (2, None, 4, None, 3, None, None, 4), 0.5, 0.35, 0, "mallets")
    rolling(song, "marimba", b * 2, 96, (4, 2, None, 3, 4, None, 2, None), 0.5, 0.4, 0, "mallets")
    for i, text in enumerate(plan):
        full = chord(text)
        song.synth(play.pad, full[2], i * 4, 4, "pad", attack=1.0, release=1.6, brightness=0.45)
        song.synth(play.pad, full[-1], i * 4, 4, "pad", attack=1.4, release=1.6, brightness=0.35)
        root = full[0] + 12 if full[0] < 34 else full[0]
        if i >= 8:
            for at, m, v in ((0, root, 0.55), (1.5, root + 12, 0.35), (2.5, root + 7, 0.4)):
                song.ring("cello_pizz", m, i * 4 + at, v, "low", 1.6)
        if i % 4 == 3:
            song.ring("glock", full[-1] + 24, i * 4 + 2.5, 0.35, "sparkle")
            song.ring("glock", full[-2] + 24, i * 4 + 3.0, 0.3, "sparkle")
    song.melody("flute", "D5:2 A5:2 C6:1 B5:1 A5:2 G5:1.5 A5:.5 F5:2 E5:4", 32, 0.5, 0, "lead")
    song.melody("violin_solo", "F4:1 G4:1 A4:2 C5:1 D5:1 E5:2 D5:1.5 C5:.5 A4:2 A4:4", 48, 0.55, 0, "lead", attack=0.08)
    song.melody("viola", "D4:4 C4:4 B3:4 A3:4 D4:4 C4:4 D4:4 E4:4", 64, 0.4, 0, "strings", attack=0.4, release=0.8)
    song.melody("flute", "-:2 A5:1 B5:1 C6:3 A5:1 G5:2 D5:2 E5:4", 80, 0.42, 0, "lead")
    song.melody("horn", "D4:2 A4:2 G4:4 E4:2 G4:2 A4:4 D4:2 A4:2 G4:3 E4:1 C5:2 B4:2 A4:4", 96, 0.45, 0, "brass", attack=0.1)
    song.melody("violin", BRIDGE_1 + " " + BRIDGE_2, 128, 0.55, 1, "strings", attack=0.12, release=0.5)
    song.melody("cello", "F3:4 A3:4 G3:4 A3:4 Bb3:4 C4:4 G3:4 D3:4", 128, 0.45, 0, "strings", attack=0.3, release=0.6)
    held(song, CHORDS_3 + CHORDS_4, 128, 0.3)
    song.beats("giant_mallet", "x..o.....o..o...", 64, 0.5, 8, index=(1, 2), velocity=0.5, tune=2)
    song.beats("giant_mallet", "x..o..x..o..o.x.", 128, 0.5, 4, index=(1, 2), velocity=0.6, tune=2)
    crash(song, 128, -6)
    song.melody("flute", "D5:2 A5:2 G5:4 -:2 E5:2 D5:4", 160, 0.38, 0, "lead")
    return song.mix({"harp": (-23, 0.3, 80, 12000), "mallets": (-28, 0.3, 100, 10000), "pad": (-28, 0.3, 90, 5000), "low": (-26, 0.15, 45, 6000),
                     "sparkle": (-36, 0.6, 500, 12000), "lead": (-23, 0.4, 180, 11000), "strings": (-26, 0.4, 60, 10000), "brass": (-26, 0.5, 80, 7000),
                     "drums": (-31, 0.3, 40, 5000), "cymbals": (-36, 0.4, 300, 12000)}, HALL)


def mus_underwater():
    """Weightless: the theme at half speed in glass and voices, with long echoes and no pulse to hold on to."""
    song = Song(60, 26, seed=4)
    plan = ["D2 A2 E3 A3", "D2 A2 F3 C4", "Bb1 F2 D3 A3", "G2 D3 A3 B3", "D2 A2 F3 E4", "C2 G2 E3 B3", "A1 E2 G3 D4", "D2 A2 E3 A3"] * 3 + ["D2 A2 E3 A3"] * 2
    for i, text in enumerate(plan):
        full = chord(text)
        song.synth(play.pad, full[1], i * 4, 4.5, "pad", attack=2.2, release=3.0, brightness=0.2, spread=0.18)
        song.synth(play.pad, full[2], i * 4, 4.5, "pad", attack=2.6, release=3.0, brightness=0.3, spread=0.2)
        song.synth(play.sub, full[0] + (12 if full[0] < 36 else 0), i * 4, 3.0, "sub", attack=1.2, release=1.4, drive=1.0)
        if i % 2 == 0:
            song.synth(play.choir, full[-1], i * 4, 6, "choir", vowel="oo", attack=2.0, release=2.6, singers=7)
            song.synth(play.choir, full[-1] + 7, i * 4 + 1, 5, "choir", vowel="oo", attack=2.4, release=2.6, singers=5)
    beat = 4.0
    for midi, beats in line(THEME_1 + " " + THEME_2):
        song.synth(play.glass, midi + 12, beat, beats * 2 * 0.9, "lead", attack=0.25, release=2.4, pan=0.25 * np.sin(beat))
        beat += beats * 2
    generator = np.random.default_rng(40)
    scale = [62, 64, 65, 69, 71, 72, 74, 76, 81]
    for i in range(46):
        at, m = generator.uniform(0, 104), int(generator.choice(scale))
        for echo in range(4):
            song.add("drops", play.ring("harp", m + 12 * (i % 3 == 0), 0.4, 3.0), at + echo * 0.75, -6.0 * echo, pan=0.6 * (-1) ** echo * generator.random())
    song.melody("violin_solo", "A5:6 G5:2 E5:8 D5:6 F5:2 E5:8", 68, 0.3, 0, "far", attack=0.8, release=1.6)
    for at, number, shift in ((22, 3, 0), (62, 1, 2), (92, 2, -2)):
        whale = dsp.lowpass(dsp.pitch(dsp.decode(os.path.join(dsp.RAW, f"boss_freed_{number}.mp3")), 12 + shift), 1500)
        song.add("far", dsp.fade(whale, 0.5, 1.0), at, -3)
    texture(song, "amb_underwater_reef", 1, 0)
    return song.mix({"pad": (-22, 0.4, 50, 3000), "sub": (-27, 0.0, 28, 300), "choir": (-25, 0.7, 150, 4500), "lead": (-23, 0.8, 200, 7000),
                     "drops": (-27, 0.8, 150, 6000), "far": (-30, 1.0, 120, 4000), "water": (-40, 0.2, 100, 5000)}, CATHEDRAL, air=2.0)


DRIVE = (0, None, 0, 0, 3, None, 0, 0, 5, None, 0, 0, 3, 0, 2, 0)


def drive_strings(song, start, bars, roots, velocity=0.6, upper=False, step=0.25):
    """Sixteenth-note engine built on the theme's rising fifth."""
    scale = (0, 2, 3, 5, 7, 8)
    for b in range(bars):
        root = note(roots[b % len(roots)])
        pattern = [None if d is None else root + (7 if d == 3 else 12 if d == 5 else scale[d]) for d in DRIVE]
        accents = (1.25, 0.8, 0.8, 0.85, 1.1, 0.8, 0.8, 0.85)
        song.ostinato("cello_short", pattern, (start + b) * 4, step, 16, velocity, accents, "engine")
        if upper:
            song.ostinato("violin_short", [None if p is None else p + 24 for p in pattern], (start + b) * 4, step, 16, velocity * 0.75, accents, "engine")


def stabs(song, start, bars, roots, pattern="X..x..X.", velocity=0.8, high=False):
    for b in range(bars):
        root = note(roots[b % len(roots)])
        for i, mark in enumerate(pattern):
            if mark == ".":
                continue
            force, at = velocity * (1.0 if mark == "X" else 0.75), (start + b) * 4 + i * 0.5
            song.tone("tuba_short", root, at, 0.45, force, "stabs", release=0.1, sustain=False)
            song.tone("trombone_short", root + 12, at, 0.45, force, "stabs", release=0.1, sustain=False)
            song.tone("trombone_short", root + 19, at, 0.45, force, "stabs", release=0.1, sustain=False)
            if high:
                song.tone("horn_short", root + 24, at, 0.45, force, "stabs", release=0.1, sustain=False)
                song.tone("horn_short", root + 27, at, 0.45, force, "stabs", release=0.1, sustain=False)


def war_drums(song, start, bars, intensity=1):
    """Big ensemble drums; intensity 1 to 3 adds players."""
    at = start * 4
    song.beats("bass_drum", "X.....x.X.......", at, 0.25, bars, index=(7, 8, 9), velocity=0.95)
    song.beats("giant_mallet", "X..x..x.X..x..xx" if intensity > 1 else "X.....x...x.....", at, 0.25, bars, index=(2, 3, 4), velocity=0.8, pan=-0.3, decibels=-2)
    if intensity > 1:
        song.beats("tenor", "x.oxx.oxx.oxx.xx", at, 0.25, bars, index=(11, 12, 13, 14), velocity=0.7, pan=0.35, decibels=-5)
    if intensity > 2:
        song.beats("giant_stick", "oxooxoxooxooxoxx", at, 0.25, bars, index=(7, 8, 9), velocity=0.7, pan=0.1, decibels=-6)
        song.beats("giant_mallet", "....X.......X...", at, 0.25, bars, index=(3, 4), velocity=0.9, tune=5, decibels=-3)


def fill(song, bar, tune=0.0):
    """The bar before a new section."""
    song.beats("tenor", "xxxxXxxxXxXxXXXX", bar * 4, 0.25, 1, index=(12, 13, 14), velocity=0.8, pan=0.2, decibels=-3)
    song.beats("giant_mallet", "........X.X.X.XX", bar * 4, 0.25, 1, index=(3, 4), velocity=0.9, tune=tune, decibels=-1)
    song.lift(bar * 4, 4, 0)


COMBAT_ROOTS = ["D2", "D2", "F2", "E2", "D2", "D2", "Bb1", "C2"]


def mus_combat():
    """Strings that never stop, drums that keep joining, the theme in the horns."""
    song = Song(140, 64, seed=5)
    drive_strings(song, 0, 24, COMBAT_ROOTS, 0.6)
    drive_strings(song, 24, 8, ["Bb1", "C2", "D2", "D2"], 0.45)
    drive_strings(song, 32, 32, COMBAT_ROOTS, 0.68, True)
    for b in range(64):
        root = note(COMBAT_ROOTS[b % 8])
        root += 12 if root < 36 else 0
        for i in range(8):
            if not 24 <= b < 32 or i in (0, 3, 6):
                song.synth(play.growl, root, b * 4 + i * 0.5, 0.34, "synth", 2 if i in (0, 3, 6) else -3, attack=0.004, release=0.06, cutoff=700 + 500 * (b >= 48))
    war_drums(song, 0, 7, 1)
    fill(song, 7)
    war_drums(song, 8, 15, 2)
    fill(song, 23)
    song.beats("bass_drum", "X.......x.......", 96, 0.25, 6, index=(7, 8), velocity=0.8)
    fill(song, 31, 3)
    war_drums(song, 32, 15, 3)
    fill(song, 47, 3)
    war_drums(song, 48, 15, 3)
    fill(song, 63)
    stabs(song, 4, 4, COMBAT_ROOTS[4:], "X.....x.")
    stabs(song, 8, 16, COMBAT_ROOTS, "X..x....", 0.75)
    stabs(song, 32, 32, COMBAT_ROOTS, "X..x..X.", 0.85, True)
    song.melody("horn", THEME_1 + " " + THEME_2, 32, 0.85, 0, "lead", attack=0.02)
    song.melody("horn", THEME_1 + " " + BRIDGE_2, 64, 0.88, 0, "lead", attack=0.02)
    song.melody("trombone", THEME_1 + " " + BRIDGE_2, 64, 0.7, -1, "lead", attack=0.02)
    # Breath: tremolo and a rising line.
    for b, text in enumerate(["Bb1 F2 D3 F3", "C2 G2 E3 G3", "D2 A2 F3 A3", "D2 A2 F3 A3", "Bb2 F3 D4 F4", "C3 G3 E4 G4", "A2 E3 C#4 A4", "A2 E3 C#4 E4"]):
        for m in chord(text):
            song.tone("cello_trem" if m < 57 else "violin_trem", m, 96 + b * 4, 4, 0.5 + 0.05 * b, "tremolo", attack=0.3, release=0.4)
    song.melody("violin", "D4:4 E4:4 F4:4 A4:4 Bb4:4 C5:4 C#5:4 E5:4", 96, 0.6, 0, "high", attack=0.2)
    song.melody("trumpet", THEME_1 + " " + THEME_2, 128, 0.8, 0, "lead", attack=0.02)
    song.melody("violin", "A5:4 G5:4 C6:4 B5:4 A5:4 F5:4 D5:4 C#5:4", 128, 0.6, 0, "high", attack=0.1)
    song.melody("horn", BRIDGE_1 + " " + BRIDGE_2, 192, 0.9, 0, "lead", attack=0.02)
    song.melody("trumpet", BRIDGE_1 + " " + BRIDGE_2, 192, 0.8, 0, "lead", attack=0.02)
    song.melody("horn", THEME_1 + " D5:2 C5:2 A4:4 G4:2 F4:2 E4:4", 224, 0.9, 0, "lead", attack=0.02)
    for b in range(48, 64):
        for m in (62, 65, 69):
            song.synth(play.choir, m + (0 if b % 4 < 2 else -2 if b % 4 == 3 else 0), b * 4, 3.6, "choir", vowel="ah", attack=0.12, release=0.5, singers=5)
    for beat in (32, 64, 128, 160, 192, 224):
        hit(song, beat)
    crash(song, 128, 2)
    crash(song, 192, 2)
    gong(song, 128, 0)
    return song.mix({"engine": (-22, 0.12, 60, 12000), "synth": (-26, 0.03, 35, 2600), "drums": (-21, 0.16, 28, 13000), "stabs": (-24, 0.2, 40, 9000),
                     "lead": (-21.5, 0.25, 90, 10000), "tremolo": (-23, 0.3, 50, 9000), "high": (-26, 0.35, 200, 11000), "choir": (-26, 0.4, 180, 8000),
                     "cymbals": (-29, 0.25, 300, 13000), "lifts": (-33, 0.2, 120, 9000)}, STAGE, -17.5, 1.2)


def mus_facility():
    """A machine that should not be running: a crooked clock, prepared piano, metal in the dark."""
    song = Song(100, 40, seed=6)
    clock = [50, None, 57, None, 51, None, 50, 62, None, 50, None, 56, None, 50, 51, None]
    for b in range(40):
        if b >= 2:
            song.ostinato("cello_pizz", clock, b * 4, 0.25, 16, 0.45 if b < 16 else 0.55, (1.1, 0.8, 0.9, 0.7), "clock")
        shift = (0, 0, 1, 0, 0, -2, 1, 0)[(b // 2) % 8]
        for at, long in ((0, 0.4), (0.75, 0.2), (2.5, 0.3)):
            song.synth(play.growl, 38 + shift, b * 4 + at, long, "synth", 0 if at == 0 else -4, attack=0.01, release=0.2, cutoff=420 + 260 * np.sin(b / 40 * np.pi) + 200 * (b >= 24))
        if b % 2 == 0:
            for m in (50 + shift, 57 + shift, 63 + shift):
                song.synth(play.pad, m, b * 4, 8, "pad", attack=2.5, release=2.5, brightness=0.5, spread=0.22)
    for i, b in enumerate(range(0, 40, 2)):
        for m in ((38, 45), (39, 46), (38, 44), (36, 43))[i % 4]:
            song.ring("piano", m, b * 4 + 0.0, 0.6, "piano", 7.0)
        song.ring("piano", (74, 75, 69, 68, 81, 80)[i % 6], b * 4 + 5.5, 0.35, "piano", 5.0)
    # The theme, upside down and half remembered.
    song.melody("viola", "D4:3 G3:3 F3:1 F#3:1 G3:4 A3:2 Bb3:2 C4:4 -:4", 32, 0.45, 0, "lead", attack=0.35, release=0.9)
    song.melody("violin_solo", "D5:3 A5:3 Ab5:2 G5:4 Eb5:4 D5:8", 64, 0.38, 0, "lead", attack=0.5, release=1.0)
    song.melody("horn", "D3:4 A3:4 C4:2 B3:2 A3:4 G3:3 A3:1 F3:4 E3:4", 96, 0.45, 0, "lead", attack=0.2, release=0.8)
    song.melody("viola", "D4:4 Eb4:4 D4:4 C#4:4", 128, 0.5, 0, "lead", attack=0.4, release=0.9)
    for b in range(24, 40):
        for m in (62, 63) if b % 4 == 3 else (62, 69):
            song.tone("violin_trem", m, b * 4, 4, 0.35, "tremolo", attack=0.5, release=0.5)
    generator = np.random.default_rng(60)
    for i in range(30):
        beat = float(generator.integers(0, 80)) * 2 + float(generator.choice([0, 0.75, 1.5]))
        song.add("metal", play.drum("bells", int(generator.integers(0, 10)), 0.8, float(generator.uniform(-19, -9)), 3.0), beat, generator.uniform(-8, 0), generator.uniform(-0.8, 0.8))
    for at, number in ((14, 1), (62, 3), (110, 2), (142, 4)):
        song.add("metal", dsp.decode(os.path.join(dsp.RAW, f"metal_groan_{number}.mp3")), at, 14, 0.3)
    song.beats("giant_mallet", "X.........o.x...", 32, 0.25, 32, index=(1, 2), velocity=0.6, tune=-4)
    song.beats("giant_stick", "..o...o...o..oo.", 96, 0.25, 16, index=(6, 7, 8), velocity=0.5, pan=0.4, decibels=-6)
    song.beats("bass_drum", "X...............", 96, 0.25, 16, index=(6, 7), velocity=0.8)
    song.lift(92, 4)
    gong(song, 96, -4, -5)
    return song.mix({"clock": (-25, 0.2, 80, 7000), "synth": (-25, 0.08, 32, 2200), "pad": (-28, 0.4, 80, 4000), "piano": (-24, 0.45, 40, 8000),
                     "lead": (-23.5, 0.5, 90, 8000), "tremolo": (-30, 0.4, 150, 9000), "metal": (-28, 0.6, 100, 9000), "drums": (-26, 0.35, 28, 8000),
                     "lifts": (-36, 0.4, 100, 6000), "cymbals": (-32, 0.5, 40, 8000)}, HALL)


def mus_ship():
    """A storm in rolling triplets: a sea shanty with its teeth showing."""
    song = Song(126, 52, seed=7)
    roots = ["D2", "D2", "C2", "C2", "Bb1", "Bb1", "A1", "A1"]
    third = 1 / 3
    waves = (0, 7, 12, 15, 12, 7, 0, 7, 14, 15, 14, 7)
    for b in range(52):
        root = note(roots[b % 8]) + (12 if note(roots[b % 8]) < 36 else 0)
        minor = roots[b % 8] == "D2"
        shape = [root + (w if minor or w != 15 else 16) for w in waves]
        quiet = 24 <= b < 32
        song.ostinato("cello_short", shape, b * 4, third, 12, 0.42 if quiet else 0.6, (1.3, 0.75, 0.85), "engine")
        if b >= 12 and not quiet:
            song.ostinato("violin_short", [s + 24 for s in shape], b * 4, third, 12, 0.45, (1.2, 0.7, 0.8), "engine")
        song.tone("bass", root, b * 4, 3.6, 0.6, "low", attack=0.04, release=0.3)
        song.synth(play.sub, root, b * 4, 1.6, "low", 0, attack=0.01, release=0.3)
        for k, m in enumerate((root + 12, root + 19)):
            song.synth(play.pad, m, b * 4, 4, "pad", attack=0.6, release=1.0, brightness=0.55)
    song.beats("bass_drum", "X.....x..X..", 16, third, 8, index=(7, 8, 9), velocity=0.9)
    song.beats("giant_mallet", "X..x.xX..x.x", 48, third, 11, index=(2, 3, 4), velocity=0.8, pan=-0.2, decibels=-2)
    song.beats("bass_drum", "X.....X.....", 48, third, 12, index=(8, 9), velocity=0.9)
    song.beats("tenor", "xoxxoxxoxxxx", 64, third, 7, index=(11, 12, 13), velocity=0.6, pan=0.35, decibels=-5)
    song.beats("bass_drum", "X...........", 96, third, 8, index=(7, 8), velocity=0.7)
    song.beats("bass_drum", "X.....X..x..", 128, third, 20, index=(8, 9), velocity=0.95)
    song.beats("giant_mallet", "X..x.xX.xx.x", 128, third, 19, index=(2, 3, 4), velocity=0.85, pan=-0.2, decibels=-2)
    song.beats("tenor", "xoxxoxXoxxxx", 128, third, 19, index=(11, 12, 13, 14), velocity=0.7, pan=0.35, decibels=-4)
    # Shanty: the theme in a rolling three.
    shanty = "D4:1.333 E4:.667 F4:1.333 G4:.667 A4:3 A4:1 C5:1.333 B4:.667 A4:1.333 G4:.667 E4:4 D4:1.333 E4:.667 F4:1.333 A4:.667 Bb4:3 A4:1 G4:1.333 F4:.667 E4:1.333 C#4:.667 A3:4"
    song.melody("horn", shanty, 16, 0.75, 0, "lead", attack=0.02)
    song.melody("horn", shanty, 48, 0.8, 0, "lead", attack=0.02)
    song.melody("trombone", shanty, 48, 0.65, -1, "lead", attack=0.02)
    song.melody("viola", "D4:4 F4:4 E4:4 G4:4 F4:4 D4:4 C#4:4 E4:4", 96, 0.6, 0, "high", attack=0.3, release=0.8)
    song.melody("violin_solo", "-:4 A5:4 G5:4 C6:4 -:4 Bb5:4 A5:8", 96, 0.45, 0, "high", attack=0.4, release=0.9)
    song.melody("trumpet", THEME_1 + " " + "D4:2 A4:2 D5:1 C5:1 A4:2 Bb4:1.5 C5:.5 Bb4:1 G4:1 A4:4", 128, 0.8, 0, "lead", attack=0.02)
    song.melody("horn", shanty, 160, 0.85, 0, "lead", attack=0.02)
    song.melody("violin", shanty, 160, 0.65, 1, "high", attack=0.04)
    song.melody("horn", "D4:4 F4:4 E4:4 A4:4", 192, 0.8, 0, "lead", attack=0.03)
    for b in range(32, 52):
        for text in (("D4", "F4", "A4"), ("C4", "E4", "G4"), ("D4", "F4", "Bb4"), ("C#4", "E4", "A4"))[(b % 8) // 2]:
            song.synth(play.choir, note(text), b * 4, 3.7, "choir", vowel="oh", attack=0.2, release=0.5, singers=5)
    stabs(song, 32, 20, ["D2", "D2", "C2", "C2", "Bb1", "Bb1", "A1", "A1"], "X.......", 0.85, True)
    for beat in (48, 128, 160, 192):
        crash(song, beat, 0)
        hit(song, beat, -2)
    song.lift(124, 4)
    song.lift(44, 4)
    texture(song, "amb_storm", 2, 0)
    return song.mix({"engine": (-22.5, 0.15, 60, 11000), "low": (-26, 0.03, 32, 1200), "pad": (-30, 0.3, 90, 5000), "drums": (-22, 0.18, 28, 12000),
                     "lead": (-21, 0.28, 80, 10000), "high": (-24, 0.4, 150, 11000), "choir": (-26, 0.4, 170, 7000), "stabs": (-26, 0.25, 40, 9000),
                     "cymbals": (-30, 0.3, 250, 13000), "lifts": (-34, 0.2, 100, 9000), "water": (-37, 0.1, 200, 7000)}, HALL, -17.5, 1.15)


def boss(song, sections, roots, theme, lead_octave=0, intensity=(1, 2, 3)):
    """Shared engine of the three boss phases; each one is faster, higher and more crowded than the last."""
    start = 0
    for number, bars in enumerate(sections):
        level = intensity[number]
        drive_strings(song, start, bars, roots, 0.55 + 0.06 * level, level > 1)
        war_drums(song, start, bars - 1, level)
        fill(song, start + bars - 1, 2)
        stabs(song, start, bars, roots, ("X.......", "X..x..X.", "X..X..XX")[level - 1], 0.7 + 0.08 * level, level > 1)
        hit(song, start * 4)
        crash(song, start * 4, 1)
        if level > 1:
            for b in range(bars):
                root = note(roots[b % len(roots)]) + 24
                for m in (root, root + 3, root + 7) if level > 2 else (root, root + 7):
                    song.synth(play.choir, m, (start + b) * 4, 3.5, "choir", vowel="ah", attack=0.06, release=0.4, singers=5)
        start += bars
    for b in range(song.bars):
        root = note(roots[b % len(roots)])
        root += 12 if root < 36 else 0
        for i in range(16):
            if i % 4 != 1:
                song.synth(play.growl, root, b * 4 + i * 0.25, 0.15, "synth", 2 if i in (0, 6, 12) else -4, attack=0.003, release=0.05, cutoff=600 + 900 * b / song.bars)


def boss_plan(brighter=0.0):
    return {"engine": (-22.5, 0.12, 60, 12000), "synth": (-25 + brighter, 0.03, 35, 3200), "drums": (-20.5, 0.16, 28, 13000), "stabs": (-23, 0.2, 40, 9000),
            "lead": (-21, 0.25, 80, 10000), "high": (-25, 0.35, 180, 11000), "choir": (-24.5 + brighter, 0.4, 170, 8000), "cymbals": (-29, 0.25, 250, 13000),
            "lifts": (-33, 0.2, 100, 9000), "voice": (-29, 0.7, 60, 4000)}


def leviathan(song, beat, number, semitones=0, level=0.0):
    """The creature's own voice, tuned into the music."""
    audio = dsp.pitch(dsp.decode(os.path.join(dsp.RAW, f"boss_stunned_{number}.mp3")), semitones)
    song.add("voice", audio, beat, level)


BROKEN = "D4:2 A4:2 C5:1 Bb4:1 Ab4:2 G4:1.5 Ab4:.5 F4:2 C#4:4"


def mus_boss_1():
    """Something enormous and in pain. The theme is here, but its fifth is bent."""
    song = Song(132, 52, seed=8)
    roots = ["D2", "D2", "D2", "Eb2", "D2", "D2", "F2", "E2"]
    boss(song, (12, 16, 8, 16), roots, BROKEN, intensity=(1, 2, 1, 3))
    song.melody("trombone", "D3:6 Ab3:2 G3:4 F3:4", 16, 0.8, 0, "lead", attack=0.03)
    song.melody("tuba", "D2:6 Ab2:2 G2:4 F2:4", 16, 0.8, 0, "lead", attack=0.03)
    song.melody("horn", BROKEN + " " + BROKEN, 48, 0.85, 0, "lead", attack=0.02)
    song.melody("horn", "D4:4 F4:4 Ab4:4 G4:4 D4:4 F4:4 A4:4 Bb4:4", 80, 0.85, 0, "lead", attack=0.02)
    song.melody("violin_trem", "D5:8 Eb5:8 F5:8 E5:8", 112, 0.6, 0, "high", attack=0.6)
    song.melody("cello", "D3:3 A3:3 Ab3:2 G3:4 Eb3:4 D3:3 A3:3 C4:2 Bb3:4 A3:4", 112, 0.7, 0, "lead", attack=0.1)
    song.melody("trumpet", BROKEN + " " + THEME_2, 144, 0.85, 0, "lead", attack=0.02)
    song.melody("horn", BROKEN + " " + THEME_2, 144, 0.85, 0, "lead", attack=0.02)
    song.melody("violin", "D6:4 C6:4 Bb5:4 A5:4 D6:4 C6:4 B5:4 A5:4", 144, 0.6, 0, "high", attack=0.1)
    song.melody("trombone", "D3:4 F3:4 G3:4 Ab3:4 D3:4 F3:4 E3:4 C#3:4", 176, 0.85, 0, "lead", attack=0.03)
    for beat, number in ((0, 1), (44, 2), (112, 3)):
        leviathan(song, beat, number)
    gong(song, 0, 0, -3)
    gong(song, 144, 0)
    return song.mix(boss_plan(), STAGE, -17.0, 1.2)


def mus_boss_2():
    """The storm comes down: a tone higher, trembling strings above, the bass falling away in half steps."""
    song = Song(144, 56, transpose=2, seed=9)
    roots = ["D2", "D2", "C#2", "C#2", "C2", "C2", "B1", "A1"]
    boss(song, (8, 16, 8, 24), roots, BROKEN, intensity=(2, 3, 1, 3))
    for start in (8, 32):
        for b in range(16 if start == 8 else 24):
            m = (74, 74, 73, 73, 72, 72, 71, 69)[b % 8]
            song.tone("violin_trem", m, (start + b) * 4, 4, 0.55, "high", attack=0.15, release=0.3)
            song.tone("violin_trem", m + 7 if b % 8 < 6 else m + 8, (start + b) * 4, 4, 0.45, "high", attack=0.15, release=0.3)
    song.melody("horn", "D4:2 A4:2 D5:2 C5:2 C#5:4 A4:4 C5:2 G4:2 Bb4:2 A4:2 B4:4 C#5:4", 32, 0.9, 0, "lead", attack=0.02)
    song.melody("trombone", "D3:2 A3:2 D4:2 C4:2 C#4:4 A3:4 C4:2 G3:2 Bb3:2 A3:2 B3:4 C#4:4", 32, 0.75, 0, "lead", attack=0.02)
    song.melody("trumpet", "D5:3 C5:.5 Bb4:.5 A4:4 C#5:3 B4:.5 A4:.5 G#4:4 C5:3 Bb4:.5 A4:.5 G4:4 F#4:4 E4:4", 64, 0.85, 0, "lead", attack=0.02)
    song.melody("horn", "D4:4 F4:4 E4:4 G#4:4 E4:4 G4:4 F#4:4 E4:4", 64, 0.75, 0, "lead", attack=0.03)
    song.melody("violin_solo", "D5:4 A5:4 C6:2 B5:2 A5:4 G5:3 A5:1 F5:4 E5:4 C#5:4", 96, 0.6, 0, "lead", attack=0.12)
    song.melody("horn", THEME_1 + " " + BRIDGE_2.replace("D4:4", "A4:4"), 128, 0.92, 0, "lead", attack=0.02)
    song.melody("trumpet", THEME_1 + " " + BRIDGE_2.replace("D4:4", "A4:4"), 128, 0.85, 0, "lead", attack=0.02)
    song.melody("trombone", "D3:2 A3:2 D4:2 C4:2 C#4:4 A3:4 C4:2 G3:2 Bb3:2 A3:2 B3:4 C#4:4", 160, 0.85, 0, "lead", attack=0.02)
    song.melody("trumpet", "D5:4 F5:4 E5:4 C#5:4 E5:4 D5:4 D#5:4 E5:4", 192, 0.85, 0, "lead", attack=0.02)
    song.melody("horn", "D4:2 A4:2 D5:4 C#5:4 A4:4 C5:4 A4:4 B4:4 C#5:4", 192, 0.9, 0, "lead", attack=0.02)
    for beat, number in ((28, 2), (96, 1), (122, 3)):
        leviathan(song, beat, number, 2)
    gong(song, 128, 1)
    return song.mix(boss_plan(0.5), STAGE, -16.8, 1.25)


def mus_boss_3():
    """Everything at once, and under it the theme standing straight again: the hero has started to answer."""
    song = Song(154, 60, transpose=3, seed=10)
    roots = ["D2", "D2", "Bb1", "C2", "D2", "F2", "G2", "A2"]
    boss(song, (8, 16, 4, 16, 16), roots, THEME_1, intensity=(2, 3, 1, 3, 3))
    song.melody("trumpet", "A4:1 D5:3 C5:1 Bb4:3 A4:1 D5:3 E5:4", 16, 0.85, 0, "lead", attack=0.02)
    song.melody("horn", "D4:2 A4:2 C5:1 B4:1 A4:2 F4:1.5 G4:.5 A4:2 G4:4 D4:2 A4:2 C5:1 D5:1 F5:2 D5:1.5 C5:.5 B4:2 C#5:4", 32, 0.92, 0, "lead", attack=0.02)
    song.melody("trombone", "D3:2 A3:2 C4:1 B3:1 A3:2 F3:1.5 G3:.5 A3:2 G3:4 D3:2 A3:2 C4:1 D4:1 F4:2 D4:1.5 C4:.5 B3:2 C#4:4", 32, 0.8, 0, "lead", attack=0.02)
    song.melody("violin", "F5:4 D5:4 F5:4 E5:4 F5:4 A5:4 B5:4 C#6:4", 32, 0.7, 0, "high", attack=0.06)
    song.melody("trumpet", "D5:2 A5:2 C6:1 B5:1 A5:2 F5:1.5 G5:.5 F5:2 E5:4 D5:2 A5:2 F5:2 C6:2 B5:2 G5:2 A5:4", 64, 0.85, -1, "lead", attack=0.02)
    song.melody("horn", "D4:4 F4:4 D4:4 E4:4 F4:4 A4:4 B4:4 A4:4", 64, 0.85, 0, "lead", attack=0.02)
    # Four bars where only the voice of the creature and the glass are left.
    for i, m in enumerate((74, 81, 79, 76)):
        song.synth(play.glass, m, 96 + i * 4, 4, "voice", 6, attack=0.4, release=1.5)
    leviathan(song, 96, 1, 3, 2)
    song.melody("violin_trem", "D5:4 D5:4 F5:4 E5:4", 96, 0.7, 0, "high", attack=0.2)
    for start in (112, 176):
        song.melody("horn", "D4:2 A4:2 C5:1 B4:1 A4:2 F4:1.5 G4:.5 A4:2 G4:4 D4:2 A4:2 C5:1 D5:1 F5:2 G5:2 F5:1 D5:1 E5:4", start, 0.95, 0, "lead", attack=0.02)
        song.melody("trumpet", "D5:2 A5:2 C6:1 B5:1 A5:2 F5:1.5 G5:.5 A5:2 G5:4 D5:2 A5:2 C6:1 D6:1 C6:2 B5:2 A5:1 G5:1 A5:4", start, 0.9, -1, "lead", attack=0.02)
        song.melody("violin", "D6:4 C6:4 D6:4 E6:4 D6:4 C6:4 D6:4 C#6:4", start, 0.7, 0, "high", attack=0.05)
        song.melody("violin", "A5:4 A5:4 F5:4 G5:4 A5:4 A5:4 B5:4 A5:4", start, 0.6, 0, "high", attack=0.05)
    song.melody("trombone", "D3:4 F3:4 Bb3:4 C4:4 D4:4 C4:4 B3:4 A3:4", 176, 0.9, 0, "lead", attack=0.02)
    for beat in (144, 208):
        crash(song, beat, 2)
        song.melody("horn", "D5:4 A4:4 Bb4:4 C5:4 D5:4 C5:4 B4:4 C#5:4", beat, 0.9, 0, "lead", attack=0.02)
        song.melody("trumpet", "F5:4 D5:4 F5:4 E5:4 D5:4 F5:4 G5:4 E5:4", beat, 0.85, 0, "lead", attack=0.02)
    gong(song, 112, 2)
    gong(song, 176, 2)
    return song.mix(boss_plan(1.0), STAGE, -16.5, 1.3)


def mus_ending():
    """The same tune, at last in major. It opens on one piano, fills the sky, and settles on calm water."""
    song = Song(72, 40, seed=14)
    bars = MAJOR_CHORDS_1 + MAJOR_CHORDS_1 + MAJOR_CHORDS_2 + MAJOR_CHORDS_3 + MAJOR_CHORDS_4 + MAJOR_CHORDS_1 + MAJOR_CHORDS_2 + MAJOR_CHORDS_3 + MAJOR_CHORDS_4 + ["D2 A2 F#3 A3 E4", "G2 D3 B3 D4", "D2 A2 F#3 A3 E4", "D2 A2 D3 A3 D4"]
    bridge_1 = "D5:2 B4:1 A4:1 F#4:4 G4:1 A4:1 B4:1 D5:1 C#5:3 A4:1"
    bridge_2 = "B4:1 C#5:1 D5:2 D5:1 E5:1 F#5:2 E5:1.5 D5:.5 C#5:1 A4:1 D5:4"
    for b, text in enumerate(bars):
        full = chord(text)
        song.synth(play.pad, full[2], b * 4, 4, "pad", attack=1.4, release=2.0, brightness=0.35)
        song.synth(play.pad, full[-2], b * 4, 4, "pad", attack=1.6, release=2.0, brightness=0.35)
        song.synth(play.sub, full[0] + (12 if full[0] < 36 else 0), b * 4, 3.6, "sub", attack=0.4, release=0.8, drive=1.1)
        if b % 2 == 0:
            song.synth(play.glass, full[-1] + 12, b * 4, 6, "glass", pan=0.4 * (-1) ** (b // 2))
    rolling(song, "piano", bars[:12], 0, (0, 2, 3, 4, 3, 2, 3, 2), velocity=0.32)
    rolling(song, "harp", bars[12:], 48, (0, 1, 2, 3, 4, 3, 2, 3), velocity=0.45)
    song.struck("piano", MAJOR_1 + " " + MAJOR_2, 16, 0.55, 1, "lead")
    held(song, bars[4:12], 16, 0.3)
    song.melody("cello", bridge_1 + " " + bridge_2, 48, 0.7, -1, "lead", attack=0.07)
    song.melody("flute", "-:4 A5:2 F#5:2 -:4 E5:2 G5:2 -:4 B5:2 A5:2 G5:4 F#5:4", 48, 0.42, 0, "air", attack=0.05)
    held(song, bars[12:20], 48, 0.42)
    crash(song, 80, -2)
    song.melody("violin", MAJOR_1 + " " + MAJOR_2, 80, 0.75, 1, "lead", attack=0.05)
    song.melody("horn", MAJOR_1 + " " + MAJOR_2, 80, 0.6, 0, "brass", attack=0.06)
    held(song, bars[20:28], 80, 0.6)
    crash(song, 112, 2)
    song.melody("violin", bridge_1 + " " + bridge_2, 112, 0.85, 1, "lead", attack=0.04)
    song.melody("trumpet", bridge_1 + " " + bridge_2, 112, 0.6, 0, "brass", attack=0.05)
    song.melody("horn", "B3:4 A3:4 G3:4 C#4:4 D4:4 D4:4 E4:4 F#4:4", 112, 0.7, 0, "brass", attack=0.1)
    held(song, bars[28:36], 112, 0.7)
    for b in range(20, 36):
        for m in chord(bars[b])[-3:]:
            song.synth(play.choir, m + 12, b * 4, 4, "choir", vowel="oo" if b < 28 else "oh", to_vowel="ah", singers=6)
        root = chord(bars[b])[0]
        song.tone("tuba", root + (12 if root < 29 else 0), b * 4, 3.8, 0.45, "brass", attack=0.12, release=0.6)
    for beat in (80, 96, 112, 120, 128, 136):
        song.beats("bass_drum", "X", beat, 1, index=(7, 8), velocity=0.85, seconds=6)
    for beat in (108, 110):
        song.ring("timpani", "A2", beat, 0.7, "drums")
    song.struck("piano", "D5:2 A5:2 F#5:4 G5:4 E5:4", 144, 0.38, 0, "lead")
    held(song, bars[36:], 144, 0.3)
    song.struck("glock", "-:12 A6:1 D7:3", 144, 0.35, -1, "glass")
    texture(song, "amb_beach", 2, 0)
    whale = dsp.lowpass(dsp.pitch(dsp.decode(os.path.join(dsp.RAW, "boss_freed_3.mp3")), 12), 1800)
    song.add("whale", dsp.fade(whale, 0.5, 1.5), 146, 0)
    song.add("whale", dsp.fade(whale, 0.5, 1.5), 4, -6)
    return song.mix({"pad": (-27, 0.35, 90, 5500), "sub": (-30, 0.0, 28, 400), "glass": (-33, 0.7, 300, 10000), "piano": (-26, 0.35, 60, 9000),
                     "harp": (-26, 0.4, 70, 11000), "lead": (-21, 0.4, 70, 12000), "air": (-27, 0.5, 250, 10000), "strings": (-23.5, 0.45, 40, 10000),
                     "brass": (-24.5, 0.5, 40, 8000), "choir": (-26, 0.6, 180, 8500), "cymbals": (-30, 0.5, 250, 12000), "drums": (-27, 0.35, 28, 5000),
                     "water": (-37, 0.1, 150, 9000), "whale": (-33, 0.9, 60, 3000)}, CATHEDRAL)


TRACKS = [mus_menu, mus_explore, mus_underwater, mus_combat, mus_facility, mus_ship, mus_boss_1, mus_boss_2, mus_boss_3, mus_ending]


def main():
    for track in TRACKS:
        if sys.argv[1:] and track.__name__ not in sys.argv[1:]:
            continue
        audio = track()
        dsp.encode(os.path.join(dsp.OUT, "music", track.__name__ + ".ogg"), audio, 6)
        parts = np.array_split(audio, 8)
        print(f"{track.__name__:15} {len(audio) / RATE:6.1f}s  {dsp.loudness(audio):.1f} LUFS  peak {dsp.db(dsp.true_peak(audio)):.1f}  "
              f"seam {dsp.loop_step(audio):.2f}  sections {[round(dsp.loudness(p), 1) for p in parts]}", flush=True)


if __name__ == "__main__":
    main()
