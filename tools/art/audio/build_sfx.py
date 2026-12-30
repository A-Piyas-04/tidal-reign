"""Builds every sound effect from the generated takes, orchestral samples and synthesis.

    python build_sfx.py [id ...]
Writes game/assets/audio/sfx/<id>_<n>.wav|ogg and the loudness of each file to sfx_levels.json.
"""
import glob
import json
import os
import sys

import numpy as np

import dsp
import instruments as play
from dsp import RATE, layer

HALL = dsp.impulse_hall(2.6, seed=3)
ROOM = dsp.impulse_hall(0.9, seed=5, bright=7000.0, predelay=0.006)
LEVELS = os.path.join(dsp.HERE, "sfx_levels.json")
# File loudness; how loud each one is in the game is set per event.
TARGET, LOOP_TARGET, CEILING = -16.0, -20.0, -1.5
MOST_LIMITING = 6.0


# --- Building blocks --------------------------------------------------------

def raw(key, number):
    return dsp.decode(os.path.join(dsp.RAW, f"{key}_{number}.mp3"))


def one(audio):
    """Mono without losing sounds whose sides cancel."""
    audio = dsp.as_frames(audio)
    if audio.shape[1] == 1:
        return audio
    middle = audio.mean(axis=1)
    sides = np.sqrt((audio ** 2).mean(axis=0))
    if np.sqrt((middle ** 2).mean()) < 0.7 * sides.max():
        middle = audio[:, int(np.argmax(sides))]
    return middle[:, None].astype(np.float32)


def cut(key, number, head=-26.0, tail=-46.0, most=None, start=None, stereo=False):
    """One take, starting right at the sound so that it answers input at once."""
    audio = raw(key, number)
    audio = audio if stereo else one(audio)
    level = dsp.envelope(audio, 0.004)
    top = level.max()
    first = int(np.nonzero(level > top * dsp.gain(head))[0][0]) if start is None else int(start * RATE)
    last = int(np.nonzero(level > top * dsp.gain(tail))[0][-1])
    audio = audio[max(0, first - int(0.005 * RATE)):last + int(0.04 * RATE)]
    if most:
        audio = audio[:int(most * RATE)]
    return dsp.fade(audio, 0.003, min(0.25, len(audio) / RATE * 0.3))


def even(audio, lufs=-18.0):
    return dsp.as_frames(audio) * dsp.gain(lufs - dsp.peak_loudness(audio))


def decay(audio, seconds, hold=0.0):
    time = np.maximum(0, np.arange(len(audio)) / RATE - hold)
    return dsp.as_frames(audio) * np.exp(-time / seconds)[:, None]


def grit(audio, drive=5.0, low=220.0, high=3800.0):
    """Overtones of a deep sound, so that it can be heard on small speakers too."""
    level = np.abs(audio).max() + 1e-9
    return dsp.lowpass(dsp.highpass(dsp.saturate(audio / level, drive), low, 3), high, 2) * level


def huge(audio, body=-7.0, octave=-10.0):
    """A deep creature made readable: its overtones plus a copy an octave up."""
    audio = even(audio)
    return layer((audio, 0, 0), (even(grit(audio)), body, 0), (even(dsp.highpass(dsp.pitch(audio, 12), 250)), octave, 0))


def thump(frequency=62.0, seconds=0.35, drop=1.8, drive=2.0):
    time = np.arange(int(seconds * RATE)) / RATE
    sweep = frequency * (1 + drop * np.exp(-time * 38))
    wave = np.sin(2 * np.pi * np.cumsum(sweep) / RATE) * np.exp(-time * 4.2 / seconds)
    return dsp.fade(np.tanh(wave * drive), 0.0008, 0.03)


def noise(seconds, low, high, seed=0):
    return dsp.lowpass(dsp.highpass(np.random.default_rng(seed).standard_normal((int(seconds * RATE), 1)), low), high)


def chain(key, numbers, overlap=1.2, stereo=False):
    """Joins takes in a ring with long crossfades: a longer loop that never repeats after a few seconds."""
    takes = [raw(key, n) if stereo else one(raw(key, n)) for n in numbers]
    takes = [t * dsp.gain(-22.0 - dsp.loudness(t)) for t in takes]
    count = int(overlap * RATE)
    ramp = np.sin(np.linspace(0, np.pi / 2, count))[:, None]
    total = sum(len(t) - count for t in takes)
    ring, at = np.zeros((total, takes[0].shape[1]), dtype=np.float32), 0
    for t in takes:
        t = t.copy()
        t[:count] *= ramp
        t[-count:] *= ramp[::-1]
        np.add.at(ring, (np.arange(at, at + len(t)) % total), t)
        at += len(t) - count
    return ring


def looped(audio, function):
    """Applies a filter or reverb to a loop without breaking its seam."""
    three = function(np.concatenate([audio, audio, audio]))
    return three[len(audio):2 * len(audio)]


def steps(key, count=6, low=70.0, high=14000.0, length=0.42, gap=0.25):
    """Cuts separate footsteps out of the walks and keeps the most typical ones."""
    found = []
    for path in sorted(glob.glob(os.path.join(dsp.RAW, key + "_*.mp3"))):
        audio = dsp.lowpass(dsp.highpass(one(dsp.decode(path)), low), high)
        starts = dsp.onsets(audio, gap)
        for i, start in enumerate(starts):
            start = max(0, start - int(0.012 * RATE))
            end = min(len(audio), start + int(length * RATE), starts[i + 1] - int(0.02 * RATE) if i + 1 < len(starts) else len(audio))
            if end - start > 0.16 * RATE:
                step = dsp.fade(audio[start:end], 0.003, 0.12)
                found.append((dsp.peak_loudness(step), dsp.centroid(step), step))
    loud, bright = np.median([f[0] for f in found]), np.median([f[1] for f in found])
    found.sort(key=lambda f: abs(f[0] - loud) / 6 + abs(np.log2(f[1] / bright)))
    return [f[2] for f in found[:count]]


