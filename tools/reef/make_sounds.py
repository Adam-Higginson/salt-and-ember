"""The reef's sounds (#1143), made here from noise and sums. No recordings.

    py tools/reef/make_sounds.py [OUT_FOLDER [NAME ...]]

Water heard from inside and out, and the quiet crackle of a living reef. Everything peaks
about -6 dBFS and keeps the harsh highs off. After writing, each is measured: peak, loudness,
where its weight sits, how much is above 6 kHz and, for a loop, the step across its seam.
Needs numpy, scipy and imageio_ffmpeg.
"""
import pathlib
import sys
import wave

import numpy as np

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "audio"))
import grave_sounds as sea  # noqa: E402

RATE = sea.RATE
PEAK = 10 ** (-6 / 20)
times, between, level, tone = sea.times, sea.between, sea.level, sea.tone


def dice(seed):
    """Each sound has its own chances, so making one never changes another."""
    return np.random.default_rng(seed)


def noise(own, seconds):
    return own.standard_normal(int(seconds * RATE))


def two(make):
    return np.stack([make(), make()], 1)


def fade(sound, start=0.003, stop=0.04):
    t = np.arange(len(sound)) / RATE
    shape = np.minimum(np.clip(t / start, 0, 1), np.clip((t[-1] - t) / stop, 0, 1))
    return sound * shape[:, None]


def done(sound, peak=PEAK, high=7000):
    soft = np.stack([between(sound[:, ear], 0, high) for ear in range(2)], 1)
    return level(fade(soft), peak)


def mix(seconds, *parts):
    out = np.zeros((int(seconds * RATE), 2))
    for at, sound, loud in parts:
        i = int(at * RATE)
        end = min(i + len(sound), len(out))
        out[i:end] += sound[:end - i] * loud
    return out


def drips(own, seconds, how_many, low, high):
    """Single drops falling back: a small high plink each, bending upward."""
    parts = []
    for _i in range(how_many):
        note = own.uniform(low, high)
        t = times(0.07)
        drop = tone(note * (1 + 0.5 * t / 0.07)) * np.exp(-t * 75) * np.minimum(t * 600, 1)
        side = own.uniform(-0.8, 0.8)
        parts.append((seconds * own.random() ** 1.6 * 0.9,
                      np.stack([drop * (1 - side), drop * (1 + side)], 1) * 0.5, own.uniform(0.25, 1)))
    return mix(seconds, *parts)


def splash(seed, seconds, hard, low, high, drops):
    own = dice(seed)
    t = times(seconds)
    body = two(lambda: between(noise(own, seconds), low, high) * np.exp(-t * hard)
               * np.minimum(t * 220, 1) * (1 + 0.6 * between(noise(own, seconds), 0, 30) * 8))
    thud = tone(70 + 120 * np.exp(-t * 30)) * np.exp(-t * 24) * np.minimum(t * 300, 1)
    return done(mix(seconds, (0, level(body, 1), 1.0), (0, np.stack([thud, thud], 1), 0.45),
                    (0.08, level(drips(own, seconds - 0.1, drops, 900, 2600), 1), 0.35)))


def splash_1():
    return splash(11, 0.75, 9, 350, 3600, 9)


def splash_2():
    return splash(12, 0.65, 11, 420, 3200, 7)


def splash_3():
    return splash(13, 0.85, 8, 300, 4000, 12)


def surface_burst(seed=21, seconds=1.7):
    """Breaking up into the air: the water sheeting off, then drips."""
    own = dice(seed)
    t = times(seconds)
    up = two(lambda: between(noise(own, seconds), 250, 3800) * np.minimum(t * 45, 1) * np.exp(-t * 6.0))
    sheet = two(lambda: between(noise(own, seconds), 900, 3200) * np.exp(-((t - 0.28) / 0.17) ** 2))
    return done(mix(seconds, (0, level(up, 1), 0.9), (0, level(sheet, 1), 0.3),
                    (0.22, level(drips(own, 1.4, 30, 800, 2900), 1), 0.55)))


