#!/usr/bin/env python3
"""Gassen der Altstadt einrichten: Graffiti-Bogen (assets/alley_art.png) zeichnen und festlegen, was wo steht
(assets/alleys.json: decor [Art,x,z,Drehung,Zahl], art [Feld,x,Höhe,z,Drehung,Breite,Bodenbild], spots [x,z,Drehung,Breite,Thema]).

Jede etwa 26 m große Ecke der Stadt hat ein eigenes Thema und eigene Mischung, damit keine Gasse aussieht wie die andere.
Aufruf: python tools/city/make_alleys.py [--shrift TTF]
"""
import json, math, os, random, sys
from collections import Counter
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CELL, COLS, ROWS = 256, 8, 6
KURO = "--kurogane" in sys.argv   # zweite Stadt: eigene Dateien, der Graffiti-Bogen bleibt
RAND = "--vororte" in sys.argv    # Vororte von County Heat, ebenso
OX, OZ = (-1290, 640) if KURO else (-1290, -730) if RAND else (-850, -650)
CITY = "kurogane" if KURO else "suburbs" if RAND else "city_infill"
FONTS = ["/usr/share/fonts/truetype/google-fonts/Poppins-Bold.ttf", "/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc",
         "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", "/usr/share/fonts/truetype/adf/GilliusADF-BoldCond.otf"]
PAINT = ["#e8453c", "#f2b632", "#38a3c9", "#5fb84f", "#b55bd0", "#f27d2e", "#ef6fa8", "#f3efe2", "#2fc4a0", "#3557c9"]
WORDS = ["MOIN", "ZACK", "FUCHS", "KRAWALL", "BROT", "HEAT", "NACHTS", "KEKS", "DONNER", "WOLKE", "RATTE", "SOLO", "PFIFF", "QUARK", "BLITZ", "ECHO"]


def lettering(word, rng):
    """Blockbuchstaben mit Kontur, Verlauf, Schatten und Nasen."""
    big = 4
    img = Image.new("RGBA", (CELL * big, CELL * big), (0, 0, 0, 0))
    a, b, edge = rng.sample(PAINT, 3)
    font_file = rng.choice(FONTS)
    size = 420
    while True:
        font = ImageFont.truetype(font_file, size)
        width = sum(font.getlength(c) * 0.90 for c in word)
        if width < CELL * big * 0.74 or size < 90:
            break
        size -= 12
    mask = Image.new("L", img.size, 0)
    x = (CELL * big - width) / 2
    for c in word:
        glyph = Image.new("L", img.size, 0)
        ImageDraw.Draw(glyph).text((x, CELL * big * 0.5 + rng.uniform(-30, 30)), c, font=font, fill=255, anchor="lm")
        glyph = glyph.rotate(rng.uniform(-13, 13), center=(x + font.getlength(c) / 2, CELL * big / 2), resample=Image.BICUBIC)
        mask = Image.composite(Image.new("L", img.size, 255), mask, glyph)
        x += font.getlength(c) * 0.90
    lean, climb, mid = rng.uniform(-0.22, 0.22), rng.uniform(-0.10, 0.10), CELL * big / 2
    mask = mask.transform(mask.size, Image.AFFINE, (1, lean, -lean * mid, climb, 1, -climb * mid), Image.BICUBIC)
    fat = mask.filter(ImageFilter.MaxFilter(31)).filter(ImageFilter.MaxFilter(15))
    glow = fat.filter(ImageFilter.MaxFilter(21)).filter(ImageFilter.GaussianBlur(9))
    img.paste(Image.new("RGBA", img.size, edge), (0, 0), glow.point(lambda v: int(v * 0.9)))
    shade = Image.new("L", img.size, 0)
    for step in range(0, 44, 4):
        shade.paste(255, (step, step), fat)
    img.paste(Image.new("RGBA", img.size, "#17151a"), (0, 0), shade)
    ramp = Image.new("RGBA", img.size)
    d = ImageDraw.Draw(ramp)
    ca, cb = Image.new("RGB", (1, 1), a).getpixel((0, 0)), Image.new("RGB", (1, 1), b).getpixel((0, 0))
    for y in range(img.size[1]):
        t = min(1, max(0, (y / img.size[1] - 0.3) / 0.4))
        d.line([(0, y), (img.size[0], y)], fill=tuple(int(ca[i] * (1 - t) + cb[i] * t) for i in range(3)) + (255,))
    img.paste(ramp, (0, 0), mask)
    d = ImageDraw.Draw(img)
    for _ in range(rng.randint(4, 9)):
        x = rng.randint(120, CELL * big - 120)
        y0 = next((y for y in range(CELL * big - 1, 0, -6) if fat.getpixel((x, y)) > 128), None)
        if y0:
            d.line([(x, y0 - 10), (x, y0 + rng.randint(30, 130))], fill=rng.choice([a, b, "#17151a"]), width=rng.randint(7, 13))
    for _ in range(3):
        x, y, r = rng.randint(100, 900), rng.randint(280, 700), rng.randint(10, 22)
        if mask.getpixel((x, y)) > 128:
            d.line([(x - r, y), (x + r, y)], fill="#ffffff", width=6); d.line([(x, y - r), (x, y + r)], fill="#ffffff", width=6)
    return img.resize((CELL, CELL), Image.LANCZOS)


