#!/usr/bin/env python3
"""Klang beim Freischalten: ein kurzer Zweiklang und ein größerer Akkord. Alles gerechnet. Aufruf: make_unlock.py <zielordner>"""
import sys, os, numpy as np
from scipy.io import wavfile
SR = 44100
def bell(f, length, loud):
    t = np.arange(int(SR * length)) / SR
    tone = sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * d) for k, a, d in [(1, 1, 4.2), (2.0, .35, 6), (3.01, .16, 9), (5.4, .06, 16)])
    return loud * tone * np.minimum(1, t / 0.004)
def mix(notes, length):
    x = np.zeros(int(SR * length))
    for at, f, loud in notes:
        n = bell(f, length - at, loud); i = int(at * SR); x[i:i + len(n)] += n[:len(x) - i]
    x *= np.minimum(1, (length - np.arange(len(x)) / SR) / 0.15)
    return (x / np.abs(x).max() * 0.8 * 32767).astype(np.int16)
folder = sys.argv[1]
wavfile.write(os.path.join(folder, "unlock.wav"), SR, mix([(0, 659.3, 1), (.11, 987.8, 1)], 1.1))
wavfile.write(os.path.join(folder, "unlock_big.wav"), SR, mix([(0, 392, .8), (.10, 523.3, .9), (.20, 659.3, .9), (.32, 784, 1), (.32, 1046.5, .8), (.32, 261.6, .7)], 2.2))
