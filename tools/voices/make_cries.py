#!/usr/bin/env python3
"""Kurze Ausrufe aus den Piper-Stimmen (siehe make_voices.py): getroffen werden, angeschossen werden, brennen. Beim Sterben
sagt niemand etwas.

Alles liegt hintereinander in assets/voice/schreie.ogg; schreie.json sagt {stimme: {art: [[Beginn, Länge], …]}}. Ein dritter
Wert 1 heißt: ganzer Satz, den jeder nur einmal sagt.

Aufruf: python tools/voices/make_cries.py --voices <Ordner mit voice-de-*>
"""
import argparse, io, json, os, subprocess, sys, tempfile, wave
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_voices as base
from piper import PiperVoice
from piper.config import SynthesisConfig

OUT = base.OUT
# Stimme: (Grundstimme, Tonhöhe)
WHO = {"mann_1": ("thorsten-low", 1.00), "mann_2": ("karlsson-low", 1.04), "mann_3": ("thorsten-low", 0.90), "frau_1": ("eva_k-x-low", 1.00), "frau_2": ("ramona-low", 1.04)}
# Text, Tempo (klein = schnell), Tonhöhe, Satz?
CRIES = {
    "schlag": [("Uff!", 1.15, 1.02, 0), ("Autsch!", .95, 1.08, 0), ("Huff!", 1.2, .98, 0), ("Au!", 1.3, 1.10, 0), ("Aua!", 1.0, 1.08, 0), ("Oh!", 1.2, 1.02, 0)],
    "treffer": [("Autsch!", .9, 1.12, 0), ("Ah!", 1.6, 1.14, 0), ("Au! Au!", .95, 1.12, 0), ("Huff!", 1.1, 1.02, 0), ("Ich blute!", .80, 1.10, 1), ("Ich bin getroffen!", .78, 1.10, 1), ("Mein Bein!", .80, 1.12, 1), ("Nicht schießen!", .78, 1.10, 1)],
    "feuer": [("Aaaaaah!", 3.4, 1.30, 0), ("Aaaaaah! Hilfe!", 1.9, 1.32, 0), ("Ich brenne! Ich brenne!", .85, 1.30, 0), ("Hilfe! Macht es aus!", .85, 1.30, 0), ("Heiß! Heiß! Heiß!", .80, 1.28, 0)],
}


def words(voice, text, length, up, rate):
    """Beste von mehreren Aufnahmen: Kurze Wörter verschluckt Piper manchmal."""
    best = None
    for noise in (.4, .5, .6, .7, .8, .9):
        box = io.BytesIO()
        with wave.open(box, "wb") as handle:
            voice.synthesize_wav(text, handle, syn_config=SynthesisConfig(length_scale=length, noise_scale=noise, noise_w_scale=.6))
        box.seek(0)
        with wave.open(box) as handle:
            x = np.frombuffer(handle.readframes(handle.getnframes()), "<i2") / 32768.0
        keep = np.where(np.abs(x) > .010)[0]
        if len(keep) == 0: continue
        x = x[max(0, keep[0] - 160):keep[-1] + 900]
        if best is None or len(x) > len(best): best = x
    n = int(len(best) / up * 22050 / rate); y = np.interp(np.linspace(0, len(best) - 1, n), np.arange(len(best)), best)
    y = np.tanh(y / np.sqrt(np.mean(y ** 2)) * .30)
    y[:60] *= np.linspace(0, 1, 60); y[-900:] *= np.linspace(1, 0, 900); return y / np.max(np.abs(y))


def main():
    parser = argparse.ArgumentParser(); parser.add_argument("--voices", required=True); args = parser.parse_args()
    table, joined, at = {}, [], 0
    for who, (name, pitch) in WHO.items():
        voice = PiperVoice.load(os.path.join(args.voices, f"voice-de-{name}", f"de-{name}.onnx"))
        rate = voice.config.sample_rate
        table[who] = {}
        for kind, list_ in CRIES.items():
            table[who][kind] = []
            for text, length, up, whole in list_:
                if name.startswith("ramona") and text in ("Huff!", "Ah!"): text = {"Huff!": "Uuf!", "Ah!": "Aah!"}[text]
                y = words(voice, text, length, up * pitch, rate) * (.7 if kind == "schlag" else .85)
                table[who][kind].append([round(at / 22050, 3), round(len(y) / 22050, 3)] + ([1] if whole else [])); joined += [y, np.zeros(4410)]; at += len(y) + 4410
                print(who, text, round(len(y) / 22050, 2), flush=True)
    whole = tempfile.mktemp(suffix=".wav")
    with wave.open(whole, "wb") as handle:
        handle.setnchannels(1); handle.setsampwidth(2); handle.setframerate(22050); handle.writeframes((np.concatenate(joined) * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", whole, "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, "schreie.ogg")], check=True)
    os.replace(whole, "/tmp/schreie.wav")
    json.dump(table, open(os.path.join(OUT, "schreie.json"), "w", encoding="utf-8"), indent=0, sort_keys=True)


if __name__ == "__main__":
    main()
