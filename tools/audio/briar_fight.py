"""The briarthorn's fight, made here from sums and noise (no recordings, no samples) (#902).

    python tools/audio/briar_fight.py [NAME ...]

It is wood and root and weight: dry cracks over a low drum, so every blow has something you hear
and something you feel. The music is the lantern's tune (A, C, B) over a running A minor, in two
halves that play together: the drums and low strings, and the brass that joins once it is hurt.

lift       roots tearing loose as the fist goes up, climbing to the moment it falls
punch      the fist through the air and into the turf
paw        a foot scraping the ground
gallop     one stride of the charge
charge     the bellow as it goes: bent wood and low horns
skid       turf tearing as it pulls up
ram        head first into something that doesn't move
dazed      the trunk creaking round, with nobody in
crack      your knife opening it
plunge     both fists going in
rumble     the roots on their way to you
burst      the roots arriving
wrench     tearing itself free: your opening is over
step       it walking
topple     the last of it going over
land       a tree coming down
duel_drums, duel_strings, duel_brass   the music, 16 bars, going round
"""
import os
import sys

import numpy as np
from scipy import signal

from grave_sounds import RATE, between, level, save, times
from orchestra_hits import brass, cymbals, hall, hz, strings, timpani

OUT = "assets/audio/briar/fight"


def hiss(hand, n):
    return hand.standard_normal(n)


def boom(hand, t, low=46, drop=70, ring=0.22):
    """The part you feel."""
    pitch = low + drop * np.exp(-t / 0.028)
    out = np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-t / ring)
    return out * np.clip(t / 0.002, 0, 1)


def wood(hand, t, pitch, ring=0.07, hard=1.0):
    """A struck log: a few stubborn partials and a knock."""
    out = np.zeros(len(t))
    for ratio, gain in ((1, 1.0), (1.47, 0.7), (2.09, 0.55), (2.86, 0.4), (4.1, 0.25)):
        f = pitch * ratio * hand.uniform(0.97, 1.03)
        out += gain * np.sin(2 * np.pi * f * t + hand.uniform(0, 1)) * np.exp(-t / (ring / ratio ** 0.6))
    knock = between(hiss(hand, len(t)), 700, 5200) * np.exp(-t / 0.006)
    return (out + hard * 1.4 * knock) * np.clip(t / 0.0008, 0, 1)


def splinters(hand, seconds, many, spread, low=900, high=6500):
    """Fibres letting go, thick at first."""
    n = int(seconds * RATE)
    out = np.zeros(n)
    for _ in range(many):
        at = min(hand.exponential(spread), seconds * 0.9)
        u = times(0.03)
        tick = between(hiss(hand, len(u)), low, high) * np.exp(-u / hand.uniform(0.0015, 0.007))
        i = int(at * RATE)
        piece = tick[:n - i]
        out[i:i + len(piece)] += piece * hand.uniform(0.25, 1.0) * np.exp(-at / (spread * 2.5))
    return out


def creak(hand, seconds, start, end, rough=0.5):
    """Wood bending: a stick and slip that quickens, heard through a hollow trunk."""
    t = times(seconds)
    rate = start * (end / start) ** (t / seconds) * (1 + 0.12 * between(hiss(hand, len(t)), 0, 9) * 12)
    turn = np.cumsum(rate) / RATE
    slip = (turn % 1.0)
    pulse = np.exp(-slip * 9) - 0.11
    pulse += rough * between(hiss(hand, len(t)), 300, 3000) * np.exp(-slip * 14)
    out = np.zeros(len(t))
    for f, gain in ((190, 1.0), (430, 0.9), (870, 0.6), (1650, 0.35)):
        w, q = f * hand.uniform(0.93, 1.07), 7
        b, a = signal.iirpeak(w, q, fs=RATE)
        out += gain * signal.lfilter(b, a, pulse)
    return out


def turf(hand, seconds, low=120, high=2400):
    t = times(seconds)
    grain = np.clip(between(hiss(hand, len(t)), 0, 60) * 9, 0.1, 2.0)
    return between(hiss(hand, len(t)), low, high) * grain


