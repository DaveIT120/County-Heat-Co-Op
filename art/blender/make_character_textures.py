"""Kachelbare Detail- und Normal-Texturen für Figuren (County Heat Co-Op).

Zehn Ebenen à 256 px, untereinander in einer PNG (Texture2DArray, slices/vertical=10):
 0 neutral  1 Haut  2 Haar  3 Baumwolle  4 Denim  5 Wolle/Anzug  6 Leder  7 Nylon/Ripstop  8 Gummi  9 Strick
RGB ~0,5 grau (wird mit der Grundfarbe ×2 multipliziert), A = Rauheitsversatz (0,5 neutral).
Aufruf: python make_character_textures.py <ausgabeordner>
"""
import numpy as np, os, sys
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
N = 256
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
U, V = xx / N * 2 * np.pi, yy / N * 2 * np.pi


def tnoise(cells, octaves=3, seed=0):
    r = np.random.default_rng(seed)
    out = np.zeros((N, N), np.float32)
    amp = total = 0.0
    amp = 1.0
    for o in range(octaves):
        c = cells * 2 ** o
        g = r.random((c, c)).astype(np.float32)
        big = np.tile(g, (3, 3))
        img = Image.fromarray((big * 255).astype(np.uint8)).resize((N * 3, N * 3), Image.BICUBIC)
        out += amp * np.asarray(img, np.float32)[N:2 * N, N:2 * N] / 255.0
        total += amp
        amp *= 0.5
    return out / total


def norm(h, lo=0.38, hi=0.62):
    h = (h - h.min()) / max(1e-6, h.max() - h.min())
    return lo + (hi - lo) * h


def stretch(cells_x, cells_y, seed):
    r = np.random.default_rng(seed)
    g = r.random((cells_y, cells_x)).astype(np.float32)
    big = np.tile(g, (3, 3))
    img = Image.fromarray((big * 255).astype(np.uint8)).resize((N * 3, N * 3), Image.BICUBIC)
    return np.asarray(img, np.float32)[N:2 * N, N:2 * N] / 255.0


layers = []  # (height, detail_gray, rough_alpha)
# 0 neutral
h = tnoise(8, 3, 1)
layers.append((h * 0.4, norm(h, 0.46, 0.54), np.full((N, N), 0.5, np.float32)))
# 1 Haut: Poren, leichte Fleckung
pores = (tnoise(64, 1, 2) > 0.72).astype(np.float32)
mottle = tnoise(6, 3, 3)
h = mottle * 0.6 - pores * 0.4
layers.append((h * 0.4, norm(mottle, 0.475, 0.525) - pores * 0.012, 0.55 + pores * 0.05))
# 2 Haar: Strähnen entlang V (vertikal)
strands = stretch(96, 4, 4) * 0.7 + stretch(40, 2, 5) * 0.3
layers.append((strands, norm(strands, 0.30, 0.68), norm(strands, 0.35, 0.6)))
# 3 Baumwolle: feines Jersey-Gestrick
jersey = (np.sin(U * 64) * 0.5 + 0.5) * (np.sin(V * 96 + np.sin(U * 64) * 1.2) * 0.5 + 0.5)
h = jersey * 0.6 + tnoise(16, 2, 6) * 0.4
layers.append((h, norm(h, 0.42, 0.58), np.full((N, N), 0.55, np.float32)))
# 4 Denim: Köper diagonal, Abrieb-Streifen, helle Flecken
twill = np.sin((U + V) * 48) * 0.5 + 0.5
fade = stretch(6, 32, 7)
flecks = (tnoise(80, 1, 8) > 0.8).astype(np.float32)
h = twill * 0.55 + fade * 0.35 + flecks * 0.2
layers.append((twill, norm(h, 0.36, 0.66), np.full((N, N), 0.58, np.float32)))
# 5 Wolle/Anzug: weicher Köper, Fischgrat
band = (np.floor(U / (2 * np.pi) * 16) % 2) * 2 - 1
herring = np.sin((V + U * band) * 40) * 0.5 + 0.5
h = herring * 0.5 + tnoise(24, 2, 9) * 0.5
layers.append((h, norm(h, 0.43, 0.57), np.full((N, N), 0.6, np.float32)))
# 6 Leder: Narben, Knitter, glänzend
cells = tnoise(28, 2, 10)
crease = np.abs(np.sin(V * 6 + tnoise(4, 2, 11) * 9)) < 0.05
h = cells * 0.7 - crease * 0.4
layers.append((h, norm(h, 0.42, 0.58), norm(cells, 0.25, 0.45)))
# 7 Nylon/Ripstop: Gitter
grid = ((np.mod(xx, 16) < 1.5) | (np.mod(yy, 16) < 1.5)).astype(np.float32)
h = grid * 0.6 + tnoise(32, 2, 12) * 0.4
layers.append((h, norm(h, 0.42, 0.6), np.full((N, N), 0.52, np.float32)))
# 8 Gummi/Kunststoff: Feinkorn
h = tnoise(64, 2, 13)
layers.append((h, norm(h, 0.47, 0.53), np.full((N, N), 0.48, np.float32)))
# 9 Strick: Rippen
rib = np.abs(np.sin(U * 24)) ** 0.6
loops = np.sin(V * 64 + np.sign(np.sin(U * 24)) * 1.5) * 0.5 + 0.5
h = rib * 0.6 + loops * 0.4
layers.append((h, norm(h, 0.38, 0.62), np.full((N, N), 0.62, np.float32)))

detail = np.zeros((N * len(layers), N, 4), np.uint8)
normal = np.zeros((N * len(layers), N, 4), np.uint8)
for i, (height, gray, rough) in enumerate(layers):
    g = np.clip(gray, 0, 1)
    detail[i * N:(i + 1) * N, :, 0] = detail[i * N:(i + 1) * N, :, 1] = detail[i * N:(i + 1) * N, :, 2] = (g * 255).astype(np.uint8)
    detail[i * N:(i + 1) * N, :, 3] = (np.clip(rough, 0, 1) * 255).astype(np.uint8)
    hh = (height - height.min()) / max(1e-6, height.max() - height.min())
    dx = (np.roll(hh, -1, 1) - np.roll(hh, 1, 1)) * 2.0
    dy = (np.roll(hh, -1, 0) - np.roll(hh, 1, 0)) * 2.0
    n = np.stack([-dx, dy, np.ones_like(dx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    normal[i * N:(i + 1) * N, :, :3] = ((n * 0.5 + 0.5) * 255).astype(np.uint8)
    normal[i * N:(i + 1) * N, :, 3] = 255
os.makedirs(OUT, exist_ok=True)
Image.fromarray(detail, "RGBA").save(os.path.join(OUT, "character_detail.png"))
Image.fromarray(normal, "RGBA").save(os.path.join(OUT, "character_normal.png"))
print("layers", len(layers), "->", OUT)
