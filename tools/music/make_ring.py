#!/usr/bin/env python3
"""Geräusche für den Boxring der Unterstadt: Menge, Jubel, Glocke. Alles gerechnet. Aufruf: make_ring.py <zielordner>"""
import sys, os, subprocess, numpy as np
from scipy.signal import butter, sosfilt
SR = 44100
rng = np.random.default_rng(3)
def bp(x, a, b): return sosfilt(butter(2, [a, b], "band", fs=SR, output="sos"), x)
def voice(length, f0, vowel, rise):
    """Ein Rufer: Sägezahn durch zwei Formanten."""
    n = int(SR * length); t = np.arange(n) / SR
    f = f0 * (1 + rise * np.sin(np.pi * t / length)) * (1 + 0.012 * np.sin(2 * np.pi * 5.3 * t + rng.random() * 6))
    phase = np.cumsum(f) / SR
    saw = 2 * (phase % 1) - 1 + 0.25 * rng.standard_normal(n)
    out = bp(saw, vowel[0] * 0.82, vowel[0] * 1.2) + 0.6 * bp(saw, vowel[1] * 0.88, vowel[1] * 1.14)
    return out * np.sin(np.pi * np.clip(t / length, 0, 1)) ** 0.7
VOWELS = [(700, 1150), (560, 900), (420, 2000), (640, 1700)]
def crowd(length, calls, loud):
    x = np.zeros(int(SR * (length + 2)))
    for _ in range(calls):
        d = rng.uniform(0.35, 1.5) * (1.3 if loud else 1.0)
        v = voice(d, rng.uniform(95, 260) * (1.35 if loud else 1.0), VOWELS[rng.integers(4)], rng.uniform(0.0, 0.35))
        at = int(rng.uniform(0, length) * SR); x[at:at + len(v)] += v * rng.uniform(0.2, 1.0)
    noise = bp(rng.standard_normal(len(x)), 350, 2600) * (0.10 if loud else 0.05)
    claps = np.zeros(len(x))
    for _ in range(int(length * (45 if loud else 7))):
        at = int(rng.uniform(0, length) * SR); n = 900
        claps[at:at + n] += rng.standard_normal(n) * np.exp(-np.arange(n) / 160) * rng.uniform(0.1, 0.5)
    return x + noise * np.abs(x).max() + bp(claps, 700, 5000) * 0.6
def save(name, x, folder, loop=False):
    if loop:
        n = int(1.5 * SR); body = x[:-n].copy(); body[:n] = body[:n] * np.linspace(0, 1, n) + x[-n:] * np.linspace(1, 0, n); x = body
    x = np.tanh(x / np.abs(x).max() * 1.6) * 0.8
    raw = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "3", os.path.join(folder, name)], input=raw, check=True)
out = sys.argv[1]
save("ring_crowd.ogg", crowd(14, 230, False), out, True)
c = crowd(3.2, 190, True); t = np.arange(len(c)) / SR
save("ring_cheer.ogg", c * np.clip(t / 0.25, 0, 1) * np.exp(-np.clip(t - 2.0, 0, None) * 1.6), out)
n = int(SR * 2.6); t = np.arange(n) / SR; bell = np.zeros(n)
for hit in (0.0, 0.32, 0.64):
    s = t - hit; on = s > 0
    for f, a, d in ((1180, 1, 3.0), (1760, .6, 4.2), (2490, .5, 5.5), (3370, .35, 7.0), (590, .4, 2.2)):
        bell += on * a * np.sin(2 * np.pi * f * s) * np.exp(-np.clip(s, 0, None) * d)
save("ring_bell.ogg", bell, out)
