"""Render the Chainkeeper's iron links and air displacement, without samples.

Run py tools/audio/chainkeeper.py from the project root. The first crest is
one second after he draws back. The second passes the ear just before release.
"""
from pathlib import Path
import wave

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parents[2] / "assets/placeholder/chainkeeper"
rng = np.random.default_rng(1196)


def air(t, width):
    noise = rng.normal(size=len(t))
    smooth = np.convolve(noise, np.hanning(width), mode="same")
    return smooth / smooth.std()


def write(name, samples):
    y = np.tanh(samples)
    y *= 0.82 / max(abs(y))
    with wave.open(str(OUT / (name + ".wav")), "wb") as f:
        f.setparams((1, 2, RATE, 0, "NONE", ""))
        f.writeframes(np.round(y * 32767).astype("<i2").tobytes())


def windup():
    t = np.arange(2 * RATE) / RATE
    y = np.zeros_like(t)
    # Irregular pairs of neighbouring links ring against the next one.
    for i in range(34):
        u = i / 33
        at = 0.045 + 1.80 * (1.52 * u - 0.52 * u * u) + rng.uniform(-0.008, 0.008)
        size = (0.18 + 0.36 * u) * rng.uniform(0.48, 1.0)
        for strike in (at, at + rng.uniform(0.007, 0.018)):
            idx = int(strike * RATE)
            local = t[:min(int(0.17 * RATE), len(t) - idx)]
            ring = rng.normal(size=len(local)) * np.exp(-local * 660)
            for frequency, level in [(282, 0.52), (923, 0.30), (2331, 0.25), (4077, 0.13)]:
                pitch = frequency * (0.77 + 0.30 * u) * rng.uniform(0.87, 1.14)
                ring += level * np.sin(2 * np.pi * pitch * local) * np.exp(-local * 42)
            y[idx:idx + len(local)] += ring * size * np.minimum(1, local * 5000)
    rush = 0.24 * air(t, 240) + 0.058 * air(t, 48)
    for peak, width, gain in [(1.04, 0.14, 0.69), (1.83, 0.092, 1.02)]:
        y += gain * rush * np.exp(-((t - peak) / width) ** 2)
    write("links", y * np.clip((2 - t) * 28, 0, 1))


def release():
    t = np.arange(int(0.62 * RATE)) / RATE
    rush = air(t, 355) * 0.35 + air(t, 90) * 0.12 + air(t, 22) * 0.046
    rush *= (1 - np.exp(-45 * t)) * np.exp(-5 * t)
    crack = air(t, 9) * np.exp(-((t - 0.036) / 0.005) ** 2)
    snap = 0.52 * np.sin(2 * np.pi * (62 * t + 5 * (1 - np.exp(-47 * t))))
    write("whip", (rush + crack * 0.31 + snap * np.exp(-16 * t))
          * np.clip((0.62 - t) * 12, 0, 1))


def crash():
    """The impact transient, stone resonance and staggered falling links."""
    t = np.arange(int(RATE * 1.65)) / RATE
    y = (0.67 * np.sin(2 * np.pi * (46 * t + 1.65 * (1 - np.exp(-64 * t))))
         + 0.29 * np.sin(2 * np.pi * 96 * t)) * np.exp(-9 * t)
    y += air(t, 105) * 0.48 * np.exp(-13 * t) + air(t, 5) * 0.47 * np.exp(-67 * t)
    for n, at in enumerate([0, .078, .119, .154, .205, .242, .324, .433, .57, .72]):
        u = t[:int(.49 * RATE)]
        start = int(at * RATE)
        hit = rng.normal(size=len(u)) * np.exp(-340 * u)
        pitch = rng.uniform(.78, 1.15)
        for hz, amount in [(185, .72), (367, .51), (710, .22), (1648, .21), (2891, .13)]:
            hit += amount * np.sin(2 * np.pi * hz * pitch * u) * np.exp(-17 * u)
        y[start:start + len(u)] += hit * (.7 if not n else .34 * np.exp(-n * .18))
    for delay, level in [(.113, .13), (.245, .07)]:
        i = int(delay * RATE)
        y[i:] += level * y[:-i].copy()
    write("crash", y * np.minimum(1, t * 3000) * np.clip((1.65 - t) * 20, 0, 1))


if __name__ == "__main__":
    windup()
    release()
    crash()
