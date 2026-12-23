"""Mix the island's tower bell from the ElevenLabs strikes, tuned to A.

    py tools/art/tower_bell.py TAKE_CLANG TAKE_BODY OUT.ogg --ffmpeg FFMPEG

The takes carry the bronze: the clang and the shimmer. They have little below
400 Hz, so the weight is added here as the notes a major-third bell sounds: a
hum an octave under the strike note, then prime, tierce, quint and nominal.
A church bell's own minor third would rub against the piano, which is in A
major when the bell rings in the opening. Everything is numpy; no Godot.
"""
import argparse
import os
import subprocess
import tempfile
import wave

import numpy as np

RATE = 44100
SECONDS = 9.0
# Hz, loudness, seconds to fall by 60 dB, how fast the pair beats (Hz).
NOTES = [
    (110.0, 0.80, 13.0, 0.35), (220.0, 1.00, 9.0, 0.55), (277.2, 0.42, 6.5, 0.8),
    (330.0, 0.30, 5.0, 0.7), (440.0, 0.60, 4.5, 1.1), (659.3, 0.24, 2.8, 1.6),
    (880.0, 0.20, 2.2, 2.1), (1174.0, 0.10, 1.4, 2.6),
]


def read(path, ffmpeg, pitch):
    """A take as mono, from its strike on, slowed to [pitch] times its own."""
    raw = subprocess.run([ffmpeg, "-loglevel", "error", "-i", path, "-ac", "1", "-ar", str(RATE),
                          "-f", "f32le", "-"], capture_output=True, check=True).stdout
    take = np.frombuffer(raw, "<f4").astype(float)
    start = max(0, int(np.argmax(np.abs(take) > 0.1 * np.abs(take).max())) - 40)
    take = take[start:]
    at = np.arange(int(SECONDS * RATE)) * pitch
    heard = np.interp(at, np.arange(len(take)), take, right=0.0)
    return heard / np.abs(heard).max()


def band(sound, low, high):
    """Keeps [low] to [high] Hz, with soft edges."""
    spectrum = np.fft.rfft(sound)
    f = np.fft.rfftfreq(len(sound), 1 / RATE)
    keep = 1 / (1 + (low / np.maximum(f, 1)) ** 6) / (1 + (f / high) ** 6)
    return np.fft.irfft(spectrum * keep, len(sound))


def body():
    t = np.arange(int(SECONDS * RATE)) / RATE
    sound = np.zeros_like(t)
    for i, (hz, loud, fall, beat) in enumerate(NOTES):
        ring = np.exp(-6.91 * t / fall) * (1 - np.exp(-t / (0.004 + 0.8 / hz)))
        pair = np.sin(2 * np.pi * (hz - beat / 2) * t + i) + 0.6 * np.sin(2 * np.pi * (hz + beat / 2) * t)
        sound += loud * ring * pair
    # The tongue landing: a short, low knock felt more than heard.
    sound += 1.5 * np.sin(2 * np.pi * (70 * t + 4 * (1 - np.exp(-t / 0.02)))) * np.exp(-t / 0.07)
    return sound / np.abs(sound).max()


def main():
    ask = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ask.add_argument("clang")
    ask.add_argument("shimmer")
    ask.add_argument("out")
    ask.add_argument("--ffmpeg", default="ffmpeg")
    ask.add_argument("--clang-pitch", type=float, default=0.859)
    ask.add_argument("--shimmer-pitch", type=float, default=0.942)
    a = ask.parse_args()
    t = np.arange(int(SECONDS * RATE)) / RATE
    clang = band(read(a.clang, a.ffmpeg, a.clang_pitch), 380, 9000)
    shimmer = band(read(a.shimmer, a.ffmpeg, a.shimmer_pitch), 420, 7000)
    low = body()
    mix = 0.62 * low + 0.75 * clang + 0.35 * shimmer * (1 - np.exp(-t / 0.15))
    # Hold the ring up under the strike, so it carries over music, then let it die.
    level = np.sqrt(np.convolve(mix ** 2, np.ones(4410) / 4410, "same")) + 1e-4
    mix *= (level.max() / level) ** 0.3
    mix = np.tanh(1.5 * mix / np.abs(mix).max())
    mix *= np.minimum(1, (SECONDS - t) / 2.0) ** 2 * 0.89 / np.abs(mix).max()
    # A little width: the two ears hear the beating a moment apart.
    late = int(0.011 * RATE)
    side = np.concatenate([np.zeros(late), band(mix, 500, 6000)[:-late]])
    stereo = np.stack([mix + 0.12 * side, mix - 0.12 * side], 1)
    stereo *= 0.89 / np.abs(stereo).max()
    with tempfile.TemporaryDirectory() as folder:
        plain = os.path.join(folder, "bell.wav")
        with wave.open(plain, "wb") as f:
            f.setnchannels(2)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes((stereo * 32767).astype("<i2").tobytes())
        subprocess.run([a.ffmpeg, "-y", "-loglevel", "error", "-i", plain, "-c:a", "libvorbis",
                        "-q:a", "6", a.out], check=True)
    print("%s: %.1f s" % (a.out, SECONDS))


if __name__ == "__main__":
    main()
