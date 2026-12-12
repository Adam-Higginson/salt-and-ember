"""Measure the opening piano so the cuts can be put on the music."""
import sys
import wave

import numpy as np

path = sys.argv[1]
w = wave.open(path)
rate = w.getframerate()
chans = w.getnchannels()
raw = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16)
x = raw.reshape(-1, chans).mean(axis=1).astype(np.float64) / 32768.0
dur = len(x) / rate
print(f"length {dur:.2f}s  rate {rate}  peak {np.abs(x).max():.3f}")

HOP = int(rate * 0.05)          # 50 ms
WIN = int(rate * 0.10)
frames = (len(x) - WIN) // HOP
t = np.arange(frames) * HOP / rate
rms = np.array([np.sqrt((x[i * HOP:i * HOP + WIN] ** 2).mean()) for i in range(frames)])
db = 20 * np.log10(np.maximum(rms, 1e-7))

# Spectral flux, for note onsets.
NFFT = 2048
spec = np.array([
    np.abs(np.fft.rfft(x[i * HOP:i * HOP + NFFT] * np.hanning(NFFT)))
    for i in range(min(frames, (len(x) - NFFT) // HOP))
])
flux = np.maximum(0, np.diff(spec, axis=0)).sum(axis=1)
flux = np.concatenate([[0], flux])
ft = np.arange(len(flux)) * HOP / rate

# Smooth the loudness over ~1 s to find phrases, not individual notes.
k = 21
smooth = np.convolve(db, np.ones(k) / k, mode="same")

print("\n=== loudness, one line a second (smoothed dB, bar = level) ===")
for sec in range(int(dur) + 1):
    i = np.argmin(np.abs(t - sec))
    if i >= len(smooth):
        break
    lvl = smooth[i]
    bar = "#" * max(0, int((lvl + 60) / 1.6))
    print(f"{sec:5d}s {lvl:7.1f} {bar}")

print("\n=== the loudest moments (smoothed) ===")
order = np.argsort(smooth)[::-1]
seen = []
for i in order:
    if all(abs(t[i] - s) > 6.0 for s in seen):
        seen.append(t[i])
        print(f"  {t[i]:7.2f}s   {smooth[i]:6.1f} dB")
    if len(seen) >= 8:
        break

print("\n=== quiet points (candidate phrase ends / cut points) ===")
# Local minima of the smoothed curve, at least 4 s apart, after the first note.
mins = []
for i in range(k, len(smooth) - k):
    if t[i] < 6.0:
        continue
    lo = smooth[max(0, i - 30):i + 30]
    if smooth[i] <= lo.min() + 0.01:
        if all(abs(t[i] - m) > 4.0 for m in mins):
            mins.append(t[i])
            print(f"  {t[i]:7.2f}s   {smooth[i]:6.1f} dB")

print("\n=== first note ===")
loud = np.where(rms > rms.max() * 0.02)[0]
print(f"  audio starts about {t[loud[0]]:.2f}s")

print("\n=== strongest onsets (new phrases / accents) ===")
thresh = np.percentile(flux, 97)
last = -9
for i in range(len(flux)):
    if flux[i] > thresh and ft[i] - last > 2.5:
        last = ft[i]
        print(f"  {ft[i]:7.2f}s   flux {flux[i]:8.1f}")

print("\n=== ends ===")
tail = np.where(rms > rms.max() * 0.02)[0]
print(f"  last sound about {t[tail[-1]]:.2f}s")
