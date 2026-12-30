#!/usr/bin/env python3
"""Kurogane einkleiden: Neon-Bogen (assets/kurogane_signs.png) malen und festlegen, wo Schilder, Laternen, Masten,
Leitungen und Kirschbäume stehen (assets/kurogane_dress.json). Schriftart: Noto Sans CJK JP (SIL OFL).
Aufruf: make_kurogane.py <kcity.json aus tools/city/export_towns.gd> <katlas.png>
"""
import json, math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONT = "/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc"
rng = random.Random(9021)
NEON = ["#ff3b46", "#ff4fd0", "#4fd8ff", "#ffd23e", "#ff8a2e", "#8f7bff", "#5dffb0", "#ffffff"]
TALL = ["居酒屋", "ラーメン", "カラオケ", "寿司", "焼き鳥", "喫茶店", "質屋", "ホテル", "パチンコ", "麻雀", "酒場", "うどん", "銭湯", "花屋", "写真館", "ゲーム",
        "スナック", "とんかつ", "薬局", "お好み焼", "天ぷら", "占い", "古本", "占いの館", "たこ焼き", "珈琲", "整体", "黒金会館", "餃子", "鰻", "牛丼", "ビリヤード"]
WIDE = [("ラーメン", "24時間"), ("カラオケ", "KARAOKE"), ("居酒屋", "まる八"), ("寿司", "SUSHI"), ("薬", "PHARMACY"), ("コンビニ", "OPEN 24H"), ("ゲームセンター", "ARCADE"), ("喫茶", "COFFEE"),
        ("質", "買取"), ("酒", "SAKE BAR"), ("焼肉", "黒牛"), ("麻雀", "二階"), ("銭湯", "黒金の湯"), ("花", "FLOWERS"), ("クリーニング", "当日"), ("自転車", "修理"),
        ("書店", "BOOKS"), ("美容室", "HAIR"), ("時計", "WATCH"), ("カメラ", "CAMERA"), ("弁当", "BENTO"), ("和菓子", "茶"), ("靴", "SHOES"), ("電気", "DENKI"),
        ("金物", "TOOLS"), ("豆腐", "TOFU"), ("ビデオ", "VIDEO"), ("旅館", "RYOKAN"), ("歯科", "DENTAL"), ("駐車場", "PARKING"), ("楽器", "MUSIC"), ("黒金", "KUROGANE")]


def glow(img, layer, power=9):
    halo = layer.filter(ImageFilter.GaussianBlur(power))
    img.alpha_composite(halo); img.alpha_composite(halo); img.alpha_composite(layer)


