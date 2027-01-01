#!/usr/bin/env python3
"""Englische Stimmen (Kokoro TTS, Apache-2.0) für Händler, Bosse, Banden, Passanten und alle Ausrufe.

REGEL: Gesprochen wird im ganzen Spiel Englisch, Untertitel und Texte bleiben Deutsch (wie bei Vesper).
Nie deutsche Aufnahmen erzeugen. Neue Zeile: deutschen Text im Spiel eintragen, englische Fassung in
figures_en.json (deutscher Text -> englischer Text), dann dieses Skript laufen lassen.

Alle Zeilen liegen hintereinander in assets/voice/figuren.ogg, figuren.json sagt {stimme: {deutsche Zeile: [Beginn, Länge]}}.
Ausrufe (getroffen, angeschossen, brennen) genauso in schreie.ogg / schreie.json.

Aufruf (aus dem Projektordner):
    pip install kokoro-onnx soundfile
    # Modell: github.com/thewh1teagle/kokoro-onnx/releases (model-files-v1.0)
    python tools/voices/make_figures_en.py --model kokoro-v1.0.onnx --voices voices-v1.0.bin --cache <Ordner> [--part 0/2] [--join]
Ohne --join entstehen nur die einzelnen Aufnahmen im Zwischenspeicher (mehrfach startbar, setzt fort), --join baut die Dateien.
"""
import argparse, hashlib, json, os, re, subprocess, tempfile
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "voice")
RATE = 24000
RAU = "bass=g=5:f=130,acrusher=bits=12:mode=log:mix=0.18"
MASKE = "highpass=f=240,lowpass=f=2900,volume=1.4"
HALL = "aecho=0.7:0.5:45:0.16"
HELL = "equalizer=f=3600:t=q:w=1:g=2"
WARM = "bass=g=3:f=160"
KLAR = "volume=1.0"
# Figur: (Stimme, Tempo (größer = schneller), Tonhöhe, Klang)
SPEAKERS = {
    "kraehe": ("bm_lewis", .84, .88, RAU), "motte": ("bf_emma", .84, .97, WARM), "qualm": ("am_puck", 1.12, 1.06, MASKE), "silas": ("bm_fable", 1.08, 1.0, HELL),
    "eisenzoll": ("af_kore", .96, .90, WARM), "vito": ("im_nicola", .90, .92, WARM), "donnerhall": ("am_fenrir", 1.04, .88, RAU), "ruth": ("bf_alice", .90, .88, WARM),
    "seidenstich": ("ff_siwis", .94, .98, HALL), "zwirn": ("bm_fable", 1.12, 1.08, HELL), "kohlhammer": ("af_nova", 1.06, .92, WARM), "konserven": ("am_echo", .98, .95, MASKE),
    "kassandra": ("bf_isabella", .82, .93, HALL), "enzo": ("im_nicola", 1.04, 1.04, WARM), "valentina": ("if_sara", 1.12, 1.03, HELL), "zimt": ("bf_emma", .94, 1.03, WARM),
    "karat": ("bm_daniel", .92, 1.04, HELL), "opalia": ("bf_alice", .86, .97, HALL), "oktan": ("am_michael", .95, .95, WARM), "doerte": ("af_river", 1.02, .87, RAU),
    "schorsch": ("am_onyx", .90, .95, WARM), "fritzi": ("af_jessica", 1.18, 1.08, HELL), "achsbruch": ("am_onyx", .84, .84, RAU), "chrom": ("am_adam", 1.08, 1.05, HELL),
    "rabatt": ("af_sarah", 1.24, 1.05, HELL), "neonfuchs": ("af_nicole", 1.04, 1.02, MASKE), "bolle": ("am_liam", .97, .97, WARM), "nele": ("af_heart", 1.16, 1.06, HELL),
    "kalle": ("am_fenrir", 1.0, .94, RAU), "vera": ("bf_isabella", .98, 1.02, HALL), "toni": ("im_nicola", 1.16, 1.08, HELL), "egon": ("am_eric", 1.02, 1.0, WARM),
    "zahnarzt": ("bm_daniel", .86, .96, HALL), "napalm": ("af_aoede", .92, 1.0, WARM), "beton": ("af_kore", .88, .82, RAU), "schrott": ("am_adam", 1.0, .82, RAU),
    "disko": ("am_puck", 1.08, .93, "bass=g=5:f=110,aphaser=type=t:speed=0.8:decay=0.4"), "metzger": ("am_onyx", .82, .82, "bass=g=5:f=120,lowpass=f=2700"),
    "imkerin": ("af_nicole", .82, 1.0, HALL), "puppe": ("bm_fable", .92, 1.16, HALL), "taucher": ("am_michael", .86, .86, "highpass=f=160,lowpass=f=2100,aecho=0.7:0.6:18:0.3,volume=1.5"),
    "shogun": ("bm_george", .90, .84, WARM), "tornado": ("am_fenrir", 1.14, .95, "bass=g=4:f=140," + HALL), "ratten": ("af_alloy", .94, 1.12, RAU),
    "bulldogge": ("am_adam", 1.14, .86, RAU), "splitter": ("am_echo", 1.0, .88, WARM), "frost": ("bf_lily", .88, .96, HALL), "blattgold": ("bm_lewis", .92, .98, HALL),
    "contessa": ("bf_lily", .92, 1.02, HALL), "treibjagd": ("bm_george", .90, .92, WARM),
    "boss_1": ("am_onyx", .84, .86, RAU), "boss_2": ("bm_lewis", .88, .87, "bass=g=5:f=130"), "boss_3": ("am_fenrir", .92, .84, MASKE), "boss_f": ("af_kore", .86, .92, HALL),
    "bande_1": ("am_adam", 1.04, .96, WARM), "bande_2": ("am_liam", 1.06, 1.0, WARM), "bande_3": ("am_echo", 1.08, 1.03, MASKE),
    "hero": ("am_puck", 1.08, 1.05, HELL), "influencer": ("af_sky", 1.24, 1.08, HELL), "rich": ("bm_daniel", .88, .98, HALL), "bodyguard": ("am_michael", .98, .87, WARM),
    "drunk": ("am_santa", .78, .96, "bass=g=3:f=150,vibrato=f=3:d=0.2"), "granny": ("bf_emma", .84, 1.12, "vibrato=f=6:d=0.16"), "thief": ("am_eric", 1.22, 1.08, HELL),
    "fremder": ("bm_george", .84, .86, "bass=g=4:f=120," + HALL), "prophet": ("am_santa", .86, .94, HALL), "nerd": ("am_puck", 1.16, 1.09, HELL),
    "glatzkopf": ("am_onyx", .94, .90, WARM),
    "mann_1": ("am_michael", 1.0, 1.0, KLAR), "mann_2": ("am_eric", 1.02, 1.02, KLAR), "frau_1": ("af_sarah", 1.0, 1.0, KLAR), "frau_2": ("af_bella", 1.02, 1.0, KLAR),
}
# Ausrufe: Stimme -> (Kokoro-Stimme, Tonhöhe)
WHO = {"mann_1": ("am_michael", 1.0), "mann_2": ("am_eric", 1.04), "mann_3": ("am_onyx", .95), "frau_1": ("af_sarah", 1.0), "frau_2": ("af_bella", 1.03)}
# Text, Tempo, Tonhöhe, ganzer Satz?
CRIES = {
    "schlag": [("Oof!", .95, 1.0, 0), ("Ouch!", 1.1, 1.05, 0), ("Ugh!", .95, .98, 0), ("Ow!", .9, 1.06, 0), ("Argh!", 1.0, 1.04, 0), ("Oh!", .95, 1.0, 0)],
    "treffer": [("Ouch!", 1.1, 1.08, 0), ("Aah!", .8, 1.10, 0), ("Ow! Ow!", 1.1, 1.10, 0), ("Argh!", .95, 1.04, 0), ("I'm bleeding!", 1.2, 1.08, 1), ("I'm hit!", 1.2, 1.08, 1), ("My leg!", 1.15, 1.10, 1), ("Don't shoot!", 1.25, 1.08, 1)],
    "feuer": [("Aaaaaah!", .6, 1.18, 0), ("Aaaah! Help!", .9, 1.18, 0), ("I'm burning! I'm burning!", 1.25, 1.18, 0), ("Help! Put it out!", 1.25, 1.18, 0), ("Hot! Hot! Hot!", 1.2, 1.16, 0)],
}
# Aussprache deutscher Namen
SAY = {"Uwe": "Oova", "Friedhelm": "Freed-helm", "Cho!": "Choh!", "Han!": "Hahn!", "Olé": "Olay", "olé": "olay", "tornadoooo": "tornaaado", "Hoooorst": "Hooorst", "Dieter": "Deeter", "Zzzz": "Zzz", "Lehmanns": "Laymans"}