def leaves(hand, seconds, late=0.05):
    t = times(seconds)
    wash = between(hiss(hand, len(t)), 2200, 9000)
    flutter = 0.55 + 0.45 * np.clip(between(hiss(hand, len(t)), 0, 28) * 12, -1, 1)
    return wash * flutter * np.clip((t - late) / 0.08, 0, 1) * np.exp(-np.maximum(t - late, 0) / (seconds * 0.28))


def put(bed, sound, at, loud=1.0):
    i = int(at * RATE)
    piece = sound[:max(0, len(bed) - i)]
    bed[i:i + len(piece)] += piece * loud


def finish(hand, dry, seconds, peak=0.86, wet=0.28, drive=1.6, ring=0.9):
    """Squeezed so it hits, then stood in the wood."""
    t = times(seconds)
    dry = between(dry, 32, 13000, 1)
    dry = np.tanh(level(dry, 1.0) * drive)
    sound = hall(hand, dry, ring, wet)
    return level(sound * np.clip((seconds - t) / 0.12, 0, 1)[:, None], peak)


def glide(hand, seconds, start, end, low, high):
    """A bending creak that also climbs in the ear: what's left of the bend is shorter and shorter."""
    t = times(seconds)
    dry = creak(hand, seconds, start, end, 1.0)
    turn = 2 * np.pi * np.cumsum(low * (high / low) ** ((t / seconds) ** 1.3)) / RATE
    ring = np.sin(turn) + 0.6 * np.sin(1.51 * turn) + 0.35 * np.sin(2.3 * turn)
    bite = np.clip(np.abs(between(dry, 60, 1200)) * 6, 0, 1.5)
    return level(ring * bite + 0.35 * between(hiss(hand, len(t)), 700, 4500) * bite, 1.0)


def lift(take):
    hand = np.random.default_rng(100 + take)
    s = 1.15
    t = times(s)
    climb = (t / s) ** 1.6
    dry = 0.8 * level(creak(hand, s, 14, 62), 1.0) * (0.35 + climb)
    dry += 0.8 * glide(hand, s, 16, 85, 350, 1100) * (0.2 + 1.2 * climb)
    dry += 0.35 * level(turf(hand, s, 200, 3000), 1.0) * np.exp(-t / 0.2)
    dry += 0.5 * splinters(hand, s, 30, 0.5)[::-1] * climb
    return finish(hand, dry * np.clip(t / 0.02, 0, 1), s, 0.55)


def punch(take):
    hand = np.random.default_rng(200 + take)
    s = 1.3
    t = times(s)
    dry = np.zeros(len(t))
    u = times(0.22)
    whoosh = between(hiss(hand, len(u)), 180, 1500) * np.sin(np.pi * np.clip(u / 0.22, 0, 1)) ** 2
    put(dry, whoosh, 0.0, 0.8)
    u = times(s - 0.19)
    hit = 1.7 * boom(hand, u, 44, 95, 0.26) + 1.0 * wood(hand, u, 150, 0.09) + 0.8 * wood(hand, u, 410, 0.05) \
        + 0.9 * turf(hand, len(u) / RATE)[:len(u)] * np.exp(-u / 0.07)
    put(dry, hit, 0.19)
    put(dry, splinters(hand, 0.7, 20, 0.12), 0.2, 0.3)
    return finish(hand, dry, s, 0.9, 0.26, 2.2)


def paw(take):
    hand = np.random.default_rng(300 + take)
    s = 0.62
    t = times(s)
    drag = turf(hand, s, 260, 3600) * np.clip(t / 0.05, 0, 1) * np.exp(-np.maximum(t - 0.12, 0) / 0.09)
    dry = drag + 0.7 * boom(hand, t, 58, 40, 0.09) + 0.35 * wood(hand, t, 210, 0.04)
    return finish(hand, dry, s, 0.62, 0.2)


