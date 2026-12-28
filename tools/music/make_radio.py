#!/usr/bin/env python3
"""Ruhige Musik fürs Radio in der ersten Wohnung (home_use.gd). Alles selbst gerechnet, keine fremden Aufnahmen.
Aufruf: make_radio.py <zielordner>   (braucht numpy, scipy, ffmpeg)"""
import sys, os, subprocess, numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
SR = 44100
rng = np.random.default_rng(7)
NOTE = {n: i for i, n in enumerate(["C", "Db", "D", "Eb", "E", "F", "Gb", "G", "Ab", "A", "Bb", "B"])}


def hz(name):
    return 440.0 * 2 ** ((NOTE[name[:-1]] + 12 * (int(name[-1]) + 1) - 69) / 12)


def lp(x, f, o=2): return sosfilt(butter(o, f, "low", fs=SR, output="sos"), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, "high", fs=SR, output="sos"), x)
def bp(x, a, b, o=2): return sosfilt(butter(o, [a, b], "band", fs=SR, output="sos"), x)


def rhodes(f, length, vel=1.0):
    n = int(SR * (length + 1.1)); t = np.arange(n) / SR
    env = np.exp(-t * (1.1 + f / 900)) * np.clip(t / 0.006, 0, 1) * np.where(t > length, np.exp(-(t - length) * 6), 1)
    bell = np.sin(2 * np.pi * f * 14 * t) * np.exp(-t * 16) * 0.12
    mod = np.sin(2 * np.pi * f * t) * np.exp(-t * 3) * (0.9 * vel)
    return (np.sin(2 * np.pi * f * t + mod) + bell) * env * vel


def guitar(f, length, vel=1.0):
    """Gezupfte Saite (Karplus-Strong)."""
    n = int(SR * (length + 0.8)); p = SR / f; size = int(p)
    buf = lp(rng.uniform(-1, 1, size), 3800); out = np.zeros(n); damp = 0.5
    from scipy.signal import lfilter
    burst = np.zeros(n); burst[:size] = buf
    a = np.zeros(size + 2); a[0] = 1; a[size] = -0.996 * damp; a[size + 1] = -0.996 * (1 - damp)
    out = lfilter([1.0], a, burst)
    t = np.arange(n) / SR
    return lp(out, 4200) * np.where(t > length, np.exp(-(t - length) * 9), 1) * vel * 0.8


def bass(f, length, vel=1.0):
    n = int(SR * (length + 0.1)); t = np.arange(n) / SR
    env = np.clip(t / 0.012, 0, 1) * np.exp(-t * 1.5) * np.where(t > length, np.exp(-(t - length) * 40), 1)
    return lp(np.sin(2 * np.pi * f * t) + 0.28 * np.sin(4 * np.pi * f * t) * np.exp(-t * 5), 700) * env * vel


def kick():
    t = np.arange(int(SR * 0.34)) / SR
    return np.sin(2 * np.pi * (48 * t + 26 * (1 - np.exp(-t * 34)) / 1.0 * 0.12 * 8)) * np.exp(-t * 11) * np.clip(t / 0.002, 0, 1)


def snare():
    t = np.arange(int(SR * 0.26)) / SR
    return bp(rng.normal(0, 1, len(t)), 900, 5200) * np.exp(-t * 19) * 0.7 + np.sin(2 * np.pi * 188 * t) * np.exp(-t * 27) * 0.5


def hat(open_=False):
    t = np.arange(int(SR * (0.20 if open_ else 0.055))) / SR
    return hp(rng.normal(0, 1, len(t)), 6500) * np.exp(-t * (17 if open_ else 75)) * 0.35


def put(track, at, sound, gain=1.0):
    i = int(at * SR); size = len(track)
    idx = (i + np.arange(len(sound))) % size      # Ausklang läuft vorn weiter: nahtlose Schleife
    np.add.at(track, idx, sound * gain)


def room(x, seconds=1.3, mix=0.2):
    n = int(SR * seconds); t = np.arange(n) / SR
    ir = lp(rng.normal(0, 1, n) * np.exp(-t * 5.2 / seconds), 3600); ir /= np.sqrt((ir ** 2).sum())
    wet = fftconvolve(np.concatenate([x, x]), ir)[len(x):2 * len(x)]
    return x * (1 - mix) + wet * mix


