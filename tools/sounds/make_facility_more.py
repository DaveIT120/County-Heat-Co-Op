#!/usr/bin/env python3
"""Geräusche der zehn neuen Kreaturen, gerechnet wie in make_facility.py. „Eric?" spricht Kokoro (Englisch):
    python tools/sounds/make_facility_more.py [--model kokoro-v1.0.onnx --voices voices-v1.0.bin]
blare: eigene Fassung eines verstimmten Orchesterschlags in D-Dur, keine Aufnahme."""
import argparse, os, wave, types
import numpy as np
from scipy.signal import resample_poly
HERE = os.path.dirname(os.path.abspath(__file__))
code = open(os.path.join(HERE, "make_facility.py"), encoding="utf-8").read(); k = types.ModuleType("k"); k.__file__ = os.path.join(HERE, "make_facility.py")
exec(code[:code.index("os.makedirs(OUT")], k.__dict__); globals().update({n: v for n, v in k.__dict__.items() if not n.startswith("__")}); rng = np.random.default_rng(457); k.rng = rng
def ping(fs, s, d, g=None): t = T(s); return sum((g[i] if g else 1 / (i + 1)) * np.sin(2 * np.pi * f * t) for i, f in enumerate(fs)) * np.exp(-t * d)
# 217
save("tick", hall(mix((ping((2100, 3350, 5200), .09, 60), 0, 1), (bp(noise(.03), 1500, 7000) * np.exp(-T(.03) * 120), 0, .6), (ping((1600, 2700, 4100), .09, 55), .33, .7), (ping((420, 690), .15, 30), .33, .35)), .5, .2, 6000), .5)
# 457
t = T(1.8); save("blaze", mix((lp(noise(1.8), 420) * np.sin(np.pi * t / 1.8) ** .7, 0, 1), (bp(noise(1.8), 700, 3800) * np.sin(np.pi * t / 1.8) ** 1.6 * (.5 + .5 * (rng.random(len(t)) > .6)), 0, .5), *[(bp(noise(.02), 1200, 6000) * np.exp(-T(.02) * 180), x, .55) for x in rng.uniform(0, 1.7, 14)], (throat(1.3, 70, ([0, .4, 1], [.9, 1.3, .6]), .2, [(300, 1), (720, .6)]), .2, .5)), .9)
# 009
def creak(s, f0, f1): t = T(s); n = len(t); f = np.interp(t / s, [0, .5, 1], [f0, f1, f0 * .8]) * wander(n, 40, .12); return bp(np.sign(osc(f)) * (rng.random(n) > .15), 500, 5200) * np.sin(np.pi * t / s)
save("ice", hall(mix((creak(.9, 38, 74), 0, .8), (creak(.6, 90, 55), .7, .6), *[(ping((rng.uniform(1800, 5200), rng.uniform(5200, 8800)), .18, 26), x, rng.uniform(.2, .7)) for x in rng.uniform(.1, 1.5, 9)], (bp(noise(.07), 900, 8000) * np.exp(-T(.07) * 60), .35, 1), (bp(noise(.07), 700, 7000) * np.exp(-T(.07) * 60), 1.1, .9)), 1.3, .35, 7000), .8)
# 250
save("rattle", hall(mix(*[(ping((rng.uniform(500, 900), rng.uniform(1100, 1900), rng.uniform(2300, 3300)), .07, 55), x, rng.uniform(.4, 1)) for x in np.sort(rng.uniform(0, 1.5, 30))], (throat(2.2, 44, ([0, .3, .8, 1], [.7, 1.4, 1.2, .5]), .22, [(160, 1), (380, .8), (820, .4)]), .1, 1.2)), 1.8, .35), .95)
save("stomp", hall(mix((osc(52 * (1 + 1.2 * np.exp(-T(.3) * 30))) * np.exp(-T(.3) * 15), 0, 1), (ping((640, 1230, 2400), .08, 60), .02, .5), (ping((510, 990), .08, 60), .07, .3)), .9, .3), .75)
# 008, 3199
save("chew", mix(*[(bp(noise(.09), 250, 2600) * np.sin(np.pi * T(.09) / .09) ** 2, x, g) for x, g in ((0, 1), (.13, .8), (.27, .9))], *[(bp(noise(.03), 900, 5000) * np.exp(-T(.03) * 130), x, .8) for x in (.05, .17, .31)]), .8)
def cluck(n, f):
    parts = []; at = 0
    for i in range(n): s = rng.uniform(.06, .13) if i < n - 1 else .55; parts.append((throat(s, f * rng.uniform(.85, 1.2) * (1 if i < n - 1 else 1.5), ([0, .3, 1], [.7, 1.35, .6]), .10, [(820, 1), (1500, .9), (2900, .7)]), at, .6 if i < n - 1 else 1)); at += s + rng.uniform(.03, .10)
    return mix(*parts)
