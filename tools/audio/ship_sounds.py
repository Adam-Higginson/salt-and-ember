"""The sounds of the lost Salt and Ember, made here from noise and sums (no recordings).

    py tools/audio/ship_sounds.py [OUT_FOLDER [NAME ...]]

Lost, she is timber under strain and one voice that can't finish its tune. Lit, the tune
gets its last note. Everything before the great lantern keeps back the B and any chord.
Needs numpy, scipy, soundfile and imageio_ffmpeg.

PLACEHOLDER MUSIC: arrival.ogg and under_way.ogg only hold the place of the real score.
"""
import os
import pathlib
import sys

import numpy as np

HERE = pathlib.Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "art")]
import grave_sounds as sea  # noqa: E402
import sound_legend as legend  # noqa: E402

RATE = sea.RATE
A, B, C = 440.0, 493.883, 523.251
times, between, level, room = sea.times, sea.between, sea.level, sea.room
own = np.random.default_rng(1)


def noise(seconds):
    return own.standard_normal(int(seconds * RATE))


def ends(sound, start=0.004, stop=0.06):
    """No click at either end."""
    t = np.arange(len(sound)) / RATE
    shape = np.minimum(np.minimum(t / start, 1), np.minimum((t[-1] - t) / stop, 1))
    return sound * (shape[:, None] if sound.ndim == 2 else shape)


def creak(seconds, low, high, clicks=26):
    """Wood giving: the groan under it, and the sticks and slips quickening, then slowing."""
    body = level(legend.groan(seconds, low, high), 0.7)
    n = len(body)
    where = 0.5 - 0.5 * np.cos(np.pi * np.linspace(0.02, 0.98, clicks))
    where = np.where(where < 0.5, 0.5 * (2 * where) ** 0.6, 1 - 0.5 * (2 - 2 * where) ** 0.6)
    for at in where + own.normal(0, 0.006, clicks):
        t = times(0.03)
        tick = between(noise(0.03), 500, 2600) * np.exp(-t * own.uniform(130, 300))
        i = int(np.clip(at, 0, 0.95) * n)
        end = min(i + len(tick), n)
        body[i:end] += level(tick, own.uniform(0.1, 0.4))[:end - i]
    return level(room(ends(body), 0.7, 1500, 0.18), 0.6)


def knock(note, loud):
    t = times(0.5)
    wood = sum(np.sin(2 * np.pi * note * k * t) * np.exp(-t * d) * w
               for k, d, w in ((1, 16, 1), (2.76, 30, 0.5), (5.4, 55, 0.25)))
    slap = between(noise(0.5), 200, 2200) * np.exp(-t * 90)
    return level(level(wood, 1) + level(slap, 0.5), loud)


def together(seconds, *parts):
    out = np.zeros(int(seconds * RATE))
    for at, sound in parts:
        i = int(at * RATE)
        end = min(i + len(sound), len(out))
        out[i:end] += sound[:end - i]
    return out


def murmur(last, tired):
    """"Light the flame", through sleep: the talking beeps' round tone on A, C and a last
    note that never gets where it's going, then breath."""
    sounds = []
    for i, (start, end) in enumerate(((110.0, 109.0), (130.8, 129.5), (118.0, last))):
        t = times(0.35 if i < 2 else 0.62)
        u = t / t[-1]
        pitch = (start + (end - start) * u ** 0.7) * (1 + 0.007 * np.sin(2 * np.pi * 5 * t))
        voice = sum(sea.tone(pitch * k) * w for k, w in ((1, 1), (2, 0.55), (3, 0.3), (4, 0.16), (6, 0.07)))
        air = level(between(noise(len(t) / RATE), 300, 1500)[:len(t)], 0.16)
        sounds.append((voice + air) * np.sin(np.pi * u ** 0.55) ** 1.2 * (1 - 0.14 * i))
    t = times(1.0)
    sigh = level(between(noise(1.0), 350, 1300) * np.sin(np.pi * t ** 0.6) ** 2, 0.28)
    return level(together(2.75 + tired, (0.02, sounds[0]), (0.44 + tired * 0.3, sounds[1]),
                          (0.88 + tired * 0.7, sounds[2]), (1.6 + tired * 0.8, sigh)), 0.6)


