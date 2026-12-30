"""Playable instruments for the music and the tonal cues: sampled orchestra (VSCO 2 CE, CC0) and our own synthesis."""
import functools
import json
import os

import numpy as np
from scipy import ndimage, signal

import dsp

RATE = dsp.RATE
LIBRARY = os.path.join(dsp.ROOT, "tools", "downloads", "vsco2ce")
with open(os.path.join(dsp.HERE, "samples.json")) as _file:
    SAMPLES = json.load(_file)


def hertz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


# --- Sampled ----------------------------------------------------------------

@functools.lru_cache(maxsize=16)
def _load(path, start, seconds=12.0):
    audio = dsp.decode(os.path.join(LIBRARY, path))[max(0, start - int(0.004 * RATE)):][:int(seconds * RATE)]
    audio = audio * dsp.gain(-20.0 - dsp.peak_loudness(audio))
    return dsp.fade(audio, 0.002, 0.02)


def _shift(audio, ratio):
    if abs(ratio - 1.0) < 1e-5:
        return audio
    positions = np.arange(int((len(audio) - 1) / ratio)) * ratio
    return np.stack([ndimage.map_coordinates(audio[:, c], [positions], order=3, prefilter=True) for c in range(audio.shape[1])], axis=1)


@functools.lru_cache(maxsize=2000)
def _choose(instrument, midi, velocity):
    choices = SAMPLES[instrument]
    nearest = min(abs(s["midi"] - midi) for s in choices)
    close = [s for s in choices if abs(s["midi"] - midi) <= nearest]
    layers = sorted({s["layer"] for s in close})
    wanted = layers[min(len(layers) - 1, int(velocity * len(layers)))]
    return tuple((s["file"], s["start"], 2.0 ** ((midi - s["tuned"]) / 12.0)) for s in close if s["layer"] == wanted)


@functools.lru_cache(maxsize=60)
def _pitched(path, start, ratio, seconds):
    return _shift(_load(path, start, 9.0)[:int(seconds * ratio * RATE)], ratio).astype(np.float32)


def _sustain(audio, count):
    """Extends a held note by repeating its steady middle with long crossfades."""
    if len(audio) >= count:
        return audio[:count]
    level = dsp.envelope(audio, 0.05)
    steady = np.nonzero(level > level.max() * 0.35)[0]
    first, last = int(steady[0]), int(steady[-1])
    a, b = first + int((last - first) * 0.3), first + int((last - first) * 0.85)
    overlap = max(64, int((b - a) * 0.4))
    ramp = np.sin(np.linspace(0, np.pi / 2, overlap))[:, None]
    result = audio[:b].copy()
    middle = audio[a:b]
    while len(result) < count:
        joined = result[-overlap:] * ramp[::-1] + middle[:overlap] * ramp
        result = np.concatenate([result[:-overlap], joined, middle[overlap:]])
    return result[:count]


_turns = {}


def play(instrument, midi, seconds, velocity=0.7, attack=0.0, release=0.25, sustain=True):
    """A sampled note as stereo. Louder notes use harder recorded layers and are brighter."""
    turn = _turns[instrument] = _turns.get(instrument, 0) + 1
    takes = _choose(instrument, int(round(midi)), round(min(0.99, velocity), 1))
    count = int((seconds + release) * RATE)
    # Short notes only need the beginning of the sample.
    needed = next((limit for limit in (1.5, 3.0, 5.0) if seconds + release < limit), 9.0)
    audio = _pitched(*takes[turn % len(takes)], needed)
    audio = _sustain(audio, count).copy() if sustain else audio[:count].copy()
    if attack > 0:
        size = min(len(audio), int(attack * RATE))
        audio[:size] *= np.sin(np.linspace(0, np.pi / 2, size))[:, None] ** 1.5
    size = min(len(audio), int(release * RATE))
    audio[-size:] *= np.cos(np.linspace(0, np.pi / 2, size))[:, None]
    return audio * (0.25 + 0.75 * velocity) * velocity ** 0.5


def ring(instrument, midi, velocity=0.7, seconds=6.0):
    """A struck or plucked note left to ring."""
    return play(instrument, midi, seconds, velocity, release=0.4, sustain=False)


def drum(kind, index=0, velocity=1.0, tune=0.0, seconds=6.0):
    choices = sorted(SAMPLES[kind], key=lambda s: s["loudness"])
    chosen = choices[index % len(choices)]
    audio = _load(chosen["file"], chosen["start"], seconds)
    if tune:
        audio = _shift(audio, 2.0 ** (tune / 12.0))
    return dsp.fade(audio, 0.0, 0.3) * velocity


# --- Synthesised ------------------------------------------------------------