def surface_burst_2():
    return surface_burst(23, 1.5)


def surface_burst_3():
    return surface_burst(24, 1.9)


def lap(seed, centre):
    """A hand drawn through the top of the water: a soft slop and a trickle after it."""
    own = dice(seed)
    seconds = 0.8
    t = times(seconds)
    slop = two(lambda: between(noise(own, seconds), centre * 0.4, centre * 2.6)
               * np.sin(np.pi * np.minimum(t / 0.34, 1)) ** 1.5)
    air = sea.under(sea.bubbles(own, 0.5, 9, 0.0014, 0.005), 2600)
    return done(mix(seconds, (0, level(slop, 1), 0.7), (0.12, level(air, 1), 0.4),
                    (0.2, level(drips(own, 0.5, 5, 900, 2100), 1), 0.18)), high=4500)


def lap_1():
    return lap(101, 420)


def lap_2():
    return lap(102, 520)


def lap_3():
    return lap(103, 360)


def lap_4():
    return lap(104, 460)


def plunge_body():
    """The weight of a whole body going in: a slap, a deep thump and the roar of air."""
    own = dice(22)
    seconds = 1.9
    t = times(seconds)
    slap = two(lambda: between(noise(own, seconds), 200, 4200) * np.exp(-t * 16) * np.minimum(t * 300, 1))
    roar = two(lambda: between(noise(own, seconds), 90, 800) * np.minimum(t * 14, 1)
               * np.exp(-np.maximum(t - 0.18, 0) * 3.4))
    thump = tone(38 + 70 * np.exp(-t * 7)) * np.exp(-t * 3.6) * np.minimum(t * 70, 1)
    fizz = sea.under(sea.bubbles(own, 1.3, 110, 0.0016, 0.012, lambda r: r ** 2), 2800)
    return done(mix(seconds, (0, level(slap, 1), 0.6), (0.02, level(roar, 1), 0.7),
                    (0, np.stack([thump, thump], 1), 0.7), (0.12, level(fizz, 1), 0.55)))


def trickle(seed, seconds, how_many, small, big):
    own = dice(seed)
    got = sea.bubbles(own, seconds, how_many, small, big, lambda r: r ** 1.5)
    return done(sea.under(got, 3200))


def bubbles_1():
    return trickle(31, 1.1, 16, 0.0016, 0.007)


def bubbles_2():
    return trickle(32, 0.8, 9, 0.002, 0.009)


def bubbles_3():
    return trickle(33, 1.5, 26, 0.0013, 0.006)


def bubbles_4():
    return trickle(34, 0.6, 7, 0.0022, 0.008)


def swim(seed, centre):
    """An arm pulled through, heard from inside: a soft swell and a few bubbles off the hand."""
    own = dice(seed)
    seconds = 0.95
    t = times(seconds)
    swell = np.sin(np.pi * np.minimum(t / 0.8, 1) ** 0.7) ** 2
    water = two(lambda: between(noise(own, seconds), centre * 0.35, centre * 2.2) * swell)
    air = sea.under(sea.bubbles(own, 0.45, 7, 0.0015, 0.005), 2200)
    return done(mix(seconds, (0, level(water, 1), 0.8), (0.2, level(air, 1), 0.22)))


def swim_1():
    return swim(41, 230)


def swim_2():
    return swim(42, 290)


def surf_break_1(seed=151, seconds=2.6):
    """A shore wave falling over: a low thump, then a rush that swells and tumbles away."""
    own = dice(seed)
    t = times(seconds)
    thump = tone(46 + 75 * np.exp(-t * 6)) * np.exp(-t * 4.5) * np.minimum(t * 60, 1)

    def rush():
        rumble = between(noise(own, seconds), 80, 600)
        white = between(noise(own, seconds), 500, 4200)
        # The top opens as the lip comes down, and closes as it spreads out.
        opening = np.clip(t / 0.55, 0, 1) ** 1.5 * np.exp(-np.maximum(t - 0.55, 0) * 1.3)
        low = np.clip(t / 0.3, 0, 1) * np.exp(-np.maximum(t - 0.3, 0) * 1.7)
        tumble = np.clip(1 + between(noise(own, seconds), 1.5, 11) * 6, 0.35, 1.7)
        return level((level(rumble, 1) * low + level(white, 1) * opening * 0.85) * tumble, 1)

    fizz = sea.under(sea.bubbles(own, seconds - 0.5, 150, 0.0012, 0.009, lambda r: r ** 2), 3500)
    return done(mix(seconds, (0, two(rush), 0.85), (0.04, np.stack([thump, thump], 1), 0.6),
                    (0.4, level(fizz, 1), 0.3)))