def vary(sounds, count):
    """More variants by small changes of pitch and brightness."""
    result = list(sounds)
    for i in range(count - len(sounds)):
        source = sounds[i % len(sounds)]
        result.append(dsp.shelf(dsp.pitch(source, (-0.8, 0.7, -1.4, 1.2)[i % 4]), 2500, (-2.0, 1.5, 1.0, -1.5)[i % 4]))
    return result


def notes(*items, instrument="harp", wet=0.35, seconds=2.2):
    """Short tuned cue: (midi, start, velocity) on a real instrument, in a hall."""
    dry = layer(*[(play.ring(instrument, midi, velocity, seconds), 0, at) for midi, at, velocity in items])
    return dsp.reverb(dry, HALL, wet)


def drops(*items):
    return layer(*[(play.bubble(f, d, 0.55), g, at) for f, d, g, at in items])


def tail(audio, impulse=ROOM, wet=0.2):
    return dsp.fade(dsp.reverb(audio, impulse, wet), 0.0, 0.3)


def takes(key, numbers=(1, 2, 3, 4), **options):
    return [cut(key, n, **options) for n in numbers]


# --- Recipes: id -> list of variants ----------------------------------------

def footstep_sand(): return steps("footstep_sand_b", 8, 80, 10000)
def footstep_rock(): return steps("footstep_rock", 8, 90, 11000, 0.34)
def footstep_metal(): return steps("footstep_metal", 8, 80, 12000, 0.45)
def footstep_wood(): return steps("footstep_wood", 8, 70, 9000, 0.36)
def footstep_wade(): return steps("footstep_wade", 8, 110, 12000, 0.55, 0.3)


def jump(): return [layer((even(a), 0, 0), (even(thump(80, 0.12)), -16, 0)) for a in takes("jump", most=0.5)]
def land_soft(): return [layer((even(a), 0, 0), (even(s), -7, 0.004)) for a, s in zip(takes("land_soft", most=0.6), steps("footstep_sand_b", 4))]
def land_hard(): return [layer((even(a), 0, 0), (even(thump(58, 0.3)), -7, 0)) for a in takes("land_hard")]
def water_enter_light(): return vary(takes("water_enter_light"), 5)


def water_enter_heavy():
    return [layer((even(a), 0, 0), (even(thump(46, 0.55, 1.2)), -6, 0.01)) for a in takes("water_enter_heavy", stereo=True)]


def water_exit(): return takes("water_exit", stereo=True)
def surf_start(): return takes("surf_start", (2, 3, 4), stereo=True)
def surf_loop(): return [chain("surf_loop", (1, 3, 4), 1.6, True)]
def swim_stroke(): return vary([dsp.highpass(a, 60) for a in takes("swim_stroke", tail=-36)], 6)


def swim_fast_loop():
    ring = chain("swim_fast_loop", (1, 4, 3), 1.4, True)
    return [looped(ring, lambda a: layer((dsp.highpass(a, 45), 0, 0), (grit(a, 3.0, 300, 2600), -9, 0)))]


def dash():
    bodies = [huge(a, -4, -8) for a in takes("dash", (1, 2, 4))]
    return [layer((b, 0, 0), (even(dsp.lowpass(cut("launch", n, most=0.7, stereo=True), 2600)), -7, 0)) for b, n in zip(bodies, (3, 4, 3))]


def launch(): return [layer((even(a), 0, 0), (even(thump(50, 0.5)), -7, 0)) for a in takes("launch", stereo=True)]


def stamina_empty():
    """The water lets go: a sinking drip and a breath of falling water."""
    fall = even(dsp.lowpass(cut("shield_down", 3, stereo=True), 3000))
    return [dsp.fade(layer((fall, -4, 0), (drops((330, 0.09, -8, 0.0), (247, 0.11, -9, 0.13), (175, 0.14, -9, 0.27)), 0, 0)), 0, 0.3)]


def stamina_ready():
    return [tail(layer((drops((392, 0.05, -10, 0), (587, 0.05, -9, 0.07), (880, 0.06, -10, 0.14)), 0, 0),
                       (notes((74, 0, 0.35), (81, 0.09, 0.4)), -4, 0.05)), HALL, 0.15)]


def hurt(who):
    return [layer((even(p), 0, 0), (even(v), 1, 0.03)) for p, v in zip(takes("body_punch"), takes("grunt_" + who))]


def hurt_heavy(who):
    return [layer((even(dsp.pitch(p, -3)), 0, 0), (even(thump(55, 0.35)), -5, 0), (even(v), 1, 0.04)) for p, v in
            zip(takes("body_punch"), takes("cry_" + who))]


def death(who, numbers):
    sink = even(dsp.lowpass(cut("water_enter_heavy", 1, stereo=True), 700))
    return [tail(layer((even(cut("death_" + who, n)), 0, 0), (sink, -9, 0.35), (play.play("bass", 38, 1.6, 0.4, 0.3, 0.8), -6, 0.2)), HALL, 0.25) for n in numbers]