def _time(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def _harmonics(phase, levels):
    """Sum of level * sin(harmonic * phase) for complex levels (their angle is the start phase), by Horner's rule."""
    turn = np.exp(1j * phase).astype(np.complex64)
    total = np.zeros(len(phase), dtype=np.complex64)
    for level in levels[::-1]:
        total += np.complex64(level)
        total *= turn
    return total.imag


def _shape(seconds, attack, release):
    time = _time(seconds + release)
    rise = np.clip(time / max(attack, 1e-3), 0, 1)
    fall = np.clip((seconds + release - time) / max(release, 1e-3), 0, 1)
    return np.sin(rise * np.pi / 2) ** 2 * np.sin(fall * np.pi / 2) ** 2


def pad(midi, seconds, brightness=0.4, attack=1.2, release=1.6, voices=6, spread=0.12, seed=0):
    """Warm detuned strings-like pad, built from harmonics so it never aliases."""
    generator = np.random.default_rng(seed + int(midi * 7))
    shape = _shape(seconds, attack, release)
    time = np.arange(len(shape)) / RATE
    out = np.zeros((len(shape), 2))
    base = hertz(midi)
    slow = 0.5 + 0.5 * np.sin(2 * np.pi * (0.06 + 0.05 * generator.random()) * time + generator.random() * 6)
    for voice in range(voices):
        detune = (voice / max(1, voices - 1) - 0.5) * 2 * spread
        drift = 0.035 * np.sin(2 * np.pi * (0.11 + 0.17 * generator.random()) * time + generator.random() * 6)
        phase = 2 * np.pi * np.cumsum(base * 2 ** ((detune + drift) / 12)) / RATE + generator.random() * 6
        pan = 0.5 + 0.42 * np.sin(voice * 2.4)
        levels = np.array([harmonic ** -(1.9 - 0.9 * brightness) * np.exp(1j * harmonic * voice) for harmonic in range(1, 13) if base * harmonic < 9000])
        wave = _harmonics(phase, levels[:2]) + (_harmonics(phase, np.concatenate([[0, 0], levels[2:]])) * (0.45 + 0.55 * slow) if len(levels) > 2 else 0)
        out[:, 0] += wave * np.cos(pan * np.pi / 2)
        out[:, 1] += wave * np.sin(pan * np.pi / 2)
    return (out * shape[:, None] * 0.13).astype(np.float32)


VOWELS = {"ah": ((730, 90, 1.0), (1090, 110, 0.5), (2440, 170, 0.22), (3400, 250, 0.12)),
          "oh": ((450, 80, 1.0), (800, 90, 0.42), (2830, 170, 0.09), (3500, 250, 0.05)),
          "oo": ((325, 60, 1.0), (700, 80, 0.2), (2530, 170, 0.04), (3500, 250, 0.02))}


def choir(midi, seconds, vowel="ah", attack=0.7, release=1.2, singers=9, seed=0, to_vowel=None):
    """A wordless choir: many slightly unsteady voices through vocal-tract resonances, with breath."""
    generator = np.random.default_rng(seed + int(midi * 13))
    shape = _shape(seconds, attack, release)
    time = np.arange(len(shape)) / RATE
    out = np.zeros((len(shape), 2))
    base = hertz(midi)
    partials = min(40, int(5000 / base))
    sway = np.linspace(0, 1, len(shape))
    for singer in range(singers):
        vibrato = 0.16 * np.sin(2 * np.pi * (4.7 + 1.1 * generator.random()) * time + generator.random() * 6)
        vibrato *= np.clip((time - 0.3) / 0.8, 0, 1)
        wander = np.interp(time, np.linspace(0, time[-1], 12), generator.normal(0, 0.07, 12))
        frequency = base * 2 ** ((vibrato + wander) / 12)
        phase = 2 * np.pi * np.cumsum(frequency) / RATE + generator.random() * 6
        size = generator.uniform(0.94, 1.08)
        pan = generator.random()
        number = np.arange(1, partials + 1)
        angles = np.exp(1j * generator.uniform(0, 6.283, partials)) * number ** -0.35

        def strength(name):
            return 0.02 + sum(level / (1 + ((base * number - centre * size) / (width * 1.6)) ** 2) for centre, width, level in VOWELS[name])

        wave = _harmonics(phase, strength(vowel) * angles)
        if to_vowel:
            wave = wave * (1 - sway) + _harmonics(phase, strength(to_vowel) * angles) * sway
        late = int(generator.uniform(0, 0.06) * RATE)
        wave = np.concatenate([np.zeros(late), wave])[:len(time)]
        out[:, 0] += wave * np.cos(pan * np.pi / 2)
        out[:, 1] += wave * np.sin(pan * np.pi / 2)
    breath = dsp.lowpass(dsp.highpass(generator.standard_normal((len(time), 2)), 900), 4200) * 0.035
    out = out / singers ** 0.5 + breath
    return (out * shape[:, None] * 0.32).astype(np.float32)


def glass(midi, seconds, attack=0.35, release=1.5, seed=0):
    """Rubbed water glasses: nearly pure partials that beat slowly, with a wet shimmer."""
    generator = np.random.default_rng(seed + int(midi * 5))
    shape = _shape(seconds, attack, release)
    time = np.arange(len(shape)) / RATE
    out = np.zeros((len(shape), 2))
    for ratio, level in ((1.0, 1.0), (2.005, 0.22), (2.99, 0.10), (4.21, 0.05), (5.43, 0.022)):
        for side in (0, 1):
            beat = 1 + 0.25 * np.sin(2 * np.pi * generator.uniform(2.2, 5.0) * time + generator.random() * 6)
            wobble = 0.03 * np.sin(2 * np.pi * generator.uniform(0.3, 0.8) * time + generator.random() * 6)
            phase = 2 * np.pi * np.cumsum(hertz(midi) * ratio * 2 ** (wobble / 12)) / RATE
            out[:, side] += level * beat * np.sin(phase + generator.random() * 6)
    return (out * shape[:, None] * 0.16).astype(np.float32)


def pluck(midi, seconds=3.0, brightness=0.5, damping=0.9965, seed=0):
    """Karplus-Strong string, tuned exactly by resampling."""
    generator = np.random.default_rng(seed + int(midi))
    period = max(8, int(round(RATE / hertz(midi))))
    burst = generator.uniform(-1, 1, period)
    burst = signal.lfilter([1 - (1 - brightness) * 0.85], [1, -(1 - brightness) * 0.85], burst)
    burst -= burst.mean()
    count = int(seconds * RATE)
    excitation = np.zeros(count)
    excitation[:period] = burst
    denominator = np.zeros(period + 2)
    denominator[0], denominator[period], denominator[period + 1] = 1.0, -damping * 0.5, -damping * 0.5
    wave = signal.lfilter([1.0], denominator, excitation)
    wave = _shift(wave[:, None], hertz(midi) * (period + 0.5) / RATE)[:, 0]
    wave /= np.abs(wave).max() + 1e-9
    return dsp.fade(np.stack([wave, np.roll(wave, 13)], axis=1), 0.0005, 0.2) * 0.4


def sub(midi, seconds, attack=0.02, release=0.2, drive=1.6):
    """Round low bass with just enough overtone to be heard on small speakers."""
    shape = _shape(seconds, attack, release)
    phase = 2 * np.pi * hertz(midi) * np.arange(len(shape)) / RATE
    wave = np.tanh(drive * (np.sin(phase) + 0.25 * np.sin(2 * phase) + 0.08 * np.sin(3 * phase))) / np.tanh(drive * 1.2)
    wave = wave * shape * 0.4
    return np.stack([wave, wave], axis=1).astype(np.float32)


def growl(midi, seconds, attack=0.02, release=0.15, cutoff=900.0, seed=0):
    """Dark distorted synth bass whose filter opens and closes, for danger."""
    shape = _shape(seconds, attack, release)
    time = np.arange(len(shape)) / RATE
    out = np.zeros((len(shape), 2))
    for side, detune in enumerate((-0.07, 0.07)):
        phase = np.cumsum(np.full(len(time), hertz(midi) * 2 ** (detune / 12))) / RATE
        wave = signal.sawtooth(2 * np.pi * phase) * 0.6 + signal.square(2 * np.pi * phase * 0.5) * 0.3
        out[:, side] = np.tanh(wave * 2.2)
    dark = dsp.lowpass(out, cutoff * 0.35, 4)
    open_ = dsp.lowpass(out, cutoff, 4)
    sweep = (0.5 + 0.5 * np.exp(-time * 3.0))[:, None]
    return ((dark * (1 - sweep) + open_ * sweep) * shape[:, None] * 0.35).astype(np.float32)


def bubble(frequency, decay=0.05, rise=0.4, seconds=0.35):
    """One water drop: the note of an air bubble closing under the surface."""
    time = _time(seconds)
    sweep = frequency * (1 + rise * np.minimum(time / decay, 4) * 0.25)
    wave = np.sin(2 * np.pi * np.cumsum(sweep) / RATE) * np.exp(-time / decay) * np.minimum(1, time / 0.0015)
    return dsp.fade(np.stack([wave, wave], axis=1).astype(np.float32), 0.0, 0.02)


def swell(seconds, low=200.0, high=5000.0, seed=0, power=2.0):
    """Noise wave that rises and opens, for lifts into a new section."""
    generator = np.random.default_rng(seed)
    count = int(seconds * RATE)
    noise = generator.standard_normal((count, 2)).astype(np.float32)
    rise = np.linspace(0, 1, count)[:, None] ** power
    dark = dsp.lowpass(dsp.highpass(noise, low * 0.5), low * 2.5)
    bright = dsp.lowpass(dsp.highpass(noise, low * 2), high)
    return dsp.fade((dark * (1 - rise) + bright * rise) * rise * 0.25, 0.01, 0.06)