def gallop(take):
    hand = np.random.default_rng(400 + take)
    s = 0.5
    t = times(s)
    dry = 1.0 * boom(hand, t, 58, 66, 0.09) + 0.7 * wood(hand, t, 390, 0.04) + 1.0 * wood(hand, t, (165, 142, 178)[take - 1], 0.05) \
        + 1.0 * turf(hand, s) * np.exp(-t / 0.05)
    return finish(hand, dry, s, 0.72, 0.2, 2.0, 0.6)


def charge(take):
    hand = np.random.default_rng(500 + take)
    s = 1.5
    t = times(s)
    shape = np.clip(t / 0.07, 0, 1) * np.exp(-np.maximum(t - 0.55, 0) / 0.26)
    roar = creak(hand, s, 74, 52, 1.1)
    throat = np.zeros(len(t))
    bend = 1 + 0.10 * np.sin(np.pi * np.clip(t / 0.5, 0, 1)) - 0.12 * np.clip((t - 0.5) / 0.8, 0, 1)
    for f in (82.4, 87.3, 123.5):
        turn = 2 * np.pi * np.cumsum(f * bend) / RATE
        throat += sum(np.sin(k * turn + k) / k ** 0.8 for k in range(1, 14))
    throat = np.tanh(throat * 0.5) * (1 + 0.5 * between(hiss(hand, len(t)), 0, 40) * 12)
    dry = level(roar, 1.0) * shape + 0.55 * level(between(throat, 90, 2100), 1.0) * shape
    dry += 0.30 * level(brass(hand, t, 40, 0.5, 1.1) + brass(hand, t, 46, 0.5, 1.1), 1.0)
    return finish(hand, dry, s, 0.8, 0.4, 1.9, 1.4)


def skid(take):
    hand = np.random.default_rng(600 + take)
    s = 1.25
    t = times(s)
    tear = turf(hand, s, 140, 3000) * np.clip(t / 0.04, 0, 1) * np.exp(-np.maximum(t - 0.3, 0) / 0.16)
    dry = tear + 0.35 * creak(hand, s, 60, 16) * np.exp(-t / 0.5)
    put(dry, boom(hand, times(0.5), 48, 50, 0.13), 0.42, 0.9)
    return finish(hand, dry, s, 0.68, 0.26)


def ram(take):
    hand = np.random.default_rng(700 + take)
    s = 2.7
    t = times(s)
    dry = 2.2 * boom(hand, t, 36, 120, 0.42) + 1.0 * wood(hand, t, 96, 0.17, 1.6) + 0.7 * wood(hand, t, 231, 0.08)
    put(dry, splinters(hand, 1.3, 90, 0.14, 700, 7500), 0.004, 0.8)
    put(dry, wood(hand, times(0.4), 128, 0.09), 0.115, 0.5)
    dry += 0.22 * leaves(hand, s, 0.12)
    # The orchestra ducks its head with it: a low, wrong-footed chord.
    chord = sum(brass(hand, t, n, 0.24, 0.9) + 0.7 * strings(hand, t, n, 0.24) for n in (33, 40, 45, 51))
    dry += 0.95 * level(chord, 1.0) + 0.9 * level(timpani(hand, t, 33), 1.0) + 0.35 * cymbals(hand, t)
    return finish(hand, dry, s, 0.96, 0.4, 2.3, 1.7)


def slam(take):
    """It runs you down: the wind knocked out of you, and a stump behind it. Loudest from 250 to
    700 Hz, which the ringing in your ears lets through."""
    hand = np.random.default_rng(750 + take)
    s = 0.95
    t = times(s)
    dry = 1.3 * boom(hand, t, 44, 105, 0.16)
    dry += 1.5 * level(between(hiss(hand, len(t)), 230, 760) * np.exp(-t / 0.055), 1.0)
    dry += 1.0 * wood(hand, t, (262, 236)[take - 1], 0.07, 1.4) + 0.6 * wood(hand, t, (415, 442)[take - 1], 0.045)
    put(dry, splinters(hand, 0.5, 22, 0.08, 700, 5200), 0.01, 0.4)
    put(dry, turf(hand, 0.6) * np.exp(-times(0.6) / 0.13), 0.16, 0.55)
    return finish(hand, dry, s, 0.94, 0.18, 2.4, 0.8)


