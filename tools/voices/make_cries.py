#!/usr/bin/env python3
"""Schmerz- und Todeslaute aus den Piper-Stimmen (siehe make_voices.py).

Gesprochene Vokale werden in einzelne Stimmperioden zerlegt und mit eigener Tonhöhe, Rauheit und Atem neu zusammengesetzt
(TD-PSOLA). Alles liegt hintereinander in assets/voice/schreie.ogg; schreie.json sagt {stimme: {art: [[Beginn, Länge], …]}}.

Aufruf: python tools/voices/make_cries.py --voices <Ordner mit voice-de-*>
"""
import argparse, io, json, os, subprocess, sys, tempfile, wave
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_voices as base
from piper import PiperVoice
from piper.config import SynthesisConfig

SR = 16000
OUT = base.OUT
rng = np.random.default_rng(11)
# Stimme: (Grundstimme, Grundtonhöhe, Formanten, Vokale a / o / u)
WHO = {"mann_1": ("thorsten-low", 118, 1.00), "mann_2": ("karlsson-low", 124, 1.05), "mann_3": ("thorsten-low", 98, 0.92),
       "frau_1": ("eva_k-x-low", 215, 1.00), "frau_2": ("ramona-low", 190, 1.03)}
# Art: Liste von (Länge, Tonhöhe als Faktor über die Zeit, Vokale über die Zeit, Rauheit, Atem, Hülle Anstieg / Abfall)
CRIES = {
    "schlag": [(0.24, [1.25, 1.0, .82], "uu", .25, .22, .010, .13), (0.30, [1.45, 1.2, .85], "au", .35, .18, .008, .18), (0.20, [1.05, .9], "oo", .2, .3, .012, .11),
               (0.34, [1.6, 1.35, 1.0], "aa", .45, .15, .008, .20)],
    "treffer": [(0.62, [1.7, 2.1, 1.75, 1.2], "aa", .55, .12, .012, .30), (0.48, [2.1, 1.9, 1.3], "aa", .7, .12, .008, .24), (0.80, [1.5, 1.95, 1.9, 1.5, 1.05], "aao", .5, .14, .02, .40)],
    "tod": [(1.35, [1.9, 1.75, 1.35, .95, .72, .62], "aaou", .55, .22, .015, .85), (1.05, [1.35, 1.25, .95, .75, .62], "aou", .65, .32, .02, .75), (1.6, [1.5, 1.7, 1.3, 1.0, .8, .66, .6], "aaouu", .4, .30, .02, 1.1),
            (0.75, [1.2, .95, .7, .6], "ou", .75, .42, .012, .55)],
    "feuer": [(1.5, [2.1, 2.7, 2.6, 2.75, 2.4, 1.9], "aaaa", .85, .10, .02, .35), (1.2, [2.5, 2.9, 2.5, 2.7, 2.2], "aaa", .95, .10, .015, .25), (1.8, [1.9, 2.5, 2.7, 2.4, 2.6, 2.2, 1.7], "aaaao", .8, .12, .02, .5)],
}
WORDS = {"treffer": [("Ah! Ich bin getroffen!", 0.78, 1.22)], "feuer": [("Hilfe! Ich brenne!", 0.74, 1.38), ("Aah! Macht es aus!", 0.74, 1.40)], "tod": [("Nein!", 1.15, 1.12)]}


def say(voice, text, length, noise=.667):
    box = io.BytesIO()
    with wave.open(box, "wb") as handle:
        voice.synthesize_wav(text, handle, syn_config=SynthesisConfig(length_scale=length, noise_scale=noise, noise_w_scale=.5))
    box.seek(0)
    with wave.open(box) as handle:
        return np.frombuffer(handle.readframes(handle.getnframes()), "<i2") / 32768.0


def track(x, low, high):
    """Tonhöhe je 5 ms, 0 = stimmlos."""
    hop, size = 80, 1024
    pitch = []
    for i in range(0, max(1, len(x) - size), hop):
        w = x[i:i + size] * np.hanning(size)
        if np.sqrt(np.mean(w ** 2)) < .02:
            pitch.append(0); continue
        a = np.fft.irfft(np.abs(np.fft.rfft(w, 4096)) ** 2)
        lo, hi = int(SR / high), int(SR / low)
        k = lo + int(np.argmax(a[lo:hi]))
        pitch.append(SR / k if a[k] > .5 * a[0] else 0)
    return np.array(pitch), hop


