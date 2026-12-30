#!/usr/bin/env python3
"""Drei eigene Karaoke-Lieder für Kurogane: Musik (assets/audio/music/karaoke_*.ogg) und Einsätze (assets/kuro_songs.json).
Alles gerechnet, keine fremden Melodien. Aufruf: make_karaoke.py"""
import json, os, subprocess, tempfile, random
import numpy as np
from scipy.io import wavfile
from scipy.signal import lfilter
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); SR = 44100
hz = lambda n: 440 * 2 ** ((n - 69) / 12)


def tone(f, secs, kind):
    t = np.arange(int(SR * secs)) / SR
    if kind == "lead":
        v = 1 + .006 * np.sin(2 * np.pi * 5.4 * t) * np.clip(t / .25, 0, 1); ph = np.cumsum(2 * np.pi * f * v / SR)
        x = np.sin(ph) + .45 * np.sin(2 * ph) + .28 * np.sin(3 * ph) + .1 * np.sin(5 * ph); env = np.minimum(1, t / .02) * np.exp(-t * .7)
    elif kind == "bass": x = np.tanh(1.8 * np.sin(2 * np.pi * f * t) + .5 * np.sin(4 * np.pi * f * t)); env = np.minimum(1, t / .006) * np.exp(-t * 3.2)
    elif kind == "pad": x = sum(np.sin(2 * np.pi * f * d * t + i) for i, d in enumerate((.996, 1, 1.004, 2.003))) / 3; env = np.minimum(1, t / .12)
    else: x = np.sin(2 * np.pi * f * t) + .4 * np.sin(2 * np.pi * f * 3 * t) * np.exp(-t * 9); env = np.exp(-t * 6)
    return x * env * np.clip((secs - t) / .04, 0, 1)


def song(file, bpm, scale, root, chords, seed, feel):
    r = random.Random(seed); beat = 60 / bpm; bars = 16; total = (bars * 4 + 6) * beat; x = np.zeros(int(SR * total)); start = 2 * beat
    def put(at, s, g): i = int(at * SR); s = s[:len(x) - i]; x[i:i + len(s)] += s * g
    noise = np.random.default_rng(seed)
    kick = lambda: np.sin(2 * np.pi * np.cumsum(48 + 110 * np.exp(-np.arange(int(SR * .22)) / SR * 32)) / SR) * np.exp(-np.arange(int(SR * .22)) / SR * 15)
    hat = lambda s: lfilter([1, -.96], [1], noise.standard_normal(int(SR * s))) * np.exp(-np.arange(int(SR * s)) / SR * (6 / s))
    motif = []
    for part in range(2):   # zwei Motive, je zwei Takte
        at, deg, m = 0.0, r.choice((0, 2, 4)), []
        while at < 8:
            d = r.choice(feel); d = min(d, 8 - at)
            m.append((at, d, deg, r.random() < .13)); at += d; deg = max(-2, min(9, deg + r.choice((-2, -1, -1, 1, 1, 2, 3 if deg < 4 else -3))))
        motif.append(m)
    notes = []
    for bar in range(bars):
        at = start + bar * 4 * beat; c = chords[bar % len(chords)]
        for step in range(8):
            put(at + step * beat / 2, tone(hz(root - 24 + c + (12 if step % 4 == 3 else 0)), beat * .5, "bass"), .5)
            put(at + step * beat / 2, hat(.05 if step % 2 == 0 else .11), .10)
        third = 3 if (root + c + 3 - root) % 12 in scale else 4
        for q in (0, third, 7): put(at, tone(hz(root + c + q - 12), beat * 4, "pad"), .10)
        for b in range(4):
            if b % 2 == 0: put(at + b * beat, kick(), .8)
            else: put(at + b * beat, noise.standard_normal(int(SR * .16)) * np.exp(-np.arange(int(SR * .16)) / SR * 24), .22)
    for phrase in range(bars // 2):
        base = start + phrase * 8 * beat; lift = 12 if phrase in (4, 5) else 0
        for i, (at, d, deg, rest) in enumerate(motif[[0, 0, 1, 0, 1, 1, 0, 0][phrase]]):
            if rest: continue
            if phrase == 7 and at >= 6: deg = 0
            n = root + 12 * (deg // len(scale)) + scale[deg % len(scale)] + lift - (12 if lift and deg > 6 else 0)
            put(base + at * beat, tone(hz(n), min(d * beat * .95, 1.6), "lead"), .30)
            put(base + at * beat + beat * .75, tone(hz(n), .3, "pluck"), .05)
            # Bahn folgt der Tonhöhe; lange Töne werden gehalten
            notes.append([round(base + at * beat, 3), int(np.clip((deg + 2) // 3, 0, 3)), round(d * beat * .8, 3) if d >= 2 else 0])
    for d in (.19, .31): k = int(d * SR); x[k:] += x[:-k] * .14
    x = np.tanh(x * .9); x *= np.clip((total - np.arange(len(x)) / SR) / .8, 0, 1); x = x / np.abs(x).max() * .85
    with tempfile.NamedTemporaryFile(suffix=".wav") as f:
        wavfile.write(f.name, SR, (x * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f.name, "-c:a", "libvorbis", "-q:a", "3", os.path.join(ROOT, "assets/audio/music", file + ".ogg")], check=True)
    return {"file": file, "secs": round(total, 2), "notes": notes}


minor, major = [0, 2, 3, 7, 8], [0, 2, 4, 7, 9]
out = [dict(song("karaoke_regen", 92, minor, 62, [0, -4, 3, -2], 21, (1, 1, 1.5, 2)), title="Regen über Kurogane", level="ruhig"),
       dict(song("karaoke_faust", 132, minor, 64, [0, 3, -2, 5], 33, (.5, 1, 1, 1.5)), title="Faust aus Neon", level="flott"),
       dict(song("karaoke_katze", 150, major, 65, [0, -3, 5, 7], 58, (.5, .5, 1, 1)), title="Mondkatze Rock", level="wild")]
json.dump(out, open(os.path.join(ROOT, "assets/kuro_songs.json"), "w"), ensure_ascii=False, separators=(",", ":"))
print([(s["title"], len(s["notes"]), s["secs"]) for s in out])
