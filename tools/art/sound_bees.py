"""Makes the hives' hum (#792) from nothing: our own sound, no recording.

    py tools/art/sound_bees.py assets/audio/life/bees.wav

A few dozen wings, each a buzzing note near 220 Hz that wavers on its own, close ones louder
than far ones. The end runs into the start, so it loops without a click.
"""
import sys
import wave

import numpy as np

RATE = 32000
SECONDS = 9
dice = np.random.default_rng(792)
t = np.arange(RATE * SECONDS) / RATE
whole = np.zeros_like(t)


def slow(low, high):
    """A slow wander that comes back to where it began."""
    made = np.zeros_like(t)
    for turns in range(1, 9):
        made += dice.normal() / turns * np.sin(2 * np.pi * (turns * t / SECONDS + dice.random()))
    made = (made - made.min()) / (made.max() - made.min())
    return low + (high - low) * made


for bee in range(26):
    pitch = dice.uniform(168, 262) * slow(0.965, 1.035)
    turns = np.cumsum(pitch) / RATE
    # A whole number of turns, so the last sample meets the first.
    turns *= round(turns[-1]) / turns[-1]
    note = sum(np.sin(2 * np.pi * turns * n + dice.random() * 6) / n ** 1.25 for n in range(1, 8))
    near = slow(0.05, 1.0) ** 3
    whole += note * near * dice.uniform(0.4, 1.0)
whole /= np.abs(whole).max()
whole = np.tanh(whole * 1.4) * 0.6
with wave.open(sys.argv[1], "wb") as out:
    out.setnchannels(1)
    out.setsampwidth(2)
    out.setframerate(RATE)
    out.writeframes((whole * 32767).astype("<i2").tobytes())
