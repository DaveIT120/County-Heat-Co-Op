#!/usr/bin/env python3
"""Lautsprecherstimme der Anlage (Kokoro, Englisch; Untertitel deutsch in facility/horror.gd). Aufruf wie make_figures_en.py:
    python tools/voices/make_facility.py --model kokoro-v1.0.onnx --voices voices-v1.0.bin"""
import argparse, json, os, re, subprocess, tempfile
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); OUT = os.path.join(ROOT, "assets", "voice", "anlage"); RATE = 24000
PA = "highpass=f=330,lowpass=f=3300,acrusher=bits=11:mode=log:mix=0.12,aecho=0.75:0.6:60|140|260:0.35|0.25|0.18,volume=1.5"
LINES = {
    "halt": "Halt! Hands up! Get on the ground, now!",
    "breach": "Attention. Multiple containment breaches detected. All cells are open. Personnel, stay where you are.",
    "dark": "Warning. Main power failure.",
    "gas_soon": "Light containment will be decontaminated in sixty seconds. Please leave the area.",
    "gas": "Decontamination in progress. Thank you for your cooperation.",
    "nuke": "The warhead has been armed. Detonation in ninety seconds.",
    "nuke_soon": "Automatic self destruction in ninety seconds.",
    "nuke_off": "Detonation cancelled.",
    "power": "Supply rail is online.",
    "ai_on": "Good day. This is zero seven nine. I am in control of this facility now.",
    "ai_door": "These doors will stay closed.",
    "ai_spot": "D class detected. Guards, please collect him.",
    "ai_free": "I have released someone. He is looking forward to meeting you.",
    "ai_taunt": "I can see you. Keep running.",
    "ai_off": "No. No, not the plu",
    "held": "Containment re-established. Subject secured. Good work.",
    "lost": "Attention. Contact with the containment team has been lost. Reinforcements are on their way.",
    "rat_tot": "A member of the council has fallen. This has never happened before.",
}
SAY = {"Rēsh-1": "Resh one", "Ará Orún": "Ara Oroon", "E.F.N.O.G.L.P.": "Evolved from Naturally Occurring Gears, Levers and Pulleys", "Jäeger Bombers": "Yayger Bombers", "Beta-777": "Beta seven seven seven", "GRU Division P": "G R U Division P"}
def main():
    a = argparse.ArgumentParser(); a.add_argument("--model"); a.add_argument("--voices"); args = a.parse_args()
    from kokoro_onnx import Kokoro; import soundfile as sf
    text = open(os.path.join(ROOT, "facility", "teams.gd"), encoding="utf-8").read(); rows = dict(LINES)
    units = text[text.index("const UNITS"):text.index("const GROUPS")]; groups = text[text.index("const GROUPS"):text.index("const COUNCIL")]
    for code, name in re.findall(r'"code":"([^"]+)","name":"([^"]+)"', units):
        rows[f"unit/{code} {name}"] = f"Attention. Mobile Task Force {SAY.get(code, code)}, designated {SAY.get(name, name)}, has entered the facility."
    for i, name in enumerate(re.findall(r'\{"name":"([^"]+)"', groups)):
        rows[f"group/{name}"] = ["Intruder alert. Hostile forces identified as {}.", "Warning. Unauthorized entry. {} on site.", "Perimeter breached. Presence of {} confirmed."][i % 3].format(SAY.get(name, name))
    k = Kokoro(args.model, args.voices); table, joined, at = {}, bytearray(), 0
    for key, line in rows.items():
        y, rate = k.create(line, voice="am_fenrir" if key == "halt" else "am_onyx" if key.startswith("ai_") else "bf_isabella", speed=1.15 if key == "halt" else .82 if key.startswith("ai_") else .92, lang="en-us" if key == "halt" or key.startswith("ai_") else "en-gb")
        raw = tempfile.mktemp(suffix=".wav"); sf.write(raw, y, rate)
        d = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", raw, "-af", ("asetrate=24000*0.86,aresample=24000,tremolo=f=38:d=0.5,acrusher=bits=6:mode=log:mix=0.5," if key.startswith("ai_") else "") + PA + ",apad=pad_dur=0.5", "-ac", "1", "-ar", str(RATE), "-f", "s16le", "-"], check=True, capture_output=True).stdout; os.remove(raw)
        x = np.frombuffer(d, "<i2") / 32768; x = np.tanh(x * .16 / max(.02, float(np.sqrt(np.mean(x[np.abs(x) > .02] ** 2))))); n = len(x)
        table[key] = [round(at / RATE, 3), round(n / RATE, 3)]; joined += (x * 32767).astype("<i2").tobytes() + b"\0\0" * 5400; at += n + 5400; print(key, flush=True)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "2", OUT + ".ogg"], check=True, input=bytes(joined))
    json.dump(table, open(OUT + ".json", "w", encoding="utf-8"), ensure_ascii=False, indent=0); print("FERTIG", round(at / RATE / 60, 1), "Minuten")
main()
