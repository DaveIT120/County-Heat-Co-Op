#!/usr/bin/env python3
"""Nahkampf, komplett gerechnet: Klinge zischt, schneidet, klirrt; Schläger und Fäuste treffen dumpf. Aufruf: python tools/sounds/make_fight.py"""
import os, wave
import numpy as np
R = 32000; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio", "arms")
rng = np.random.default_rng(23)

def band(noise, centre, width):
    """Rauschen durch einen wandernden Bandpass (centre: Hz je Abtastwert)."""
    y = np.zeros_like(noise); low = b = 0.0
    f = 2 * np.sin(np.pi * np.minimum(centre, R / 6.5) / R)
    for i, x in enumerate(noise):
        low += f[i] * b; high = x - low - width * b; b += f[i] * high; y[i] = b
    return y

def save(name, y, peak):
    y = np.tanh(y / np.max(np.abs(y)) * 1.4) * peak
    y[-500:] *= np.linspace(1, 0, 500)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(R); f.writeframes((y * 32767).astype("<i2").tobytes())

def swing(length, top, low, width, at=.42, sharp=7.0):
    t = np.arange(int(R * length)) / R / length
    env = np.exp(-(np.abs(t - at) * sharp) ** 1.7)
    return band(rng.normal(0, 1, len(t)), low + (top - low) * env, width) * env

def ring(freqs, length, damp):
    t = np.arange(int(R * length)) / R
    return sum(a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t * damp * (.5 + f / 4200)) for f, a in freqs)

def add(*parts):
    n = max(int(a * R) + len(y) for y, a, g in parts); out = np.zeros(n)
    for y, a, g in parts: i = int(a * R); out[i:i + len(y)] += y / np.max(np.abs(y)) * g
    return out

def thump(low, length, drop):
    t = np.arange(int(R * length)) / R
    return np.sin(2 * np.pi * np.cumsum(low * (1 + drop * np.exp(-t * 45))) / R) * np.exp(-t * 15)

def burst(length, damp, tone, width=.6):
    n = int(R * length); t = np.arange(n) / R
    return band(rng.normal(0, 1, n), np.full(n, float(tone)), width) * np.exp(-t * damp)

for i in (1, 2, 3):
    f = [1.0, 1.13, .9][i - 1]
    save("blade_swing_%d" % i, add((swing(.30, 5200 * f, 900, .35), 0, 1), (swing(.30, 2400 * f, 420, .5), .01, .55), (ring([(4300 * f, 1), (6900 * f, .5)], .26, 16), .09, .07)), .62)
    save("heavy_swing_%d" % i, add((swing(.36, 1300 * f, 170, .45, .45, 6), 0, 1), (swing(.36, 620 * f, 90, .6, .45, 6), .01, .8)), .72)
    save("blade_hit_%d" % i, add((burst(.05, 90, 3600 * f, .5), 0, .7), (thump(84 * f, .24, 1.4), .004, .85), (burst(.20, 24, 1250 * f, .35), .012, .75), (burst(.16, 30, 520 * f, .4), .03, .6)), .92)
    save("fist_hit_%d" % i, add((burst(.022, 210, 2100 * f, .8), 0, .65), (thump(96 * f, .22, 1.9), .002, 1.0), (burst(.07, 60, 430 * f, .5), .004, .6)), .95)
    save("club_hit_%d" % i, add((burst(.03, 160, 1500 * f, .7), 0, .8), (thump(66 * f, .30, 2.2), .002, 1.0), (ring([(310 * f, 1), (742 * f, .5), (1290 * f, .25)], .16, 38), .001, .55)), .95)
    save("clash_%d" % i, add((burst(.018, 230, 4600, .7), 0, .8), (ring([(1830 * f, .8), (2970 * f, 1), (4410 * f, .8), (6230 * f, .6), (7900 * f, .3)], .85, 6.5), .001, 1.0), (ring([(1857 * f, .5), (3034 * f, .6)], .85, 7), .002, .5), (thump(120, .1, 1), 0, .35)), .8)
