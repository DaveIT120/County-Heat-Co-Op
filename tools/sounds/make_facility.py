#!/usr/bin/env python3
"""Geräusche der Anlage, komplett gerechnet (keine fremden Aufnahmen). Aufruf: python tools/sounds/make_facility.py"""
import os, wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
R = 22050; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio", "facility")
rng = np.random.default_rng(66)
T = lambda s: np.arange(int(R * s)) / R
noise = lambda s: rng.normal(0, 1, int(R * s))
def bp(x, lo, hi, order=2): return sosfilt(butter(order, [lo, min(hi, R * .49)], "bandpass", fs=R, output="sos"), x)
def lp(x, hi): return sosfilt(butter(2, hi, "lowpass", fs=R, output="sos"), x)
def norm(x): return x / (np.max(np.abs(x)) + 1e-9)
def env(t, a, d): return np.minimum(t / a, 1) * np.exp(-np.maximum(t - a, 0) * d)
def osc(f): return np.sin(2 * np.pi * np.cumsum(f) / R)
def saw(f): return 2 * (np.cumsum(f) / R % 1) - 1
def wander(n, speed, depth): return 1 + depth * np.interp(np.arange(n), np.linspace(0, n, max(4, int(n / R * speed))), rng.normal(0, 1, max(4, int(n / R * speed))))
def hall(x, s=1.6, wet=.5, dark=2600):
    t = T(s); ir = lp(noise(s) * np.exp(-t * 4.2 / s), dark); y = fftconvolve(x, norm(ir))
    out = np.zeros(len(y)); out[:len(x)] += norm(x) * (1 - wet); return out + norm(y) * wet
def mix(*parts):
    n = max(int(a * R) + len(y) for y, a, g in parts); out = np.zeros(n)
    for y, a, g in parts: i = int(a * R); out[i:i + len(y)] += norm(y) * g
    return out
def save(name, y, peak=.8, loop=False):
    y = np.tanh(norm(y) * 1.5) / np.tanh(1.5) * peak
    if loop:
        k = int(R * .6); fade = np.linspace(0, 1, k); y[:k] = y[:k] * fade + y[-k:] * (1 - fade); y = y[:-k]
    else: y[-400:] *= np.linspace(1, 0, min(400, len(y)))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(R); f.writeframes((y * 32767).astype("<i2").tobytes())

def throat(s, base, bend, rough, forms):
    """Kehle: rauer Ton durch Formanten. base Hz, bend Verlauf 0..1 -> Faktor"""
    t = T(s); n = len(t); f = base * np.interp(t / s, *bend) * wander(n, 30, rough)
    src = saw(f) + .6 * saw(f * 1.012) + .5 * saw(f * .5) + rng.normal(0, .55, n) * (0.5 + .5 * np.sign(osc(f * .25)))
    return sum(g * bp(src, c * .82, c * 1.22) for c, g in forms)