def spoken(text):
    """So liest es die Stimme: keine Buchstabiererei bei GROSS geschriebenen Wörtern, Namen nach Gehör."""
    text = re.sub(r"[A-ZÉ][A-ZÉ']*[A-ZÉ]", lambda m: m.group(0) if m.group(0) in ("TV", "ID") else m.group(0).lower(), text)
    text = re.sub(r"\bi'm\b", "I'm", text)
    for word, sound in SAY.items():
        text = text.replace(word, sound)
    return text.replace("...", "… ").strip()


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
    text = open(os.path.join(ROOT, "canal_people.gd"), encoding="utf-8").read()
    for voice, lines in re.findall(r'"voice":"(\w+)".*?"lines":\[(.*?)\]', text):
        found.setdefault("+" + voice, set()).update(strings(lines))
    text = open(os.path.join(ROOT, "canal_happenings.gd"), encoding="utf-8").read()
    for func, who in (("_stand", "drunk"), ("_wait_for_help", "mann_1")):
        body = text.split("func %s(" % func, 1)[1].split("\nfunc ", 1)[0]
        for row in body.splitlines():
            if "extras.say(record," in row:
                found.setdefault("+" + who, set()).update(s for s in strings(row) if len(s) > 4)
    found.setdefault("+mann_1", set()).add("Danke! Und iss hier unten nichts. NICHTS!")
    # Anlage: dieselben Rufe von mehreren Stimmen (facility/crew.gd CRY)
    text = open(os.path.join(ROOT, "facility", "crew.gd"), encoding="utf-8").read()
    for key, lines in re.findall(r'"(wache|einheit|gruppe|hilfe|d|gierig|wild|wahn|held|schlau|petze|suche|raus|neid|halt|evak|befreier|befreit|ergeben|frei|forscher|rettung|gefolge|schutz|enttaeuscht)":\[(.*?)\],\n', text[text.index("const CRY"):]):
        for voice in (["mann_1", "mann_2", "frau_1", "frau_2"] if key not in ("wache", "einheit", "gruppe", "hilfe", "halt", "evak", "befreier") else ["bande_1", "bande_2", "bande_3", "mann_2"]):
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


