"""Shared signal helpers for the audio build. Audio is float32, shape (samples, channels), 44.1 kHz."""
import os
import subprocess

import numpy as np
import soundfile
from scipy import signal

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
RAW = os.path.join(ROOT, "temp", "audio", "raw")
OUT = os.path.join(ROOT, "game", "assets", "audio")
RATE = 44100


def db(value):
    return 20.0 * np.log10(max(float(value), 1e-9))


def gain(decibels):
    return 10.0 ** (decibels / 20.0)


def decode(path, channels=2, rate=RATE):
    data, source_rate = soundfile.read(path, dtype="float32", always_2d=True)
    if data.shape[1] != channels:
        data = data.mean(axis=1, keepdims=True) if channels == 1 else np.repeat(data[:, :1], channels, axis=1)
    if source_rate != rate:
        data = signal.resample_poly(data, rate, source_rate, axis=0).astype(np.float32)
    return data


def encode(path, audio, quality=5):
    """Writes .ogg (Vorbis) or .wav (16-bit) depending on the extension."""
    audio = as_frames(audio)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    codec = ["-c:a", "libvorbis", "-q:a", str(quality)] if path.endswith(".ogg") else ["-c:a", "pcm_s16le"]
    command = ["ffmpeg", "-v", "error", "-y", "-threads", "1", "-f", "f32le", "-ar", str(RATE), "-ac", str(audio.shape[1]), "-i", "-",
               "-map_metadata", "-1", *codec, path]
    subprocess.run(command, input=audio.astype(np.float32).tobytes(), check=True)


def as_frames(audio):
    audio = np.asarray(audio, dtype=np.float32)
    return audio[:, None] if audio.ndim == 1 else audio


def mono(audio):
    return as_frames(audio).mean(axis=1)


# --- Measuring -------------------------------------------------------------

def _k_weight(audio):
    # ITU-R BS.1770 filters at 44.1 kHz.
    shelf = ([1.5308412300503478, -2.6509799951547297, 1.169079079921587], [1.0, -1.6636551132560204, 0.7125954280732254])
    high = ([1.0, -2.0, 1.0], [1.0, -1.9891696736297957, 0.9891990357870394])
    return signal.lfilter(*high, signal.lfilter(*shelf, audio, axis=0), axis=0)


def loudness(audio):
    """Integrated loudness in LUFS, gated; short sounds are measured whole."""
    weighted = _k_weight(as_frames(audio).astype(np.float64))
    block, hop = int(0.4 * RATE), int(0.1 * RATE)
    if len(weighted) < block:
        power = np.array([np.sum(np.mean(weighted ** 2, axis=0))])
    else:
        total = np.cumsum(np.vstack([np.zeros(weighted.shape[1]), weighted ** 2]), axis=0)
        starts = np.arange(0, len(weighted) - block + 1, hop)
        power = ((total[starts + block] - total[starts]) / block).sum(axis=1)
    levels = -0.691 + 10 * np.log10(np.maximum(power, 1e-12))
    kept = power[levels > -70]
    if not len(kept):
        return -99.0
    gate = -0.691 + 10 * np.log10(kept.mean()) - 10
    kept = power[(levels > -70) & (levels > gate)]
    return float(-0.691 + 10 * np.log10(kept.mean()))


def peak_loudness(audio):
    """Loudest 400 ms, which is how loud a short effect feels."""
    weighted = _k_weight(as_frames(audio).astype(np.float64))
    block = min(int(0.4 * RATE), len(weighted))
    total = np.cumsum(np.concatenate([[0.0], (weighted ** 2).sum(axis=1)]))
    power = (total[block:] - total[:-block]) / int(0.4 * RATE)
    return float(-0.691 + 10 * np.log10(max(power.max(), 1e-12)))


def true_peak(audio):
    return float(np.abs(signal.resample_poly(as_frames(audio), 4, 1, axis=0)).max())


