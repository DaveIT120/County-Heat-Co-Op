#!/usr/bin/env python3
"""Geräusche der Würfelstube, komplett gerechnet: Rasseln im Becher, Aufsetzen auf den Tisch, Anheben. Aufruf: python tools/sounds/make_dice.py"""
import os, wave
import numpy as np
R = 32000; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio", "arms")
rng = np.random.default_rng(7)

def knock(freqs, length, damp, noise=.25):
    t = np.arange(int(R * length)) / R
    y = sum(np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t * damp * (.7 + f / 2500)) * a for f, a in freqs)
    return y + rng.normal(0, 1, len(t)) * np.exp(-t * damp * 5) * noise

def put(buffer, clip, at, gain):
    i = int(at * R); n = min(len(clip), len(buffer) - i)
    if n > 0: buffer[i:i + n] += clip[:n] * gain

def save(name, y, peak):
    y = np.tanh(y / np.max(np.abs(y)) * 1.3) * peak
    y[-600:] *= np.linspace(1, 0, 600)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(R); f.writeframes((y * 32767).astype("<i2").tobytes())

shake = np.zeros(int(R * 1.7))
for beat in np.arange(0.02, 1.5, .135):
    for k in range(5):
        f = rng.uniform(.88, 1.14)
        put(shake, knock([(1900 * f, .5), (3300 * f, .4), (620 * f, .6), (5100 * f, .2)], .07, 85), beat + rng.uniform(0, .075), rng.uniform(.3, 1))
save("dice_shake", shake, .7)
slam = np.zeros(int(R * .9))
put(slam, knock([(88, 1.2), (173, .8), (412, .5), (950, .25)], .8, 11, .5), 0, 1)
put(slam, knock([(1700, .3), (2900, .2)], .1, 70), .035, .5); put(slam, knock([(1500, .3), (3100, .2)], .1, 80), .085, .3)
save("dice_slam", slam, .95)
lift = np.zeros(int(R * .5)); t = np.arange(len(lift)) / R
hiss = np.convolve(rng.normal(0, 1, len(t)), np.ones(9) / 9, "same") * np.exp(-((t - .12) / .07) ** 2)
lift += hiss * .7; put(lift, knock([(520, .5), (1250, .3)], .15, 45), .02, .3)
save("dice_lift", lift, .5)
