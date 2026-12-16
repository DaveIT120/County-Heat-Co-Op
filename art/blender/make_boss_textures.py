"""Tileable textures for Director Kranich (County Heat Co-Op). Writes PNGs into tex_boss/."""
import numpy as np, os, sys, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "tex_boss")
os.makedirs(OUT, exist_ok=True)
N = 256
rng = np.random.default_rng(30517)
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)


def hexc(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32)


def tile_noise(scale, octaves=3, seed=0):
    r = np.random.default_rng(seed)
    out = np.zeros((N, N), np.float32)
    amp, total = 1.0, 0.0
    for o in range(octaves):
        cells = scale * (2 ** o)
        grid = r.random((cells, cells)).astype(np.float32)
        img = Image.fromarray((grid * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC)
        # wrap: tile the small grid 3x3, resize, crop centre so borders match
        big = np.tile(grid, (3, 3))
        img = Image.fromarray((big * 255).astype(np.uint8)).resize((N * 3, N * 3), Image.BICUBIC)
        out += amp * (np.asarray(img, np.float32)[N:2 * N, N:2 * N] / 255.0)
        total += amp
        amp *= 0.5
    return out / total


def save(name, rgb):
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))


def lerp(a, b, t):
    return a + (b - a) * t[..., None]


# Gehrock: tiefes Pflaumenschwarz, Köper-Diagonale, feine Nadelstreifen.
twill = (np.sin((xx + yy) * (2 * math.pi / 4.0)) * 0.5 + 0.5)
n = tile_noise(8, 3, 1)
coat = lerp(hexc("#22161d"), hexc("#3a2531"), 0.35 * twill + 0.45 * n)
stripe = (np.abs(((xx + 0.5) % 32) - 16) < 0.75).astype(np.float32) * (0.75 + 0.25 * tile_noise(16, 1, 2))
coat = lerp(coat, hexc("#6e5466"), stripe * 0.55)
save("gehrock", coat)

# Weste: karminroter Brokat mit Damastmuster und goldenen Fäden.
u, v = xx / N * 2 * math.pi, yy / N * 2 * math.pi
motif = (np.cos(2 * u) * np.cos(2 * v) + 0.6 * np.cos(4 * u + 2 * v) * np.cos(4 * v - 2 * u))
petal = np.clip(np.sin(4 * u) * np.sin(4 * v) * 1.6, 0, 1)
diamond = (np.abs(np.sin(2 * u + 2 * v)) + np.abs(np.sin(2 * u - 2 * v))) * 0.5
base = lerp(hexc("#5c0f17"), hexc("#962330"), np.clip(motif * 0.5 + 0.5, 0, 1) * 0.8 + 0.2 * tile_noise(16, 2, 3))
base = lerp(base, hexc("#b03a3a"), np.clip(petal - 0.3, 0, 1))
thread = (diamond > 0.97).astype(np.float32)
base = lerp(base, hexc("#c99a45"), thread * 0.85)
weave = (np.sin(xx * math.pi) * np.sin(yy * math.pi)) * 6
save("brokat", base + weave[..., None] * 0.6)

# Hose: Anthrazit mit Nadelstreifen.
n = tile_noise(16, 3, 4)
pants = lerp(hexc("#2e3035"), hexc("#44474d"), n * 0.7 + 0.15 * twill)
pin = (np.abs(((xx + 0.5) % 21.333) - 10.67) < 0.6).astype(np.float32)
save("nadelstreifen", lerp(pants, hexc("#8a8d93"), pin * 0.6))

# Messing mit Gravur: Ranken, Kratzer, Patina in den Vertiefungen.
n = tile_noise(6, 4, 5)
brass = lerp(hexc("#8d6a28"), hexc("#e2bd62"), n * 0.8 + 0.1)
scroll = np.abs(np.sin(u * 2 + np.sin(v * 2) * 1.8) * np.cos(v * 2 + np.sin(u * 4) * 0.7))
groove = (scroll < 0.06).astype(np.float32)
brass = lerp(brass, hexc("#5a3f16"), groove * 0.85)
img = Image.fromarray(np.clip(brass, 0, 255).astype(np.uint8))
d = ImageDraw.Draw(img)
for i in range(70):
    x0, y0 = rng.integers(0, N, 2)
    ang = rng.normal(0.4, 0.5)
    ln = rng.integers(6, 40)
    d.line([(x0, y0), (x0 + math.cos(ang) * ln, y0 + math.sin(ang) * ln)], fill=(242, 214, 140), width=1)
