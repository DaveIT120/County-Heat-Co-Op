#!/usr/bin/env python3
"""Stimmen für Händler, Bosse, Banden, besondere Zivilisten und Passanten (Piper, siehe make_voices.py).

Alle Zeilen aller Stimmen liegen hintereinander in assets/voice/figuren.ogg; wo welche Zeile steht, sagt
assets/voice/figuren.json {stimme: {zeile: [Beginn, Länge]}}. voice_bank.gd spielt nur den Abschnitt.

Aufruf: python tools/voices/make_figures.py --voices <Ordner mit voice-de-*> --lines <lines.json>
lines.json = {figur: {"lines": [...]}} aus merchants.gd, bosses.gd, gang_looks.gd, boss_powers.gd, county_gangs.gd,
county_characters.gd. Eingestreute Zeilen von county_characters.gd, county_quests.gd und county_gangs.gd liest das Skript selbst.
"""
import argparse, json, os, re, sys, tempfile, wave, subprocess
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_voices as base
from piper import PiperVoice

ROOT = base.ROOT
OUT = os.path.join(ROOT, "assets", "voice")
T, K, L, E, R = "thorsten-low", "kerstin-low", "karlsson-low", "eva_k-x-low", "ramona-low"
RAU = "bass=g=6:f=130,acrusher=bits=11:mode=log:mix=0.25"
MASKE = "highpass=f=260,lowpass=f=2600,volume=1.4"
HALL = "aecho=0.7:0.5:45:0.18"
HELL = "equalizer=f=3600:t=q:w=1:g=3"
WARM = "bass=g=3:f=160"
# Figur: (Grundstimme, Tempo (größer = langsamer), Tonhöhe, Klang, Lebhaftigkeit)
SPEAKERS = {
    "kraehe": (L, 1.22, 0.80, RAU, .6), "motte": (R, 1.20, 0.94, WARM, .6), "qualm": (T, 0.90, 1.16, MASKE, .9), "silas": (L, 0.92, 1.04, HELL, .8),
    "eisenzoll": (R, 1.04, 0.84, WARM, .4), "vito": (L, 1.12, 0.90, WARM, .6), "donnerhall": (T, 0.96, 0.78, RAU, .9), "ruth": (K, 1.14, 0.84, WARM, .5),
    "seidenstich": (E, 1.10, 0.96, HALL, .6), "zwirn": (T, 0.88, 1.10, HELL, 1.), "kohlhammer": (R, 0.92, 0.96, WARM, .9), "konserven": (T, 1.02, 0.90, MASKE, .7),
    "kassandra": (K, 1.24, 0.90, HALL, .4), "enzo": (L, 0.96, 1.00, WARM, .9), "valentina": (E, 0.86, 1.10, HELL, 1.), "zimt": (K, 1.10, 1.02, WARM, .5),
    "karat": (L, 1.10, 1.08, HELL, .5), "opalia": (E, 1.18, 0.90, HALL, .5), "oktan": (T, 1.06, 0.95, WARM, .7), "doerte": (R, 0.96, 0.80, RAU, .8),
    "schorsch": (T, 1.12, 0.86, WARM, .6), "fritzi": (K, 0.84, 1.18, HELL, 1.), "achsbruch": (T, 1.16, 0.74, RAU, .5), "chrom": (L, 0.90, 1.12, HELL, .9),
    "rabatt": (E, 0.80, 1.06, HELL, 1.), "neonfuchs": (K, 0.96, 1.06, MASKE, .7), "bolle": (T, 1.04, 1.02, WARM, .8), "nele": (K, 0.82, 1.10, HELL, 1.),
    "kalle": (T, 0.98, 0.82, RAU, .9), "vera": (R, 1.00, 1.06, HALL, .6), "toni": (L, 0.84, 1.06, HELL, 1.), "egon": (T, 0.94, 1.07, WARM, .8),
    "zahnarzt": (L, 1.16, 0.94, HALL, .5), "napalm": (R, 1.08, 1.04, WARM, .8), "beton": (R, 1.10, 0.74, RAU, .5), "schrott": (T, 1.00, 0.72, RAU, 1.),
    "disko": (L, 0.94, 0.88, "bass=g=5:f=110,aphaser=type=t:speed=0.8:decay=0.4", 1.), "metzger": (T, 1.20, 0.70, "bass=g=6:f=120,lowpass=f=2400", .5),
    "imkerin": (E, 1.26, 0.98, HALL, .4), "puppe": (L, 1.08, 1.20, HALL, 1.), "taucher": (T, 1.18, 0.80, "highpass=f=180,lowpass=f=1800,aecho=0.7:0.6:18:0.35,volume=1.5", .6),
    "shogun": (L, 1.10, 0.76, WARM, .7), "tornado": (T, 0.86, 0.90, "bass=g=4:f=140," + HALL, 1.), "ratten": (K, 1.08, 1.12, RAU, 1.),
    "bulldogge": (T, 0.86, 0.76, RAU, 1.), "splitter": (T, 1.02, 0.84, WARM, .8), "frost": (E, 1.14, 0.94, HALL, .3), "blattgold": (L, 1.10, 0.96, HALL, .8),
    "contessa": (K, 1.10, 1.00, HALL, .8), "treibjagd": (L, 1.12, 0.84, WARM, .7),
    "boss_1": (T, 1.18, 0.74, RAU, .5), "boss_2": (L, 1.14, 0.80, "bass=g=5:f=130", .5), "boss_3": (L, 1.06, 0.72, MASKE, .6), "boss_f": (R, 1.16, 0.86, HALL, .4),
    "bande_1": (T, 0.96, 0.92, WARM, .8), "bande_2": (L, 0.94, 1.00, WARM, .8), "bande_3": (T, 0.92, 1.04, MASKE, .9),
    "hero": (L, 0.92, 1.10, HELL, 1.), "influencer": (E, 0.80, 1.12, HELL, 1.), "rich": (L, 1.14, 0.98, HALL, .4), "bodyguard": (T, 1.02, 0.80, WARM, .4),
    "drunk": (T, 1.36, 0.90, "bass=g=3:f=150,vibrato=f=3:d=0.25", 1.), "granny": (R, 1.18, 1.10, "vibrato=f=6:d=0.2", .9), "thief": (T, 0.82, 1.12, HELL, .9),
    "fremder": (L, 1.20, 0.80, "bass=g=4:f=120," + HALL, .35),
    "prophet": (L, 1.18, 0.86, HALL, 1.), "nerd": (T, 0.86, 1.14, HELL, .9),
    "mann_1": (T, 1.00, 1.00, "volume=1.0", .7), "mann_2": (L, 0.98, 1.05, "volume=1.0", .7), "frau_1": (K, 1.00, 1.00, "volume=1.0", .7), "frau_2": (E, 0.98, 1.00, "volume=1.0", .7),
}


