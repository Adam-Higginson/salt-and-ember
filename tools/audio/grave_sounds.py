"""The sounds of the Grave of the Lanterns, made here from noise and sums (no recordings).

    python tools/audio/grave_sounds.py [OUT_FOLDER]

A place that is nearly the one you know and wrong: a drone that never settles on a note,
breath with nobody breathing, wet clicks close to your ear, and far off things calling
backwards. Needs numpy, scipy and imageio_ffmpeg (for the .ogg files).

fog_dread.ogg   the still heart of the fog, a loop
deep_dread.ogg  the same place from under the water, a loop
pull.ogg        the dead drawing his light down: it swells and stops short
stir.ogg        the vast thing, turning over
flare.ogg       his light thrown out: breath and warmth, no bell in it
"""

import os
import subprocess
import sys
import tempfile
import wave

import imageio_ffmpeg
import numpy as np
from scipy import signal

RATE = 44100
random = np.random.default_rng(16)


def times(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def between(sound, low, high, order=2):
    if low <= 0:
        way = signal.butter(order, high, "low", fs=RATE, output="sos")
    else:
        way = signal.butter(order, [low, high], "band", fs=RATE, output="sos")
    return signal.sosfilt(way, sound)


def noise(seconds):
    return random.standard_normal(int(seconds * RATE))


def wander(seconds, every, low, high):
    """A value that drifts between low and high and ends where it began."""
    points = max(3, int(seconds / every))
    values = random.uniform(low, high, points)
    values = np.append(values, values[0])
    place = np.linspace(0, points, int(seconds * RATE), endpoint=False)
    step = place.astype(int)
    part = place - step
    part = part * part * (3 - 2 * part)
    return values[step] * (1 - part) + values[step + 1] * part


def tone(pitch):
    """A sine whose pitch may change as it goes."""
    return np.sin(2 * np.pi * np.cumsum(pitch) / RATE)


def level(sound, peak):
    return sound / max(np.max(np.abs(sound)), 1e-9) * peak


def room(sound, seconds=4.0, dark=1800, wet=0.6):
    """A big, dark, wet place, each ear hearing it a little differently."""
    t = times(seconds)
    sides = []
    for _side in range(2):
        tail = between(noise(seconds), 60, dark) * np.exp(-t * 5.0 / seconds)
        tail /= np.sqrt(np.sum(tail ** 2))
        ring = signal.fftconvolve(sound, tail)
        dry = np.pad(sound, (0, len(ring) - len(sound)))
        sides.append(dry * (1 - wet) + ring * wet)
    return np.stack(sides, 1)


def lay(bed, sound, at, loud, side=0.0):
    """Puts a sound in the bed, going round the end of a loop to its beginning."""
    where = (int(at * RATE) + np.arange(len(sound))) % len(bed)
    bed[where, 0] += sound[:, 0] * loud * (1 - max(side, 0))
    bed[where, 1] += sound[:, 1] * loud * (1 + min(side, 0))


def closed(sound, overlap):
    """Folds the end of a stretch over its beginning, so it goes round without a seam."""
    n = int(overlap * RATE)
    up = np.sin(np.linspace(0, np.pi / 2, n))[:, None]
    whole = sound[:-n].copy()
    whole[:n] = whole[:n] * up + sound[-n:] * up[::-1]
    return whole


def call(seconds, start, end, rough):
    """Something a long way off, calling: heard backwards."""
    t = times(seconds)
    pitch = start * (end / start) ** (t / seconds) * (1 + 0.012 * np.sin(2 * np.pi * 4.7 * t))
    voice = sum(tone(pitch * k) / k ** 1.4 for k in (1, 2.01, 2.98, 4.03))
    voice *= 1 + rough * between(noise(seconds), 0, 45) * 6
    voice *= np.exp(-t * 2.6 / seconds) * np.minimum(t * 12, 1)
    return room(level(voice, 1.0), 3.5, 1300, 0.85)[::-1]


def wet_clicks(seconds):
    """A run of small damp ticks, like a throat."""
    out = np.zeros(int((seconds + 0.2) * RATE))
    at, gap = 0.0, random.uniform(0.09, 0.14)
    while at < seconds:
        t = times(0.05)
        pitch = random.uniform(420, 900)
        tick = np.sin(2 * np.pi * pitch * t * (1 - 3 * t)) * np.exp(-t * 170)
        i = int(at * RATE)
        out[i:i + len(tick)] += tick * random.uniform(0.4, 1.0)
        gap *= random.uniform(0.80, 1.12)
        at += max(gap, 0.022)
    return room(between(out, 200, 2600), 1.6, 2200, 0.45)


def breath(seconds, low, high):
    air = between(noise(seconds), low, high)
    t = times(seconds) / seconds
    return room(level(air * np.sin(np.pi * t ** 1.7) ** 2, 1.0), 2.5, 1600, 0.6)


def drone(seconds, notes, drift):
    """Notes that rub against each other and never agree."""
    sides = []
    for side in range(2):
        out = 0
        for i, note in enumerate(notes):
            pitch = note * wander(seconds, 5.0, 1 - drift, 1 + drift)
            out = out + tone(pitch + side * 0.23) * wander(seconds, 6.0, 0.2, 1.0) / (1 + i * 0.35)
        sides.append(out)
    return np.stack(sides, 1)


def fog_dread(seconds=48.0, over=4.0):
    whole = seconds + over
    bed = level(drone(whole, (55.0, 58.3, 82.4, 116.5, 164.8), 0.018), 0.20)
    # A thin whine right at the edge of hearing it.
    whine = drone(whole, (1244.0, 1318.0, 1861.0), 0.006) * wander(whole, 5.0, 0.0, 1.0)[:, None]
    bed += level(whine, 0.030)
    for side in range(2):
        air = between(noise(whole), 140, 620) * wander(whole, 2.6, 0.15, 1.0)
        bed[:, side] += level(air, 0.15)
    bed = closed(bed, over)
    for at, start, end, side in ((6, 210, 128, -0.7), (19, 150, 236, 0.6), (33, 262, 139, 0.2),
                                 (42, 118, 92, -0.4)):
        lay(bed, level(call(3.2, start, end, 0.5), 1.0), at, 0.46, side)
    for at, side in ((3.5, 0.8), (14.6, -0.8), (28.0, 0.5), (38.5, -0.6)):
        lay(bed, level(wet_clicks(random.uniform(0.7, 1.5)), 1.0), at, 0.34, side)
    for at, side in ((10, 0.5), (24, -0.6), (30.5, 0.7), (45, -0.2)):
        lay(bed, level(breath(3.4, 300, 1500), 1.0), at, 0.34, side)
    return level(bed, 0.72)


def deep_dread(seconds=40.0, over=4.0):
    whole = seconds + over
    bed = level(drone(whole, (49.0, 51.9, 73.4, 103.8), 0.022), 0.26)
    for side in range(2):
        bed[:, side] += level(between(noise(whole), 0, 240) * wander(whole, 3.0, 0.3, 1.0), 0.20)
    bed = closed(bed, over)
    for at, start, end, side in ((4, 98, 61, 0.5), (16, 73, 116, -0.6), (27, 131, 82, 0.1)):
        lay(bed, level(call(5.0, start, end, 0.35), 1.0), at, 0.50, side)
    # Old iron, a long way down.
    for at, note, side in ((9, 187, -0.7), (22, 143, 0.7), (35, 211, -0.2)):
        t = times(3.0)
        groan = tone(note * (1 + 0.05 * np.sin(2 * np.pi * 0.7 * t) + 0.02 * between(noise(3.0), 0, 14) * 30))
        groan = groan * np.sin(np.pi * t / 3.0) ** 2 * (0.6 + 0.4 * signal.sawtooth(2 * np.pi * 19 * t))
        lay(bed, level(room(between(groan, 90, 900), 3.0, 700, 0.8), 1.0), at, 0.36, side)
    return level(bed, 0.72)


def pull(seconds=5.2):
    t = times(seconds)
    u = t / seconds
    pitch = 46 + 88 * u ** 2.2
    body = tone(pitch) + 0.7 * tone(pitch * 1.059) + 0.4 * tone(pitch * 2.02)
    air = between(noise(seconds), 180, 900) * u * 3
    shake = 0.65 + 0.35 * np.sin(2 * np.pi * np.cumsum(4 + 13 * u) / RATE)
    sound = (level(body, 1) + level(air, 0.7)) * u ** 1.8 * shake * np.minimum((1 - u) * 30, 1)
    return level(room(sound, 2.2, 900, 0.35), 0.75)


def stir(seconds=5.0):
    t = times(seconds)
    u = t / seconds
    pitch = 58 - 24 * u + 5 * np.sin(2 * np.pi * 0.9 * t)
    throat = sum(tone(pitch * k) / k for k in range(1, 7))
    throat *= 0.7 + 0.3 * signal.sawtooth(2 * np.pi * 11 * t)
    sound = between(throat, 28, 420) * np.sin(np.pi * u ** 0.6) ** 1.5
    return level(room(level(sound, 1), 4.0, 420, 0.55), 0.75)


def flare(seconds=3.2):
    t = times(seconds)
    rush = between(noise(seconds), 200, 2400) * np.minimum(t * 9, 1) * np.exp(-t * 2.2)
    low = tone(np.full(len(t), 62.0) + 40 * np.exp(-t * 6)) * np.exp(-t * 2.4) * np.minimum(t * 40, 1)
    warm = sum(tone(np.full(len(t), f)) for f in (147, 220.5, 294.4, 441)) \
        * np.minimum(t * 1.6, 1) * np.exp(-t * 1.3)
    return level(room(level(rush, 0.7) + level(low, 0.8) + level(warm, 0.35), 3.0, 2600, 0.4), 0.75)


def save(sound, path):
    whole = (np.clip(sound, -1, 1) * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as folder:
        plain = os.path.join(folder, "plain.wav")
        with wave.open(plain, "wb") as out:
            out.setnchannels(2)
            out.setsampwidth(2)
            out.setframerate(RATE)
            out.writeframes(whole.tobytes())
        subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-y", "-loglevel", "error", "-i", plain,
                        "-c:a", "libvorbis", "-q:a", "4", path], check=True)
    print(os.path.basename(path), "%.1f s" % (len(sound) / RATE), os.path.getsize(path) // 1024, "KB")


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "assets/audio/grave"
    os.makedirs(out, exist_ok=True)
    for make in (fog_dread, deep_dread, pull, stir, flare):
        save(make(), os.path.join(out, make.__name__ + ".ogg"))


if __name__ == "__main__":
    main()
