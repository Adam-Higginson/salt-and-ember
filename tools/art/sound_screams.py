"""The thing in Nell's house, screaming (#834).

Makes assets/audio/briar/scream_long.wav (it has found where you hid) and
scream_strike.wav (it is on you). Sums only: no recording and no licence.

A scream is a throat pushed past what it can hold. So: a voice whose pitch
climbs and shakes, put through the shape of a wide open mouth, and then beaten
30 to 150 times a second, which is the roughness that makes a scream alarming.
Three throats at once, never quite together, because it isn't a person.

    py tools/art/sound_screams.py
"""
import pathlib
import wave

import numpy as np
from scipy.signal import butter, fftconvolve, iirpeak, lfilter, sosfilt

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "audio" / "briar"
chance = np.random.default_rng(834)


def curve(points, n):
    """Through (share of the way, value), smoothly."""
    at, value = zip(*points)
    t = np.linspace(0, 1, n)
    out = np.interp(t, at, value)
    soft = np.hanning(int(RATE * 0.03) | 1)
    padded = np.pad(out, len(soft) // 2, mode="edge")
    return np.convolve(padded, soft / soft.sum(), "valid")


def wander(n, rate, depth):
    """A slow drift: noise with nothing in it quicker than [rate] a second."""
    knots = chance.standard_normal(max(4, int(n / RATE * rate) + 3))
    return depth * np.interp(np.linspace(0, len(knots) - 1, n), np.arange(len(knots)), knots)


def throat(pitch, tight):
    """Folds slapping shut: a tone with every overtone, harder when tight."""
    phase = np.cumsum(pitch) / RATE
    out = np.zeros(len(pitch))
    for k in range(1, 40):
        inside = np.clip((RATE * 0.42 - pitch * k) / 2000.0, 0, 1)
        out += np.sin(2 * np.pi * (k * phase + 0.13 * k * k)) * inside / k ** tight
    return out


def mouth(sound, shape):
    out = np.zeros(len(sound))
    for hertz, width, loud in shape:
        b, a = iirpeak(hertz, hertz / width, fs=RATE)
        out += lfilter(b, a, sound) * loud
    return out


def rough(n, rate, depth):
    beat = np.cumsum(rate * (1 + wander(n, 14, 0.18))) / RATE
    return 1 - depth * (0.5 + 0.5 * np.sin(2 * np.pi * beat))


def breath(n, low, high):
    sos = butter(3, [low, high], "bandpass", fs=RATE, output="sos")
    return sosfilt(sos, chance.standard_normal(n))


def room(sound, seconds, wet):
    n = int(RATE * seconds)
    tail = chance.standard_normal(n) * np.exp(-6.0 * np.arange(n) / n)
    sos = butter(2, [250, 4200], "bandpass", fs=RATE, output="sos")
    tail = sosfilt(sos, tail)
    echo = fftconvolve(sound, tail / np.sqrt(np.sum(tail ** 2)))
    return np.pad(sound, (0, n - 1)) + wet * echo


def save(name, sound, drive):
    sound = np.tanh(drive * sound / np.percentile(np.abs(sound), 99.5))
    sound = sosfilt(butter(2, 90, "highpass", fs=RATE, output="sos"), sound)
    fade = int(RATE * 0.05)
    sound[-fade:] *= np.linspace(1, 0, fade)
    sound *= 0.89 / np.abs(sound).max()
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((sound * 32767).astype("<i2").tobytes())
    print(name, round(len(sound) / RATE, 2), "seconds")


WIDE = [(820, 190, 1.0), (1350, 230, 0.9), (2900, 420, 0.75), (3900, 600, 0.4)]
HOLLOW = [(520, 110, 1.0), (1050, 160, 0.7), (2500, 380, 0.45), (3500, 500, 0.25)]


def long_scream():
    n = int(RATE * 3.6)
    # In through the teeth, a thin note that shouldn't be there, and then all of it.
    pitch = curve([(0, 310), (0.2, 330), (0.36, 520), (0.5, 1080), (0.62, 1190),
                   (0.8, 980), (0.93, 610), (1, 380)], n)
    force = curve([(0, 0), (0.14, 0.09), (0.32, 0.22), (0.46, 0.9), (0.66, 1),
                   (0.84, 0.6), (0.95, 0.18), (1, 0)], n)
    out = np.zeros(n)
    for step, late, loud in [(1.0, 0, 1.0), (1.059, 0.045, 0.7), (0.502, 0.02, 0.8)]:
        shake = 1 + wander(n, 9, 0.012) + force * (0.02 * np.sin(
            2 * np.pi * np.cumsum(6.3 + wander(n, 2, 1.1)) / RATE) + wander(n, 55, 0.016))
        voice = throat(pitch * step * shake, 1.05)
        shaped = mouth(voice, HOLLOW) * (1 - force) + mouth(voice, WIDE) * force
        out += np.roll(shaped, int(late * RATE)) * loud * rough(n, 74 * step, 0.62 * force)
    out /= np.abs(out).max()
    air = breath(n, 1500, 7000)
    out = out * force + 0.16 * air / np.abs(air).max() * curve(
        [(0, 0), (0.12, 0.9), (0.3, 0.7), (0.6, 1), (1, 0)], n)
    save("scream_long.wav", room(out, 1.4, 0.4), 1.7)


def strike():
    n = int(RATE * 1.25)
    pitch = curve([(0, 760), (0.05, 1320), (0.3, 1420), (0.6, 1180), (1, 520)], n)
    force = np.minimum(1, np.arange(n) / (RATE * 0.006)) * curve([(0, 1), (0.55, 0.9), (1, 0)], n)
    out = np.zeros(n)
    for step, loud in [(1.0, 1.0), (1.066, 0.9), (0.498, 1.0), (0.251, 0.8)]:
        voice = throat(pitch * step * (1 + wander(n, 70, 0.03) + wander(n, 12, 0.02)), 0.9)
        out += mouth(voice, WIDE) * loud * rough(n, 96 * step, 0.75)
    out /= np.abs(out).max()
    air = breath(n, 1200, 9000)
    out = (out + 0.35 * air / np.abs(air).max()) * force
    save("scream_strike.wav", room(out, 0.7, 0.28), 2.6)


if __name__ == "__main__":
    long_scream()
    strike()
