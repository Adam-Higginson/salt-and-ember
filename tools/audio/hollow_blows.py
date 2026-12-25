"""The Hollow's blows meeting black water, made here from sums and noise (no recordings) (#1012).

    python tools/audio/hollow_blows.py [NAME ...]

Each is a weight you feel, a slap you hear, and then the water coming down again. They stand in
order: the slam is the only one that shakes the place.

slam     both hands, and the whole lake answering
pounce   all of it landing at once, and sliding
sweep    a hand torn through the top of the water, left to right
reach    one hand, flat and hard
"""
import os
import sys

import numpy as np

from briar_fight import boom, finish, hiss, put
from grave_sounds import between, level, save, times

OUT = "assets/audio/combat/hollow"


def slap(hand, t, ring=0.03, low=260, high=5200):
    """Something flat meeting the top of the water."""
    return level(between(hiss(hand, len(t)), low, high) * np.exp(-t / ring), 1.0) * np.clip(t / 0.001, 0, 1)


def torn(hand, seconds, rise, fall, low=350, high=4200):
    """Water thrown up, breaking as it goes."""
    t = times(seconds)
    grain = np.clip(0.55 + between(hiss(hand, len(t)), 0, 45) * 7, 0.08, 2.0)
    shape = np.clip(t / rise, 0, 1) ** 1.5 * np.exp(-np.maximum(t - rise, 0) / fall)
    return level(between(hiss(hand, len(t)), low, high) * grain * shape, 1.0)


def patter(hand, seconds, many, start, spread):
    """The drops coming back down, each a small hollow plink."""
    out = np.zeros(int(seconds * 44100))
    for _ in range(many):
        at = start + abs(hand.normal(0, spread))
        if at > seconds - 0.08:
            continue
        u = times(0.07)
        pitch = hand.uniform(500, 1900) * (1 + 2.5 * u)
        put(out, np.sin(2 * np.pi * np.cumsum(pitch) / 44100) * np.exp(-u / hand.uniform(0.006, 0.02)), at,
            hand.uniform(0.15, 1.0) ** 2)
    return out


def slam(take):
    hand = np.random.default_rng(100 + take)
    s = 2.6
    t = times(s)
    dry = 2.2 * boom(hand, t, 37, 115, 0.4) + 1.3 * slap(hand, t, 0.045, 180, 4200)
    put(dry, 0.9 * slap(hand, times(0.3), 0.02), 0.022)
    dry += 0.95 * torn(hand, s, 0.13, 0.3) + 0.3 * patter(hand, s, 60, 0.5, 0.35)
    # The place itself, a moment later, from underneath.
    dry += 0.8 * level(between(hiss(hand, len(t)), 28, 90), 1.0) * np.clip((t - 0.08) / 0.2, 0, 1) * np.exp(-t / 0.6)
    return finish(hand, dry, s, 0.96, 0.42, 2.2, 1.9)


def pounce(take):
    hand = np.random.default_rng(200 + take)
    s = 2.0
    t = times(s)
    dry = 1.7 * boom(hand, t, 45, 100, 0.25) + 1.0 * slap(hand, t, 0.05, 220, 3600)
    dry += 1.1 * torn(hand, s, 0.2, 0.24, 300, 5200) + 0.25 * patter(hand, s, 45, 0.5, 0.3)
    return finish(hand, dry, s, 0.86, 0.34, 2.0, 1.4)


def sweep(take):
    hand = np.random.default_rng(300 + take)
    s = 1.3
    t = times(s)
    dry = 1.2 * torn(hand, s, 0.15, 0.13, 500, 6500) + 0.55 * boom(hand, t, 62, 60, 0.1)
    dry += 0.4 * slap(hand, t, 0.02) + 0.25 * patter(hand, s, 30, 0.35, 0.22)
    return finish(hand, dry, s, 0.6, 0.26, 1.6, 0.9)


def reach(take):
    hand = np.random.default_rng(400 + take)
    s = 1.1
    t = times(s)
    dry = 0.9 * boom(hand, t, 58, 80, 0.11) + 1.3 * slap(hand, t, 0.028, 320, 5600)
    dry += 0.55 * torn(hand, s, 0.07, 0.11) + 0.2 * patter(hand, s, 18, 0.3, 0.18)
    return finish(hand, dry, s, 0.62, 0.24, 1.8, 0.8)


def main():
    wanted = sys.argv[1:]
    os.makedirs(OUT, exist_ok=True)
    for make in (slam, pounce, sweep, reach):
        if not wanted or make.__name__ in wanted:
            for take in (1, 2):
                save(make(take), os.path.join(OUT, "%s_%d.ogg" % (make.__name__, take)))


if __name__ == "__main__":
    main()
