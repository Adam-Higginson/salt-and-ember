"""Makes the five sounds of the opening legend (#851), one for each picture.

    py tools/art/sound_legend.py assets/audio/legend

Our own sounds, synthesised, over the CC0 sea and gulls already in assets/audio/sea. Each
file starts as its picture does and has a tail that dies away under the next one. The times
in here are seconds into that picture, matched to scripts/intro/legend.gd.
Needs numpy, scipy and soundfile.
"""
import pathlib
import sys

import numpy as np
import soundfile
from scipy.signal import butter, fftconvolve, resample_poly, sosfilt

RATE = 44100
# As in legend.gd: how fast the pictures play. The times below are the pictures' own seconds.
PACE = 0.89
dice = np.random.default_rng(851)
AUDIO = pathlib.Path(__file__).resolve().parents[2] / "assets" / "audio"


def silence(seconds):
    return np.zeros((int(RATE * seconds), 2))


def clock(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def curve(length, *points):
    """A level that goes through (second, value) points, with soft corners."""
    at, to = np.array(points, float).T
    at = at / PACE
    t = np.arange(length) / RATE
    where = np.clip(np.searchsorted(at, t, "right") - 1, 0, len(at) - 2)
    k = np.clip((t - at[where]) / (at[where + 1] - at[where]), 0, 1)
    return (to[where] + (to[where + 1] - to[where]) * k * k * (3 - 2 * k))[:, None]


def passed(sound, low=None, high=None, order=2):
    if low:
        sound = sosfilt(butter(order, low, "highpass", fs=RATE, output="sos"), sound, axis=0)
    if high:
        sound = sosfilt(butter(order, high, "lowpass", fs=RATE, output="sos"), sound, axis=0)
    return sound


def noise(seconds, low, high, order=2):
    """Air: different in each ear, so it is around you and not in front of you."""
    made = passed(dice.normal(size=(int(RATE * seconds), 2)), low, high, order)
    return made / made.std()


def recording(name, seconds, start=0.0):
    sound, rate = soundfile.read(AUDIO / name, always_2d=True)
    sound = resample_poly(sound, RATE, rate, axis=0)
    sound = np.repeat(sound, 2, axis=1) if sound.shape[1] == 1 else sound
    sound = np.roll(sound, -int(start * RATE), axis=0)
    return np.resize(sound, (int(RATE * seconds), 2)) if seconds else sound


def add(whole, sound, at, level=1.0, pan=0.0):
    """Lays a sound in at a second, from the left (-1) to the right (1)."""
    if sound.ndim == 1:
        sound = np.repeat(sound[:, None], 2, axis=1)
    first = int(at / PACE * RATE)
    sound = sound[:max(0, len(whole) - first)]
    whole[first:first + len(sound)] += sound * level * [np.sqrt((1 - pan) / 2 + 0.02),
            np.sqrt((1 + pan) / 2 + 0.02)]


def far_off(sound, seconds, dark, wet=1.0):
    """The same sound from across the water: a long dark echo."""
    t = clock(seconds)
    space = passed(dice.normal(size=(len(t), 2)), 120, dark) * np.exp(-t * 5.5 / seconds)[:, None]
    space *= np.minimum(1, t / 0.03)[:, None]
    space /= np.sqrt((space ** 2).sum(axis=0))
    if sound.ndim == 1:
        sound = np.repeat(sound[:, None], 2, axis=1)
    dry = np.vstack([sound, np.zeros((len(t) - 1, 2))])
    made = dry * (1 - wet) + fftconvolve(sound, space, axes=0) * wet
    # A steady note rings an echo up far louder than a knock does: as loud as it went in.
    return made * np.abs(sound).max() / np.abs(made).max()


def bell(note, seconds, bright=1.0, sag=0.0):
    t = clock(seconds)
    made = np.zeros_like(t)
    for part, loud, lasts in ((0.5, 0.5, 1.0), (1.0, 1.0, 0.8), (1.19, 0.5, 0.6), (1.5, 0.3, 0.5),
            (2.0, 0.55 * bright, 0.42), (2.74, 0.3 * bright, 0.25), (4.1, 0.16 * bright, 0.14)):
        pitch = note * part * (1 - sag * t / seconds)
        for off in (-0.35, 0.35):
            made += loud * np.sin(2 * np.pi * np.cumsum(pitch + off) / RATE + dice.random() * 6) \
                    * np.exp(-t * 5 / (seconds * lasts))
    made *= np.minimum(1, t / 0.004)
    return made / np.abs(made).max()


def link(note):
    """One iron link knocking on another."""
    t = clock(1.1)
    made = np.zeros_like(t)
    for part in (1.0, 1.47, 2.09, 2.56, 3.39, 4.08, 5.2):
        made += np.sin(2 * np.pi * note * part * dice.uniform(0.985, 1.015) * t) \
                * np.exp(-t * dice.uniform(7, 15) * part ** 0.6) / part ** 0.75
    knock = passed(dice.normal(size=len(t)), 250, 2600) * np.exp(-t * 55)
    made = made / np.abs(made).max() + 0.7 * knock / np.abs(knock).max()
    return made * np.minimum(1, t / 0.002)


def groan(seconds, low, high):
    """Something heavy taking a strain: a slow stick and slip."""
    t = clock(seconds)
    pitch = low + (high - low) * (0.5 - 0.5 * np.cos(np.pi * t / seconds))
    pitch *= 1 + 0.05 * np.interp(t, np.linspace(0, seconds, 24), dice.normal(size=24))
    turns = np.cumsum(pitch) / RATE
    teeth = (turns % 1.0) ** 7
    body = sum(passed(teeth, hz * 0.8, hz * 1.25) * loud
            for hz, loud in ((170, 1.0), (390, 0.8), (720, 0.45), (1250, 0.2)))
    return body / np.abs(body).max() * np.sin(np.pi * t / seconds) ** 0.7


def fire(seconds, lively=1.0):
    """A big fire some way off: a low flutter, and wood cracking."""
    t = clock(seconds)
    flutter = np.interp(t, np.arange(0, seconds + 1, 0.09),
            dice.uniform(0.45, 1.0, len(np.arange(0, seconds + 1, 0.09))))[:, None]
    made = noise(seconds, 60, 420) * 0.055 * flutter + noise(seconds, 900, 5200) * 0.006 * flutter
    for _ in range(int(seconds * 13 * lively)):
        crack = passed(dice.normal(size=int(RATE * 0.03)), dice.uniform(500, 1800), 7000)
        crack *= np.exp(-clock(0.03) * dice.uniform(150, 600))[:len(crack)]
        add(made, crack, dice.uniform(0, seconds - 0.05) * PACE, 0.16 * dice.random() ** 2.5,
                dice.uniform(-0.5, 0.5))
    return made


def breath(seconds, hz):
    """The fog's breath: air through a wide throat, with no voice in it."""
    made = sum(noise(seconds, hz * a * 0.86, hz * a * 1.16) * loud
            for a, loud in ((1.0, 1.0), (1.9, 0.5), (3.3, 0.22)))
    t = clock(seconds)[:len(made)]
    swell = np.sin(np.pi * np.clip(t / seconds, 0, 1) ** 0.75) ** 2
    return made / made.std() * swell[:, None]


def hollow(seconds, note=49.0):
    """What is under the fog: a note too low to hum, never quite steady."""
    t = clock(seconds)
    made = silence(seconds)
    for part, loud in ((1.0, 1.0), (1.498, 0.5), (2.0, 0.5), (2.99, 0.25), (4.03, 0.1)):
        for ear in (0, 1):
            drift = 0.5 * np.sin(2 * np.pi * t / dice.uniform(5, 9) + dice.random() * 6)
            wax = 0.7 + 0.3 * np.sin(2 * np.pi * t / dice.uniform(3.5, 7) + dice.random() * 6)
            made[:, ear] += loud * wax * np.sin(
                    2 * np.pi * np.cumsum(note * part + drift * 0.6) / RATE)
    return made / np.abs(made).max()


def muffled(sound, *points):
    """The tops go as the fog closes: slides between darker and darker copies."""
    steps = [9000, 3000, 1100, 420, 170]
    at = curve(len(sound), *points)
    return sum(passed(sound, high=hz) * np.clip(1 - np.abs(at - i), 0, 1)
            for i, hz in enumerate(steps))


def lap(seconds=0.9):
    """A little water against wood."""
    t = clock(seconds)
    wash = noise(seconds, 260, 1500) * (np.minimum(1, t / 0.12) * np.exp(-t * 6))[:, None]
    return wash / np.abs(wash).max()


def mainland():
    """Picture 1, 9.4 s: a harbour town in the evening, everybody home."""
    whole = recording("sea/open_swell.wav", 9.4 / PACE, 4) * 0.75
    whole += passed(recording("intro/quay_murmur.wav", 9.4 / PACE), 180, 2400) * 0.085
    for name, at, level, pan in (("sea/gull_1.wav", 0.9, 0.2, 0.5), ("sea/gull_3.wav", 4.3, 0.13, -0.6),
            ("sea/gull_2.wav", 5.4, 0.1, 0.1)):
        add(whole, far_off(recording(name, 0), 1.4, 5000, 0.35), at, level, pan)
    for at, level in ((2.2, 0.13), (3.55, 0.1), (4.9, 0.07)):
        add(whole, far_off(bell(392, 3.2), 2.2, 3200, 0.5), at, level, -0.35)
    for at, pan in ((1.7, -0.4), (5.0, 0.2)):
        add(whole, groan(0.9, 34, 52), at, 0.05, pan)
        add(whole, lap(), at + 0.5, 0.09, pan)
    return whole * curve(len(whole), (0, 0), (1.2, 1), (6.6, 1), (9.2, 0))


def fog_comes():
    """Picture 2, 10.5 s: the sounds of the town are put out one after another."""
    length = 10.5
    town = recording("sea/open_swell.wav", length / PACE, 10.6) * 0.75
    town += passed(recording("intro/quay_murmur.wav", length / PACE, 6.6), 180, 2400) * 0.085
    # The voices go with the windows: from 3.6 seconds, and all of them by 6.2.
    town = muffled(town, (0, 0), (1.2, 0.4), (4.0, 2.4), (6.6, 4), (length, 4))
    whole = town * curve(len(town), (0, 0), (0.7, 1), (3.0, 0.9), (6.6, 0.28), (length, 0.16))
    whole += hollow(length / PACE) * 0.17 * curve(len(whole), (0, 0), (1.0, 0), (5.5, 1), (length, 0.8))
    for at, lasts, hz, level in ((0.2, 5.2, 330, 0.034), (3.6, 5.4, 250, 0.03), (6.6, 3.9, 290, 0.02)):
        add(whole, breath(lasts, hz), at, level)
    # The harbour bell again, once, a little flat, from much further off.
    add(whole, far_off(bell(370, 4.0, 0.25, 0.012), 4.5, 900), 5.9, 0.15, -0.25)
    add(whole, lap(), 7.9, 0.05, -0.2)
    return whole * curve(len(whole), (0, 1), (8.2, 1), (length, 0))


def lantern():
    """Picture 3, 11.5 s: two sets of steps, a lamp, and people you stop hearing."""
    length = 11.5
    whole = hollow(length / PACE, 46.2) * 0.13
    whole *= curve(len(whole), (0, 0.6), (3, 0.75), (length, 0.5))
    whole += noise(length / PACE, 150, 520) * 0.007
    for at, lasts, hz in ((0.0, 4.6, 270), (4.0, 5.0, 230), (7.2, 4.2, 300)):
        add(whole, breath(lasts, hz), at, 0.019)
    # A step each time the traveller dips, and the child's lighter one behind it.
    for step in range(1, 12):
        at = step * np.pi / 3.6
        for late, level, dark in ((0.0, 0.17, 1500), (0.31, 0.06, 2600)):
            t = clock(0.16)
            foot = passed(dice.normal(size=len(t)), 130, dark) * np.exp(-t * 32) * np.minimum(1, t / 0.008)
            add(whole, far_off(foot / np.abs(foot).max(), 0.5, 1800, 0.3), at + late, level, -0.25)
        if step % 2:
            t = clock(0.24)
            creak = np.sin(2 * np.pi * np.cumsum(1180 + 260 * np.sin(np.pi * t / 0.24)) / RATE)
            add(whole, far_off(creak * np.sin(np.pi * t / 0.24) ** 2, 0.4, 4000, 0.4),
                    at + 0.12, 0.012, -0.2)
    whole += fire(length / PACE, 0.35) * 0.16
    # Each of the lost, as they fade: a breath let go, on the side they stand.
    for at, hz, pan in ((1.8, 620, 0.65), (3.3, 540, 0.4), (4.8, 680, -0.8), (6.3, 500, 0.8)):
        add(whole, far_off(breath(2.4, hz), 3.2, 1300, 0.85), at, 0.03, pan)
    return whole * curve(len(whole), (0, 0), (1.0, 1), (9.4, 1), (length, 0))


def chained():
    """Picture 4, 11 s: open sea, a great fire, and a chain taking the strain."""
    length = 11.0
    whole = recording("sea/open_swell.wav", length / PACE, 17) * 1.0
    whole += recording("sea/soft_wind.wav", length / PACE, 3) * 0.22
    whole += fire(length / PACE) * 0.75
    at = 1.3
    while at < 4.6:
        add(whole, far_off(link(dice.uniform(92, 128)), 1.6, 2400, 0.35), at,
                dice.uniform(0.13, 0.3), dice.uniform(-0.3, 0.25))
        at += dice.uniform(0.16, 0.42)
    add(whole, far_off(groan(3.4, 17, 31), 2.4, 1500, 0.45), 4.5, 0.3)
    add(whole, far_off(link(74), 3.0, 1600, 0.4), 7.7, 0.45)
    return whole * curve(len(whole), (0, 0), (1.2, 1), (9.2, 1), (length, 0))


def spring():
    """Picture 5, 9.35 s: a bell for each ship as the fog takes it, then only the fire."""
    length = 9.35
    sea = recording("sea/open_swell.wav", length / PACE, 25) * 0.8
    whole = sea * curve(len(sea), (0, 1), (5.6, 1), (8.4, 0.25), (length, 0.1))
    add(whole, far_off(recording("sea/gull_4.wav", 0), 2.2, 2600, 0.6), 0.9, 0.08, 0.3)
    for at, note, level, dark, pan in ((1.9, 523, 0.26, 2600, 0.7), (3.9, 466, 0.24, 1700, 0.5),
            (6.2, 392, 0.24, 1100, 0.25)):
        add(whole, far_off(bell(note, 2.8, 0.6), 3.0, dark, 0.8), at, level, pan)
    for at in (0.7, 2.6):
        add(whole, groan(1.1, 30, 46), at, 0.05, 0.2)
        add(whole, lap(), at + 0.6, 0.08, 0.1)
    whole += fire(length / PACE, 1.3) * curve(len(whole), (0, 0.3), (5.6, 0.4), (8.4, 1.25), (length, 1.1))
    return whole * curve(len(whole), (0, 0), (1.0, 1), (8.4, 1), (length, 0))


if __name__ == "__main__":
    folder = pathlib.Path(sys.argv[1])
    for picture in (mainland, fog_comes, lantern, chained, spring):
        made = passed(picture(), 28)
        # Only a safety for the loudest knocks: nothing else reaches it.
        made = np.where(np.abs(made) > 0.6, np.sign(made) * (0.6 + 0.3 * np.tanh(
                (np.abs(made) - 0.6) / 0.3)), made)
        with soundfile.SoundFile(folder / f"{picture.__name__}.ogg", "w", RATE, 2,
                format="OGG", subtype="VORBIS") as out:
            # In pieces: the encoder can fall over on a whole one.
            for first in range(0, len(made), RATE):
                out.write(made[first:first + RATE])
        second = [20 * np.log10(made[i * RATE:(i + 1) * RATE].std() + 1e-6)
                for i in range(len(made) // RATE)]
        print(picture.__name__, f"peak {np.abs(made).max():.2f}, dB by second:",
                " ".join(f"{level:.0f}" for level in second))