def surf_break_2():
    return surf_break_1(152, 2.4)


def surf_break_3():
    return surf_break_1(153, 2.8)


def surf_wash_1(seed=161, seconds=1.6):
    """The broken water running up the sand: a soft, wide hiss."""
    own = dice(seed)
    t = times(seconds)
    shape = np.sin(np.pi * np.clip(t / seconds, 0, 1) ** 0.6) ** 1.6

    def hiss():
        sand = between(noise(own, seconds), 1100, 5200)
        body = between(noise(own, seconds), 300, 1400)
        grain = np.clip(1 + between(noise(own, seconds), 0, 24) * 5, 0.5, 1.5)
        return level((level(sand, 1) + level(body, 1) * 0.55) * grain * shape, 1)

    return done(two(hiss), high=6500)


def surf_wash_2():
    return surf_wash_1(162, 1.5)


def surf_wash_3():
    return surf_wash_1(163, 1.75)


def surf_drain_1(seed=171, seconds=3.2):
    """The water drawing back through the sand: thin, fizzing, and falling away."""
    own = dice(seed)
    t = times(seconds)
    shape = np.minimum(t / 0.35, 1) * np.clip(1 - t / seconds, 0, 1) ** 1.4

    def sheet():
        high = between(noise(own, seconds), 2200, 5500)
        low = between(noise(own, seconds), 600, 1900)
        turn = np.clip(t / (seconds * 0.8), 0, 1)
        return level((level(high, 1) * (1 - turn) + level(low, 1) * turn) * shape, 1)

    pops = sea.under(sea.bubbles(own, seconds, 260, 0.0007, 0.0028), 5000)[:len(t)]
    fizz = level(pops, 1) * shape[:len(pops), None]
    return done(mix(seconds, (0, two(sheet), 0.45), (0, fizz, 0.75)), high=6500)


def surf_drain_2():
    return surf_drain_1(172, 3.0)


def surf_drain_3():
    return surf_drain_1(173, 3.4)


def closed_loop(bed, over, peak):
    got = sea.closed(bed, over)
    return level(got, peak)


def joined_quietly(loop):
    """Turned round to join where it is quietest and flattest: coding the file bends its two ends a little."""
    flat = np.abs(loop.mean(1)) + 8 * np.abs(np.gradient(loop.mean(1)))
    calm = np.convolve(flat, np.ones(400) / 400, "same")
    return np.roll(loop, -int(np.argmin(calm[1000:-1000]) + 1000), axis=0)


def round_noise(own, n, low, high):
    """Filtered noise."""
    return between(own.standard_normal(n), low, high)