def envelope(audio, window=0.01):
    size = max(1, int(window * RATE))
    return np.sqrt(np.convolve(mono(audio) ** 2, np.ones(size) / size, mode="same") + 1e-12)


def active_range(audio, threshold_db=-45.0):
    level = envelope(audio)
    loud = np.nonzero(level > level.max() * gain(threshold_db))[0]
    return (int(loud[0]), int(loud[-1]) + 1) if len(loud) else (0, len(level))


def centroid(audio):
    frequencies, power = signal.welch(mono(audio), RATE, nperseg=min(2048, len(audio)))
    return float((frequencies * power).sum() / max(power.sum(), 1e-20))


def band_share(audio):
    frequencies, power = signal.welch(mono(audio), RATE, nperseg=min(2048, len(audio)))
    total = max(power.sum(), 1e-20)
    return tuple(float(power[(frequencies >= a) & (frequencies < b)].sum() / total) for a, b in ((0, 250), (250, 2500), (2500, 22050)))


def onsets(audio, minimum_gap=0.25, threshold=0.12):
    """Start samples of separate hits."""
    level = envelope(audio, 0.008)
    slow = envelope(audio, 0.12)
    rising = np.nonzero((level > threshold * level.max()) & (level > 1.3 * np.roll(slow, int(0.05 * RATE))))[0]
    found = []
    for index in rising:
        if not found or index - last > minimum_gap * RATE:
            found.append(int(index))
        last = index
    return found


# --- Shaping ---------------------------------------------------------------

def fade(audio, start=0.002, end=0.02):
    audio = as_frames(audio).copy()
    a, b = min(int(start * RATE), len(audio)), min(int(end * RATE), len(audio))
    if a:
        audio[:a] *= (0.5 - 0.5 * np.cos(np.linspace(0, np.pi, a)))[:, None]
    if b:
        audio[-b:] *= (0.5 + 0.5 * np.cos(np.linspace(0, np.pi, b)))[:, None]
    return audio


def trim(audio, threshold_db=-45.0, lead=0.004, tail=0.05):
    start, end = active_range(audio, threshold_db)
    audio = as_frames(audio)[max(0, start - int(lead * RATE)):min(len(audio), end + int(tail * RATE))]
    return fade(audio, 0.003, min(0.08, len(audio) / RATE * 0.25))


def pitch(audio, semitones):
    """Resamples, so length changes too, like tape speed."""
    audio = as_frames(audio)
    count = int(len(audio) / 2 ** (semitones / 12))
    return signal.resample_poly(audio, count, len(audio), axis=0).astype(np.float32) if abs(semitones) > 0.01 else audio.copy()


def filtered(audio, kind, cutoff, order=2):
    sections = signal.butter(order, cutoff, kind, fs=RATE, output="sos")
    return signal.sosfilt(sections, as_frames(audio), axis=0).astype(np.float32)


def lowpass(audio, cutoff, order=2):
    return filtered(audio, "lowpass", cutoff, order)


def highpass(audio, cutoff, order=2):
    return filtered(audio, "highpass", cutoff, order)


def shelf(audio, frequency, decibels, high=True):
    """First-order-style tilt: adds a filtered copy."""
    part = highpass(audio, frequency, 1) if high else lowpass(audio, frequency, 1)
    return as_frames(audio) + part * (gain(decibels) - 1.0)


def saturate(audio, drive=1.5):
    return np.tanh(as_frames(audio) * drive) / np.tanh(drive)


def layer(*parts):
    """Mixes (audio, gain_db, offset_seconds) parts."""
    parts = [(as_frames(p[0]), gain(p[1]), int(p[2] * RATE)) for p in parts]
    channels = max(p[0].shape[1] for p in parts)
    mix = np.zeros((max(len(a) + o for a, _, o in parts), channels), dtype=np.float32)
    for audio, level, offset in parts:
        mix[offset:offset + len(audio)] += audio * level
    return mix


