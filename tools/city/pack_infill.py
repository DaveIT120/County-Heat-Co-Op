#!/usr/bin/env python3
"""Füllt die Häuserblocks der Stadt mit dicht stehenden Häusern und Gassen (Straßen bleiben, wie sie sind).

Eingabe: Freiflächen aus dem Spiel (tests/_exp.gd: city.json + atlas.png). Ausgabe: assets/city_infill.json, gelesen von
city_infill.gd: {"homes": begehbare Häuser [x,z,Winkel,Seed], "houses": Reihenhäuser [x,z,Breite,Tiefe,Winkel,Etagen,Seed]}.
Aufruf: pack_infill.py <city.json> <atlas.png> <ausgabe.json> [bild.png] [--kurogane | --vororte]
"""
import json, os, sys, math, random
import numpy as np, cv2

S = 2            # Pixel je Meter
KURO = "--kurogane" in sys.argv   # zweite Stadt: anderer Ausschnitt, keine großen Wohnhäuser, flachere Häuser
RAND = "--vororte" in sys.argv    # Vororte von County Heat; die alte Innenstadt (city_infill.json) bleibt stehen
NEW = KURO or RAND
sys.argv = [a for a in sys.argv if not a.startswith("--")]
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OX, OY = (1290, -640) if KURO else (1290, 730) if RAND else (850, 650)
LIMIT = [-690, -490, 1380, 980]
CORE = (-330, 1190) if KURO else (0, 0)
random.seed(4711)
d = json.load(open(sys.argv[1]))
atlas = cv2.imread(sys.argv[2], 0)
if NEW:
    # Ausschnitt aus der gemeinsamen Karte beider Städte (tools/city/export_towns.gd)
    atlas = atlas[1370:] if KURO else atlas[:1370]
    here = lambda y: (y > 640) == KURO
    for key in ("front", "bodies", "rail"): d[key] = [q for q in d[key] if here(q[1])]
    d["buildings"] = [b for b in d["buildings"] if here(b[3])]
H, W = atlas.shape
big = cv2.resize(atlas, (W * S, H * S), interpolation=cv2.INTER_NEAREST)
px = lambda x, y: ((x + OX) * S, (y + OY) * S)


def rect(img, r, grow=0.0, val=255):
    a, b = px(r[0] - grow, r[1] - grow), px(r[0] + r[2] + grow, r[1] + r[3] + grow)
    cv2.rectangle(img, (round(a[0]), round(a[1])), (round(b[0]) - 1, round(b[1]) - 1), val, -1)


def corners(x, y, w, dd, a, grow=0.0):
    # a: Drehung wie rotation.y, vorn = (sin a, cos a)
    f = (math.sin(a), math.cos(a)); s = (f[1], -f[0]); hw, hd = w / 2 + grow, dd / 2 + grow
    return np.array([px(x + s[0] * i * hw + f[0] * j * hd, y + s[1] * i * hw + f[1] * j * hd) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))], np.float32)