def dazed(take):
    hand = np.random.default_rng(800 + take)
    s = 3.4
    t = times(s)
    wave = 0.35 + 0.65 * np.sin(2 * np.pi * t / 0.95) ** 2
    dry = level(creak(hand, s, 12, 20), 1.0) * wave
    for i in range(8):
        put(dry, wood(hand, times(0.3), (660, 784, 622, 740)[i % 4], 0.09, 0.4), 0.12 + 0.4 * i, 0.34)
    return finish(hand, dry * np.clip((s - t) / 0.5, 0, 1), s, 0.5, 0.35)


def crack(take):
    hand = np.random.default_rng(900 + take)
    s = 0.8
    t = times(s)
    dry = 0.9 * wood(hand, t, (205, 236, 188)[take - 1], 0.06, 1.8) + 0.8 * boom(hand, t, 70, 70, 0.07)
    dry += 0.75 * splinters(hand, s, 34, 0.05, 1200, 8000) + 0.12 * leaves(hand, s, 0.03)
    return finish(hand, dry, s, 0.8, 0.18, 2.0, 0.6)


def plunge(take):
    hand = np.random.default_rng(1000 + take)
    s = 1.9
    t = times(s)
    dry = 1.6 * boom(hand, t, 42, 90, 0.22) + 1.0 * wood(hand, t, 118, 0.12) + 0.9 * wood(hand, t, 360, 0.07)
    put(dry, boom(hand, times(0.6), 46, 70, 0.2), 0.07, 1.2)
    dry += 1.3 * turf(hand, s) * np.exp(-t / 0.12)
    dry += 0.5 * level(between(hiss(hand, len(t)), 28, 95), 1.0) * np.clip(t / 0.1, 0, 1) * np.exp(-t / 0.22)
    return finish(hand, dry, s, 0.88, 0.3, 2.1, 1.2)


def rumble(take):
    hand = np.random.default_rng(1100 + take)
    s = 0.78
    t = times(s)
    climb = (t / s) ** 1.5
    dry = 0.6 * level(between(hiss(hand, len(t)), 40, 150), 1.0) * (0.2 + climb)
    dry += 1.1 * glide(hand, s, 22, 95, 320, 1500) * (0.35 + climb)
    dry += 0.8 * level(turf(hand, s, 400, 3200), 1.0) * (0.35 + climb)
    # Shut off a breath before they come, so the burst has room.
    return finish(hand, dry * np.clip((s - 0.10 - t) / 0.02, 0, 1), s, 0.66, 0.08, 1.5, 0.3)


def burst(take):
    hand = np.random.default_rng(1200 + take)
    s = 1.5
    t = times(s)
    dry = 1.5 * boom(hand, t, 50, 130, 0.12) + 0.9 * turf(hand, s) * np.exp(-t / 0.08)
    for i, at in enumerate((0.0, 0.035, 0.075, 0.13)):
        put(dry, wood(hand, times(0.35), 150 * 1.22 ** i, 0.07, 1.5), at, 0.75 - 0.1 * i)
    dry += 0.6 * splinters(hand, s, 46, 0.09)
    u = np.clip(t / 0.16, 0, 1)
    dry += 0.35 * between(hiss(hand, len(t)), 900, 4500) * u * np.exp(-t / 0.09)
    return finish(hand, dry, s, 0.86, 0.26, 2.1)


def wrench(take):
    hand = np.random.default_rng(1400 + take)
    s = 0.75
    t = times(s)
    dry = 0.8 * glide(hand, s, 30, 90, 260, 620) * np.exp(-np.maximum(t - 0.28, 0) / 0.06)
    dry += 0.7 * level(turf(hand, s, 200, 3400), 1.0) * np.clip((t - 0.14) / 0.12, 0, 1) * np.exp(-np.maximum(t - 0.3, 0) / 0.07)
    put(dry, wood(hand, times(0.35), 190, 0.08, 1.6), 0.3, 1.5)
    put(dry, boom(hand, times(0.3), 60, 60, 0.07), 0.3, 1.0)
    return finish(hand, dry, s, 0.68, 0.22, 1.8, 0.7)