def tag(rng, word):
    """Schneller Schriftzug aus einer dünnen Dose, schräg und unterstrichen."""
    big = CELL * 4
    mask = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(mask)
    font = ImageFont.truetype("/usr/share/fonts/truetype/google-fonts/Lora-Italic-Variable.ttf", 460 if len(word) < 5 else 340)
    x = (big - font.getlength(word)) / 2
    for i, c in enumerate(word):
        d.text((x, big * .5 + (-1) ** i * rng.uniform(10, 55)), c, font=font, fill=255, anchor="lm", stroke_width=9)
        x += font.getlength(c) * .97
    y = big * .5 + 250
    d.line([(big * .14, y + rng.randint(-30, 40)), (big * .80, y - rng.randint(10, 70)), (big * .55, y + 70)], fill=255, width=26, joint="curve")
    for _ in range(rng.randint(2, 5)):
        px_ = rng.randint(int(big * .2), int(big * .8)); d.ellipse([px_, y - 560, px_ + 26, y - 534], fill=255)
    lean = rng.uniform(.1, .4)
    mask = mask.transform(mask.size, Image.AFFINE, (1, lean, -lean * big / 2, .08, 1, -.08 * big / 2), Image.BICUBIC).filter(ImageFilter.GaussianBlur(3))
    img = Image.new("RGBA", mask.size, (0, 0, 0, 0))
    img.paste(Image.new("RGBA", mask.size, rng.choice(PAINT + ["#1c1b20"] * 6)), (0, 0), mask)
    return img.resize((CELL, CELL), Image.LANCZOS)


