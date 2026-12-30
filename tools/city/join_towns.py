#!/usr/bin/env python3
"""Fügt die Karten der Innenstadt, der Vororte und von Kurogane zu einer zusammen, damit das Spiel beim Laden nicht
Millionen Bildpunkte einzeln anfassen muss: town_ground.png (Pflaster), town_solid.png (hier steht ein Haus),
town_blocks.png (bebaut im Straßenplan). Ein Punkt = 1 m, Ursprung wie ORIGIN in city_infill.gd.

Alte Häuser, durch die jetzt eine Vorortstraße führt, ziehen um: Ihr Platz in der Liste (Spielstände!) bekommt ein
Haus aus den Vororten. Aufruf: join_towns.py <katlas.png aus tools/city/export_towns.gd>
"""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw
A = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "assets")
read = lambda n: json.load(open(os.path.join(A, n)))
def save(n, d): json.dump(d, open(os.path.join(A, n), "w"), separators=(",", ":"), ensure_ascii=False)
stock, sub = read("city_infill.json"), read("suburbs.json")
old = Image.open(os.path.join(A, "city_infill.png")).convert("RGB")
if sub.get("dead"):
    gone = [stock["houses"][i] for i in sub["dead"]]
    def near(x, z, r=1.4):
        for h in gone:
            if abs(h[0] - x) + abs(h[1] - z) > 40: continue
            c, s = math.cos(h[4]), math.sin(h[4]); dx, dz = x - h[0], z - h[1]
            if abs(dx * c - dz * s) < h[2] / 2 + r and abs(dx * s + dz * c) < h[3] / 2 + r: return True
        return False
    g = old.getchannel("G"); d = ImageDraw.Draw(g)
    for h in gone:
        f = (math.sin(h[4]), math.cos(h[4])); s = (f[1], -f[0])
        d.polygon([(h[0] + s[0] * i * (h[2] / 2 + 1) + f[0] * j * (h[3] / 2 + 1) + 850, h[1] + s[1] * i * (h[2] / 2 + 1) + f[1] * j * (h[3] / 2 + 1) + 650) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))], fill=0)
    # Nachbarn, die der etwas größere Pinsel angeschnitten hat
    for i, h in enumerate(stock["houses"]):
        if i in sub["dead"] or not any(abs(h[0] - q[0]) + abs(h[1] - q[1]) < 45 for q in gone): continue
        f = (math.sin(h[4]), math.cos(h[4])); s = (f[1], -f[0])
        d.polygon([(h[0] + s[0] * i2 * h[2] / 2 + f[0] * j * h[3] / 2 + 850, h[1] + s[1] * i2 * h[2] / 2 + f[1] * j * h[3] / 2 + 650) for i2, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))], fill=255)
    old = Image.merge("RGB", (old.getchannel("R"), g, old.getchannel("B"))); old.save(os.path.join(A, "city_infill.png"), optimize=True)
    pool = [h for h in sub["houses"] if h[5] >= 2 and min(h[2], h[3]) > 6]
    for i in sub["dead"]:
        h = pool.pop(len(pool) // 2); sub["houses"].remove(h); stock["houses"][i] = h
    stock["lines"] = [q for q in stock["lines"] if not near(q[0], q[1]) and not near(q[2], q[3])]
    stock["lamps"] = [q for q in stock["lamps"] if not near(q[0], q[1])]
    alleys = read("alleys.json")
    alleys["decor"] = [q for q in alleys["decor"] if not near(q[1], q[2])]
    alleys["art"] = [q for q in alleys["art"] if not near(q[1], q[3], 2.5)]
    # Plätze behalten ihre Nummer: Ein verlorener rückt an die Stelle des nächsten freien.
    kept = [q for q in alleys["spots"] if not near(q[0], q[1])]
    alleys["spots"] = [q if q in kept else kept[(k * 7) % len(kept)] for k, q in enumerate(alleys["spots"])]
    print("umgezogen", len(sub["dead"])); sub["dead"] = []
    save("city_infill.json", stock); save("suburbs.json", sub); save("alleys.json", alleys)
paved = np.array(Image.open(sys.argv[1]).convert("L")) > 100
whole = np.zeros((2450, 2200, 3), np.uint8)
for name, x, y in (("city_infill", 440, 80), ("suburbs", 0, 0), ("kurogane", 0, 1370)):
    part = np.array(old if name == "city_infill" else Image.open(os.path.join(A, name + ".png")).convert("RGB"))
    h, w = part.shape[:2]
    whole[y:y + h, x:x + w] = np.maximum(whole[y:y + h, x:x + w], part)
Image.fromarray(whole[:, :, 0]).save(os.path.join(A, "town_ground.png"), optimize=True)
Image.fromarray(np.where((whole[:, :, 1] > 127) & ~paved, 255, 0).astype(np.uint8)).save(os.path.join(A, "town_solid.png"), optimize=True)
alpha = np.where((whole[:, :, 2] > 127) & ~paved, 255, 0).astype(np.uint8)
Image.fromarray(np.dstack([np.zeros_like(alpha), alpha]), "LA").save(os.path.join(A, "town_blocks.png"), optimize=True)