os.makedirs(OUT, exist_ok=True)
t = T(.75); save("door", mix((bp(noise(.75), 300, 2200) * np.sin(np.pi * t / .75) ** .6, 0, .5), (lp(noise(.16), 260) * np.exp(-T(.16) * 26), .60, 1), (osc(np.full(len(T(.1)), 90.)) * np.exp(-T(.1) * 40), 0, .8)), .6)
t = T(9); n = len(t)
save("drone", lp(sum(a * np.sin(2 * np.pi * f * t + 2 * np.sin(t * w)) for f, a, w in [(41, 1, .7), (43.5, .8, .9), (61.5, .5, 1.3), (87, .3, .5), (123, .16, 2.1)]) + 1.4 * lp(noise(9), 90) * (1 + .5 * np.sin(t * 1.1)) + .10 * bp(noise(9), 700, 1500) * np.maximum(0, np.sin(t * .8)) ** 4, 900), .55, True)
t = T(8); save("dread", hall(sum(np.sin(2 * np.pi * f * t * (1 + .004 * np.sin(t * (1 + i * .37)))) for i, f in enumerate([233, 247, 262, 277, 294, 311, 466, 494, 523])) * (.6 + .4 * np.sin(t * .8)), 2, .7), .45, True)
beat = lambda: osc(58 * (1 + .8 * np.exp(-T(.22) * 40))) * np.exp(-T(.22) * 17)
save("heart", mix((beat(), 0, 1), (beat(), .24, .7), (np.zeros(R // 3), .4, 0)), .9)
def whisper(s):
    y = np.zeros(int(R * s)); at = 0
    while at < s - .3:
        d = rng.uniform(.06, .22); tt = T(d); c = rng.choice([900, 1500, 2300, 3400, 5200]); i = int(at * R); w = bp(rng.normal(0, 1, len(tt)), c * .7, c * 1.5) * np.sin(np.pi * tt / d) ** .8; y[i:i + len(w)] += norm(w) * rng.uniform(.4, 1); at += d * rng.uniform(.7, 1.5)
    return y
for i in (1, 2, 3): save("whisper_%d" % i, hall(whisper(2.6) + .6 * np.roll(whisper(2.6), 900), 1.2, .4, 5000), .5)
for i in (1, 2):
    a = bp(noise(1.3), 350, 1500) * np.sin(np.pi * T(1.3) / 1.3) ** 1.5; b = bp(noise(1.5), 250, 900) * np.sin(np.pi * T(1.5) / 1.5) ** 2; save("breath_%d" % i, mix((a, 0, .7), (b, 1.35, 1)), .5)
F = [(700, 1), (1250, .9), (2700, .8), (3600, .5)]
save("scream_1", hall(throat(2.3, 520, ([0, .12, .5, 1], [.6, 1.6, 1.9, .7]), .10, F), 1.6, .35), .98)
save("scream_2", hall(throat(1.8, 330, ([0, .2, .8, 1], [.5, 2.4, 2.0, .6]), .20, F), 1.4, .3), .98)
save("scream_3", hall(throat(2.8, 170, ([0, .3, .7, 1], [.8, 1.5, 1.2, .5]), .25, [(420, 1), (900, .9), (1900, .6)]), 2.0, .4), .98)
save("growl", hall(throat(2.4, 52, ([0, .4, 1], [.8, 1.15, .7]), .16, [(180, 1), (420, .8), (900, .4)]), 1.2, .25), .85)
save("groan", hall(throat(2.8, 88, ([0, .5, 1], [1.1, .85, .6]), .05, [(330, 1), (760, .7), (2100, .2)]), 2.0, .5), .6)
t = T(7); save("choir", hall(sum(throat(7, f, ([0, .3, .6, 1], [1, 1.03, .96, 1]), .02, [(600, 1), (1050, .7), (2500, .25)]) for f in (131, 139, 185, 196, 262)), 2.2, .65), .6, True)
save("crack", mix(*[(bp(noise(.05), 700 + 400 * i, 4500) * np.exp(-T(.05) * 90), .04 * i + rng.uniform(0, .02), rng.uniform(.5, 1)) for i in range(7)]), .9)
save("bang", hall(mix((osc(70 * (1 + 1.4 * np.exp(-T(.4) * 30))) * np.exp(-T(.4) * 11), 0, 1), (sum(a * np.sin(2 * np.pi * f * T(.9)) for f, a in [(212, 1), (347, .7), (581, .5), (912, .3)]) * np.exp(-T(.9) * 6), 0, .55), (bp(noise(.06), 500, 3000) * np.exp(-T(.06) * 60), 0, .6)), 1.6, .3), .95)
t = T(1.0); save("charge", osc(200 + 1500 * t ** 2) * t * .5 + bp(noise(1.0), 2500, 7000) * t ** 2, .5)
t = T(.9); save("zap", (np.sign(osc(np.full(len(t), 100.))) * .5 + bp(noise(.9), 1200, 9000) * (rng.random(len(t)) > .35)) * env(t, .004, 5), .95)
t = T(3.2); save("alarm", lp(np.sign(osc(np.where((t % 1.6) < .8, 420., 340.))) * (1 - .3 * ((t % 1.6) > 1.45)), 1800), .5)
t = T(4.0); save("siren", hall(lp(saw(180 + 260 * np.sin(np.pi * t / 4) ** 2), 1500), 1.8, .4), .7)
t = T(4.5); save("gas", bp(noise(4.5), 2200, 8000) * np.minimum(t / .1, 1) * np.exp(-t * .5) + .4 * bp(noise(4.5), 400, 900) * np.exp(-t * .8), .55)
t = T(5.0); save("ears", (np.sin(2 * np.pi * 3520 * t) + .5 * np.sin(2 * np.pi * 3560 * t)) * np.exp(-t * .75) + .25 * lp(noise(5), 200) * np.exp(-t), .5)
save("sting_1", hall(mix((sum(saw(np.full(len(T(1.6)), f)) for f in (92.5, 98, 185, 196, 277, 1109, 1175, 1244)) * env(T(1.6), .004, 2.6), 0, 1), (bp(noise(.4), 200, 5000) * np.exp(-T(.4) * 9), 0, .8)), 2.0, .35, 6000), .98)
t = T(1.8); save("sting_2", hall(sum(osc(f * (1 + .5 * (t / 1.8) ** 3)) for f in (740, 784, 830, 880, 1480, 1568)) * (t / 1.8) ** 2.2 + bp(noise(1.8), 3000, 9000) * (t / 1.8) ** 4, 1.0, .25, 8000), .9)
save("flicker", mix(*[(np.sign(osc(np.full(len(T(.05)), 100.))) * .5 + bp(noise(.05), 2000, 8000), x, rng.uniform(.4, 1)) for x in (0, .07, .19, .23, .38)]), .4)
save("scissors_1", mix((bp(noise(.12), 3000, 9500) * np.sin(np.pi * T(.12) / .12), 0, .8), (sum(np.sin(2 * np.pi * f * T(.3)) for f in (4100, 5300, 7600)) * np.exp(-T(.3) * 22), .11, .7)), .7)
save("scissors_2", mix((bp(noise(.08), 3500, 9800) * np.sin(np.pi * T(.08) / .08), 0, .8), (sum(np.sin(2 * np.pi * f * T(.3)) for f in (4400, 5700, 8100)) * np.exp(-T(.3) * 26), .07, .7)), .7)
save("gurgle", hall(lp(sum(np.concatenate([np.zeros(int(R * a)), osc(rng.uniform(140, 420) * (1 + 2 * T(.12))) * np.sin(np.pi * T(.12) / .12), np.zeros(int(R * (2.4 - a - .12)) + 4)])[:int(R * 2.4)] for a in rng.uniform(0, 2.2, 34)), 1400), 1.0, .3), .7)
t = T(1.6); save("chime", hall(sum(np.concatenate([np.zeros(int(R * a)), np.sin(2 * np.pi * f * T(1.6 - a)) * np.exp(-T(1.6 - a) * 4)])[:len(t) - 3] for f, a in [(523, 0), (659, .28), (440, .56)]), 1.8, .5), .5)
t = T(1.6); save("static", bp(noise(1.6), 900, 4200) * (rng.random(len(t)) > .2) * np.minimum(1, (1.6 - t) * 6), .35)
t = T(9); save("nuke", hall(mix((lp(noise(9), 120) * env(t, .02, .5), 0, 1), (osc(30 + 60 * np.exp(-t * 3)) * env(t, .01, .7), 0, 1), (bp(noise(1), 100, 6000) * np.exp(-T(1) * 6), 0, .7)), 2.5, .4, 900), .98)
save("laugh", hall(mix(*[(throat(.13, 300 - 14 * i, ([0, 1], [1.15, .9]), .04, F), .19 * i, 1 - i * .07) for i in range(8)]), 1.8, .5), .7)
save("drip", hall(osc(900 + 1300 * T(.05) * 20) * np.exp(-T(.05) * 60), 1.6, .6, 6000), .35)
save("knock", hall(mix(*[(osc(np.full(len(T(.09)), 140.)) * np.exp(-T(.09) * 45) + .4 * bp(noise(.09), 400, 1800) * np.exp(-T(.09) * 70), x, 1) for x in (0, .42, .84)]), 1.4, .35), .8)
save("tone", hall(osc(np.full(len(T(.25)), 880.)) * .5 + osc(np.full(len(T(.25)), 1320.)) * .3, .4, .1), .35)
for i, d in ((1, .9), (2, 1.3)): # Stein schleift auf Beton
    t = T(d); grit = np.repeat(rng.uniform(.25, 1, int(d * 46) + 2), R // 46 + 1)[:len(t)]; save("stone_%d" % i, hall((lp(noise(d), 260) * 1.6 + bp(noise(d), 500, 2600) * .55)[:len(t)] * lp(grit, 70)[:len(t)] * np.minimum(1, np.minimum(t * 25, (d - t) * 9)), .8, .25, 3000), .9)
t = T(5.2); save("gears", hall(mix(*[(bp(noise(.05), 900, 5200) * np.exp(-T(.05) * 70) + .5 * np.sin(2 * np.pi * rng.uniform(500, 1400) * T(.05)) * np.exp(-T(.05) * 60), x, rng.uniform(.3, 1)) for x in np.concatenate([np.arange(0, 5, .11), np.arange(.05, 5, .27), np.arange(.5, 5, .5)])]), .9, .3), .7)
save("ping", mix((np.sin(2 * np.pi * 1318 * T(.35)) * np.exp(-T(.35) * 9), 0, .8), (np.sin(2 * np.pi * 1760 * T(.5)) * np.exp(-T(.5) * 7), .13, .8)), .5)