def stringed(pitch, seconds, rise, fall):
    """Soft, several to a note, none quite agreeing."""
    t = times(seconds)
    shape = np.minimum(t / rise, 1) ** 1.5 * np.minimum((seconds - t) / fall, 1) ** 1.5
    out = np.zeros((len(t), 2))
    for ear in range(2):
        for cents in (-7, -2.5, 3, 8):
            note = pitch * 2 ** ((cents + ear * 1.6) / 1200)
            for k, w in ((1, 1), (2, 0.42), (3, 0.2), (4, 0.1), (5, 0.05)):
                out[:, ear] += np.sin(2 * np.pi * note * k * t + own.uniform(0, 6.28)) * w
    return out * shape[:, None] / 8


def plucked(pitch, seconds=5.0):
    t = times(seconds)
    ring = sum(np.sin(2 * np.pi * pitch * k * t) * np.exp(-t * (0.8 + k * 0.9)) * w
               for k, w in ((1, 1), (2, 0.5), (3, 0.22), (4.02, 0.1)))
    return ends(ring * np.minimum(t * 90, 1), 0.002, 0.5)


def settle(music, wet=0.35):
    """Two sides of music in a wide open room."""
    left = room(music[:, 0], 4.0, 5200, wet)
    right = room(music[:, 1], 4.0, 5200, wet)
    return np.stack([left[:, 0], right[:, 1]], 1)


def arrival():
    """Starts as the flame flares. A at 0.5 s, C at 3.7, B at 6.7, which holds and dies away."""
    seconds = 17.0
    bed = np.zeros((int(seconds * RATE), 2))

    def put(at, sound, loud):
        sound = sound if sound.ndim == 2 else np.stack([sound, sound], 1)
        i = int(at * RATE)
        end = min(i + len(sound), len(bed))
        bed[i:end] += sound[:end - i] * loud

    # Each is still sounding as the next begins: one tune, with no hole in it.
    for at, long, tune, under in ((0.3, 5.0, A, (73.42, 146.83, 220.0)),
                                  (3.5, 4.6, C, (87.31, 174.61, 261.63)),
                                  (6.4, 10.4, B, (98.0, 146.83, 196.0, 293.66, 392.0))):
        grow = {A: 0.8, C: 0.85, B: 1.0}[tune]
        fall = 5.0 if tune == B else 1.2
        for note in under:
            put(at, stringed(note, long, 0.7, fall), 0.34 * grow)
        put(at + 0.2, stringed(tune, long, 0.12, fall), 0.6 * grow)
        put(at + 0.2, stringed(tune * 2, long, 0.5, fall), 0.22 * grow)
        put(at + 0.2, plucked(tune), 0.4 * grow)
        put(at + 0.22, plucked(tune * 2), 0.14 * grow)
    return level(ends(settle(bed)[:int((seconds + 1.5) * RATE)], 0.004, 2.5), 0.66)


def sea_air():
    """Open air over moving water: the top of the sound, that the fog kept from her."""
    seconds, over = 24.0, 3.0
    whole = seconds + over
    t = times(whole)
    ears = []
    for ear in range(2):
        swell = 0.62 + 0.24 * np.sin(2 * np.pi * t * 3 / seconds + ear * 0.7) \
            + 0.14 * np.sin(2 * np.pi * t * 5 / seconds + 2 + ear)
        low, high = level(between(noise(whole), 1500, 3600), 1), level(between(noise(whole), 3600, 8000), 1)
        ears.append((low + 0.8 * high * swell) * swell)
    return level(sea.closed(np.stack(ears, 1), over), 0.6)