def reef_crackle(seconds=30.0, over=3.0):
    """What a real reef sounds like: a low hum, a haze of tiny snaps and the odd louder click."""
    own = dice(51)
    whole = seconds + over
    n = int(whole * RATE)
    bed = np.zeros((n, 2))
    for ear in range(2):
        swell = 0.6 + 0.4 * sea.between(own.standard_normal(n), 0, 0.7) * 25
        bed[:, ear] = level(round_noise(own, n, 70, 260) * np.clip(swell, 0.2, 1.4), 0.045) \
            + level(round_noise(own, n, 1400, 3400), 0.012)
    bed = sea.closed(bed, over)
    for _i in range(int(seconds * 34)):
        length = own.uniform(0.004, 0.012)
        t = times(length)
        note = own.uniform(1500, 4200)
        snap = np.sin(2 * np.pi * note * t) * np.exp(-t * own.uniform(500, 1100)) * np.minimum(t * 3000, 1)
        side = own.uniform(-1, 1)
        loud = own.random() ** 4 * 0.34 + 0.014
        sea.lay(bed, np.stack([snap * (1 - side) * 0.5, snap * (1 + side) * 0.5], 1),
                own.uniform(0, seconds), loud)
    for _i in range(26):
        t = times(0.06)
        note = own.uniform(320, 800)
        click = np.sin(2 * np.pi * note * t * (1 - 2 * t)) * np.exp(-t * 130)
        at = own.uniform(0, seconds)
        for k in range(int(own.integers(1, 5))):
            sea.lay(bed, np.stack([click, click], 1), at + k * own.uniform(0.07, 0.13),
                    own.uniform(0.03, 0.09), own.uniform(-0.8, 0.8))
    return level(bed, PEAK)


# How loud the deep's higher voice is, beside its hum.
BODY = 0.06


def abyss(seconds=40.0, over=5.0):
    """The deep off the lip: a soft low groan, and iron creaking a long way down."""
    own = dice(61)
    whole = seconds + over
    n = int(whole * RATE)
    place = np.arange(n) / RATE
    bed = np.zeros((n, 2))
    knots = own.uniform(0.2, 1.0, 16)
    swell = np.interp(place / 4.0, np.arange(len(knots)), knots)
    for ear in range(2):
        hum = tone(np.full(n, 43.0 + ear * 0.21)) * 0.5 + tone(np.full(n, 64.6 - ear * 0.17)) * 0.25
        bed[:, ear] = hum * swell * 0.22 + level(round_noise(own, n, 28, 130), 0.20)
    # The same voice an octave or two up, quiet: small speakers can't play the hum itself.
    air = dice(62)
    for ear in range(2):
        body = sum(tone(np.full(n, note + side)) * loud for note, side, loud in (
            (172.0, ear * 0.3, 1.0), (258.4, -ear * 0.25, 0.6), (193.5, ear * 0.2, 0.35)))
        bed[:, ear] += body * swell * BODY + level(round_noise(air, n, 150, 400), BODY * 1.6) * swell
    bed = sea.closed(bed, over)

    def far_groan(length, note, bend):
        t = times(length)
        pitch = note * (1 + bend * np.sin(np.pi * t / length) + 0.006 * np.sin(2 * np.pi * 3.1 * t))
        voice = sum(tone(pitch * k) / k ** 1.1 for k in (1, 2.01, 3.02)) \
            + sum(tone(pitch * k) * 0.42 / (k - 3) ** 0.5 for k in (4.01, 5.03, 6.02))
        return sea.room(level(voice * np.sin(np.pi * t / length) ** 2, 1.0), 4.0, 900, 0.85)

    def far_iron(length, note):
        t = times(length)
        stick = 0.55 + 0.45 * np.clip(np.sin(2 * np.pi * np.cumsum(9 + 14 * t / length) / RATE) * 3, -1, 1)
        rung = sum(tone(np.full(len(t), note * k) * (1 - 0.04 * t / length)) * w
                   for k, w in ((1, 1), (2.76, 0.4), (4.07, 0.15)))
        creak = between(rung * stick * np.sin(np.pi * t / length) ** 3, 80, 900)
        return sea.room(level(creak, 1.0), 4.0, 700, 0.85)

    for at, length, note, bend, side in ((5, 7.0, 71, 0.14, -0.4), (21, 8.5, 58, -0.1, 0.5),
                                         (33, 6.0, 88, 0.09, 0.0)):
        sea.lay(bed, level(far_groan(length, note, bend), 1.0), at, 0.24, side)
        sea.lay(bed, level(far_groan(length, note * 2, bend), 1.0), at, 0.09, side)
    for at, length, note, side in ((12.5, 2.2, 176, 0.7), (15.6, 1.1, 149, 0.6),
                                   (29, 2.8, 121, -0.7)):
        sea.lay(bed, level(far_iron(length, note), 1.0), at, 0.13, side)
    return joined_quietly(level(bed, PEAK))