def step(take):
    hand = np.random.default_rng(1500 + take)
    s = 0.34
    t = times(s)
    dry = 0.6 * boom(hand, t, 62, 50, 0.06) + 1.0 * wood(hand, t, (176, 158, 191, 167)[take - 1], 0.05, 0.7)
    dry += 0.7 * turf(hand, s, 300, 3400) * np.exp(-t / 0.05)
    return finish(hand, dry, s, 0.6, 0.16, 1.6, 0.5)


def topple(take):
    hand = np.random.default_rng(1300 + take)
    s = 1.35
    t = times(s)
    dry = 0.8 * glide(hand, s, 16, 88, 520, 210) * np.linspace(0.5, 1.1, len(t))
    dry += 0.6 * level(creak(hand, s, 16, 80, 0.8), 1.0) * np.linspace(0.4, 1, len(t))
    dry += 0.6 * splinters(hand, s, 70, 0.6)
    return finish(hand, dry * np.clip((1.12 - t) / 0.05, 0, 1), s, 0.62, 0.3)


def land(take):
    hand = np.random.default_rng(1350 + take)
    s = 2.6
    u = times(s)
    dry = 1.8 * boom(hand, u, 38, 100, 0.36) + 1.2 * wood(hand, u, 88, 0.16) + 1.0 * wood(hand, u, 330, 0.08) \
        + 1.3 * turf(hand, s) * np.exp(-u / 0.13)
    dry += 0.6 * leaves(hand, s, 0.04)
    put(dry, boom(hand, times(0.6), 48, 40, 0.14), 0.34, 0.7)
    put(dry, wood(hand, times(0.4), 240, 0.06), 0.34, 0.4)
    return finish(hand, dry, s, 0.92, 0.36, 2.0, 1.6)


# --- the music ---------------------------------------------------------------------------------

BEAT = 60.0 / 138
BARS = 16
#        Am        Am        F         F         Dm        Dm        E         E
ROOTS = (45, 45, 41, 41, 38, 38, 40, 40, 45, 45, 41, 41, 38, 41, 40, 40)
THIRDS = (3, 3, 4, 4, 3, 3, 4, 4, 3, 3, 4, 4, 3, 4, 4, 4)


def around(bed, sound, at, loud=1.0):
    where = (int(at * RATE) + np.arange(len(sound))) % len(bed)
    np.add.at(bed, where, sound * loud)


def skin(hand, pitch, ring, hard):
    t = times(ring * 5)
    return boom(hand, t, pitch, pitch * 1.1, ring) + hard * between(hiss(hand, len(t)), 250, 2600) * np.exp(-t / 0.011)


def bed_of(hand, dry, wet, ring):
    """Rung in the hall twice round, and the second round kept: it has the first's tail in it."""
    twice = hall(hand, np.concatenate([dry, dry]), ring, wet)
    return twice[len(dry):]


def duel_drums():
    hand = np.random.default_rng(21)
    dry = np.zeros(int(BARS * 4 * BEAT * RATE))
    for bar in range(BARS):
        start = bar * 4 * BEAT
        # Three, three and two: it never quite lets you stand still.
        for eighth, loud in ((0, 1.0), (3, 0.8), (6, 0.9)):
            around(dry, skin(hand, 74, 0.12, 1.3), start + eighth * BEAT / 2, 1.1 * loud)
        for eighth in (1, 2, 4, 5, 7):
            around(dry, skin(hand, 185, 0.045, 1.0), start + eighth * BEAT / 2 + hand.uniform(0, 0.004), 0.5)
        if bar % 4 == 3:
            for i in range(6):
                around(dry, skin(hand, 100 + 14 * i, 0.08, 0.9), start + (2.5 + i * 0.25) * BEAT, 0.4 + 0.12 * i)
    dry = np.tanh(level(dry, 1.0) * 1.9)
    return level(bed_of(hand, dry, 0.3, 1.2), 0.72)