def drawing(kind, rng, nth=0):
    s = 3
    img = Image.new("RGBA", (CELL * s, CELL * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    W = CELL * s
    dark = "#1b1a1f"
    def P(*v): return [tuple(W * k / 100 for k in q) for q in v]
    def E(x, y, rx, ry, **k): d.ellipse([W * (x - rx) / 100, W * (y - ry) / 100, W * (x + rx) / 100, W * (y + ry) / 100], **k)
    if kind == "krone":
        d.line(P((15, 70), (12, 35), (32, 55), (50, 25), (68, 55), (88, 35), (85, 70), (15, 70)), fill=rng.choice(PAINT), width=34, joint="curve")
    elif kind == "herz":
        c = "#e0403a"
        d.polygon(P(*[(50 + 2.4 * 16 * math.sin(t / 30 * math.tau) ** 3, 42 - 2.4 * (13 * math.cos(t / 30 * math.tau) - 5 * math.cos(2 * t / 30 * math.tau) - 2 * math.cos(3 * t / 30 * math.tau) - math.cos(4 * t / 30 * math.tau))) for t in range(30)]), outline=c, width=26)
        d.text((W / 2, W * 0.42), "L + T", font=ImageFont.truetype(FONTS[0], 120), fill=c, anchor="mm")
    elif kind == "oktopus":
        c = "#7a4fc9"
        for i in range(6):
            pts = [(28 + i * 9 + (i - 2.5) * t * 1.3 + 5 * math.sin(t * 0.9 + i), 50 + t * 4.2) for t in range(10)]
            d.line(P(*pts), fill=c, width=40, joint="curve")
        E(50, 36, 25, 23, fill=c); E(41, 38, 6, 7, fill="#fff"); E(59, 38, 6, 7, fill="#fff"); E(42, 40, 2.6, 3.4, fill=dark); E(58, 40, 2.6, 3.4, fill=dark)
    elif kind == "vogel":
        d.polygon(P((20, 55), (45, 35), (70, 32), (88, 40), (72, 46), (66, 66), (40, 72)), fill=dark); E(70, 38, 2, 2, fill="#fff")
        d.line(P((50, 70), (48, 86)), fill=dark, width=12); d.line(P((58, 68), (58, 86)), fill=dark, width=12)
        d.text((W * 0.3, W * 0.2), "?!", font=ImageFont.truetype(FONTS[0], 130), fill="#e8453c", anchor="mm")
    elif kind == "gesicht":
        c = rng.choice(PAINT)
        d.rounded_rectangle([W * .2, W * .15, W * .8, W * .85], 90, outline=c, width=28); E(38, 42, 7, 9, fill=c); E(62, 42, 7, 9, fill=c)
        d.arc([W * .33, W * .45, W * .67, W * .75], 10, 170, fill=c, width=26)
    elif kind == "pfeil":
        c = rng.choice(PAINT); d.line(P((12, 60), (40, 35), (55, 60), (84, 32)), fill=c, width=40, joint="curve"); d.polygon(P((92, 22), (88, 50), (66, 28)), fill=c)
    elif kind == "hase":
        c = "#f3efe2"
        E(40, 25, 7, 21, fill=c); E(60, 25, 7, 21, fill=c); E(50, 60, 24, 24, fill=c); E(42, 56, 4, 6, fill=dark); E(58, 56, 4, 6, fill=dark); d.polygon(P((46, 66), (54, 66), (50, 71)), fill="#ef6fa8")
    elif kind == "plakat":
        base = rng.choice(["#e7dcc0", "#e4b23b", "#cf4a3c", "#3b6fa5", "#7fae6a"])
        d.rectangle([W * .17, W * .05, W * .83, W * .95], fill=base)
        title, sub = [("KATZE\nWEG", "hört auf Horst"), ("KONZERT", "Die Nebelkrähen"), ("ZIMMER\nFREI", "nur Nichtdenker"), ("FLOHMARKT", "Sonntag, Brückenplatz"), ("RINGEN", "Oma gegen Opa"), ("WANTED", "mein Fahrrad"), ("TANZ", "bis der Hahn kräht"), ("SUCHE", "linken Schuh")][nth]
        ink = dark if base != "#3b6fa5" else "#f3efe2"
        size = 150
        while max(ImageFont.truetype(FONTS[3], size).getlength(q) for q in title.split("\n")) > W * .58: size -= 6
        d.multiline_text((W / 2, W * .27), title, font=ImageFont.truetype(FONTS[3], size), fill=ink, anchor="mm", align="center")
        d.rectangle([W * .27, W * .45, W * .73, W * .76], fill=ink)
        E(50, 58, 9, 10, fill=base); d.polygon(P((36, 76), (41, 67), (59, 67), (64, 76)), fill=base)
        d.text((W / 2, W * .85), sub, font=ImageFont.truetype(FONTS[3], 48), fill=ink, anchor="mm")
        for i in range(5): d.line(P((24 + i * 11, 95), (24 + i * 11, 90)), fill=dark, width=5)
    elif kind == "kreide":
        c = rng.choice(["#f3efe2", "#f0b6cf", "#a8d8ea"])
        for i in range(8):
            y = 90 - i * 10.5
            d.rectangle([W * .38, W * (y - 10) / 100, W * .62, W * y / 100], outline=c, width=12)
            d.text((W / 2, W * (y - 5) / 100), str(i + 1), font=ImageFont.truetype(FONTS[0], 60), fill=c, anchor="mm")
    elif kind == "sonne":
        c = "#f2d35a"; E(50, 50, 15, 15, outline=c, width=14)
        for i in range(10):
            t = i / 10 * math.tau; d.line(P((50 + 20 * math.cos(t), 50 + 20 * math.sin(t)), (50 + 32 * math.cos(t), 50 + 32 * math.sin(t))), fill=c, width=13)
    elif kind == "fleck":
        for _ in range(14): E(rng.uniform(30, 70), rng.uniform(35, 65), rng.uniform(6, 22), rng.uniform(5, 15), fill=(28, 27, 25, 120))
    elif kind == "pfuetze":
        for _ in range(12): E(rng.uniform(28, 72), rng.uniform(35, 65), rng.uniform(9, 22), rng.uniform(6, 15), fill=(70, 88, 98, 255))
        for _ in range(3): E(rng.uniform(35, 65), rng.uniform(42, 58), rng.uniform(3, 9), rng.uniform(1, 3), fill=(150, 172, 182, 255))
        a = img.split()[3].point(lambda v: 170 if v else 0); img.putalpha(a)
    return img.resize((CELL, CELL), Image.LANCZOS)


rng = random.Random(4711)
fields = [("wort", w) for w in WORDS] + [("tag", q) for q in ["Rox", "N8", "Moe", "Zino", "Pax", "Juno", "Kilo", "Vee"]] + [("bild", k) for k in ["krone", "herz", "oktopus", "vogel", "gesicht", "pfeil", "hase", "krone"]] \
    + [("plakat", i) for i in range(8)] + [("boden", k) for k in ["kreide", "sonne", "fleck", "pfuetze", "kreide", "fleck", "pfuetze", "pfuetze"]]
assert len(fields) == COLS * ROWS
sheet = Image.new("RGBA", (COLS * CELL, ROWS * CELL), (0, 0, 0, 0))
for i, (kind, what) in enumerate(fields):
    pic = lettering(what, rng) if kind == "wort" else tag(rng, what) if kind == "tag" else drawing("plakat" if kind == "plakat" else what, rng, what if kind == "plakat" else 0)
    sheet.paste(pic, (i % COLS * CELL, i // COLS * CELL))
KURO or RAND or sheet.save(os.path.join(ROOT, "assets", "alley_art.png"))

# --------------------------------------------------------------- Was steht wo?
city = json.load(open(os.path.join(ROOT, "assets", CITY + ".json")))
atlas = Image.open(os.path.join(ROOT, "assets", CITY + ".png")).convert("RGB")
W, H = atlas.size
px = atlas.load()
def solid(x, z):
    a, b = math.floor(x) - OX, math.floor(z) - OZ
    return not (0 <= a < W and 0 <= b < H) or px[a, b][1] > 127
def paved(x, z):
    a, b = math.floor(x) - OX, math.floor(z) - OZ
    return 0 <= a < W and 0 <= b < H and px[a, b][0] > 60

SACK, DUMPSTER, BINS, PALLETS, CRATES, SOFA, MATTRESS, SHELTER, CART, BIKE, POTS, BARREL, LITTER, FRIDGE, BENCH, TIRES, SITE, BOXES, VENDING, LADDER, CAT, POWER, TABLE, PLANKS, STAIRS = range(25)
BIG = {DUMPSTER, PALLETS, SOFA, SHELTER, FRIDGE, VENDING, SITE}
THEMES = {
    "sauber": {POTS: 6, BENCH: 2, BIKE: 2, CAT: 1, BINS: 1}, "muell": {SACK: 6, DUMPSTER: 3, LITTER: 5, FRIDGE: 2, BOXES: 2, MATTRESS: 1},
    "werkstatt": {TIRES: 5, CRATES: 3, PALLETS: 3, BARREL: 1, POWER: 2, PLANKS: 2}, "bunt": {LITTER: 3, SACK: 1, SOFA: 2, BARREL: 2, CRATES: 2},
    "markt": {CRATES: 6, BOXES: 4, PALLETS: 3, CART: 1, TABLE: 2}, "baustelle": {SITE: 5, PLANKS: 4, LADDER: 3, PALLETS: 2, SACK: 1},
    "raeder": {BIKE: 7, POTS: 1, BINS: 2, BENCH: 1}, "garten": {POTS: 8, TABLE: 2, CAT: 2, BENCH: 2}, "verlassen": {MATTRESS: 3, FRIDGE: 3, LITTER: 4, PLANKS: 3, SOFA: 2, CART: 1},
    "obdach": {SHELTER: 5, CART: 3, MATTRESS: 2, BARREL: 2, LITTER: 2, SACK: 1}, "trinker": {CRATES: 4, LITTER: 6, SOFA: 1, BENCH: 2, BARREL: 1},
    "kinder": {CAT: 1, POTS: 2, BENCH: 1, BIKE: 2, BOXES: 1}, "hinterhof": {BINS: 5, LADDER: 1, BIKE: 1, STAIRS: 3, POWER: 2, POTS: 1}, "lager": {PALLETS: 4, BOXES: 4, DUMPSTER: 2, POWER: 1, VENDING: 1},
}
SPRAY = {"bunt": .75, "verlassen": .55, "trinker": .45, "obdach": .40, "muell": .35, "werkstatt": .30, "lager": .30, "hinterhof": .22, "raeder": .2, "baustelle": .15, "markt": .12, "kinder": .25, "garten": .05, "sauber": .03}
GROUND = {"kinder": [40, 41, 44, 40], "muell": [42, 45, 43], "trinker": [42, 43], "werkstatt": [42, 45], "verlassen": [42, 46], "baustelle": [43, 47], "hinterhof": [46, 47], "bunt": [45]}
names = list(THEMES)
if KURO:
    # Mehr Räder, Pflanzen, Automaten und Kisten, weniger Müll und Graffiti
    for name in ("sauber", "garten", "raeder", "markt", "lager", "trinker"): THEMES[name][VENDING] = 4
    for name in SPRAY: SPRAY[name] *= 0.45
    names += ["sauber", "garten", "raeder", "markt", "sauber", "garten"]
corners = {}
def theme(x, z):
    key = (math.floor((x + 9 * math.sin(z / 31)) / 26), math.floor((z + 9 * math.sin(x / 27)) / 26))
    if key not in corners:
        near = {corners.get((key[0] + a, key[1] + b)) for a in (-1, 0, 1) for b in (-1, 0, 1)}
        pool = [n for n in names if n not in near] or names
        corners[key] = random.Random(hash(key) * 31 + 7).choice(pool)
    return corners[key], key

decor, art, spots, used = [], [], [], []
grid = {}
def busy(x, z, r):
    for a in range(math.floor((x - r) / 3), math.floor((x + r) / 3) + 1):
        for b in range(math.floor((z - r) / 3), math.floor((z + r) / 3) + 1):
            for u in grid.get((a, b), []):
                if math.hypot(u[0] - x, u[1] - z) < r + u[2]: return True
    return False
def take(x, z, r): grid.setdefault((math.floor(x / 3), math.floor(z / 3)), []).append((x, z, r))
for lamp in city["lamps"]: pass
for number, house in enumerate(city["houses"]):
    x, z, w, d, yaw = house[:5]
    r = random.Random(house[6] * 13 + 5)
    c, s = math.cos(yaw), math.sin(yaw)
    for side in range(4):
        # Außenrichtung und Wandrichtung in Weltachsen (Drehung um Y wie in Godot)
        nx, nz, half, length = [(0, 1, d / 2, w), (0, -1, d / 2, w), (1, 0, w / 2, d), (-1, 0, w / 2, d)][side]
        out = (nx * c + nz * s, -nx * s + nz * c)
        along = (out[1], -out[0])
        t = -length / 2 + 0.9 + r.uniform(0, 1.2)
        while t < length / 2 - 0.7:
            wx, wz = x + out[0] * half + along[0] * t, z + out[1] * half + along[1] * t
            here = t
            t += r.uniform(1.2, 2.7)
            if side == 0 and abs(here) < 1.7: continue
            room = 0.0
            while room < 9 and not solid(wx + out[0] * (room + 1.0), wz + out[1] * (room + 1.0)): room += 0.5
            if room < 1.5 or not paved(wx + out[0] * 1.2, wz + out[1] * 1.2): continue
            name, key = theme(wx, wz)
            face = math.atan2(out[0], out[1])
            mix = THEMES[name]
            if r.random() < SPRAY[name] * 0.95 and here - 1.0 > -length / 2 and here + 1.0 < length / 2 and not busy(wx, wz, .5):
                field = r.choices([r.randrange(0, 16), r.randrange(16, 24), r.randrange(24, 32), r.randrange(32, 40)], [4, 4, 2, 2] if name in ("bunt", "verlassen") else [2, 4, 1, 3])[0]
                size = r.uniform(1.9, 3.3) if field < 16 else r.uniform(0.7, 1.3) if field < 32 else 0.8
                size = min(size, (length / 2 - abs(here)) * 2 - 0.1)
                if size > 0.55: art.append([field, round(wx + out[0] * .055, 2), round(r.uniform(1.05, 1.55) if field >= 32 else size * .5 + r.uniform(.15, .6), 2), round(wz + out[1] * .055, 2), round(face, 3), round(size, 2), 0])
            if name in GROUND and r.random() < 0.16 and room > 2.4:
                art.append([r.choice(GROUND[name]), round(wx + out[0] * 1.6, 2), 0.03, round(wz + out[1] * 1.6, 2), round(r.uniform(0, 6.28), 2), round(r.uniform(1.4, 2.6), 2), 1])
            if r.random() < 0.68:
                kind = r.choices(list(mix), list(mix.values()))[0]
                if kind in BIG and room < 3.4: kind = r.choice([LITTER, SACK]) if name not in ("sauber", "garten", "kinder") else POTS
                radius = 1.15 if kind in BIG or kind in (BIKE, TABLE, BENCH) else 0.75
                if not busy(wx + out[0] * .5, wz + out[1] * .5, radius):
                    take(wx + out[0] * .5, wz + out[1] * .5, radius)
                    decor.append([kind, round(wx, 2), round(wz, 2), round(face, 3), r.randrange(10000)])
                    continue
            if room >= 2.4 and r.random() < 0.42 and not busy(wx + out[0] * .9, wz + out[1] * .9, 1.0):
                take(wx + out[0] * .9, wz + out[1] * .9, 1.0)
                spots.append([round(wx, 2), round(wz, 2), round(face, 3), round(room, 1), name])
json.dump({"decor": decor, "art": art, "spots": spots}, open(os.path.join(ROOT, "assets", "kurogane_alleys.json" if KURO else "suburbs_alleys.json" if RAND else "alleys.json"), "w"), separators=(",", ":"), ensure_ascii=False)
print("Dinge", len(decor), "Bilder", len(art), "Plätze", len(spots)); print(Counter(q[0] for q in decor)); print(Counter(q[4] for q in spots))