def player_hurt(): return hurt("female")
def player_hurt_heavy(): return hurt_heavy("female")
def player_death(): return death("female", (1, 2, 4))
def player_hurt__protagonist_male(): return hurt("male")
def player_hurt_heavy__protagonist_male(): return hurt_heavy("male")
def player_death__protagonist_male(): return death("male", (2, 3))


def heal():
    chord = notes((62, 0, 0.4), (69, 0.09, 0.45), (74, 0.18, 0.5), (78, 0.27, 0.5), (81, 0.36, 0.55), wet=0.5)
    return [layer((even(dsp.lowpass(cut("heal_shimmer", n, stereo=True), 9000)), -7, 0), (even(chord), -1, 0),
                  (even(play.choir(74, 0.9, "oo", 0.4, 0.9)), -9, 0.1)) for n in (4, 2)]


# Abilities. The hero's own sounds keep one character, so only the best takes are used.
def hydro_shot_fire():
    return [layer((even(a), 0, 0), (even(thump(95, 0.16, 2.2)), -8, 0), (even(decay(noise(0.12, 1800, 9000, n), 0.03)), -14, 0))
            for n, a in enumerate(takes("hydro_shot_fire", (1, 2, 4)))]


def hydro_shot_impact():
    splash = takes("water_enter_light", (1, 2, 3, 4), most=0.6)
    return [layer((even(a), 0, 0), (even(s), -3, 0.012), (even(thump(75, 0.2)), -7, 0)) for a, s in zip(takes("hydro_shot_impact", (1, 4, 3, 1)), splash)]


def hydro_shot_impact_armor():
    clang = takes("lever_pull", (1, 2, 3), most=0.35)
    return [layer((even(a), 0, 0), (even(c), -8, 0), (even(thump(90, 0.14)), -9, 0)) for a, c in zip(takes("hydro_shot_impact_armor", (1, 3, 4)), clang)]


def blade_swing():
    spray = [dsp.highpass(cut("surf_start", n, start=0.0, most=0.4), 1200) for n in (1, 2, 4)]
    return vary([layer((even(a), 0, 0), (even(s), -9, 0.01)) for a, s in zip(takes("blade_swing", (1, 2, 3)), spray)], 4)


def blade_hit_flesh():
    """Soft and wet: the edge is dulled and the weight comes from below."""
    blades = [dsp.lowpass(a, 3600) for a in takes("blade_hit_flesh", (1, 2, 3))]
    wet = takes("hydro_shot_impact", (1, 3, 4), most=0.5)
    body = [dsp.pitch(p, 1.5) for p in takes("body_punch", (1, 3, 2))]
    return vary([layer((even(b), -4, 0), (even(w), -4, 0.005), (even(p), 0, 0)) for b, w, p in zip(blades, wet, body)], 5)


def blade_hit_armor():
    ring = takes("hydro_shot_impact_armor", (4, 3, 4, 1), most=0.5)
    return vary([layer((even(dsp.shelf(a, 7000, -4)), 0, 0), (even(r), -7, 0), (even(thump(130, 0.09)), -10, 0)) for a, r in zip(takes("blade_hit_armor"), ring)], 5)


def shield_up():
    """A curtain of water pulled tight until it hums on the hero's note, D."""
    hum = play.glass(38, 0.9, 0.35, 0.7) + play.glass(50, 0.9, 0.45, 0.7) * 0.7
    return [layer((even(cut("shield_up_b", n, stereo=True)), 0, 0), (even(dsp.shelf(cut("shield_up", 3, stereo=True), 1500, 4)), -8, 0), (even(hum), -8, 0.05)) for n in (1, 2, 3)]


def shield_loop():
    ring = looped(chain("shield_loop", (1, 4), 1.4, True), lambda a: layer((a, 0, 0), (grit(a, 4, 180, 2200), -7, 0)))
    count, time = len(ring), np.arange(len(ring)) / RATE
    # Whole numbers of cycles, so the resonance also closes on itself.
    hum = np.zeros((count, 2), dtype=np.float32)
    for side, beat in enumerate((3, 4)):
        for note, level in ((50, 1.0), (57, 0.45), (62, 0.3), (74, 0.08)):
            cycles = round(play.hertz(note) * count / RATE)
            hum[:, side] += level * np.sin(2 * np.pi * cycles * time * RATE / count) * (1 + 0.35 * np.sin(2 * np.pi * beat * time * RATE / count + note))
    trickle = looped(chain("surf_loop", (3,), 2.0, True)[:count], lambda a: dsp.highpass(a, 2500)) if count <= 8 * RATE else None
    parts = [(ring, 0, 0), (even(hum, -26), 0, 0)]
    if trickle is not None:
        parts.append((even(trickle, -36), 0, 0))
    return [layer(*parts)]


def shield_block():
    ping = play.glass(62, 0.25, 0.004, 0.5)
    return [layer((huge(a, -5, -9), 0, 0), (even(s), -7, 0), (even(ping), -13, 0)) for a, s in
            zip(takes("shield_block", (2, 3, 4)), takes("hydro_shot_impact", (3, 4, 1), stereo=True))]


def shield_break(): return [layer((even(a), 0, 0), (even(thump(60, 0.4)), -6, 0), (even(s), -7, 0.02)) for a, s in
                            zip(takes("shield_break", (2, 3, 4), stereo=True), takes("water_enter_heavy", (1, 2, 3), stereo=True, most=1.2))]