def strings(text):
    return [s.replace('\\"', '"') for s in re.findall(r'"((?:[^"\\]|\\.)*)"', text)]


def inline():
    """Sprüche, die direkt im Code stehen."""
    found = {}
    func = ""
    for row in open(os.path.join(ROOT, "county_characters.gd"), encoding="utf-8"):
        hit = re.match(r"func (\w+)", row)
        if hit:
            func = hit.group(1)
        if ("_say(record," in row or "_calm_walk(record," in row) and not row.startswith("func"):
            who = func.replace("_think_", "") if func.startswith("_think_") else "nerd"
            for block in re.findall(r"\[([^\[\]]*)\]", row):
                found.setdefault(who, set()).update(s for s in strings(block) if len(s) > 3)
    for file, who in (("county_quests.gd", "ziel"), ("county_gangs.gd", "bande")):
        for row in open(os.path.join(ROOT, file), encoding="utf-8"):
            if "extras.say(record," in row:
                found.setdefault(who, set()).update(s for s in strings(row) if len(s) > 4)
    # Eigene Listen: korrupte Polizisten, letzte Worte, Launen der Passanten
    text = open(os.path.join(ROOT, "street_cops.gd"), encoding="utf-8").read()
    found["crooked"] = set(strings(text[text.index("const GREED"):text.index("func _think_crooked")])) | {"Dann eben so.", "Selber schuld!"}
    text = open(os.path.join(ROOT, "county_fbi.gd"), encoding="utf-8").read()
    found["fbi"] = set(strings(text[text.index("const LINES"):text.index("var world")]))
    text = open(os.path.join(ROOT, "county_gangs.gd"), encoding="utf-8").read()
    found["boss"] = set(strings(text[text.index("const LAST_WORDS"):text.index("func _finale")]))
    text = open(os.path.join(ROOT, "county_characters.gd"), encoding="utf-8").read()
    found["mood"] = {s for row in text[text.index("const MOODS"):text.index("const LIMIT")].splitlines() if "[[" not in row for s in strings(row.split(",[", 1)[1] if ",[" in row else "")}
    # Spezialgegner und Hausbewohner: Stimme steht in KINDS
    text = open(os.path.join(ROOT, "county_villains.gd"), encoding="utf-8").read()
    for voice, lines in re.findall(r'"voice":"(\w+)".*?"lines":\[(.*?)\]\}', text, re.S):
        found.setdefault("+" + voice, set()).update(strings(lines))
    text = open(os.path.join(ROOT, "house_guests.gd"), encoding="utf-8").read()
    voices = dict(re.findall(r'&"(\w+)":\{"name":"[^"]+","voice":"(\w+)"', text))
    func = ""
    for row in text.splitlines():
        hit = re.match(r"func _(?:think_)?(\w+)", row)
        func = hit.group(1) if hit else func
        who = voices.get("sammlerin" if func == "watch" else func)
        if who and ("_say(record,[" in row or "extras.say(record," in row):
            found.setdefault("+" + who, set()).update(s for s in strings(row) if len(s) > 4)
    return found


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--voices", required=True)
    parser.add_argument("--lines", required=True)
    args = parser.parse_args()
    data = json.load(open(args.lines, encoding="utf-8"))
    code = inline()
    texts = {who: set(entry["lines"]) for who, entry in data.items() if not who.startswith("_")}
    for who in ("hero", "influencer", "rich", "bodyguard", "drunk", "granny", "thief", "prophet", "nerd"):
        texts[who] = code.get(who, set())
    texts["bodyguard"] |= {"Waffe runter!", "Hinter mich, Boss!", "Kontakt!"}
    for n in ("boss_1", "boss_2", "boss_3", "boss_f"):
        texts[n] = set(data["_boss"]["lines"]) | code["boss"] | {s for s in code["bande"] if s in ("Jetzt reicht es mir!", "War das alles?", "Ich fang gerade erst an!")}
    for n in ("bande_1", "bande_2", "bande_3"):
        texts[n] = set(data["_gang"]["lines"]) | code["bande"]
    for n in ("mann_1", "mann_2", "frau_1", "frau_2"):
        texts[n] = code["mood"] | (code["ziel"] if n == "mann_1" else set())
    for who, voices in {"neighbor": ("frau_1", "mann_2"), "jogger": ("frau_2",), "tourist": ("mann_1",), "geek": ("nerd",), "psycho": ("bande_3",), "crooked": ("bande_1",), "fbi": ("bodyguard",)}.items():
        for voice in voices:
            texts[voice] |= code.get(who, set())
    for scene in json.load(open(os.path.join(ROOT, "assets", "street_talk.json"), encoding="utf-8")).values():
        for block in scene["talk"]:
            for who, line in block:
                texts.setdefault(scene["roles"][who]["voice"], set()).add(line)
        for role in scene["roles"]:
            texts.setdefault(role["voice"], set()).update(role.get("beg", []))
            for block in role.get("says", {}).values():
                texts[role["voice"]].update(block)
    for who, lines in code.items():
        if who.startswith("+"):
            texts.setdefault(who[1:], set()).update(lines)
    os.makedirs(OUT, exist_ok=True)
    loaded, table, joined, at = {}, {}, bytearray(), 0
    for who, lines in texts.items():
        name = SPEAKERS[who][0]
        if name not in loaded:
            loaded[name] = PiperVoice.load(os.path.join(args.voices, f"voice-de-{name}", f"de-{name}.onnx"))
        base.SPEAKERS[who] = SPEAKERS[who]
        table[who] = {}
        for line in sorted(lines):
            clip = tempfile.mktemp(suffix=".wav")
            base.render(loaded[name], line.replace("HALALI", "Halali"), who, clip)
            with wave.open(clip) as handle:
                frames = handle.readframes(handle.getnframes())
            os.remove(clip)
            count = len(frames) // 2
            table[who][line] = [round(at / 22050, 3), round(count / 22050, 3)]
            joined += frames + b"\0\0" * 6615
            at += count + 6615
        print(who, len(lines), flush=True)
    whole = tempfile.mktemp(suffix=".wav")
    with wave.open(whole, "wb") as handle:
        handle.setnchannels(1); handle.setsampwidth(2); handle.setframerate(22050); handle.writeframes(bytes(joined))
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", whole, "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "2", os.path.join(OUT, "figuren.ogg")], check=True)
    os.remove(whole)
    json.dump(table, open(os.path.join(OUT, "figuren.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=0, sort_keys=True)


if __name__ == "__main__":
    main()