img.save(os.path.join(OUT, "messing.png"))

# Stahl: gebürstet, dunkel.
streak = tile_noise(64, 1, 6)
streak = np.asarray(Image.fromarray((streak * 255).astype(np.uint8)).resize((N, 4)).resize((N, N)), np.float32) / 255
save("stahl", lerp(hexc("#3c4045"), hexc("#7d848c"), streak * 0.6 + tile_noise(12, 2, 7) * 0.4))

# Leder: schwarz glänzend mit Narben.
cells = tile_noise(24, 2, 8)
leather = lerp(hexc("#0f0d10"), hexc("#2f2a31"), np.clip((cells - 0.4) * 2.2, 0, 1))
save("leder", leather)

# Zylinder-Seide: vertikale Glanzbahnen.
sheen = np.asarray(Image.fromarray((tile_noise(32, 2, 9) * 255).astype(np.uint8)).resize((N, 2)).resize((N, N)), np.float32) / 255
save("seide", lerp(hexc("#120e13"), hexc("#3b3240"), sheen ** 2))

# Haar: grau, Strähnen.
strands = np.asarray(Image.fromarray((tile_noise(48, 2, 10) * 255).astype(np.uint8)).resize((N, 6)).resize((N, N)), np.float32) / 255
save("haar", lerp(hexc("#6f6c68"), hexc("#c9c5bd"), strands))

# Hemd/Kragen: Leinen.
save("leinen", lerp(hexc("#d9d3c5"), hexc("#f6f2e8"), tile_noise(32, 2, 11) * 0.7 + 0.15 * twill))

# Zifferblatt (nicht kachelnd, 512): Emaille, römische Ziffern, Minutenring, Zahnrad-Rosette.
Z = 512
dial = Image.new("RGB", (Z, Z), (226, 214, 186))
d = ImageDraw.Draw(dial)
c = Z / 2
for r, col in ((c - 2, (120, 86, 34)), (c - 18, (231, 221, 196)), (c - 112, (214, 198, 160)), (c - 150, (226, 214, 186))):
    d.ellipse([c - r, c - r, c + r, c + r], fill=col)
for i in range(60):
    a = i / 60 * math.tau
    r0 = c - 30 if i % 5 else c - 44
    d.line([(c + math.sin(a) * r0, c - math.cos(a) * r0), (c + math.sin(a) * (c - 22), c - math.cos(a) * (c - 22))],
           fill=(40, 30, 26), width=3 if i % 5 == 0 else 1)
font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", 46)
for i, s in enumerate(["XII", "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI"]):
    a = i / 12 * math.tau
    x, y = c + math.sin(a) * (c - 80), c - math.cos(a) * (c - 80)
    t = Image.new("RGBA", (140, 60), (0, 0, 0, 0))
    ImageDraw.Draw(t).text((70, 30), s, font=font, fill=(36, 26, 24), anchor="mm")
    t = t.rotate(-math.degrees(a), resample=Image.BICUBIC, expand=True)
    dial.paste(t, (int(x - t.width / 2), int(y - t.height / 2)), t)
for k in range(24):
    a = k / 24 * math.tau
    d.line([(c + math.sin(a) * 40, c - math.cos(a) * 40), (c + math.sin(a) * (c - 152), c - math.cos(a) * (c - 152))],
           fill=(176, 140, 70), width=3)
d.ellipse([c - 40, c - 40, c + 40, c + 40], fill=(150, 112, 44))
small = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf", 20)
d.text((c, c + 74), "ZENTRALAMT", font=small, fill=(90, 30, 34), anchor="mm")
dial.save(os.path.join(OUT, "zifferblatt.png"))
print("textures ->", OUT, sorted(os.listdir(OUT)))