def under_way():
    """The chord the last note came home to, going along. No tune: that's been said."""
    seconds, over = 24.0, 4.0
    whole = seconds + over
    t = times(whole)
    bed = np.zeros((len(t), 2))
    for i, (note, loud) in enumerate(((98.0, 1.0), (146.83, 0.8), (196.0, 0.7), (293.66, 0.5),
                                      (392.0, 0.35), (587.33, 0.16))):
        slow = 0.62 + 0.38 * np.sin(2 * np.pi * t * (1 + i % 3) / seconds + i * 1.9)
        bed += stringed(note, whole, 0.01, 0.01) * loud * slow[:, None]
    bed = sea.closed(level(bed, 0.6), over)
    for at, note, side in ((1.0, 392.0, -0.4), (7.0, 587.33, 0.4), (13.0, 440.0, -0.2), (19.0, 293.66, 0.3)):
        pluck = plucked(note)
        sea.lay(bed, room(level(pluck, 1), 3.0, 4000, 0.45), at, 0.16, side)
    return level(bed, 0.55)


def stove_fire():
    return level(sea.closed(legend.fire(27.0, 0.6), 3.0), 0.6)


def soup_simmer():
    own_bubbles = np.random.default_rng(9)
    bed = level(sea.bubbles(own_bubbles, 13.5, 420, 0.004, 0.017), 0.8)[:int(14 * RATE)]
    bed += np.stack([level(between(noise(len(bed) / RATE), 200, 1400), 0.12)[:len(bed)] for _ear in range(2)], 1)
    return level(sea.closed(bed, 2.0), 0.5)


def stove_catch():
    seconds = 2.8
    t = times(seconds)
    whoomph = sea.tone(38 + 70 * np.exp(-t * 7)) * np.minimum(t * 22, 1) * np.exp(-t * 3.2)
    rush = between(noise(seconds), 120, 1500) * np.minimum(t * 7, 1) * np.exp(-t * 2.0)
    flutter = 0.7 + 0.3 * np.sin(2 * np.pi * 13 * t + 2 * np.sin(2 * np.pi * 3 * t))
    out = room(level(whoomph, 0.9) + level(rush * flutter, 0.6), 1.2, 1800, 0.2)
    return level(ends(out, 0.004, 0.6), 0.68)


def bow_groan():
    long = legend.groan(5.5, 17, 34)
    low = sea.tone(41 + 9 * np.sin(np.pi * times(5.5) / 5.5)) * np.sin(np.pi * times(5.5) / 5.5) ** 2
    return level(ends(room(between(level(long, 1) + 0.5 * low, 28, 900), 4.0, 700, 0.55), 0.02, 1.0), 0.68)


def key_turn():
    scrape = between(noise(0.3), 1400, 5200) * (0.4 + 0.6 * (np.sin(2 * np.pi * 38 * times(0.3)) > 0))
    clunk = knock(150, 0.9)
    tick = level(between(noise(0.05), 900, 6000) * np.exp(-times(0.05) * 160), 0.5)
    return level(room(ends(together(1.2, (0.0, ends(level(scrape, 0.16), 0.03)), (0.34, tick), (0.52, tick),
                                    (0.58, clunk))), 0.5, 2600, 0.12), 0.62)


def hatch_open():
    body = level(legend.groan(1.5, 38, 80), 0.6)
    out = together(2.4, (0.0, knock(95, 0.35)), (0.12, body), (1.62, knock(62, 0.95)), (1.75, knock(80, 0.3)))
    return level(room(ends(out), 1.0, 1300, 0.25), 0.68)


def frost_crackle():
    out = np.zeros(int(2.0 * RATE))
    for _i in range(70):
        t = times(0.05)
        ping = np.sin(2 * np.pi * own.uniform(2200, 6400) * t) * np.exp(-t * own.uniform(90, 260))
        i = int(own.random() ** 1.4 * 1.85 * RATE)
        out[i:i + len(ping)] += ping[:len(out) - i] * own.uniform(0.1, 1.0) ** 2
    return level(room(ends(out), 1.0, 7000, 0.3), 0.45)