def limit(audio, ceiling_db=-1.5, lookahead=0.003, release=0.06):
    """Smooth look-ahead peak limiter that works on the 4x oversampled peak."""
    audio = as_frames(audio)
    ceiling = gain(ceiling_db)
    over = np.abs(signal.resample_poly(audio, 4, 1, axis=0)).max(axis=1)[:len(audio) * 4].reshape(-1, 4).max(axis=1)
    if over.max() <= ceiling:
        return audio.astype(np.float32)
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    size = int(lookahead * RATE) * 2 + 1
    needed = minimum_filter1d(np.minimum(1.0, ceiling / np.maximum(over, 1e-9)), size)
    slow = uniform_filter1d(minimum_filter1d(needed, int(release * RATE)), int(release * RATE))
    needed = uniform_filter1d(np.minimum(needed, np.maximum(slow, needed * 0.0 + slow)), size)
    result = audio * needed[:, None]
    peak = true_peak(result)
    return (result * min(1.0, ceiling / peak)).astype(np.float32)


def level(audio, target_lufs, ceiling_db=-1.5, short=True):
    """Sets loudness (loudest 400 ms for effects) and keeps peaks under the ceiling."""
    measured = peak_loudness(audio) if short else loudness(audio)
    return limit(as_frames(audio) * gain(target_lufs - measured), ceiling_db)


def seamless(audio, overlap=1.0):
    """Makes a loop by folding the last part over the start with an equal-power crossfade."""
    audio = as_frames(audio)
    count = min(int(overlap * RATE), len(audio) // 3)
    ramp = np.sin(np.linspace(0, np.pi / 2, count))[:, None]
    body = audio[:-count].copy()
    body[:count] = body[:count] * ramp + audio[-count:] * ramp[::-1]
    return body.astype(np.float32)


def loop_step(audio):
    """How big the jump at the loop point is against typical sample steps (about 1 is clean)."""
    audio = as_frames(audio)
    typical = np.sqrt(np.mean(np.diff(audio, axis=0) ** 2)) + 1e-9
    return float(np.abs(audio[0] - audio[-1]).max() / typical)


def impulse_hall(seconds=2.4, seed=1, bright=5200.0, predelay=0.018, width=1.0):
    """Synthetic hall: dense decaying noise, darker as it fades, with a few early reflections."""
    generator = np.random.default_rng(seed)
    count = int(seconds * RATE)
    time = np.arange(count) / RATE
    noise = generator.standard_normal((count, 2))
    if width < 1.0:
        noise = noise * width + noise.mean(axis=1, keepdims=True) * (1 - width)
    bands = [(lowpass(noise, 400), 1.15), (lowpass(highpass(noise, 400), 2200), 0.9), (lowpass(highpass(noise, 2200), bright), 0.5)]
    response = sum(band * np.exp(-6.9 * time / (seconds * scale))[:, None] for band, scale in bands)
    response *= np.minimum(1.0, time / 0.03)[:, None] ** 0.5
    for delay, strength in ((0.011, 0.7), (0.019, 0.55), (0.027, 0.5), (0.041, 0.4), (0.058, 0.3)):
        response[int(delay * RATE), generator.integers(0, 2)] += strength * 6
    response = np.vstack([np.zeros((int(predelay * RATE), 2)), response])
    return (response / np.sqrt((response ** 2).sum(axis=0).mean())).astype(np.float32)


def reverb(audio, impulse, wet=0.25, dry=1.0):
    audio = as_frames(audio)
    stereo = np.repeat(audio, 2, axis=1) if audio.shape[1] == 1 else audio
    tail = signal.fftconvolve(stereo, impulse, axes=0)
    mix = tail * wet
    mix[:len(stereo)] += stereo * dry
    return mix.astype(np.float32)


def gain_curve(decibels):
    return 10.0 ** (np.asarray(decibels) / 20.0)