def thin(seconds=8.0, over=1.0):
    """The air running out: a faint high ringing in your ears that wavers."""
    own = dice(71)
    whole = seconds + over
    n = int(whole * RATE)
    bed = np.zeros((n, 2))
    place = np.arange(n) / RATE
    for ear in range(2):
        ring = tone(np.full(n, 1870.0 + ear * 1.5)) + 0.5 * tone(np.full(n, 2505.0 - ear * 2.0))
        waver = 0.7 + 0.3 * np.sin(2 * np.pi * place * 0.875 + ear)
        bed[:, ear] = ring * waver + level(round_noise(own, n, 1500, 2600), 0.5)
    return closed_loop(bed, over, PEAK)


def sand_puff():
    own = dice(81)
    seconds = 0.8
    t = times(seconds)
    soft = two(lambda: between(noise(own, seconds), 90, 900) * np.minimum(t * 60, 1) * np.exp(-t * 8))
    grain = two(lambda: between(noise(own, seconds), 1200, 3000)
                * np.clip(between(noise(own, seconds), 0, 60) * 18, 0, 1) * np.exp(-t * 6))
    return done(mix(seconds, (0, level(soft, 1), 1.0), (0.03, level(grain, 1), 0.18)), high=4000)


def wood_step(seed, note):
    """A step on the jetty's boards, heard from below: dull, hollow, with no top."""
    own = dice(seed)
    t = times(0.4)
    wood = sum(np.sin(2 * np.pi * note * k * t) * np.exp(-t * d) * w
               for k, d, w in ((1, 20, 1), (2.3, 34, 0.45), (3.9, 55, 0.18)))
    slap = between(noise(own, 0.4), 80, 600) * np.exp(-t * 70)
    one = level(wood, 1) + level(slap, 0.4)
    return done(np.stack([one, one], 1), high=800)


def wood_step_1():
    return wood_step(91, 96)


def wood_step_2():
    return wood_step(92, 112)


def wood_step_3():
    return wood_step(93, 87)


def shimmer():
    """The shoal taking you in: a few small glassy notes, going up, soft."""
    own = dice(95)
    seconds = 2.2
    parts = []
    for i, note in enumerate((440.0, 523.3, 987.8, 1046.5, 1760.0)):
        t = times(1.4)
        bell = (tone(np.full(len(t), note)) + 0.25 * tone(np.full(len(t), note * 2.01))) \
            * np.exp(-t * 3.6) * np.minimum(t * 40, 1)
        side = own.uniform(-0.6, 0.6)
        parts.append((i * 0.11, np.stack([bell * (1 - side), bell * (1 + side)], 1) * 0.5, 0.9 - i * 0.1))
    dry = mix(seconds, *parts)
    wet = sea.room(level(dry[:, 0] + dry[:, 1], 1.0), 1.2, 4000, 0.5)[:len(dry)]
    return done(wet, high=5000)


def mouth(source, low, high, width):
    """[source] through one resonance of a mouth that moves from [low] to [high] sample by sample."""
    keep = np.exp(-np.pi * width / RATE)
    turn = 2 * keep * np.cos(2 * np.pi * np.linspace(low, high, len(source)) / RATE)
    out = np.zeros(len(source))
    one = two_back = 0.0
    for i in range(len(source)):
        now = (1 - keep) * source[i] + turn[i] * one - keep * keep * two_back
        two_back, one = one, now
        out[i] = now
    return out


def child_breath(own, seconds, opens, shape, width):
    """A breath through a small child's mouth: three resonances, each gliding as [opens] says."""
    air = between(noise(own, seconds), 250, 6000)
    got = sum(level(mouth(air, low, high, width * wide), 1) * loud
              for (low, high), wide, loud in zip(opens, (1.0, 1.4, 2.2), (1.0, 0.75, 0.4)))
    return level(got + level(air, 1) * 0.05, 1) * shape


