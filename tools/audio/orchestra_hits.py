"""The orchestra that answers your blows, made here from sums (no recordings, no samples).

    python tools/audio/orchestra_hits.py [OUT_FOLDER]

The three blows of the knife are the three notes the lantern hums (A, C, B: scripts/companion/hum.gd),
each on top of its own chord, so a full combo plays the tune. Brass, strings and a timpani strike
together, short and hard, and a hall rings after them. Each has two takes, played by slightly
different hands, so it never sounds stamped out; neither is ever off the note.

hit_a, hit_c, hit_b  the three blows: A minor, F, and E, which wants to go home
finish               the blow that ends it: home, in A major, with the cymbals
parry                a perfect parry: trumpets and high strings, up and away
uneasy               something found that you wish you hadn't: a fanfare that sours and never comes home

Needs numpy, scipy and imageio_ffmpeg (for the .ogg files).
"""

import os
import sys

import numpy as np
from scipy import signal

from grave_sounds import RATE, between, level, save, times


def hz(note):
    return 440.0 * 2 ** ((note - 69) / 12)


def swell(t, attack, hold, release):
    """Struck hard, sags a little, and is let go."""
    up = np.clip(t / attack, 0, 1) ** 0.7
    sag = 0.62 + 0.38 * np.exp(-t / 0.09)
    return up * sag * np.exp(-np.maximum(t - hold, 0) / release)


def brass(hand, t, note, hold, bright=1.0):
    """Brass gets brighter as it gets louder, which is most of what makes it brass."""
    out = np.zeros(len(t))
    for _ in range(3):
        late = hand.uniform(0.0, 0.014)
        u = np.maximum(t - late, 0)
        shape = swell(u, 0.022, hold, 0.07)
        # Lips find the note from just under it.
        pitch = hz(note) * 2 ** (hand.normal(0, 4) / 1200) * (1 - 0.022 * np.exp(-u / 0.016))
        turn = 2 * np.pi * np.cumsum(pitch) / RATE + hand.uniform(0, 6)
        for k in range(1, int(min(26, 9500 / hz(note))) + 1):
            edge = np.exp(-k * hz(note) / (520 + 2700 * bright * shape ** 1.6))
            formant = 1 + 0.9 * np.exp(-((k * hz(note) - 1200) / 650) ** 2)
            out += shape * edge * formant * np.sin(k * turn)
    return out / 3


def strings(hand, t, note, hold):
    out = np.zeros(len(t))
    for _ in range(7):
        late = hand.uniform(0.0, 0.018)
        u = np.maximum(t - late, 0)
        wobble = 0.0035 * np.clip(u / 0.25, 0, 1) * np.sin(2 * np.pi * hand.uniform(5, 6.4) * u + hand.uniform(0, 6))
        pitch = hz(note) * 2 ** (hand.normal(0, 8) / 1200) * (1 + wobble)
        turn = 2 * np.pi * np.cumsum(pitch) / RATE + hand.uniform(0, 6)
        one = np.zeros(len(t))
        for k in range(1, int(min(30, 11000 / hz(note))) + 1):
            one += np.sin(k * turn + 0.3 * k) / k ** 1.05
        out += one * swell(u, 0.028, hold, 0.11)
    # The bow biting.
    bite = between(hand.standard_normal(len(t)), 1800, 6500) * np.exp(-t / 0.022) * np.clip(t / 0.003, 0, 1)
    out = out / 7
    return out + 0.35 * bite


def timpani(hand, t, note, loud=1.0):
    out = np.zeros(len(t))
    for ratio, gain, ring in ((1.0, 1.0, 0.5), (1.5, 0.6, 0.38), (1.99, 0.35, 0.26), (2.44, 0.2, 0.17)):
        sink = 1 + 0.02 * np.exp(-t / 0.03)
        out += gain * np.sin(2 * np.pi * hz(note) * ratio * np.cumsum(sink) / RATE) * np.exp(-t / ring)
    skin = between(hand.standard_normal(len(t)), 60, 900) * np.exp(-t / 0.02)
    return loud * (out * np.clip(t / 0.002, 0, 1) + 0.8 * skin)


def bass_drum(hand, t):
    drop = 48 + 40 * np.exp(-t / 0.03)
    boom = np.sin(2 * np.pi * np.cumsum(drop) / RATE) * np.exp(-t / 0.3)
    return boom + 0.3 * between(hand.standard_normal(len(t)), 40, 400) * np.exp(-t / 0.03)