def lit(size, i):
    """Dunkles Schild mit Neonrand oder hinterleuchtetes helles Schild."""
    kind = i % 3
    tint = NEON[(i * 5 + i // 8) % 7]
    if kind == 2:
        back, ink = (tint, "#fff8ec") if i % 2 else ("#fdf4dc", "#c8202a")
        return Image.new("RGBA", size, back), ink, back, False
    return Image.new("RGBA", size, "#120d16"), tint, NEON[(i * 3 + 2) % 7], True


def text(layer, at, word, size, ink, tube):
    d = ImageDraw.Draw(layer)
    font = ImageFont.truetype(FONT, size, index=0)
    if tube:
        d.text(at, word, font=font, fill=ink, anchor="mm")
        d.text(at, word, font=ImageFont.truetype(FONT, size, index=0), fill="#ffffff", anchor="mm", stroke_width=0) if False else None
    else:
        d.text(at, word, font=font, fill=ink, anchor="mm")


sheet = Image.new("RGBA", (2048, 2048), "#000000")
TINTS = [[], []]
for i, word in enumerate(TALL):
    w, h = 128, 512
    img, ink, edge, tube = lit((w, h), i)
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(layer).rounded_rectangle([7, 7, w - 8, h - 8], 14, outline=edge if tube else ink, width=6)
    step = min(108, (h - 56) / len(word))
    size = int(min(98, step * 1.0))
    y = h / 2 - step * (len(word) - 1) / 2
    for c in word:
        if c == "ー":
            ImageDraw.Draw(layer).line([(w / 2, y - size * .36), (w / 2, y + size * .36)], fill=ink, width=max(8, size // 8))
        else:
            text(layer, (w / 2, y), c, size, ink, tube)
        y += step
    glow(img, layer) if tube else img.alpha_composite(layer)
    sheet.paste(img, (i % 16 * 128, i // 16 * 512)); TINTS[0].append(ink if tube else edge if edge != "#fdf4dc" else "#ffb070")
for i, (word, sub) in enumerate(WIDE):
    w, h = 512, 128
    img, ink, edge, tube = lit((w, h), i + 1)
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(layer).rounded_rectangle([6, 6, w - 7, h - 7], 14, outline=edge if tube else ink, width=5)
    size = 92
    while ImageFont.truetype(FONT, size).getlength(word) > 300: size -= 4
    text(layer, (170, 58), word, size, ink, tube)
    small = 46
    while ImageFont.truetype(FONT, small).getlength(sub) > 150: small -= 2
    text(layer, (415, 62), sub, small, edge if tube else ink, tube)
    glow(img, layer, 7) if tube else img.alpha_composite(layer)
    sheet.paste(img, (i % 4 * 512, 1024 + i // 4 * 128)); TINTS[1].append(ink if tube else edge if edge != "#fdf4dc" else "#ffb070")
sheet.convert("RGB").save(os.path.join(ROOT, "assets", "kurogane_signs.png"), optimize=True)

d = json.load(open(sys.argv[1]))
atlas = np.array(Image.open(sys.argv[2]).convert("L"))[1370:]
city = json.load(open(os.path.join(ROOT, "assets", "kurogane.json")))
mask = np.array(Image.open(os.path.join(ROOT, "assets", "kurogane.png")).convert("RGB"))
OX, OZ = -1290, 640
H, W = atlas.shape
def look(x, z):
    a, b = math.floor(x) - OX, math.floor(z) - OZ
    return (a, b) if 0 <= a < W and 0 <= b < H else None
def road(x, z): q = look(x, z); return q is not None and atlas[q[1], q[0]] > 200
def walk(x, z): q = look(x, z); return q is not None and 100 < atlas[q[1], q[0]] <= 200
def wall(x, z): q = look(x, z); return q is None or mask[q[1], q[0]][1] > 127

signs, lanterns, poles, wires, trees = [], [], [], [], []
for number, h in enumerate(city["houses"]):
    x, z, w, dd, a, levels, seed = h
    r = random.Random(seed * 7 + number)
    out = (math.sin(a), math.cos(a)); side = (out[1], -out[0])
    fx, fz = x + out[0] * dd / 2, z + out[1] * dd / 2
    street = any(road(fx + out[0] * k, fz + out[1] * k) for k in range(2, 13)) and not any(wall(fx + out[0] * k, fz + out[1] * k) for k in range(1, 6))
    core = max(0.0, 1.0 - math.hypot((x + 330) / 420, (z - 1190) / 330))
    chance = (0.62 if street else 0.30) + 0.45 * core
    if w < 3.4 or levels < 1: continue
    if r.random() < chance and w > 3.8:
        wide = min(w - 0.5, r.uniform(2.4, 4.2))
        signs.append([1, r.randrange(32), round(fx + out[0] * .62, 2), 3.55, round(fz + out[1] * .62, 2), round(a, 3), round(wide, 2)])
    if levels >= 2 and r.random() < chance * 0.95 and not wall(fx + out[0] * 2.2, fz + out[1] * 2.2):
        way = r.choice((-1, 1)); tall = min(levels * 3.05 - 2.6, r.uniform(2.6, 4.8 if levels < 4 else 7.5))
        if tall > 1.9:
            broad = max(.72, tall / 4)
            off = w / 2 - .25
            signs.append([0, r.randrange(32), round(fx + side[0] * way * off + out[0] * (broad / 2 + .22), 2), round(3.35 + tall / 2, 2), round(fz + side[1] * way * off + out[1] * (broad / 2 + .22), 2), round(a, 3), round(broad, 2)])
    if r.random() < 0.20 + 0.45 * core:
        for way in (-1, 1):
            lanterns.append([round(fx + side[0] * way * .95 + out[0] * .42, 2), round(fz + side[1] * way * .95 + out[1] * .42, 2), round(a, 3), 0 if r.random() < .7 else 1])

# Strommasten auf einer Straßenseite, dazwischen drei durchhängende Leitungen
front = [f[:5] for f in d["front"] if f[1] > 640]
last = None
spots = []
for i, (x, z, nx, nz, rad) in enumerate(front):
    here = (x + nx * (rad + 3.2), z + nz * (rad + 3.2))
    fresh = last is None or math.hypot(x - last[0], z - last[1]) > 40
    last = (x, z)
    spots.append((here, fresh, (nx, nz)))
chain = None
for k, (here, fresh, n) in enumerate(spots):
    if fresh: chain = None
    if k % 2: continue
    ok = walk(*here) and not wall(*here) and all(math.hypot(here[0] - p[0], here[1] - p[1]) > 14 for p in poles[-400:])
    if not ok: chain = None if not walk(*here) else chain; continue
    yaw = math.atan2(n[0], n[1])
    poles.append([round(here[0], 2), round(here[1], 2), round(yaw, 3), rng.randrange(1000)])
    if chain and math.hypot(here[0] - chain[0], here[1] - chain[1]) < 60: wires.append([len(poles) - 2, len(poles) - 1])
    chain = here
# Kirschbäume am Straßenrand der breiten Straßen
for k, (x, z, nx, nz, rad) in enumerate(front):
    if rad < 7: continue
    for way in (-1, 1):
        at = (x + nx * way * (rad + 3.0), z + nz * way * (rad + 3.0))
        if k % 2 == (way > 0) and walk(*at) and all(math.hypot(at[0] - p[0], at[1] - p[1]) > 5 for p in poles):
            trees.append([round(at[0], 2), round(at[1], 2), round(rng.uniform(.62, .85), 2), rng.randrange(1000)])
json.dump({"tints": TINTS, "signs": signs, "lanterns": lanterns, "poles": poles, "wires": wires, "trees": trees}, open(os.path.join(ROOT, "assets", "kurogane_dress.json"), "w"), separators=(",", ":"))
print({k: len(v) for k, v in dict(signs=signs, lanterns=lanterns, poles=poles, wires=wires, trees=trees).items()})