save("cluck_1", hall(cluck(4, 250), 1.2, .3), .85); save("cluck_2", hall(cluck(3, 190), 1.4, .35), .85)
save("retch", hall(mix((throat(.8, 110, ([0, .5, 1], [.8, 1.5, .7]), .28, [(420, 1), (1100, .8)]), 0, .8), (throat(1.1, 90, ([0, .6, 1], [.9, 1.9, .6]), .32, [(480, 1), (1250, .9), (2400, .4)]), .85, 1), (bp(noise(.5), 200, 1800) * np.sin(np.pi * T(.5) / .5) ** 2, 1.7, .8)), 1.1, .25), .9)
# 1360
t = T(.7); save("servo", mix((bp(saw(np.interp(t, [0, .12, .5, .7], [180, 920, 760, 240])), 300, 5000) * np.sin(np.pi * t / .7) ** .5, 0, .8), (osc(np.interp(t, [0, .12, .5, .7], [720, 3680, 3040, 960])) * np.sin(np.pi * t / .7), 0, .3), (ping((1300, 2900), .05, 80), .66, .8)), .5)
# Geräte der Einheiten
t = T(1.4); save("foam", mix((bp(noise(1.4), 1800, 8500) * np.minimum(t / .04, 1) * np.minimum(1, (1.4 - t) * 5), 0, .8), (bp(saw(np.full(len(t), 96.)) * (1 + .5 * np.sin(t * 60)), 200, 2600) * np.minimum(1, (1.4 - t) * 5), 0, .5)), .55)
# 990: Spieluhr, rückwärts und zu langsam
notes = [587, 740, 880, 1109, 988, 740, 587, 554]; y = mix(*[(ping((f, f * 2.01, f * 3.9), 1.6, 3.2), .34 * i, .8) for i, f in enumerate(notes)]); y = y[::-1] * .8 + np.roll(y, 2600) * .5; n = len(y); y = np.interp(np.arange(n) + 60 * np.sin(np.arange(n) / R * 4.1), np.arange(n), y); save("dream", hall(y, 2.6, .6, 4000), .7)
# 066: das ganze Orchester auf einmal, viel zu laut
def horn(f, s, bright=6): t = T(s); n = len(t); return sum(np.sin(2 * np.pi * np.cumsum(f * j * wander(n, 7, .004)) / R) / j ** .8 for j in range(1, bright + 1)) * np.minimum(t / .02, 1) * np.minimum(1, (s - t) * 9)
chord = lambda fs, s: sum(norm(horn(f * d, s)) for f in fs for d in (.997, 1.004)); D = (73.4, 146.8, 220, 293.7, 440, 587.3); A = (55, 110, 220, 277.2, 440, 554.4, 659.3); G = (98, 196, 246.9, 392, 493.9, 784)
y = mix((chord(D, .12), 0, .9), (chord(D, .95), .14, 1), (chord(A, .12), 1.20, .9), (chord(A, .8), 1.34, 1), (chord(G, .22), 2.2, .9), (chord(A, .22), 2.44, .95), (chord(D + (880,), 1.1), 2.68, 1)); save("blare", np.tanh(norm(hall(y, 1.2, .25, 7000)) * 6), .99)
a = argparse.ArgumentParser(); a.add_argument("--model"); a.add_argument("--voices"); a = a.parse_args()
if a.model:
    from kokoro_onnx import Kokoro
    ko = Kokoro(a.model, a.voices)
    for i, (line, sp) in enumerate((("Eric?", .7), ("Are you Eric?", .75), ("Eric. Eric? Eric.", .8)), 1):
        y, r = ko.create(line, voice="am_onyx", speed=sp, lang="en-us"); y = resample_poly(y, 100, 84); y = resample_poly(y, R, r); t = np.arange(len(y)) / R; y = lp(y * (1 + .35 * np.sin(2 * np.pi * 31 * t)), 2600); y = np.concatenate([y, np.zeros(R // 4)]); save("eric_%d" % i, hall(y, .9, .3, 2200), .9)
print("FERTIG")