def shield_down(): return takes("shield_down_b", (1, 3, 2), stereo=True)
def vortex_cast(): return [layer((even(a), 0, 0), (even(grit(a)), -9, 0)) for a in takes("vortex_cast", (1, 2, 3), stereo=True)]
def vortex_loop(): return [looped(chain("vortex_loop", (1, 2, 3), 1.6), lambda a: layer((dsp.highpass(a, 40), 0, 0), (grit(a, 3, 250, 3000), -10, 0)))]
def vortex_end(): return [layer((even(a), 0, 0), (even(s), -3, 0.04)) for a, s in zip(takes("vortex_end", (1, 2, 3)), takes("water_enter_heavy", (2, 3, 4), most=1.4))]
def grasp_cast(): return takes("grasp_cast", (1, 2, 3))
def grasp_loop(): return [looped(chain("grasp_loop", (1, 2, 3), 1.2), lambda a: layer((dsp.highpass(a, 60), 0, 0), (grit(a, 3, 300, 3000), -10, 0)))]
def grasp_throw(): return [layer((even(a), 0, 0), (even(thump(70, 0.3)), -7, 0)) for a in takes("grasp_throw", (1, 2, 3))]


def ability_denied():
    """A dull, muffled refusal: the water will not answer."""
    return [layer((even(dsp.lowpass(cut("body_punch", n), 700)), 0, 0), (drops((196, 0.06, -6, 0.0), (165, 0.08, -6, 0.09)), 0, 0)) for n in (1, 3)]


def ability_unlock():
    """The sea remembers: swell, then the first notes of the main theme over an open chord."""
    rise = layer(*[(play.play("cello", m, 3.0, 0.6, 0.9, 1.4), -4, 0.0) for m in (38, 45, 50)],
                 *[(play.choir(m, 2.6, "oo", 1.0, 1.5, to_vowel="ah"), -3, 0.3) for m in (62, 69, 74)])
    motif = layer(*[(play.ring("harp", m, 0.7), 0, t) for m, t in ((62, 0.9), (69, 1.25), (72, 1.6), (71, 1.78), (69, 1.96), (74, 2.35))],
                  (play.ring("glock", 86, 0.5), -8, 2.35), (play.drum("cymbal", 1, 0.5), -8, 0.9), (play.drum("bass_drum", 7, 0.8), -5, 0.9))
    return [dsp.fade(dsp.reverb(layer((even(cut("unlock_swell", 1, stereo=True)), -8, 0), (even(rise), -3, 0), (even(motif), 0, 0)), HALL, 0.3), 0, 1.0)]


# Impacts. Layered over the sound of the weapon, one for each weight of a blow.
def slap(n, most=0.45):
    """A palm of water: the bright front of a splash and nothing after it."""
    return decay(dsp.highpass(cut("water_enter_light", n, most=most), 300), 0.16)


def hit_light(): return vary([layer((even(slap(n, 0.3)), 0, 0), (even(dsp.pitch(cut("body_punch", n, most=0.3), 3)), -3, 0)) for n in (1, 2, 3)], 4)


def hit_heavy():
    return [layer((even(slap(n)), -1, 0.004), (even(cut("body_punch", n)), 0, 0), (even(thump(58, 0.3)), -3, 0), (even(cut("hydro_shot_impact", m, most=0.5)), -6, 0.01))
            for n, m in ((1, 3), (2, 4), (4, 1))]


def hit_finisher():
    return [layer((even(cut("water_enter_heavy", n, most=1.3)), -2, 0.015), (even(cut("body_punch", n)), -1, 0), (even(thump(44, 0.6, 1.6, 3)), 0, 0),
                  (even(decay(dsp.pitch(cut("explosion", n, head=-12, most=0.7), 3), 0.16)), -6, 0)) for n in (1, 2, 3)]


def player_hit():
    """What the hero feels: a dull blow close to the ear, a gasp of water, a short ring."""
    ring = play.glass(74, 0.4, 0.01, 0.5)
    return [layer((even(dsp.lowpass(dsp.pitch(cut("body_punch", n), -2), 2600)), 0, 0), (even(thump(66, 0.3, 1.5, 3)), -2, 0), (even(slap(n)), -5, 0.006),
                  (even(ring), -17, 0.01)) for n in (1, 2, 3)]


def dodge_warning():
    """Rises and snaps, so that it is never taken for a hit: now is the time to move."""
    time = np.arange(int(0.22 * RATE)) / RATE
    rise = np.sin(2 * np.pi * np.cumsum(700 + 1500 * (time / 0.22) ** 1.6) / RATE) * (time / 0.22) ** 1.5
    rise = dsp.fade(rise[:, None].astype(np.float32), 0.01, 0.02)
    return [one(layer((even(rise), -9, 0), (even(notes((86, 0.16, 0.8), (93, 0.17, 0.75), instrument="glock", wet=0.2, seconds=0.7)), 0, 0),
                      (even(decay(noise(0.1, 3500, 12000, 4), 0.02)), -12, 0.16)))]


def dodge_perfect():
    """The blow goes by and time stretches: a breath drawn in, then a clear chord."""
    rush = even(dsp.highpass(cut("bullet_whiz", 2), 400))
    fall = even(dsp.lowpass(dsp.pitch(cut("water_exit", 2, most=0.8), -5), 3000))
    return [layer((rush, -4, 0), (fall, -5, 0.02), (even(notes((74, 0.02, 0.6), (81, 0.05, 0.65), (86, 0.08, 0.6), wet=0.6, seconds=1.4)), 0, 0), (even(thump(48, 0.45, 0.8)), -6, 0))]


