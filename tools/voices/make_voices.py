#!/usr/bin/env python3
"""Erzeugt die KI-Stimmen (Piper TTS, deutsche Stimmen) für alle sprechenden Figuren.

Aufruf (aus dem Projektordner):
    pip install piper-tts
    python tools/voices/make_voices.py --voices <Ordner mit den Piper-Stimmen> --lines /tmp/cast_lines.json

Die Stimmen stammen aus den GitHub-Releases von rhasspy/piper (v0.0.2): thorsten (CC0),
kerstin (CC0), karlsson / eva_k / ramona (M-AILABS, frei nutzbar). Jede Figur bekommt eine
eigene Grundstimme bzw. eigene Tonhöhe, Sprechtempo und Klangfilter, damit sich alle
voneinander unterscheiden. Ergebnis: assets/voice/<figur>/<nr>.wav und assets/voice/manifest.json.
"""
import argparse, json, os, re, subprocess, tempfile, wave
from piper import PiperVoice
from piper.config import SynthesisConfig

# Neuere espeak-ng-Versionen liefern den Ich-Laut als "c" + kombinierende Cedille; die Piper-Modelle
# kennen nur das fertige "ç". Ohne diese Korrektur würde aus "ich" ein "i".
_phonemize = PiperVoice.phonemize


def _merged_phonemize(self, text):
    result = []
    for sentence in _phonemize(self, text):
        merged = []
        for phoneme in sentence:
            if phoneme == "\u0327" and merged and merged[-1] == "c":
                merged[-1] = "ç"
            else:
                merged.append(phoneme)
        result.append(merged)
    return result


PiperVoice.phonemize = _merged_phonemize

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "voice")

# Figur -> (Grundstimme, Sprechtempo length_scale, Tonhöhe, ffmpeg-Klangfilter, noise_scale)
SPEAKERS = {
    "vesper":   ("karlsson-low", 1.10, 0.86, "bass=g=5:f=120,equalizer=f=2800:t=q:w=1:g=2,aecho=0.7:0.5:35:0.12", 0.55),
    "kranich":  ("thorsten-low", 1.14, 0.82, "bass=g=3:f=150,equalizer=f=1200:t=q:w=1:g=3,aecho=0.6:0.4:60:0.2", 0.45),
    "pfoertner":("thorsten-low", 0.94, 1.10, "highpass=f=320,lowpass=f=3300,volume=1.3", 0.75),
    "valerie":  ("kerstin-low",  1.02, 0.93, "equalizer=f=250:t=q:w=1:g=2", 0.6),
    "rosalie":  ("kerstin-low",  0.92, 1.15, "equalizer=f=4000:t=q:w=1:g=2", 0.8),
    "mila":     ("eva_k-x-low",  0.96, 1.03, "equalizer=f=3000:t=q:w=1:g=1", 0.7),
    "ronja":    ("ramona-low",   0.97, 1.04, "highpass=f=90", 0.7),
    "margot":   ("ramona-low",   1.12, 0.87, "bass=g=2:f=180,aecho=0.6:0.4:30:0.1", 0.5),
}
NAMES = {"Vesper": "vesper", "Kranich": "kranich", "Pförtner": "pfoertner", "Valerie": "valerie",
         "Rosalie": "rosalie", "Mila": "mila", "Ronja": "ronja", "Margot": "margot"}
DEALER_NAMES = ["Valerie", "Mila", "Ronja", "Rosalie", "Margot"]


def heist_lines():
    found = {}
    pattern = re.compile(r'"(Vesper|Kranich|Pförtner): ([^"%]+)"')
    folder = os.path.join(ROOT, "heist_central")
    for name in sorted(os.listdir(folder)):
        if name.endswith(".gd"):
            text = open(os.path.join(folder, name), encoding="utf-8").read()
            for who, line in pattern.findall(text):
                found.setdefault(NAMES[who], set()).add(line.strip())
    return found


def render(voice, text, speaker, target):
    base, length, pitch, filters, noise = SPEAKERS[speaker]
    raw = tempfile.mktemp(suffix=".wav")
    with wave.open(raw, "wb") as handle:
        voice.synthesize_wav(text, handle, syn_config=SynthesisConfig(length_scale=length, noise_scale=noise, noise_w_scale=0.8))
    rate = 16000
    chain = f"asetrate={int(rate*pitch)},aresample=22050,atempo={1.0/pitch:.4f},{filters},alimiter=limit=0.9,silenceremove=start_periods=1:start_threshold=-45dB"
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", raw, "-af", chain, "-ac", "1", "-ar", "22050",
                    "-sample_fmt", "s16", target], check=True)
    os.remove(raw)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--voices", required=True)
    parser.add_argument("--lines", required=True, help="JSON mit den Zeilen der Bar-Figuren (aus LINES)")
    args = parser.parse_args()
    cast = json.load(open(args.lines, encoding="utf-8"))
    texts = {speaker: set() for speaker in SPEAKERS}
    for cid, data in cast.items():
        for options in data["lines"].values():
            for line in options:
                if "%s" in line:
                    head, tail = line.split("%s", 1)
                    for piece in (head, tail):
                        if piece.strip(" ."):
                            texts[cid].add(piece.strip())
                    for name in DEALER_NAMES + ["und"]:
                        texts[cid].add(name)
                else:
                    texts[cid].add(line)
    for speaker, lines in heist_lines().items():
        texts[speaker].update(lines)
    manifest = {}
    loaded = {}
    for speaker, lines in texts.items():
        if not lines:
            continue
        base = SPEAKERS[speaker][0]
        if base not in loaded:
            loaded[base] = PiperVoice.load(os.path.join(args.voices, f"voice-de-{base}", f"de-{base}.onnx"))
        os.makedirs(os.path.join(OUT, speaker), exist_ok=True)
        manifest[speaker] = {}
        for index, line in enumerate(sorted(lines)):
            file = f"{speaker}/{index:03d}.wav"
            render(loaded[base], line, speaker, os.path.join(OUT, file))
            manifest[speaker][line] = file
        print(speaker, len(lines))
    json.dump(manifest, open(os.path.join(OUT, "manifest.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