def song(bpm, bars, chords, lead, voice, swing, seed, drums=True, crackle=0.004):
    global rng
    rng = np.random.default_rng(seed)
    beat = 60 / bpm; total = int(SR * beat * 4 * bars)
    keys, low, beats, top = (np.zeros(total) for _ in range(4))
    sw = lambda s: (s // 2) * beat * 0.5 + (s % 2) * beat * 0.25 * swing if False else (s * 0.25 + (swing if s % 2 else 0)) * beat
    k, s, h, o = kick(), snare(), hat(), hat(True)
    for bar in range(bars):
        at = bar * 4 * beat; root, notes = chords[bar % len(chords)]
        hush = bar % 16 in (0, 1) or bar % 16 == 15
        for j, name in enumerate(notes):
            put(keys, at + 0.012 * j, rhodes(hz(name), beat * 1.7, 0.55), 0.20)
            put(keys, at + beat * 2.5 + 0.010 * j, rhodes(hz(name), beat * 1.1, 0.42), 0.16)
        put(low, at, bass(hz(root), beat * 1.4), 0.55)
        put(low, at + beat * 2.5, bass(hz(root) * (1.5 if bar % 2 else 1.0), beat * 0.9), 0.42)
        if bar % 4 == 3: put(low, at + beat * 3.5, bass(hz(root) * 2 ** (2 / 12), beat * 0.4), 0.36)
        if drums and not hush:
            for step in (0, 7, 10) if bar % 2 else (0, 10): put(beats, at + sw(step), k, 0.62)
            for step in (4, 12): put(beats, at + sw(step) + 0.012, s, 0.30)
            for step in range(0, 16, 2): put(beats, at + sw(step) + rng.normal(0, 0.004), h, 0.22 + 0.10 * (step % 4 == 2))
            if bar % 4 == 2: put(beats, at + sw(14), o, 0.16)
        for start, name, length, vel in lead[bar % len(lead)]:
            if bar % 16 < 2: continue
            put(top, at + start * beat + rng.normal(0, 0.006), voice(hz(name), length * beat, vel), 0.24)
    keys = lp(keys, 3800); t = np.arange(total) / SR
    keys *= 1 + 0.16 * np.sin(2 * np.pi * round(4.2 * total / SR) / (total / SR) * t)
    mix = room(keys, 1.5, 0.25) * 2.3 + hp(low, 55) * 0.42 + beats * 0.8 + room(top, 1.8, 0.34) * 2.2
    # Bandleiern: ganze Zahl Schwingungen, damit die Schleife passt
    dur = total / SR; wow = 0.0011 * np.sin(2 * np.pi * round(0.55 * dur) / dur * t) + 0.0003 * np.sin(2 * np.pi * round(5.1 * dur) / dur * t)
    mix = np.interp((t + wow) % dur, t, mix, period=dur)
    dust = np.zeros(total)
    for i in rng.integers(0, total - 200, int(dur * 7)): dust[i:i + 60] += rng.normal(0, 1, 60) * np.exp(-np.arange(60) / 9) * rng.uniform(0.3, 1.4)
    mix += lp(dust, 5200) * 0.035 + lp(rng.normal(0, 1, total), 2400) * crackle
    mix = np.tanh(hp(lp(mix, 8600), 48) * 1.35) ; mix /= np.abs(mix).max() / 0.82
    side = np.roll(mix - lp(mix, 500), int(SR * 0.011)) * 0.22
    return np.stack([mix + side, mix - side], 1) * 0.9


R = lambda: []
SONGS = {
    # Regen auf der Scheibe: Moll, langsam, Rhodes
    "radio_regenfenster": lambda: song(74, 32, [("D2", ["F4", "A4", "C5", "E5"]), ("G2", ["F4", "A4", "B4", "E5"]), ("C2", ["E4", "G4", "B4", "D5"]), ("A1", ["E4", "G4", "C5", "D5"])],
        [[(0.5, "A5", 1, .7), (2, "G5", .5, .6), (2.75, "E5", 1, .7)], [(1, "D5", .5, .6), (1.75, "E5", 1.5, .7)], [(0, "G5", .75, .7), (1, "E5", .5, .6), (2.5, "D5", 1.2, .7)], [(1.5, "C5", .5, .6), (2.25, "A4", 1.5, .7)],
         [(0.5, "C6", .75, .7), (1.5, "A5", .5, .6), (2.5, "G5", 1, .7)], [(0, "E5", .5, .6), (1, "F5", .5, .6), (2, "E5", 1.5, .7)], [(0.75, "D5", .5, .6), (1.5, "E5", .5, .6), (2.25, "G5", 1.5, .8)], [(0.5, "E5", 1.5, .7)]], rhodes, 0.08, 11),
    # Kaffee um Mitternacht: Gitarre, etwas wärmer
    "radio_mitternachtskaffee": lambda: song(82, 32, [("F2", ["A4", "C5", "E5", "G5"]), ("E2", ["G4", "B4", "D5", "Gb5"]), ("D2", ["F4", "A4", "C5", "E5"]), ("C2", ["E4", "G4", "Bb4", "D5"])],
        [[(0, "C5", .5, .8), (.5, "E5", .5, .7), (1, "G5", 1, .8), (2.5, "E5", .5, .6), (3, "D5", .75, .7)], [(0, "B4", .5, .7), (1, "D5", .5, .7), (1.5, "E5", 1.5, .8)], [(0, "A4", .5, .8), (.5, "C5", .5, .7), (1, "E5", 1, .8), (2.5, "F5", .5, .6), (3, "E5", .75, .7)], [(0.5, "D5", .5, .7), (1, "C5", 1, .8), (2.5, "Bb4", 1, .6)]], guitar, 0.10, 23),
    # Morgensonne: ohne Schlagzeug, fast nur Flächen und Saiten
    "radio_morgensonne": lambda: song(66, 24, [("G2", ["B4", "D5", "Gb5"]), ("E2", ["G4", "B4", "D5"]), ("C2", ["G4", "B4", "E5"]), ("D2", ["A4", "D5", "Gb5"])],
        [[(0, "D5", 1, .7), (1, "G5", 1, .7), (2, "B5", 1.5, .8)], [(0, "B4", 1, .7), (1, "E5", 1, .7), (2, "G5", 1.5, .8)], [(0, "G4", 1, .7), (1, "C5", 1, .7), (2, "E5", 1, .7), (3, "G5", 1, .7)], [(0, "A4", 1, .7), (1, "D5", 1, .7), (2, "Gb5", 1.5, .8)]], guitar, 0.0, 31, drums=False, crackle=0.003),
}
out = sys.argv[1]
for name, make in SONGS.items():
    pcm = (np.clip(make(), -1, 1) * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "2", os.path.join(out, name + ".ogg")], input=pcm, check=True)
    print(name, round(len(pcm) / 4 / SR, 1), "s", os.path.getsize(os.path.join(out, name + ".ogg")) // 1024, "kB")