# The super jump.
def super_charge():
    """The sea is drawn in: a whirl that climbs for as long as the charge lasts."""
    whirl = one(cut("vortex_cast", 2, start=0.0, most=1.6))
    count = int(0.95 * RATE)
    steps_up = np.cumsum(np.linspace(0.75, 2.1, count))
    bent = np.interp(steps_up, np.arange(len(whirl)), whirl[:, 0], right=0.0)[:, None]
    swell = np.linspace(0.12, 1.0, count)[:, None] ** 1.4
    time = np.arange(count) / RATE
    tone = np.sin(2 * np.pi * np.cumsum(73 * 2 ** (time / 0.8)) / RATE)[:, None] * swell
    air = noise(0.95, 900, 7000, 8) * swell ** 2
    return [dsp.fade(layer((even(bent * swell), 0, 0), (even(np.tanh(tone * 2)), -7, 0), (even(air), -13, 0)), 0.02, 0.05)]


def super_launch():
    return [layer((huge(cut("launch", n, stereo=True), -4, -8), 0, 0), (even(thump(40, 0.9, 2.2, 3)), 0, 0), (even(decay(cut("explosion", n, head=-12, most=1.4), 0.3)), -5, 0),
                  (even(dsp.lowpass(cut("boss_lunge", n, most=1.4), 2500)), -7, 0.02)) for n in (1, 2)]


def super_breach():
    """The surface breaks: a wall of water stands up, then comes down as rain."""
    rain = [dsp.fade(chain("surf_loop", (n,), 1.0, True)[:int(2.6 * RATE)], 0.5, 1.6) for n in (3, 4)]
    return [layer((even(cut("water_enter_heavy", n, stereo=True)), 0, 0), (even(cut("explosion", n, head=-12, most=1.6)), -6, 0), (even(thump(36, 1.0, 1.2, 3)), -2, 0),
                  (even(cut("water_exit", n, stereo=True)), -4, 0.03), (even(dsp.highpass(r, 500)), -8, 0.2)) for n, r in zip((1, 3), rain)]


# The Leviathan Surge.
def surge_cast():
    whirl = one(cut("vortex_cast", 3, start=0.0, most=0.9))
    swell = np.linspace(0.15, 1.0, len(whirl))[:, None]
    return [layer((even(whirl * swell), 0, 0), (even(dsp.lowpass(dsp.pitch(cut("boss_lunge_warn", 2, most=1.0), 4), 3500)), -6, 0))]


def surge_roar():
    """The serpent of water: the leviathan's voice an octave up, inside a rushing river."""
    river = dsp.fade(chain("vortex_loop", (1, 2), 1.2)[:int(2.4 * RATE)], 0.03, 1.2)
    return [deep(layer((huge(dsp.pitch(cut("boss_roar", n, most=2.4), 5), -4, -8), 0, 0), (even(river), -3, 0), (even(cut("water_enter_heavy", n, most=1.6)), -3, 0),
                       (even(thump(38, 0.9, 1.4, 3)), -3, 0)), 0.18) for n in (4, 2)]


def surge_hit(): return [deep(layer((even(cut("water_enter_heavy", n, most=1.4)), 0, 0), (even(cut("body_punch", n)), -4, 0), (even(thump(42, 0.7, 1.4, 3)), -1, 0)), 0.15) for n in (2, 3, 4)]


# Enemies.
def razorfin_swim_loop():
    """Water dragged along a flank, one push for every beat of the tail."""
    flow = chain("swim_fast_loop", (1, 4), 1.4)
    beats = round(len(flow) / RATE * 1.7)
    time = np.arange(len(flow)) / len(flow)
    push = (0.5 + 0.5 * np.cos(2 * np.pi * beats * time)) ** 2
    throat = looped(flow, lambda a: grit(dsp.pitch(a, -7)[:len(a)] if len(dsp.pitch(a, -7)) >= len(a) else a, 4, 120, 1600))[:len(flow)]
    return [layer((flow * (0.3 + 0.9 * push)[:, None], 0, 0), (even(throat * push[:, None], -26), 0, 0))]


def razorfin_swish():
    return [layer((even(dsp.pitch(cut("swim_stroke", n, tail=-36), -4)), 0, 0), (even(dsp.lowpass(cut("dash", m, most=0.6), 1800)), -5, 0)) for n, m in ((1, 1), (2, 2), (3, 4), (4, 1))]


def razorfin_lunge():
    """It shoots forward: a hard kick of the tail and water torn open."""
    return [layer((huge(cut("dash", m, most=0.9), -4, -7), 0, 0), (even(dsp.pitch(cut("boss_lunge", n, most=0.9), 7)), -2, 0), (even(thump(70, 0.3, 1.6)), -5, 0)) for n, m in ((1, 1), (2, 2), (4, 4))]


def razorfin_idle(): return takes("razorfin_idle_b")
def razorfin_charge(): return [layer((even(a), 0, 0), (even(s), -8, 0)) for a, s in zip(takes("razorfin_charge"), takes("swim_stroke"))]


def razorfin_bite():
    return [layer((even(dsp.shelf(a, 5000, -4)), 0, 0), (even(dsp.pitch(b, 7)), -6, 0), (even(thump(120, 0.1)), -9, 0)) for a, b in
            zip(takes("razorfin_bite"), takes("boss_bite", most=0.5))]


def razorfin_hurt(): return takes("razorfin_hurt")
def razorfin_death(): return takes("razorfin_death")


