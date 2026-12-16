#!/usr/bin/env python3
"""Englisches Voice Acting (Kokoro TTS, Apache-2.0) mit deutschen Untertiteln.

Die Untertitel im Spiel bleiben deutsch; jede deutsche Zeile wird über lines_en.json auf ihre
englische Fassung abgebildet und mit einer eigenen Kokoro-Stimme je Figur eingesprochen.
Das Manifest bleibt nach dem deutschen Text geschlüsselt, damit voice_bank.gd unverändert sucht.

Aufruf (aus dem Projektordner):
    pip install kokoro-onnx soundfile
    # Modell: github.com/thewh1teagle/kokoro-onnx/releases (model-files-v1.0)
    python tools/voices/make_voices_en.py --model kokoro-v1.0.onnx --voices voices-v1.0.bin --lines cast_lines.json
"""
import argparse, json, os, re, subprocess, tempfile
import soundfile as sf
from kokoro_onnx import Kokoro

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "voice")

# Figur -> (Kokoro-Stimme, Sprache, Tempo, Tonhöhe, ffmpeg-Klangfilter)
SPEAKERS = {
    "vesper":   ("bm_george",   "en-gb", 0.90, 0.93, "bass=g=4:f=120,aecho=0.7:0.5:35:0.10"),
    "kranich":  ("bm_lewis",    "en-gb", 0.86, 0.88, "bass=g=3:f=150,aecho=0.6:0.45:70:0.22"),
    "pfoertner":("am_eric",     "en-us", 1.04, 1.02, "highpass=f=320,lowpass=f=3400,volume=1.3"),
    "valerie":  ("bf_isabella", "en-gb", 0.94, 0.97, "equalizer=f=250:t=q:w=1:g=2"),
    "rosalie":  ("af_bella",    "en-us", 1.06, 1.06, "equalizer=f=4000:t=q:w=1:g=2"),
    "mila":     ("af_sky",      "en-us", 1.14, 1.04, "equalizer=f=3000:t=q:w=1:g=1"),
    "ronja":    ("af_kore",     "en-us", 0.96, 0.90, "bass=g=2:f=140"),
    "margot":   ("bf_alice",    "en-gb", 0.90, 0.94, "aecho=0.6:0.4:30:0.08"),
}
NAMES = {"Vesper": "vesper", "Kranich": "kranich", "Pförtner": "pfoertner"}
DEALERS = ["Valerie", "Mila", "Ronja", "Rosalie", "Margot"]


def heist_lines():
    found = {}
    pattern = re.compile(r'"(Vesper|Kranich|Pförtner): ([^"%]+)"')
    for folder, _dirs, files in os.walk(os.path.join(ROOT, "heist_central")):
        for name in files:
            if name.endswith(".gd"):
                for who, line in pattern.findall(open(os.path.join(folder, name), encoding="utf-8").read()):
                    found.setdefault(NAMES[who], set()).add(line.strip())
    return found


def render(kokoro, english, speaker, target):
    voice, lang, speed, pitch, filters = SPEAKERS[speaker]
    samples, rate = kokoro.create(english, voice=voice, speed=speed, lang=lang)
    raw = tempfile.mktemp(suffix=".wav")
    sf.write(raw, samples, rate)
    chain = f"asetrate={int(rate*pitch)},aresample=24000,atempo={1.0/pitch:.4f},{filters},alimiter=limit=0.9,silenceremove=start_periods=1:start_threshold=-45dB"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", raw, "-af", chain, "-ac", "1", "-ar", "24000",
                    "-sample_fmt", "s16", target], check=True)
    os.remove(raw)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", required=True)
    parser.add_argument("--voices", required=True)
    parser.add_argument("--lines", required=True)
    args = parser.parse_args()
    english = json.load(open(os.path.join(HERE, "lines_en.json"), encoding="utf-8"))
    cast = json.load(open(args.lines, encoding="utf-8"))
    jobs = {speaker: {} for speaker in SPEAKERS}   # deutscher Schlüssel -> englischer Text
    missing = []
    for cid, data in cast.items():
        for options in data["lines"].values():
            for line in options:
                if line not in english:
                    missing.append(line)
                    continue
                if "%s" in line:
                    de_head, de_tail = [p.strip() for p in line.split("%s", 1)]
                    en_head, en_tail = [p.strip() for p in english[line].split("%s", 1)]
                    jobs[cid][de_head] = en_head
                    jobs[cid][de_tail] = en_tail
                    for name in DEALERS:
                        jobs[cid][name] = name
                    jobs[cid]["und"] = english["und"]
                else:
                    jobs[cid][line] = english[line]
    for speaker, lines in heist_lines().items():
        for line in lines:
            if line in english:
                jobs[speaker][line] = english[line]
            else:
                missing.append(line)
    if missing:
        print("Ohne Übersetzung:", missing)
    kokoro = Kokoro(args.model, args.voices)
    manifest = {}
    for speaker, lines in jobs.items():
        if not lines:
            continue
        os.makedirs(os.path.join(OUT, speaker), exist_ok=True)
        for old in os.listdir(os.path.join(OUT, speaker)):
            os.remove(os.path.join(OUT, speaker, old))
        manifest[speaker] = {}
        for index, (german, text) in enumerate(sorted(lines.items())):
            file = f"{speaker}/{index:03d}.wav"
            render(kokoro, text, speaker, os.path.join(OUT, file))
            manifest[speaker][german] = file
        print(speaker, len(lines))
    json.dump(manifest, open(os.path.join(OUT, "manifest.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