ENGLISH = json.load(open(os.path.join(HERE, "figures_en.json"), encoding="utf-8"))


def needed():
    """{stimme: Zeilen}: was schon eingesprochen ist, dazu neue Zeilen aus dem Code."""
    table = json.load(open(os.path.join(OUT, "figuren.json"), encoding="utf-8"))
    texts = {who: set(lines) for who, lines in table.items()}
    code = inline()
    for who, lines in code.items():
        for voice in {"+": [who[1:]], "neighbor": ["frau_1", "mann_2"], "jogger": ["frau_2"], "tourist": ["mann_1"], "geek": ["nerd"], "psycho": ["bande_3"], "crooked": ["bande_1"],
                      "fbi": ["bodyguard"], "mood": ["mann_1", "mann_2", "frau_1", "frau_2"], "ziel": ["mann_1"], "bande": ["bande_1", "bande_2", "bande_3"],
                      "boss": ["boss_1", "boss_2", "boss_3", "boss_f"]}.get("+" if who[0] == "+" else who, [who] if who in SPEAKERS else []):
            texts.setdefault(voice, set()).update(lines)
    text = open(os.path.join(ROOT, "kuro_games", "dice.gd"), encoding="utf-8").read()
    texts["glatzkopf"] = {s for s in strings(text[text.index("const LINES"):text.index("const LOOK")]) if s in ENGLISH or " " in s}
    for scene in json.load(open(os.path.join(ROOT, "assets", "street_talk.json"), encoding="utf-8")).values():
        for block in scene["talk"]:
            for who, line in block:
                texts.setdefault(scene["roles"][who]["voice"], set()).add(line)
        for role in scene["roles"]:
            texts.setdefault(role["voice"], set()).update(role.get("beg", []))
            for block in role.get("says", {}).values():
                texts[role["voice"]].update(block)
    return texts