def periods(voice, texts, base_pitch):
    """Längstes gleichmäßig stimmhaftes Stück als Liste von Perioden (je zwei Perioden lang, gefenstert)."""
    best = []
    for text in texts:
        for length in (1.6, 2.5, 3.2):
            x = say(voice, text, length)
            pitch, hop = track(x, base_pitch * .6, base_pitch * 1.75)
            run, start = 0, 0
            top = (0, 0)
            for i, p in enumerate(list(pitch) + [0]):
                if p > 0 and (run == 0 or abs(p / pitch[i - 1] - 1) < .14):
                    run += 1
                else:
                    if run > top[0]: top = (run, i - run)
                    run = 0 if p <= 0 else 1
            if top[0] < 5: continue
            a = (top[1] + 1) * hop + 512; b = (top[1] + top[0] - 1) * hop + 512
            marks, at = [], a
            while at < b:
                t = SR / pitch[min(len(pitch) - 1, max(0, (at - 512) // hop))]
                near = x[int(max(0, at - t * .3)):int(at + t * .3)]
                if len(near) == 0: break
                peak = int(max(0, at - t * .3)) + int(np.argmax(near))
                marks.append((peak, t)); at = int(peak + t)
            grains = []
            for peak, t in marks:
                n = int(t); g = x[max(0, peak - n):peak + n]
                if len(g) == 2 * n: grains.append(g * np.hanning(2 * n) / (np.sqrt(np.mean(g ** 2)) + 1e-6))
            if len(grains) > len(best): best = grains
    return best


def shape(points, share):
    return np.interp(share, np.linspace(0, 1, len(points)), points)


def cry(vowels, ground, form, spec, lift):
    secs, contour, path, rough, breath, attack, decay = spec
    secs *= rng.uniform(.93, 1.08); total = int(secs * SR); y = np.zeros(total + 4000)
    at, odd, wander = 0.0, 0, 0.0
    while at < total:
        share = at / total
        wander = wander * .92 + rng.normal(0, .010)
        f = ground * lift * shape(contour, share) * (1 + wander + rng.normal(0, .006 + rough * .018))
        spot = share * (len(path) - 1); i = min(int(spot), len(path) - 1); j = min(i + 1, len(path) - 1); mix = spot - i
        grain = None
        for key, weight in ((path[i], 1 - mix), (path[j], mix)):
            if weight < .02: continue
            pool = vowels[key]; pick = pool[min(len(pool) - 1, int(abs((share * 1.7) % 2 - 1) * (len(pool) - 1)) + int(rng.integers(0, 2)))]
            # Wer schreit, reißt den Mund auf: Formanten wandern mit der Tonhöhe leicht nach oben.
            stretch = form * (1 + .10 * max(0.0, shape(contour, share) - 1.1))
            n = max(8, int(len(pick) / stretch)); g = np.interp(np.linspace(0, len(pick) - 1, n), np.arange(len(pick)), pick)
            if grain is None: grain = g * weight
            else:
                m = max(len(grain), n); a, b = np.zeros(m), np.zeros(m)
                a[(m - len(grain)) // 2:(m - len(grain)) // 2 + len(grain)] = grain; b[(m - n) // 2:(m - n) // 2 + n] = g * weight; grain = a + b
        odd += 1
        # Rauheit: jede zweite Schwingung schwächer, dazu Flattern.
        gain = 1 - rough * (.42 * (odd % 2) + .22 * rng.random())
        begin = int(at); end = min(len(y), begin + len(grain)); y[begin:end] += grain[:end - begin] * gain
        at += SR / f
    y = y[:total]; t = np.arange(total) / SR
    noise = rng.standard_normal(total + 64); spectrum = np.fft.rfft(noise); freq = np.fft.rfftfreq(len(noise), 1 / SR)
    air = np.fft.irfft(spectrum * np.exp(-((freq - 1500) / 1300) ** 2), len(noise))[:total]; air /= np.sqrt(np.mean(air ** 2))
    y = y / (np.sqrt(np.mean(y ** 2)) + 1e-9) + air * breath * (.6 + .9 * t / t[-1])
    # Lautes Rufen klingt heller als Sprechen.
    y = y + np.concatenate([[0], np.diff(y)]) * (1.6 if rough >= .5 else .7)
    hold = np.clip(t / attack, 0, 1) * np.clip((t[-1] - t) / decay, 0, 1) ** 1.4
    y = np.tanh(y * (1.0 + rough * 1.3)) * hold
    return y / np.max(np.abs(y))


def words(voice, text, length, up):
    x = say(voice, text, length, .9)
    keep = np.where(np.abs(x) > .02)[0]; x = x[max(0, keep[0] - 200):keep[-1] + 800]
    n = int(len(x) / up); y = np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)
    y = np.tanh(y / np.sqrt(np.mean(y ** 2)) * .8); y[-400:] *= np.linspace(1, 0, 400); return y / np.max(np.abs(y))


def main():
    parser = argparse.ArgumentParser(); parser.add_argument("--voices", required=True); args = parser.parse_args()
    table, joined, at = {}, [], 0
    for who, (name, ground, form) in WHO.items():
        voice = PiperVoice.load(os.path.join(args.voices, f"voice-de-{name}", f"de-{name}.onnx"))
        vowels = {"a": periods(voice, ["Ah!", "Aah.", "Haah.", "Ja, ah."], ground), "o": periods(voice, ["Oh!", "Ooh.", "So."], ground), "u": periods(voice, ["Uh!", "Uuh.", "Du.", "Buh!"], ground)}
        for key in "aou":
            if len(vowels[key]) < 4: vowels[key] = max(vowels.values(), key=len)
        print(who, {k: len(v) for k, v in vowels.items()}, flush=True)
        table[who] = {}
        clips = {kind: [cry(vowels, ground, form, spec, 1.0 if ground < 160 else .86) for spec in specs] for kind, specs in CRIES.items()}
        for kind, list_ in WORDS.items():
            for text, length, up in list_: clips[kind].append(words(voice, text, length, up * (form if ground < 160 else 1.0)))
        for kind, list_ in clips.items():
            table[who][kind] = []
            for y in list_:
                y = np.interp(np.arange(0, len(y), SR / 22050), np.arange(len(y)), y) * (.62 if kind == "schlag" else .8)
                table[who][kind].append([round(at / 22050, 3), round(len(y) / 22050, 3)]); joined += [y, np.zeros(4410)]; at += len(y) + 4410
    whole = tempfile.mktemp(suffix=".wav")
    with wave.open(whole, "wb") as handle:
        handle.setnchannels(1); handle.setsampwidth(2); handle.setframerate(22050); handle.writeframes((np.concatenate(joined) * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", whole, "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, "schreie.ogg")], check=True)
    os.replace(whole, "/tmp/schreie.wav")
    json.dump(table, open(os.path.join(OUT, "schreie.json"), "w", encoding="utf-8"), indent=0, sort_keys=True)


if __name__ == "__main__":
    main()