def rifle_fire():
    """Built from the recorded shot plus a sharp crack, a chest thump and a concrete tail."""
    result = []
    for n in range(4):
        crack = decay(noise(0.10, 1200, 13000, n), 0.012)
        blast = decay(dsp.pitch(cut("explosion", n + 1, head=-12, most=0.5), 7), 0.07)
        shot = layer((even(crack), -1, 0), (even(blast), 0, 0), (even(cut("rifle_fire", n + 1)), -4, 0), (even(thump(110, 0.12, 2.5)), -5, 0))
        result.append(one(tail(dsp.saturate(shot * 1.2, 1.6), ROOM, 0.3)))
    return result


def bullet_impact(): return vary(takes("bullet_impact"), 5)
def bullet_whiz(): return takes("bullet_whiz")
def operative_alert(): return takes("operative_alert")
def operative_hurt(): return takes("operative_hurt")
def operative_death(): return takes("operative_death")


def drone_hum_loop():
    """Four rotors that beat against each other, over the recorded hover."""
    hover = chain("drone_hum_loop_b", (1, 2), 1.0)
    time = np.arange(len(hover)) / len(hover)
    rotors = np.zeros(len(hover))
    for number, speed in enumerate((88.0, 91.0, 93.5, 97.0)):
        cycles = round(speed * len(hover) / RATE)
        for harmonic in range(1, 13):
            rotors += harmonic ** -0.9 * np.sin(2 * np.pi * cycles * harmonic * time + number * harmonic * 1.7)
    rotors = looped(rotors[:, None], lambda a: dsp.lowpass(a, 1500))
    return [layer((even(hover, -26), 0, 0), (even(rotors, -28), 0, 0))]


def drone_alert(): return [dsp.shelf(a, 4500, -5) for a in takes("drone_alert")]
def drone_charge(): return [dsp.shelf(dsp.shelf(a, 4500, -4), 500, 5, False) for a in takes("drone_charge", (2, 3))]
def drone_fire(): return [layer((even(dsp.shelf(a, 5000, -4)), 0, 0), (even(thump(140, 0.16, 2.5)), -7, 0)) for a in takes("drone_fire", (1, 2, 3))]


def drone_hurt():
    clang = takes("hydro_shot_impact_armor", (1, 3, 4), most=0.4)
    return [layer((even(dsp.shelf(a, 5000, -5)), -2, 0), (even(dsp.pitch(c, 3)), -3, 0)) for a, c in zip(takes("drone_hurt", (1, 2, 4)), clang)]


def drone_explode(): return [layer((even(dsp.shelf(a, 6000, -3)), 0, 0), (even(thump(52, 0.5)), -5, 0.01)) for a in takes("drone_explode", (1, 2, 3))]


# The leviathan. Deep takes get overtones, and all of it shares one great space.
def deep(audio, wet=0.22):
    return one(dsp.fade(dsp.reverb(audio, HALL, wet), 0, 0.6))


def boss_roar():
    snarl = [dsp.lowpass(dsp.pitch(cut("razorfin_death", n), -15), 3000) for n in (2, 1, 4)]
    return [deep(layer((huge(a, -3, -6), 0, 0), (even(s), -8, 0.25))) for a, s in zip(takes("boss_roar", (4, 2, 3)), snarl)]


def boss_lunge_warn(): return [deep(huge(a, -4, -7)) for a in takes("boss_lunge_warn", (2, 1, 3))]
def boss_lunge(): return [deep(layer((huge(a, -5, -8), 0, 0), (even(cut("swim_fast_loop", n, most=1.8)), -6, 0)), 0.15) for n, a in enumerate(takes("boss_lunge", (1, 2, 4)), 1)]
def boss_bite(): return [deep(layer((even(a), 0, 0), (even(thump(44, 0.45)), -4, 0.02)), 0.18) for a in takes("boss_bite")]
def boss_tail_warn(): return [deep(huge(a, -4, -7)) for a in takes("boss_tail_warn", (3, 2, 4))]
def boss_tail(): return [deep(layer((even(a), 0, 0), (even(grit(a)), -9, 0), (even(thump(40, 0.6)), -7, 0.12)), 0.18) for a in takes("boss_tail", (1, 2, 4))]
def boss_orb_fire(): return [deep(layer((even(a), 0, 0), (even(thump(60, 0.4)), -8, 0))) for a in takes("boss_orb_fire", (1, 2, 3))]
def boss_orb_burst(): return [deep(layer((huge(a, -4, -8), 0, 0), (even(cut("hydro_shot_impact", s, most=0.7)), -9, 0))) for a, s in zip(takes("boss_orb_burst", (1, 2, 3)), (1, 3, 4))]
def boss_beam_warn(): return [deep(layer((even(cut("boss_beam_warn", h)), -4, 0), (huge(cut("boss_beam_warn", l)), 0, 0))) for h, l in ((4, 1), (2, 3))]


def boss_beam_loop():
    """The song turned into a weapon: the deep beam with a torn, singing edge."""
    ring = chain("boss_beam_loop", (1, 2, 3), 1.4)
    edge = chain("vortex_loop", (1, 2), 1.4)
    edge = np.resize(edge, (len(ring), 1)) if len(edge) < len(ring) else edge[:len(ring)]
    edge = dsp.seamless(np.concatenate([edge, edge[:RATE]]), 1.0)[:len(ring)]
    return [looped(ring, lambda a: layer((a, 0, 0), (even(grit(a, 8, 250, 5000)), -9, 0)))[:len(edge)] + dsp.highpass(even(edge, -34), 900)]