def cymbals(hand, t):
    wash = between(hand.standard_normal(len(t)), 3200, 13000)
    ring = sum(np.sin(2 * np.pi * f * t + hand.uniform(0, 6)) for f in hand.uniform(3100, 9200, 24)) / 24
    return (wash * 0.8 + ring) * np.clip(t / 0.004, 0, 1) * (0.7 * np.exp(-t / 0.16) + 0.3 * np.exp(-t / 0.7))


def hall(hand, dry, seconds, wet):
    """Two ears' worth of a wooden hall."""
    t = times(seconds)
    ears = []
    for _ in range(2):
        tail = hand.standard_normal(len(t)) * np.exp(-t * 6.9 / seconds) * np.clip((t - 0.018) / 0.03, 0, 1)
        tail = between(tail, 140, 4200, 1)
        tail /= np.sqrt(np.sum(tail ** 2))
        for _ in range(7):
            tail[int(hand.uniform(0.007, 0.05) * RATE)] += hand.choice([-1, 1]) * hand.uniform(0.1, 0.24)
        ears.append(signal.fftconvolve(dry, tail)[:len(dry)])
    both = np.stack(ears, 1)
    return dry[:, None] + wet * both


def strike(seed, seconds, low, middle, top, drum, hold=0.17, big=False):
    hand = np.random.default_rng(seed)
    t = times(seconds)
    dry = np.zeros(len(t))
    for note in low:
        dry += 0.85 * brass(hand, t, note, hold, 0.75) + 0.6 * strings(hand, t, note, hold)
    for note in middle:
        dry += 0.5 * brass(hand, t, note, hold, 0.9) + 0.42 * strings(hand, t, note, hold)
    # The tune, over everything.
    for note, gain in top:
        dry += gain * (1.05 * brass(hand, t, note, hold, 1.25) + 0.8 * strings(hand, t, note, hold))
    if drum:
        dry += timpani(hand, t, drum, 1.9)
    if big:
        dry += 2.2 * bass_drum(hand, t) + 0.75 * cymbals(hand, t)
    dry = np.tanh(level(dry, 1.0) * 1.7)
    sound = hall(hand, dry, 2.0 if big else 1.5, 0.55)
    close = np.clip((seconds - t) / 0.25, 0, 1)
    return level(sound * close[:, None], 0.86)


HITS = {
    # name: seconds, low, middle, (tune, how loud), timpani, hold, big
    "hit_a": (1.3, (45, 52), (57, 60, 64), ((69, 1.0), (81, 0.35)), 45, 0.16, False),
    "hit_c": (1.3, (41, 53), (57, 60, 65), ((72, 1.0), (84, 0.35)), 41, 0.16, False),
    "hit_b": (1.4, (40, 52), (56, 59, 64), ((71, 1.0), (83, 0.4)), 40, 0.2, False),
    "finish": (2.5, (33, 45, 52), (57, 61, 64), ((69, 0.9), (76, 0.7), (81, 0.8)), 45, 0.42, True),
    "parry": (1.1, (), (69, 76), ((81, 0.9), (88, 0.5)), 0, 0.09, False),
}


def uneasy():
    """The found-something fanfare, climbing as it should and then landing on the wrong chord."""
    seconds = 3.6
    whole = np.zeros((len(times(seconds)), 2))
    climb = [(0.0, (57,), 69), (0.17, (57,), 70), (0.34, (58,), 73), (0.51, (58,), 74)]
    for i, (at, low, top) in enumerate(climb):
        one = strike(900 + i, 0.9, (), low, ((top, 0.8),), 0, 0.09)
        start = int(at * RATE)
        whole[start:start + len(one)] += one * (0.3 + 0.07 * i)
    last = strike(950, 2.6, (38, 45), (56, 62, 65), ((77, 0.7), (80, 0.5)), 38, 1.0)
    start = int(0.8 * RATE)
    whole[start:start + len(last)] += last * 0.75
    return level(whole, 0.7)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "assets/audio/combat/orchestra"
    os.makedirs(out, exist_ok=True)
    for i, (name, hit) in enumerate(HITS.items()):
        for take in (1, 2):
            save(strike(100 * (i + 1) + take, *hit), os.path.join(out, "%s_%d.ogg" % (name, take)))
    save(uneasy(), os.path.join(out, "uneasy.ogg"))


if __name__ == "__main__":
    main()