def smooth(points, step=3.0):
    P = [np.array(p, float) for p in points]; out = []; n = len(P)
    T = [(P[min(n - 1, i + 1)] - P[max(0, i - 1)]) / max(1e-6, np.linalg.norm(P[min(n - 1, i + 1)] - P[max(0, i - 1)])) for i in range(n)]
    for i in range(n - 1):
        L = np.linalg.norm(P[i + 1] - P[i]); a, b, c, e = P[i], P[i] + T[i] * L / 3, P[i + 1] - T[i + 1] * L / 3, P[i + 1]
        for t in np.linspace(0, 1, max(3, int(L / step))): out.append((1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * b + 3 * (1 - t) * t * t * c + t ** 3 * e)
    return out


def poly(img, pts, val=255):
    cv2.fillConvexPoly(img, np.round(pts * 16).astype(np.int32), val, shift=4)


paved = (big > 100).astype(np.uint8) * 255
road = (big > 200).astype(np.uint8) * 255
# Stadt: innerhalb des Rings und ein Streifen dahinter
near = np.zeros_like(paved)
for f in d["front"]:
    if RAND and f[5] != 2: continue
    p = px(f[0], f[1]); cv2.circle(near, (round(p[0]), round(p[1])), 47 * S, 255, -1)
cnts, _ = cv2.findContours(near, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
city = np.zeros_like(paved); cv2.drawContours(city, [max(cnts, key=cv2.contourArea)], -1, 255, -1)
lim = np.zeros_like(paved)
if NEW:
    if RAND: city = near
    shape = json.load(open(os.path.join(ROOT, "assets/town_plan.json")))["kurogane" if KURO else "county"]["outline"]
    cv2.fillPoly(lim, [np.array([px(*q) for q in shape], np.int32)], 255)
else: rect(lim, LIMIT, 42)
city &= lim
OLD, DEAD = [], []
if RAND:
    stock = json.load(open(os.path.join(ROOT, "assets/city_infill.json")))
    lanes = np.zeros_like(paved)
    for q in json.load(open(os.path.join(ROOT, "assets/town_plan.json")))["county"]["streets"]: cv2.polylines(lanes, [np.array([px(*v) for v in smooth(q["points"])], np.int32)], False, 255, 20 * S)
    for b in d["buildings"]:
        if b[1] != "parking": poly(lanes, corners(b[2], b[3], b[5], b[6], b[4], 1.2))
    for i, h in enumerate(stock["houses"]):
        m = np.zeros((60 * S, 60 * S), np.uint8); c = corners(*h[:5]); o = np.floor(c.min(0)).astype(int); poly(m, c - o, 1)
        part = lanes[max(0, o[1]):o[1] + 60 * S, max(0, o[0]):o[0] + 60 * S]
        (DEAD if (part[:, :] * m[:part.shape[0], :part.shape[1]]).any() else OLD).append(i)
    print("alte Häuser im Weg:", len(DEAD))

block = np.zeros_like(paved)
block |= cv2.dilate(paved, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * S // 2 + 1,) * 2))
soft = np.zeros_like(paved)
HAS = [(b[2], b[3]) for b in d["buildings"] if b[1] != "parking"]
for r in d["occupied"]:
    # Grundstücke mit Haus: Es zählt das Haus selbst (unten), nicht der Rasen darum.
    if not any(r[0] < x < r[0] + r[2] and r[1] < y < r[1] + r[3] for x, y in HAS): rect(soft, r, 1.9)
for i in OLD: poly(soft, corners(*stock["houses"][i][:5], 2.7))
for r in d["public"]: rect(soft, r, 1.0)
for r in d["keep"]: rect(soft, r, 0.5)
for r in d["spans"]: rect(soft, r, 6)
for r in d["sites"] if NEW else d["sites"][:4] + d["sites"][6:11] + d["sites"][12:]: rect(soft, r, 3)
for x, z in d["rail"]: rect(soft, [x, z, 4, 4], 2)
for x, z, tag in d["bodies"]:
    if tag.startswith(("Landscape/Ground/", "Landscape/RoadGeometry", "Landscape/City/", "Landscape/CitySidewalk")) or "Street" in tag or "Lamp" in tag:
        continue
    rect(soft, [x, z, 4, 4], 1.5)
GAP = 2.7
for name, kind, x, y, a, w, dd, st, gs, bs, ramp in d["buildings"]:
    f = (math.sin(a), math.cos(a)); s = (f[1], -f[0])
    if kind == "parking": continue
    poly(soft, corners(x, y, w, dd, a, GAP))
    poly(soft, corners(x + f[0] * 1.5, y + f[1] * 1.5, w + 0.8, dd + 3, a, 0.3))
    if gs: poly(soft, corners(x + s[0] * gs * (w / 2 + 2.6) + f[0] * (dd / 2 - 3.3), y + s[1] * gs * (w / 2 + 2.6) + f[1] * (dd / 2 - 3.3), 5.3, 6.8, a, 2.2))
    if bs:
        mx, mz = ramp[0] + ramp[2] / 2, ramp[1] + ramp[3] / 2
        poly(soft, corners(x + s[0] * mx + f[0] * mz, y + s[1] * mx + f[1] * mz, ramp[2], ramp[3], a, 1.2))
    if kind in ("house", "villa", "terrace"):
        poly(soft, corners(x - f[0] * (dd / 2 + 3.1), y - f[1] * (dd / 2 + 3.1), w, 6.4, a, 1.4))
block |= soft
# Freie Bahn von jeder Haustür, Einfahrt und Rampe bis zur Straße
FULL = {"fuel", "garage", "dealer", "parking", "police", "casino", "hotel", "bank", "guns", "clothing", "stash"}
for name, kind, x, y, a, w, dd, st, gs, bs, ramp in d["buildings"]:
    f = (math.sin(a), math.cos(a)); s = (f[1], -f[0])
    strips = [(0, w + 3)] if kind in FULL else [(0, 4.4)]
    if gs: strips.append((gs * (w / 2 + 2.55), 6.2))
    if bs: strips.append((ramp[0] + ramp[2] / 2, ramp[2] + 1.5))
    for off, wide in strips:
        cx, cy = x + s[0] * off, y + s[1] * off
        length = dd / 2
        while length < dd / 2 + 48:
            q = px(cx + f[0] * length, cy + f[1] * length)
            if not (0 <= q[0] < W * S and 0 <= q[1] < H * S) or road[int(q[1]), int(q[0])]:
                break
            length += 0.5
        else:
            length = dd / 2 + 6
        mid = (dd / 2 + length) / 2
        poly(block, corners(cx + f[0] * mid, cy + f[1] * mid, wide, length - dd / 2 + 1, a))
if NEW:
    # Durchfahrten: Alle rund 110 m bleibt zwischen Randstraße und Wiese ein Weg für Autos frei.
    doors = []
    outside = (lim == 0)
    for f in d["front"]:
        if f[5] == 0: continue
        for side in (-1, 1):
            n = (f[2] * side, f[3] * side); length = f[4] + 6.0; good = False
            while length < 95:
                q = px(f[0] + n[0] * length, f[1] + n[1] * length); u, v = int(q[0]), int(q[1])
                if not (0 <= u < W * S and 0 <= v < H * S) or outside[v, u]: good = True; break
                if road[v, u]: break
                length += 1.0
            mid = (f[4] + length) / 2 + 2; a = math.atan2(n[0], n[1]); c = corners(f[0] + n[0] * mid, f[1] + n[1] * mid, 9.4, length - f[4] + 4, a)
            if not good or any(math.hypot(f[0] - t[0], f[1] - t[1]) < 110 for t in doors): continue
            test = np.zeros_like(paved); poly(test, corners(f[0] + n[0] * mid, f[1] + n[1] * mid, 7.6, length - f[4] - 8, a))
            if (test & soft).any(): continue
            doors.append((f[0], f[1])); poly(block, c)
    print("Durchfahrten", len(doors))
free = (city > 0) & (block == 0)
free = free.astype(np.uint8)
start_free = int(free.sum()) / S / S

fronts = np.array([[f[0], f[1], f[2], f[3]] for f in d["front"]])


def facing(x, y):
    """Winkel, mit dem ein Haus hier zur nächsten Straße schaut."""
    k = np.argmin((fronts[:, 0] - x) ** 2 + (fronts[:, 1] - y) ** 2)
    n = fronts[k, 2:4]
    to = fronts[k, :2] - (x, y)
    if n @ to < 0: n = -n
    # Liegt der Punkt fast in Straßenrichtung daneben (Ecke), passt die Querstraße auch
    return math.atan2(n[0], n[1])


def fits(x, y, w, dd, a):
    c = corners(x, y, w, dd, a)
    lo = np.floor(c.min(0)).astype(int); hi = np.ceil(c.max(0)).astype(int) + 1
    if lo.min() < 0 or hi[0] >= W * S or hi[1] >= H * S: return False
    m = np.zeros((hi[1] - lo[1], hi[0] - lo[0]), np.uint8)
    poly(m, c - lo, 1)
    return not (m.astype(bool) & (free[lo[1]:hi[1], lo[0]:hi[0]] == 0)).any()


def take(x, y, w, dd, a, grow):
    poly(free, corners(x, y, w, dd, a, grow), 0)


houses, homes = [], []
dist = cv2.distanceTransform((paved == 0).astype(np.uint8), cv2.DIST_L2, 5) / S


def levels(x, y):
    core = max(0.0, 1.0 - math.hypot((x - CORE[0]) / 330, (y - CORE[1]) / 270))
    return max(1, min(6, round(random.gauss((2.1 + 2.6 * core) if KURO else 1.9 if RAND else 2.9 + 2.1 * core, 0.9))))


# Begehbare zuerst: echte Wohnhäuser an der Straße
HOME, LOT = (18.0, 16.0), (19.6, 20.0)
order = [f for f in d["front"]]; random.shuffle(order)
for x0, y0, nx, ny, rad in ([] if NEW else order):
    if len(homes) >= 64 or NEW: break
    for side in random.sample((-1, 1), 2):
        f = (nx * side, ny * side); a = math.atan2(f[0], f[1])
        done = False
        for back in (rad + 4.7 + LOT[1] / 2, rad + 6.5 + LOT[1] / 2):
            cx, cy = x0 - f[0] * back, y0 - f[1] * back
            if fits(cx, cy, *LOT, a) and all(math.hypot(cx - h[0], cy - h[1]) > 48 for h in homes):
                hx, hy = cx - f[0] * 1.5, cy - f[1] * 1.5
                homes.append([round(hx, 2), round(hy, 2), round(a, 4), random.randrange(1000)])
                take(cx, cy, *LOT, a, 1.9); done = True; break
        if done: break


def side_of(house, i):
    """0..3: eine Seite einen halben Meter hinausschieben"""
    x, y, w, dd, a = house; f = (math.sin(a), math.cos(a)); s = (f[1], -f[0]); e = 0.25
    if i == 0: return (x + s[0] * e, y + s[1] * e, w + 0.5, dd, a)
    if i == 1: return (x - s[0] * e, y - s[1] * e, w + 0.5, dd, a)
    if i == 2: return (x - f[0] * e, y - f[1] * e, w, dd + 0.5, a)
    return (x + f[0] * e, y + f[1] * e, w, dd + 0.5, a)


def swell(house, most_w, most_d):
    """Wächst, bis nur noch Gassen übrig sind."""
    open_sides = [0, 1, 2, 3]
    while open_sides:
        for i in list(open_sides):
            new = side_of(house, i)
            if new[2] > most_w or new[3] > most_d or not fits(*new): open_sides.remove(i)
            else: house = new
    return house


def fill(small, most, step, row_max):
    ys, xs = np.nonzero(free[::step * S, ::step * S])
    pts = [(dist[y * step * S, x * step * S] + random.random() * 1.5, x * step - OX, y * step - OY) for y, x in zip(ys, xs)]
    pts.sort()
    for _, x, y in pts:
        if not free[int((y + OY) * S), int((x + OX) * S)]: continue
        a0 = facing(x, y); house = None
        for a in (a0, a0 + math.pi / 2, a0 - math.pi / 2):
            f = (math.sin(a), math.cos(a))
            one = (x - f[0] * small / 2, y - f[1] * small / 2, small, small, a)
            if fits(*one): house = one; break
        if not house: continue
        house = swell(house, random.uniform(*most), random.uniform(*most))
        row = [house]; a = house[4]; f = (math.sin(a), math.cos(a)); s = (f[1], -f[0])
        for way in (1, -1):
            last = house
            for i in range(random.randint(0, row_max)):
                # Wand an Wand; vorn leicht versetzt
                stag = random.uniform(0.0, 0.7)
                off = way * (last[2] / 2 + small / 2 + 0.01); back = last[3] / 2 - small / 2 - stag
                nxt = (last[0] + s[0] * off + f[0] * back, last[1] + s[1] * off + f[1] * back, small, small, a)
                if not fits(*nxt): break
                # nur nach außen und hinten wachsen
                want_w, want_d = random.uniform(*most), random.uniform(*most); grow = [0 if way > 0 else 1, 2]
                while grow:
                    for k in list(grow):
                        new = side_of(nxt, k)
                        if new[2] > want_w or new[3] > want_d or not fits(*new): grow.remove(k)
                        else: nxt = new
                row.append(nxt); last = nxt
        for h in row:
            houses.append([round(h[0], 2), round(h[1], 2), round(h[2], 2), round(h[3], 2), round(h[4], 4), levels(h[0], h[1]), random.randrange(100000)])
        for h in row: take(*h, random.choice((2.7, 2.8, 2.9, 3.2)))


fill(7.5, (9, 14), 1, 2)
fill(6.0, (7, 12), 1, 2)
fill(4.2, (5, 10), 1, 1)
fill(3.2, (3.5, 7), 1, 0)
area = sum(h[2] * h[3] for h in houses)
print("frei %.0f m2, Haeuser %d (%.0f m2), begehbar %d, Rest %.0f m2" % (start_free, len(houses), area, len(homes), free.sum() / S / S))
# Gehbar? Türen vorn und hinten müssen vom Gehweg erreichbar sein
wall = np.zeros_like(paved)
for h in houses: poly(wall, corners(h[0], h[1], h[2], h[3], h[4], 0.4))
for i in OLD: poly(wall, corners(*stock["houses"][i][:5], 0.4))
for h in homes: poly(wall, corners(h[0], h[1], *HOME, h[2], 0.4))
for b in d["buildings"]:
    if b[1] != "parking": poly(wall, corners(b[2], b[3], b[5], b[6], b[4], 0.4))
walk = ((wall == 0) & ((city > 0) | (paved > 0))).astype(np.uint8)
n, lab = cv2.connectedComponents(walk, connectivity=4)
main = np.bincount(lab[(paved > 0) & (walk > 0)]).argmax()
bad = 0
for b in d["buildings"] + [["neu", "apartment", h[0], h[1], h[2], *HOME] for h in homes]:
    f = (math.sin(b[4]), math.cos(b[4]))
    for way in (1, -1):
        q = px(b[2] + f[0] * way * (b[6] / 2 + 1.7), b[3] + f[1] * way * (b[6] / 2 + 1.7))
        if 0 <= q[0] < W * S and 0 <= q[1] < H * S and city[int(q[1]), int(q[0])] and lab[int(q[1]), int(q[0])] != main:
            bad += 1; print("zugebaut:", b[0], way, lab[int(q[1]), int(q[0])], wall[int(q[1]), int(q[0])])
print("unerreichbare Tueren", bad)
# Wäscheleinen quer über Gassen und Laternen an Hauswänden
solid = np.zeros_like(paved)
index = np.full((H, W), -1, np.int32)
for i, h in enumerate(houses):
    c = np.round(corners(*h[:5]) / S).astype(np.int32); cv2.fillConvexPoly(index, c, i)
lines, lamps = [], []
for i, h in enumerate(houses):
    x, y, w, dd, a = h[:5]
    for turn in range(4):
        b = a + turn * math.pi / 2; n = (math.sin(b), math.cos(b)); half = (dd if turn % 2 == 0 else w) / 2
        gap = 0.0; other = -1
        while gap < 5.5:
            gap += 0.25; q = (x + n[0] * (half + gap), y + n[1] * (half + gap)); u, v = int(q[0] + OX), int(q[1] + OY)
            if not (0 <= u < W and 0 <= v < H) or paved[v * S, u * S]: gap = 9; break
            if index[v, u] >= 0 and index[v, u] != i and gap <= 1.2: gap = 9; break
            if index[v, u] >= 0 and index[v, u] != i: other = index[v, u]; break
        if other > i and h[5] > 1 and houses[other][5] > 1 and random.random() < 0.30:
            lines.append([round(x + n[0] * half, 2), round(y + n[1] * half, 2), round(x + n[0] * (half + gap), 2), round(y + n[1] * (half + gap), 2), round(random.uniform(3.6, 3.1 * min(h[5], houses[other][5]) - 0.3), 1), random.randrange(1000)])
        elif gap < 9 and random.random() < 0.16 and all(math.hypot(x - l[0], y - l[1]) > 17 for l in lamps[-160:]):
            lamps.append([round(x + n[0] * half, 2), round(y + n[1] * half, 2), round(b, 3)])
cnt, _ = cv2.findContours(city, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
out = {"homes": homes, "houses": houses, "lines": lines, "lamps": lamps}
if RAND: out["dead"] = DEAD
json.dump(out, open(sys.argv[3], "w"), separators=(",", ":"))
print("Leinen", len(lines), "Laternen", len(lamps))
# Karte je Meter: R Pflaster statt Gras, G hier steht ein Haus (Fußwege), B im Straßenplan als bebaut eintragen
green = np.zeros_like(paved)
for r in d["public"]:
    if abs(r[2] - 36) < 0.6 and abs(r[3] - 26) < 0.6 or abs(r[2] - 38) < 0.1 and abs(r[3] - 31) < 0.1: rect(green, r)
wall = np.zeros_like(paved)
for h in houses: poly(wall, corners(h[0], h[1], h[2], h[3], h[4], 0.30))
for i in OLD: poly(wall, corners(*stock["houses"][i][:5], 0.30))
for h in homes: poly(wall, corners(h[0], h[1], *HOME, h[2], 0.30))
for b in d["buildings"]:
    if b[1] == "parking": continue
    poly(wall, corners(b[2], b[3], b[5], b[6], b[4], 0.30))
    if b[8]:
        f = (math.sin(b[4]), math.cos(b[4])); s = (f[1], -f[0])
        poly(wall, corners(b[2] + s[0] * b[8] * (b[5] / 2 + 2.6) + f[0] * (b[6] / 2 - 3.3), b[3] + s[1] * b[8] * (b[5] / 2 + 2.6) + f[1] * (b[6] / 2 - 3.3), 5.2, 6.6, b[4], 0.3))
small = lambda m: cv2.resize(m, (W, H), interpolation=cv2.INTER_AREA)
R = small(((city > 0) & (green == 0)).astype(np.uint8) * 255)
G = (small(wall) > 127).astype(np.uint8) * 255
B = (small(((city > 0) & (green == 0)).astype(np.uint8) * 255) > 250).astype(np.uint8) * 255
B[cv2.dilate((atlas > 10).astype(np.uint8), np.ones((3, 3), np.uint8)) > 0] = 0
cv2.imwrite(sys.argv[3].replace(".json", ".png"), cv2.merge([B, G, R]), [cv2.IMWRITE_PNG_COMPRESSION, 9])
if len(sys.argv) > 4:
    img = np.full((H * S, W * S, 3), (60, 110, 70), np.uint8); img[city > 0] = (140, 150, 150)
    img[paved > 0] = (175, 175, 175); img[road > 0] = (50, 50, 50)
    for r in d["public"]: rect(img, r, 0, (90, 160, 90))
    for b in d["buildings"]: poly(img, corners(b[2], b[3], b[5], b[6], b[4]), (50, 60, 200))
    for h in homes: poly(img, corners(h[0], h[1], *HOME, h[2]), (200, 60, 200))
    for h in houses: poly(img, corners(h[0], h[1], h[2], h[3], h[4]), (60, 60 + h[5] * 30, 230)); cv2.polylines(img, [np.round(corners(h[0], h[1], h[2], h[3], h[4])).astype(int)], True, (30, 60, 110), 1)
    cv2.imwrite(sys.argv[4], img if NEW else img[300:2300, 200:3200])