def jobs():
    english = ENGLISH
    missing, rows = [], []
    for who, lines in sorted(needed().items()):
        for line in sorted(lines):
            if line not in english:
                missing.append((who, line)); continue
            voice, speed, pitch, sound = SPEAKERS[who]
            rows.append(("figur", who, line, spoken(english[line]), voice, speed, pitch, sound, 0))
    for who, (voice, up) in WHO.items():
        for kind, takes in CRIES.items():
            for text, speed, pitch, whole in takes:
                rows.append(("schrei", who, kind, text, voice, speed, pitch * up, KLAR, whole))
    if missing:
        print("OHNE ENGLISCHE FASSUNG (figures_en.json ergänzen):", *missing, sep="\n  ")
    return rows


def clip(cache, row):
    return os.path.join(cache, hashlib.sha1(repr(row[3:8]).encode()).hexdigest()[:20] + ".raw")


def render(kokoro, row, target):
    import soundfile as sf
    _, _, _, text, voice, speed, pitch, sound, _ = row
    lang = "en-gb" if voice[0] == "b" else "en-us"
    # Das Tempo bleibt beim Verschieben der Tonhöhe gleich.
    samples, rate = kokoro.create(text, voice=voice, speed=speed, lang=lang)
    raw = tempfile.mktemp(suffix=".wav")
    sf.write(raw, samples, rate)
    chain = (f"asetrate={int(rate * pitch)},aresample={RATE},atempo={1.0 / pitch:.4f},silenceremove=start_periods=1:start_threshold=-45dB,areverse,"
             f"silenceremove=start_periods=1:start_threshold=-45dB,areverse,{sound},apad=pad_dur=0.06")
    data = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", raw, "-af", chain, "-ac", "1", "-ar", str(RATE), "-f", "s16le", "-"], check=True, capture_output=True).stdout
    os.remove(raw)
    x = np.frombuffer(data, "<i2") / 32768.0
    loud = x[np.abs(x) > .02]
    x = np.tanh(x * (.15 / max(.02, float(np.sqrt(np.mean(loud ** 2))) if len(loud) else .15)))
    open(target + ".neu", "wb").write((x * 32767).astype("<i2").tobytes())
    os.replace(target + ".neu", target)


def join(cache, rows, name):
    table, joined, at = {}, bytearray(), 0
    for row in rows:
        kind, who, key, _, _, _, _, _, whole = row
        frames = open(clip(cache, row), "rb").read()
        count = len(frames) // 2
        spot = [round(at / RATE, 3), round(count / RATE, 3)]
        if kind == "figur":
            table.setdefault(who, {})[key] = spot
        else:
            table.setdefault(who, {}).setdefault(key, []).append(spot + ([1] if whole else []))
        joined += frames + b"\0\0" * 5400
        at += count + 5400
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "2", os.path.join(OUT, name + ".ogg")], check=True, input=bytes(joined))
    json.dump(table, open(os.path.join(OUT, name + ".json"), "w", encoding="utf-8"), ensure_ascii=False, indent=0, sort_keys=True)
    print(name, len(rows), "Aufnahmen,", round(at / RATE / 60, 1), "Minuten")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--model"); parser.add_argument("--voices"); parser.add_argument("--cache", required=True)
    parser.add_argument("--part", default="0/1"); parser.add_argument("--join", action="store_true")
    args = parser.parse_args()
    os.makedirs(args.cache, exist_ok=True)
    rows = jobs()
    if args.join:
        join(args.cache, [r for r in rows if r[0] == "figur"], "figuren")
        join(args.cache, [r for r in rows if r[0] == "schrei"], "schreie")
        return
    from kokoro_onnx import Kokoro
    import onnxruntime
    setup = onnxruntime.SessionOptions(); setup.intra_op_num_threads = 1
    kokoro = Kokoro.from_session(onnxruntime.InferenceSession(args.model, setup, providers=["CPUExecutionProvider"]), args.voices)
    mine, of = map(int, args.part.split("/"))
    for i, row in enumerate(rows):
        target = clip(args.cache, row)
        if i % of == mine and not os.path.exists(target):
            render(kokoro, row, target)
            print(i, len(rows), row[1], row[3][:50], flush=True)
    print("FERTIG", flush=True)


if __name__ == "__main__":
    main()