def gasp(seed=131, inward=0.40, outward=0.75, size=1.0):
    """Air at last: a quick sharp breath in as the mouth opens, a tiny catch, and a soft one out."""
    own = dice(seed)
    t = times(inward)
    # In: it swells fast and stops short.
    shape = np.minimum(t / 0.05, 1) * (0.45 + 0.55 * t / inward) * np.clip((inward - t) / 0.035, 0, 1)
    drawn = child_breath(own, inward, ((520 * size, 1050 * size), (1550 * size, 2300 * size),
                                       (3100 * size, 3900 * size)), shape, 170)
    # The catch: the throat closing on the air for a moment.
    c = times(0.03)
    catch = np.sin(2 * np.pi * 390 * size * c) * np.exp(-c * 170) * np.minimum(c * 900, 1)
    # Out: softer, longer, the mouth closing again, and no shake in it.
    u = times(outward)
    ease = np.minimum(u / 0.11, 1) ** 1.5 * np.exp(-u * 3.4) * np.clip((outward - u) / 0.2, 0, 1)
    let_go = child_breath(own, outward, ((880 * size, 520 * size), (1750 * size, 1350 * size),
                                         (3200 * size, 2850 * size)), ease, 240)
    seconds = inward + 0.18 + outward
    one = lambda sound: np.stack([sound, sound], 1)
    return done(mix(seconds, (0, one(drawn), 1.0), (inward + 0.055, one(catch), 0.16),
                    (inward + 0.17, one(level(let_go, 1)), 0.45)), high=6000)


def gasp_2():
    return gasp(132, 0.34, 0.68, 1.07)


def gasp_3():
    return gasp(133, 0.45, 0.85, 0.95)


def lantern_wake():
    """An old lantern remembering: warm low notes on the lantern's own A, C and B."""
    seconds = 3.6
    parts = []
    for at, note, loud in ((0.0, 220.0, 0.8), (0.34, 261.63, 0.8), (0.80, 493.88, 0.55), (0.80, 246.94, 0.6)):
        t = times(2.7)
        warm = (tone(np.full(len(t), note)) + 0.35 * tone(np.full(len(t), note * 2)) * np.exp(-t * 2)
                + 0.10 * tone(np.full(len(t), note * 3)) * np.exp(-t * 5)) * np.exp(-t * 1.5) * np.minimum(t * 16, 1)
        parts.append((at, np.stack([warm, warm], 1), loud))
    dry = mix(seconds, *parts)
    return done(sea.room(level(dry[:, 0], 1.0), 2.0, 2600, 0.45)[:len(dry)], high=3500)


def lapping(seconds=24.0, over=3.0):
    """The sea round your ears as you float: slow slops, near and to one side."""
    own = dice(111)
    n = int((seconds + over) * RATE)
    bed = np.stack([level(round_noise(own, n, 180, 900), 0.02) for _ear in range(2)], 1)
    bed = sea.closed(bed, over)
    at = 0.4
    while at < seconds - 1.0:
        length = own.uniform(0.5, 0.95)
        t = times(length)
        centre = own.uniform(260, 560)
        slop = between(noise(own, length), centre * 0.5, centre * 2.4) * np.sin(np.pi * t / length) ** 2
        side = own.uniform(-0.7, 0.7)
        sea.lay(bed, level(np.stack([slop * (1 - side), slop * (1 + side)], 1), 1.0), at, own.uniform(0.12, 0.34))
        drop = drips(own, 0.5, 3, 800, 1900)
        sea.lay(bed, level(drop, 1.0), at + length * 0.6, own.uniform(0.02, 0.07))
        at += own.uniform(0.7, 1.7)
    return level(bed, PEAK)


