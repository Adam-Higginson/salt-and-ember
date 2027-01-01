"""The watch house's sounds, cut, cleaned and levelled from ElevenLabs recordings.

    py tools/audio/watch_sounds.py

Reads assets/third_party/elevenlabs/watch/raw/*.wav and writes the finished sounds beside that folder:
three clacks of the signal lamp's shutter, and loops of the flag, the quill, Bram's net and Bram asleep.
Both stay in the private art library.
"""
import os

import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfiltfilt

HERE = os.path.join("assets", "third_party", "elevenlabs", "watch")
# Where each clack begins in the recording, in seconds.
CLACKS = (0.50, 4.60, 8.33)
# The lowest sound kept (Hz), how loud it ends up (RMS) and the loudest single knock allowed.
LOOPS = dict(flag=(90, 0.050, 0.35), quill=(260, 0.030, 0.30), snore=(70, 0.055, 0.40), net=(160, 0.028, 0.22))
# Seconds at the end laid over the beginning, so a loop has no seam.
JOIN = 1.2


def read(name):
    sound, rate = sf.read(os.path.join(HERE, "raw", name + ".wav"))
    return sound, rate


def low_cut(sound, rate, hertz):
    return sosfiltfilt(butter(4, hertz, "highpass", fs=rate, output="sos"), sound)


def write(name, sound, rate):
    path = os.path.join(HERE, name + ".ogg")
    sf.write(path, sound.astype(np.float32), rate, format="OGG", subtype="VORBIS")
    print("%-10s %5.2f s, peak %.2f, rms %.3f" % (name, len(sound) / rate, abs(sound).max(), np.sqrt((sound ** 2).mean())))


def main():
    sound, rate = read("shutter")
    sound = low_cut(sound, rate, 120)
    for number, start in enumerate(CLACKS, 1):
        cut = sound[int(start * rate):int((start + 0.42) * rate)].copy()
        cut *= np.minimum(1, np.arange(len(cut)) / (0.004 * rate)) * np.minimum(1, np.arange(len(cut))[::-1] / (0.12 * rate))
        write("shutter_%d" % number, cut / abs(cut).max() * 0.6, rate)
    for name, (hertz, loud, top) in LOOPS.items():
        sound, rate = read(name)
        sound = low_cut(sound, rate, hertz)
        sound *= loud / np.sqrt((sound ** 2).mean())
        # Knocks are rounded off and not chopped.
        sound = np.tanh(sound / top) * top
        join = int(JOIN * rate)
        ramp = np.sin(np.linspace(0, np.pi / 2, join))
        loop = sound[:-join].copy()
        loop[:join] = loop[:join] * ramp + sound[-join:] * ramp[::-1]
        write(name, loop, rate)


main()