def lantern_drop():
    """Brass and glass on a table, then a rock from side to side and still."""
    def clink(loud):
        t = times(0.6)
        ring = sum(np.sin(2 * np.pi * f * t) * np.exp(-t * d) * w
                   for f, d, w in ((1180, 13, 0.6), (2730, 17, 0.5), (4310, 26, 0.35), (420, 24, 0.6)))
        return level(ring, loud)
    return level(room(ends(together(1.5, (0, clink(0.9)), (0, knock(170, 0.5)), (0.21, clink(0.38)),
                                    (0.37, clink(0.22)), (0.49, clink(0.13)), (0.58, clink(0.07)))),
                      0.8, 4500, 0.16), 0.6)


def fog_lean():
    """The fog drawing off: air going away from you, rising a little as it goes."""
    t = times(3.6)
    u = t / 3.6
    out = []
    for _ear in range(2):
        low, high = between(noise(3.6), 180, 700), between(noise(3.6), 600, 2200)
        out.append((low * (1 - u) + 0.6 * high * u) * np.sin(np.pi * u ** 0.6) ** 2)
    return level(np.stack(out, 1), 0.5)


def thunder_far():
    t = times(6.0)
    roll = np.interp(t, np.linspace(0, 6, 22), own.uniform(0.25, 1.0, 22))
    shape = np.minimum(t * 3, 1) * np.exp(-t * 0.6) * roll
    return level(np.stack([ends(between(noise(6.0), 26, 210) * shape, 0.01, 1.0) for _e in range(2)], 1), 0.65)


def sail(high):
    t = times(0.9)
    out = sum(np.where(t > at, 1, 0) * np.minimum(np.maximum(t - at, 0) / 0.04, 1)
              * np.exp(-np.maximum(t - at, 0) * 11) * loud for at, loud in ((0, 1.0), (0.2, 0.5)))
    return level(room(ends(between(noise(0.9), 80, high) * out), 0.8, 1400, 0.2), 0.6)


MADE = {
    "hull_creak_1": lambda: creak(1.1, 55, 95),
    "hull_creak_2": lambda: creak(1.9, 34, 62, 34),
    "hull_creak_3": lambda: creak(0.8, 80, 130, 18),
    "hull_creak_4": lambda: creak(2.4, 46, 28, 30),
    "bow_groan": bow_groan,
    "captain_murmur_1": lambda: murmur(110.0, 0.0),
    "captain_murmur_2": lambda: murmur(106.0, 0.25),
    "captain_murmur_3": lambda: murmur(103.0, 0.5),
    "door_knock_1": lambda: level(room(ends(together(1.3, (0, knock(112, 0.9)), (0.42, knock(106, 0.55)))), 0.6, 1100, 0.2), 0.62),
    "door_knock_2": lambda: level(room(ends(together(1.0, (0, knock(98, 0.8)))), 0.6, 1100, 0.2), 0.55),
    "stove_catch": stove_catch,
    "stove_fire": stove_fire,
    "soup_simmer": soup_simmer,
    "key_turn": key_turn,
    "hatch_open": hatch_open,
    "frost_crackle": frost_crackle,
    "lantern_drop": lantern_drop,
    "fog_lean": fog_lean,
    "thunder_far": thunder_far,
    "sail_1": lambda: sail(900),
    "sail_2": lambda: sail(650),
    "arrival": arrival,
    "under_way": under_way,
    "sea_air": sea_air,
}
LOOPS = ("stove_fire", "soup_simmer", "under_way", "sea_air")


def main():
    global own
    out = sys.argv[1] if len(sys.argv) > 1 else "assets/audio/ship"
    os.makedirs(out, exist_ok=True)
    for i, (name, make) in enumerate(MADE.items()):
        if sys.argv[2:] and name not in sys.argv[2:]:
            continue
        # A seed each, so making one never changes another.
        own = np.random.default_rng(900 + i)
        legend.dice = np.random.default_rng(700 + i)
        sea.random = np.random.default_rng(500 + i)
        sound = make()
        if sound.ndim == 1:
            sound = np.stack([sound, sound], 1)
        if name not in LOOPS:
            sound = ends(sound, 0.002, 0.05)
        sea.save(sound, os.path.join(out, name + ".ogg"))


if __name__ == "__main__":
    main()