def current(seconds=16.0, over=3.0):
    """Water going somewhere, heard from inside it: a rush that leans and eases."""
    own = dice(121)
    n = int((seconds + over) * RATE)
    place = np.arange(n) / RATE
    bed = np.zeros((n, 2))
    for ear in range(2):
        lean = 0.65 + 0.35 * np.sin(2 * np.pi * place / 5.3 + ear * 0.9)
        bed[:, ear] = level(round_noise(own, n, 140, 620), 0.30) * lean + level(round_noise(own, n, 620, 1700), 0.06) * lean ** 2
    return closed_loop(bed, over, PEAK)


def falls_below(seconds=14.0, over=2.5):
    """A waterfall heard from under its pool: all rumble, with the air it drags down turning over in it."""
    own = dice(141)
    n = int((seconds + over) * RATE)
    place = np.arange(n) / RATE
    bed = np.zeros((n, 2))
    for ear in range(2):
        roll = 0.8 + 0.2 * np.sin(2 * np.pi * place / 1.9 + ear * 1.3) * np.sin(2 * np.pi * place / 0.73)
        bed[:, ear] = level(round_noise(own, n, 45, 210), 0.42) * roll + level(round_noise(own, n, 210, 760), 0.13) * roll ** 3
    return joined_quietly(closed_loop(bed, over, PEAK))


ONE_SHOTS = (splash_1, splash_2, splash_3, surface_burst, surface_burst_2, surface_burst_3, lap_1, lap_2, lap_3, lap_4,
             gasp, gasp_2, gasp_3, lantern_wake, plunge_body, bubbles_1, bubbles_2,
             bubbles_3, bubbles_4, swim_1, swim_2, sand_puff, wood_step_1, wood_step_2,
             wood_step_3, shimmer,
             surf_break_1, surf_break_2, surf_break_3, surf_wash_1, surf_wash_2, surf_wash_3,
             surf_drain_1, surf_drain_2, surf_drain_3)
def asleep(seconds=11.0):
    """Something very big breathing in its sleep, felt more than heard: in, held, out, and a rest.

    ReefCut.BREATH and breath_at keep the same time."""
    own = dice(191)
    t = times(seconds)
    share = t / seconds
    ease = lambda a, b: (lambda k: k * k * (3 - 2 * k))(np.clip((share - a) / (b - a), 0, 1))
    draws = np.sin(np.pi * np.clip(share / 0.38, 0, 1)) ** 1.5
    lets_go = ease(0.44, 0.52) * (1 - ease(0.52, 0.92))
    note = 41 + 5 * ease(0, 0.38) - 9 * ease(0.46, 0.9)
    hum = tone(note) + 0.5 * tone(note * 2.01) + 0.22 * tone(note * 3.02)
    hum = level(hum * (0.35 * draws + 1.0 * lets_go) * (1 + 0.25 * np.sin(2 * np.pi * 5.5 * t)), 1)
    rush = two(lambda: between(noise(own, seconds), 70, 340) * draws * 0.55 + between(noise(own, seconds), 50, 210) * lets_go)
    return done(mix(seconds, (0, np.stack([hum, hum], 1), 0.8), (0, level(rush, 1), 0.7)), high=900)


def big_voice(note, loud, own, seconds):
    """A great throat: a slow note and its overtones, rough at the edges, with the room round it."""
    t = times(seconds)
    wander = 1 + 0.012 * between(noise(own, seconds), 0.2, 4) * 40
    body = sum(k * tone(note * n * np.clip(wander, .96, 1.04)) for n, k in ((1, 1.0), (2, .55), (3, .30), (4.02, .14), (5.03, .07)))
    body = body * loud * (1 + 0.18 * np.sin(2 * np.pi * 6.1 * t))
    return sea.room(level(body, 1), 3.2, 1500, 0.5)[:len(t)]


def rise_fall(t, a, top, b):
    k = np.interp(t, [a, top, b], [0, 1, 0], left=0, right=0)
    return k * k * (3 - 2 * k)