def duel_strings():
    """The run underneath, kept apart so it can step back for a blow."""
    hand = np.random.default_rng(23)
    dry = np.zeros(int(BARS * 4 * BEAT * RATE))
    for bar in range(BARS):
        root, start, third = ROOTS[bar], bar * 4 * BEAT, THIRDS[bar]
        for eighth, up in enumerate((0, 0, 7, 0, 12, 7, third, 7)):
            t = times(0.42)
            note = strings(hand, t, root + up, 0.075) + 0.7 * strings(hand, t, root + up + 12, 0.075) \
                + 0.3 * strings(hand, t, root + up - 12, 0.075)
            around(dry, note, start + eighth * BEAT / 2, 1.0 if eighth in (0, 3, 6) else 0.7)
    dry = np.tanh(level(dry, 1.0) * 1.6)
    return level(bed_of(hand, dry, 0.34, 1.3), 0.62)


def duel_brass():
    hand = np.random.default_rng(22)
    dry = np.zeros(int(BARS * 4 * BEAT * RATE))
    # (bar, beat, note, beats long): the tune, A C B, asked twice and then answered.
    tune = [(0, 0, 69, 1.5), (0, 1.5, 72, 1.5), (0, 3, 71, 1), (1, 0, 69, 2.5), (1, 3, 67, 1),
            (2, 0, 69, 1.5), (2, 1.5, 72, 1.5), (2, 3, 74, 1), (3, 0, 72, 3),
            (4, 0, 74, 1.5), (4, 1.5, 77, 1.5), (4, 3, 76, 1), (5, 0, 74, 2.5), (5, 3, 72, 1),
            (6, 0, 71, 2), (6, 2, 68, 2), (7, 0, 71, 3),
            (8, 0, 81, 1.5), (8, 1.5, 84, 1.5), (8, 3, 83, 1), (9, 0, 81, 2.5), (9, 3, 79, 1),
            (10, 0, 77, 1.5), (10, 1.5, 81, 1.5), (10, 3, 79, 1), (11, 0, 77, 3),
            (12, 0, 77, 1), (12, 1, 76, 1), (12, 2, 74, 2), (13, 0, 72, 2), (13, 2, 74, 2),
            (14, 0, 76, 3), (14, 3, 74, 1), (15, 0, 71, 1.5), (15, 1.5, 68, 1.5), (15, 3, 71, 1)]
    for bar, beat, note, long in tune:
        hold = long * BEAT * 0.82
        t = times(hold + 0.6)
        one = brass(hand, t, note - 12, hold, 1.15) + 0.55 * strings(hand, t, note, hold)
        around(dry, one, (bar * 4 + beat) * BEAT, 0.8)
    for bar in range(BARS):
        root, third = ROOTS[bar], THIRDS[bar]
        for eighth in (0, 3, 6):
            t = times(0.5)
            stab = sum(brass(hand, t, root + 12 + n, 0.09, 0.8) for n in (0, third, 7))
            around(dry, stab, (bar * 4 + eighth / 2) * BEAT, 0.26 if eighth else 0.36)
        if bar % 8 == 0:
            around(dry, cymbals(hand, times(2.0)), bar * 4 * BEAT, 0.35)
    dry = np.tanh(level(dry, 1.0) * 1.5)
    return level(bed_of(hand, dry, 0.45, 1.8), 0.72)


TAKES = {lift: 2, punch: 2, paw: 2, gallop: 3, charge: 2, skid: 2, ram: 1, slam: 2, dazed: 1, crack: 3, plunge: 1,
         rumble: 1, burst: 2, wrench: 2, step: 4, topple: 1, land: 1}


def main():
    wanted = sys.argv[1:]
    os.makedirs(OUT, exist_ok=True)
    for make, takes in TAKES.items():
        if wanted and make.__name__ not in wanted:
            continue
        for take in range(1, takes + 1):
            save(make(take), os.path.join(OUT, "%s_%d.ogg" % (make.__name__, take)))
    for make in (duel_drums, duel_strings, duel_brass):
        if not wanted or make.__name__ in wanted:
            save(make(), os.path.join(OUT, make.__name__ + ".ogg"))


if __name__ == "__main__":
    main()