def boss_stunned(): return [deep(huge(a, -4, -7)) for a in takes("boss_stunned", (1, 2, 3))]
def boss_hurt(): return [deep(layer((even(a), 0, 0), (even(dsp.lowpass(dsp.pitch(a, -12), 600)), -4, 0))) for a in takes("boss_hurt", (3, 2, 1, 4))]
def boss_pylon_break(): return [deep(layer((even(a), 0, 0), (even(thump(38, 0.9, 1.0)), -5, 0.03)), 0.2) for a in takes("boss_pylon_break", (1, 3, 4))]


def boss_phase():
    return [deep(layer((even(a), 0, 0), (huge(r, -3, -8), -1, 0.1), (even(thump(36, 1.2, 0.8)), -7, 0)), 0.28) for a, r in
            zip(takes("boss_phase", (2, 4, 1)), takes("boss_roar", (4, 1, 2)))]


def boss_freed(): return [deep(huge(a, -5, -6), 0.45) for a in takes("boss_freed", (3, 1))]


# World.
def beacon_loop(): return [looped(chain("beacon_loop", (1, 4), 1.4), lambda a: layer((a, 0, 0), (grit(a, 4, 180, 2600), -6, 0)))]
def beacon_shutdown(): return takes("beacon_shutdown", (2, 3, 4))
def door_open(): return takes("door_open", (2, 3, 4))
def door_close(): return takes("door_close", (1, 2, 4))
def valve_turn(): return takes("valve_turn", (1, 2, 3))
def lever_pull(): return takes("lever_pull", (1, 2, 4))


def pickup_health():
    return [layer((drops((523, 0.05, -9, 0), (784, 0.05, -10, 0.08)), 0, 0), (even(notes((69, 0.03, 0.5), (74, 0.12, 0.55), (78, 0.21, 0.6))), 0, 0),
                  (even(dsp.lowpass(cut("heal_shimmer", 2, stereo=True), 8000)), -12, 0))]


def pickup_stamina():
    return [layer((drops((392, 0.05, -8, 0), (587, 0.05, -8, 0.06), (880, 0.05, -9, 0.12)), 0, 0),
                  (even(notes((62, 0.0, 0.5), (69, 0.09, 0.6), instrument="marimba")), 0, 0))]


def pickup_collectible():
    return [layer((even(notes((74, 0, 0.6), (81, 0.16, 0.65), (84, 0.32, 0.55), (83, 0.42, 0.55), (81, 0.54, 0.6), wet=0.5)), 0, 0),
                  (even(notes((86, 0.0, 0.4), (93, 0.54, 0.45), instrument="glock", wet=0.5)), -9, 0), (drops((698, 0.06, -12, 0),), 0, 0))]


def thunder():
    return [dsp.fade(even(a), 0.005, 2.5) for a in takes("thunder")]


def explosion():
    return [dsp.fade(dsp.reverb(layer((even(a), 0, 0), (even(thump(40, 0.9, 1.4, 3)), -4, 0)), HALL, 0.12), 0, 0.6) for a in takes("explosion")]


def metal_groan(): return [one(tail(layer((even(a), 0, 0), (even(grit(a, 3, 300, 3500)), -8, 0)), HALL, 0.3)) for a in takes("metal_groan")]
def alarm_loop(): return [looped(chain("alarm_loop", (1,), 0.4), lambda a: dsp.reverb(dsp.lowpass(a, 3500), ROOM, 0.35)[:len(a)])]
def crystal_shatter(): return [layer((even(dsp.shelf(a, 6500, -4)), 0, 0), (even(thump(70, 0.3)), -8, 0)) for a in takes("crystal_shatter", (1, 3, 4))]


def console_beep():
    """An old terminal accepting input: a relay, then a worn little speaker."""
    result = []
    for first, second in ((988, 1319), (880, 1175), (988, 880)):
        voice = np.zeros((int(0.34 * RATE), 1), dtype=np.float32)
        for note, at in ((first, 0.05), (second, 0.15)):
            time = np.arange(int(0.12 * RATE)) / RATE
            wave = np.tanh(3 * np.sin(2 * np.pi * note * time + 1.4 * np.sin(2 * np.pi * note * 2.01 * time) * np.exp(-time * 40))) * np.exp(-time * 14)
            voice[int(at * RATE):int(at * RATE) + len(wave), 0] += dsp.fade(wave, 0.002, 0.03)[:, 0]
        speaker = dsp.lowpass(dsp.highpass(voice, 700, 3), 2600, 3)
        relay = even(dsp.highpass(cut("lever_pull", 3, most=0.06), 1500))
        result.append(one(tail(layer((even(speaker), 0, 0), (relay, -6, 0), (even(cut("console_beep", 2, most=0.5)), -14, 0)), ROOM, 0.25)))
    return result


def pump_loop(): return [looped(chain("pump_loop", (1, 3, 4), 1.4), lambda a: layer((a, 0, 0), (grit(a, 3, 250, 3000), -9, 0)))]


def checkpoint():
    return [layer((even(notes((50, 0, 0.5), (62, 0.02, 0.55), (69, 0.2, 0.6), (74, 0.42, 0.65), wet=0.5)), 0, 0),
                  (even(play.choir(62, 1.2, "oo", 0.4, 1.4) + play.choir(69, 1.2, "oo", 0.5, 1.4)), -7, 0.05),
                  (even(cut("water_exit", 1, stereo=True, most=0.8)), -14, 0))]