def starback_stir():
    """Her breath catches, and a groan goes down the length of her."""
    own, seconds = dice(201), 5.5
    t = times(seconds)
    groan = big_voice(np.interp(t, [0, .5, 1.6, 3.6, 5.5], [58, 62, 79, 52, 44]), rise_fall(t, .3, 1.5, 4.4), own, seconds)
    water = two(lambda: between(noise(own, seconds), 40, 260) * rise_fall(t, .4, 1.9, 4.6))
    return done(mix(seconds, (0, groan, .8), (0, level(water, 1), .6)), high=1600)


def starback_turn():
    """She rolls over: a low complaint, then all the water in the room on the move."""
    own, seconds = dice(202), 8.0
    t = times(seconds)
    groan = big_voice(np.interp(t, [0, .8, 2.4, 5], [66, 88, 47, 38]), rise_fall(t, .1, 1.1, 3.6), own, seconds)
    swell = two(lambda: between(noise(own, seconds), 45, 620) * rise_fall(t, 1.9, 3.4, 7.6))
    thump = tone(30 + 44 * np.exp(-np.maximum(t - 2.6, 0) * 5)) * np.where(t > 2.6, np.exp(-(t - 2.6) * 2.2) * np.minimum((t - 2.6) * 30, 1), 0)
    return done(mix(seconds, (0, groan, .7), (0, level(swell, 1), .9), (0, np.stack([thump, thump], 1), .7)), high=2400)


def starback_wake():
    """She wakes and sings on the way up: the lantern's own A, C and B, five notes long and very low."""
    own, seconds = dice(203), 24.0
    t = times(seconds)
    parts = []
    for at, lasts, begins, ends in ((1.0, 4.6, 55.0, 65.4), (5.2, 4.2, 65.4, 123.5), (9.8, 5.0, 110.0, 130.8),
                                    (15.0, 4.0, 123.5, 110.0), (18.6, 5.2, 110.0, 55.0)):
        u = times(lasts)
        k = np.clip(u / lasts, 0, 1)
        note = begins * (ends / begins) ** (np.clip((k - .3) / .45, 0, 1) ** 2 * (3 - 2 * np.clip((k - .3) / .45, 0, 1)))
        parts.append((at, big_voice(note, np.sin(np.pi * k) ** 1.2, own, lasts), .55 if at < 5 else .8))
    water = two(lambda: between(noise(own, seconds), 50, 480) * (rise_fall(t, 6.5, 9.5, 15) + .5 * rise_fall(t, 13, 17, 23)))
    return done(mix(seconds, *parts, (0, level(water, 1), .45)), high=2600)


ONE_SHOTS += (starback_stir, starback_turn, starback_wake)
LOOPS = (reef_crackle, abyss, thin, lapping, current, falls_below, asleep)


def save_wav(sound, path):
    whole = (np.clip(sound, -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as out:
        out.setnchannels(2)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(whole.tobytes())


def measure(name, sound, loops):
    flat = sound.mean(1)
    power = np.abs(np.fft.rfft(flat)) ** 2
    pitch = np.fft.rfftfreq(len(flat), 1 / RATE)
    line = "%-14s %5.1f s  peak %5.1f  rms %6.1f  centre %5.0f Hz  over 6k %5.2f%%" % (
        name, len(sound) / RATE, 20 * np.log10(np.abs(sound).max()),
        10 * np.log10(np.mean(sound ** 2)), (power * pitch).sum() / power.sum(),
        100 * power[pitch > 6000].sum() / power.sum())
    if loops:
        # The step across the join against the usual step between samples.
        usual = np.percentile(np.abs(np.diff(flat)), 99)
        line += "  seam %.2f of the 99th step" % (abs(flat[0] - flat[-1]) / usual)
    print(line)


def main():
    out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "assets/audio/reef")
    out.mkdir(parents=True, exist_ok=True)
    wanted = sys.argv[2:]
    for make in ONE_SHOTS + LOOPS:
        name = make.__name__
        if wanted and name not in wanted:
            continue
        sound = make()
        loops = make in LOOPS
        if loops:
            sea.save(sound, str(out / (name + ".ogg")))
        else:
            save_wav(sound, out / (name + ".wav"))
        measure(name, sound, loops)


if __name__ == "__main__":
    main()