# Interface: wood, string and water, never a tone generator.
def ui_move(): return [layer((play.ring("marimba", m, 0.35, 0.5), 0, 0), (play.bubble(f, 0.03, 0.4, 0.12), -14, 0)) for m, f in ((74, 900), (74, 1000), (72, 850))]
def ui_confirm(): return [layer((notes((74, 0, 0.55), (81, 0.07, 0.6), wet=0.2, seconds=1.1), 0, 0), (drops((587, 0.05, -12, 0.0),), 0, 0))]
def ui_back(): return [layer((notes((81, 0, 0.4), (74, 0.07, 0.45), wet=0.2, seconds=0.9), 0, 0), (drops((294, 0.07, -12, 0.03),), 0, 0))]


def ui_pause():
    """Ducking under the surface."""
    dunk = dsp.lowpass(cut("water_enter_light", 2, stereo=True, most=0.7), 1400)
    return [layer((even(dunk), -2, 0), (notes((50, 0.0, 0.5), (57, 0.05, 0.45), wet=0.35, seconds=1.6), 0, 0))]


def ui_objective():
    return [layer((notes((62, 0, 0.5), (69, 0.18, 0.6), (74, 0.36, 0.6), wet=0.5), 0, 0), (notes((86, 0.36, 0.4), instrument="glock", wet=0.5), -8, 0),
                  (play.play("horn", 50, 0.9, 0.4, 0.15, 0.8), -7, 0))]


def ui_low_health():
    beat = dsp.lowpass(layer((thump(56, 0.28, 0.9), 0, 0), (thump(50, 0.34, 0.8), -3, 0.24)), 900)
    return [layer((even(beat), 0, 0), (even(play.play("bass", 38, 0.7, 0.4, 0.15, 0.4)), -9, 0))]


LOOPS = ("razorfin_swim_loop", "surf_loop", "swim_fast_loop", "shield_loop", "vortex_loop", "grasp_loop", "drone_hum_loop", "boss_beam_loop", "beacon_loop", "alarm_loop", "pump_loop")
STEREO = ("dodge_perfect", "super_launch", "super_breach", "water_enter_heavy", "water_exit", "surf_start", "surf_loop", "swim_fast_loop", "dash", "launch", "stamina_empty", "stamina_ready", "player_death",
          "player_death__protagonist_male", "heal", "shield_up", "shield_loop", "shield_block", "shield_break", "shield_down", "vortex_cast", "ability_unlock",
          "pickup_health", "pickup_stamina", "pickup_collectible", "checkpoint", "ui_move", "ui_confirm", "ui_back", "ui_pause", "ui_objective", "ui_low_health")
SINGLE = {"footstep_": True}


def recipes():
    skip = {"slap", "raw", "one", "cut", "even", "decay", "grit", "huge", "thump", "noise", "chain", "looped", "steps", "vary", "notes", "drops", "tail", "takes",
            "hurt", "hurt_heavy", "death", "deep", "recipes", "finish", "match", "main", "layer"}
    return {name: value for name, value in globals().items() if callable(value) and getattr(value, "__module__", "") == __name__ and name not in skip}


def finish(audio, name):
    audio = audio if name in STEREO else one(audio)
    if name in LOOPS:
        audio = looped(audio, lambda a: dsp.highpass(a, 28))
        audio = audio * dsp.gain(LOOP_TARGET - dsp.loudness(audio))
        peak = dsp.true_peak(audio)
        return audio * min(1.0, dsp.gain(CEILING) / peak)
    audio = dsp.highpass(audio, 28)
    level = dsp.envelope(audio, 0.03)
    end = int(np.nonzero(level > level.max() * dsp.gain(-44))[0][-1]) + 1
    audio = dsp.fade(audio[:end], 0.001, min(0.3, end / RATE * 0.25))
    wanted = TARGET - dsp.peak_loudness(audio)
    allowed = CEILING - dsp.db(dsp.true_peak(audio)) + MOST_LIMITING
    return dsp.limit(audio * dsp.gain(min(wanted, allowed)), CEILING)


def match(sounds):
    """Variants of one event sound equally loud; a take far weaker than the rest is dropped."""
    loud = [dsp.peak_loudness(s) for s in sounds]
    middle = np.median(loud)
    kept = [(s, l) for s, l in zip(sounds, loud) if l > middle - 4.5 or len(sounds) <= 2]
    top = min(l for _, l in kept) + 1.5
    return [s * dsp.gain(min(0.0, top - l)) for s, l in kept]


def main():
    chosen = sys.argv[1:]
    levels = json.load(open(LEVELS)) if os.path.exists(LEVELS) else {}
    folder = os.path.join(dsp.OUT, "sfx")
    os.makedirs(folder, exist_ok=True)
    for name, recipe in recipes().items():
        if chosen and name not in chosen:
            continue
        for old in glob.glob(os.path.join(folder, name + "_[0-9].*")):
            if not old.endswith(".import"):
                os.remove(old)
        levels[name] = {}
        for number, audio in enumerate(match([finish(a, name) for a in recipe()]), 1):
            extension = "wav" if len(audio) < 1.0 * RATE and name not in LOOPS else "ogg"
            path = os.path.join(folder, f"{name}_{number}.{extension}")
            dsp.encode(path, audio, 6)
            levels[name][os.path.basename(path)] = round(dsp.loudness(audio) if name in LOOPS else dsp.peak_loudness(audio), 1)
        with open(LEVELS, "w") as file:
            json.dump(levels, file, indent=1)
        print(name, list(levels[name].values()), f"{len(audio) / RATE:.2f}s", flush=True)


if __name__ == "__main__":
    main()
