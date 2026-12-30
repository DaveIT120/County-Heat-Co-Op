#!/usr/bin/env python3
"""Grundriss beider Städte außen: assets/town_plan.json (gelesen von county_roads.gd).

Städte wachsen nicht als Rechteck: Der Kern liegt an der Kreuzung, die Ränder laufen wie Finger an den Landstraßen
hinaus, dazwischen bleiben grüne Buchten (Köln, Kopenhagen, alte japanische Burgstädte). Kurogane ist darum ein
verzogenes Netz mit unregelmäßigem Rand und Ausläufern, County Heat bekommt Vororte an seinen Ausfallstraßen.
Aufruf: plan_towns.py <exp_old.json> [bild.png]   (exp: tests/_exp.gd)
"""
import json, math, os, random, sys
import numpy as np, cv2

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
old = json.load(open(sys.argv[1]))
TRUNKS = [([(-620, -2048), (-380, -1610), (260, -1230), (510, -620), (0, -400), (0, -40), (0, 40), (-260, 440), (-400, 920), (210, 1440), (520, 2048)], 9),
          ([(-400, 920), (-960, 1130), (-1100, 1510), (-1720, 1770)], 5), ([(1400, 540), (1200, 980), (840, 1220), (210, 1440)], 8),
          ([(-2048, 430), (-1630, 310), (-1410, -10), (-1040, -150), (-760, -350), (-440, -170), (-245, -40), (-112, -40)], 11),
          ([(112, -40), (250, -40), (460, 110), (700, 20), (970, 210), (1400, 540), (1710, 380), (2048, 580)], 11),
          ([(-1040, -150), (-860, 190), (-810, 410), (-590, 530), (-260, 440)], 7), ([(510, -411), (536, -503), (510, -620)], 9)]
RAILS = [((100, 575), (230, 2012)), ((-690, 540), (-1950, 1500)), ((-70, -535), (50, -2033)), ((746, -531), (1920, -1520)), ((-915, -303), (-2020, -670)), ((776, 170), (2020, 710))]


def smooth(points, step=4.0):
    """Wie _smooth() in county_roads.gd"""
    P = [np.array(p, float) for p in points]; out = []
    n = len(P)
    T = []
    for i in range(n):
        d = P[min(n - 1, i + 1)] - P[max(0, i - 1)]; T.append(d / max(1e-6, np.linalg.norm(d)))
    for i in range(n - 1):
        L = np.linalg.norm(P[i + 1] - P[i]); a, b, c, d = P[i], P[i] + T[i] * L / 3, P[i + 1] - T[i + 1] * L / 3, P[i + 1]
        k = max(2, int(L / step))
        for j in range(k):
            t = j / k; out.append((1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * b + 3 * (1 - t) * t * t * c + t ** 3 * d)
    out.append(P[-1]); return np.array(out)


SIZE = 4096
def mask(): return np.zeros((SIZE, SIZE), np.uint8)
def line(img, pts, wide, val=255): cv2.polylines(img, [np.round((pts + 2048) * 8).astype(np.int32)], False, val, max(1, int(wide)), shift=3)
trunk = mask()
for pts, r in TRUNKS: line(trunk, smooth(pts), r * 2 + 2)
trunkfat = cv2.dilate(trunk, np.ones((13, 13)))
rail = mask()
for a, b in RAILS: line(rail, np.array([a, b], float), 24)
lots = mask()
for o in old["occupied"]: cv2.rectangle(lots, (int(o[0] + 2042), int(o[1] + 2042)), (int(o[0] + o[2] + 2054), int(o[1] + o[3] + 2054)), 255, -1)
hit = lambda img, pts: int((img[np.clip(pts[:, 1] + 2048, 0, 4095).astype(int), np.clip(pts[:, 0] + 2048, 0, 4095).astype(int)] > 0).sum())

# ---------------------------------------------------------------- Kurogane
COLS, ROWS = 11, 9
WIDE_C, WIDE_R = (4, 8), (3, 6)
MID, REACH = np.array([-505.0, 1160.0]), np.array([588.0, 470.0])


def net(seed):
    r = random.Random(seed)
    lobes = [(r.uniform(0, math.tau), r.uniform(.03, .10), k) for k in (2, 3, 5)]
    def edge(t):
        # Nach Norden und Südosten (Landstraße) weiter hinaus, im Südwesten und Nordosten eingezogen
        v = 1.0 + sum(a * math.cos(k * t + p) for p, a, k in lobes)
        v += .15 * math.exp(-((math.atan2(math.sin(t - .62), math.cos(t - .62))) / .42) ** 2) - .13 * math.exp(-((math.atan2(math.sin(t - 2.45), math.cos(t - 2.45))) / .5) ** 2)
        return v
    us = np.cumsum([0] + [r.uniform(.82, 1.2) for _ in range(COLS - 1)]); us = us / us[-1] * 2 - 1
    vs = np.cumsum([0] + [r.uniform(.82, 1.2) for _ in range(ROWS - 1)]); vs = vs / vs[-1] * 2 - 1
    turn = r.uniform(-.10, .10); P = {}
    for j, v in enumerate(vs):
        for i, u in enumerate(us):
            k = .86
            x = u * math.sqrt(1 - k * v * v / 2); y = v * math.sqrt(1 - k * u * u / 2)
            rho = math.hypot(x, y); t = math.atan2(y, x); grow = 1 + (edge(t) - 1) * rho ** 1.5
            x, y = x * grow, y * grow
            x, y = x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn)
            inner = max(0, 1 - rho)
            q = MID + np.array([x, y]) * REACH + np.array([r.uniform(-9, 9), r.uniform(-8, 8)]) * (.3 + inner)
            P[(i, j)] = q
    # Kerben im Rand: ein paar Ecken fehlen ganz
    for c in [(0, ROWS - 1), (COLS - 1, 0), (0, 0)]: P.pop(c, None)
    if r.random() < .7: P.pop((1, ROWS - 1), None)
    if r.random() < .5: P.pop((COLS - 1, 1), None)
    if r.random() < .5: P.pop((COLS - 1, ROWS - 1), None)
    return P


def runs(P):
    out = []
    for j in range(ROWS):
        run = []
        for i in range(COLS + 1):
            if (i, j) in P: run.append((i, j))
            else:
                if len(run) > 1: out.append((run, 7 if j in WIDE_R else 5))
                run = []
    for i in range(COLS):
        run = []
        for j in range(ROWS + 1):
            if (i, j) in P: run.append((i, j))
            else:
                if len(run) > 1: out.append((run, 7 if i in WIDE_C else 5))
                run = []
    return out


def judge(P):
    bad = 0
    for run, r in runs(P):
        pts = smooth([P[k] for k in run])
        bad += hit(lots, pts) * 22 + hit(trunkfat, pts) + hit(rail, pts) * 9
        if (pts[:, 0] > 40 + (pts[:, 1] - 575) * .09).any(): bad += 25 * int((pts[:, 0] > 40 + (pts[:, 1] - 575) * .09).sum())
        if (pts[:, 1] < 668).any(): bad += 60 * int((pts[:, 1] < 668).sum())
        for a, b in zip(run, run[1:]):
            L = np.linalg.norm(P[a] - P[b])
            if L < 62: bad += (62 - L) * 4
    for k, q in P.items():
        if trunk[int(q[1]) + 2036:int(q[1]) + 2060, int(q[0]) + 2036:int(q[0]) + 2060].any(): bad += 12
    return bad


best = min(((judge(net(s)), s) for s in range(1400)), key=lambda q: q[0])
P = net(best[1])
# Die Hauptstraße macht einen Bogen um die Häuser des alten Dorfs
for (i, j), q in P.items():
    if j == 3: q[1] += max(0.0, 1070 - q[1]) * math.exp(-max(0.0, abs(q[0] + 430) - 75) / 60)
print("Kurogane: Saat", best[1], "Störung", best[0])
kuro = [{"points": [[round(float(v), 1) for v in P[k]] for k in run], "radius": r} for run, r in runs(P)]
# Ausläufer: an der Landstraße nach Südosten über die Bahn, am Westzweig, nach Norden
FINGERS = [[(60, 850), (100, 872), (106, 955), (100, 1035), (50, 1050)],     # am Bahnsteig entlang
           [(-20, 1330), (60, 1420), (175, 1510), (300, 1480), (330, 1385), (250, 1345), (150, 1345), (60, 1310)], [(175, 1510), (255, 1600), (365, 1610), (395, 1540), (300, 1480)]]
for f in FINGERS:
    for e in (0, -1):
        k = min(P, key=lambda k: math.dist(P[k], f[e]))
        if math.dist(P[k], f[e]) < 112: f[e] = tuple(round(float(v), 1) for v in P[k])
junctions = []
for (i, j), q in P.items():
    if all(k in P for k in ((i - 1, j), (i + 1, j), (i, j - 1), (i, j + 1))):
        way = lambda a, b: [round(float(v), 4) for v in (P[b] - P[a]) / np.linalg.norm(P[b] - P[a])]
        junctions.append({"centre": [round(float(v), 1) for v in q], "east": way((i - 1, j), (i + 1, j)), "south": way((i, j - 1), (i, j + 1)), "row": 7 if j in WIDE_R else 5, "col": 7 if i in WIDE_C else 5})
json.dump({"P": {f"{i},{j}": list(map(float, q)) for (i, j), q in P.items()}}, open("/tmp/perf/knet.json", "w"))

# ---------------------------------------------------------------- Vororte von County Heat (hängen an Kreuzungen des Rings)
def J(x, z):
    bend = 36 * math.sin(x / 180 + z / 270)
    return (x + 27 * math.sin(z / 160 + x / 310), z + bend)
county = json.load(open(os.path.join(ROOT, "tools/city/county_suburbs.json"))) if os.path.exists(os.path.join(ROOT, "tools/city/county_suburbs.json")) else []
# Was stehen bleibt: Häuser samt Eingang, Garage und Rampe; Parkplätze. Vom Rasen darf eine Straße etwas abschneiden.
solid = mask()
HAS = []
for name, kind, x, y, ang, w, dd, st, gy, ground, gs, bs, ramp in old["buildings"]:
    f = (math.sin(ang), math.cos(ang)); sd = (f[1], -f[0])
    def box(cx, cy, ww, hh):
        c = [(cx + sd[0] * i * ww / 2 + f[0] * j * hh / 2 + 2048, cy + sd[1] * i * ww / 2 + f[1] * j * hh / 2 + 2048) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        cv2.fillConvexPoly(solid, np.round(np.array(c)).astype(np.int32), 255)
    if kind == "parking": box(x, y, 44, 38); HAS.append((x, y)); continue
    box(x, y, w, dd); box(x + f[0] * 2, y + f[1] * 2, w * .6, dd + 4); HAS.append((x, y))
    if gs: box(x + sd[0] * gs * (w / 2 + 2.6) + f[0] * (dd / 2 - 1), y + sd[1] * gs * (w / 2 + 2.6) + f[1] * (dd / 2 - 1), 5.4, 12)
    if bs: box(x + sd[0] * (ramp[0] + ramp[2] / 2) + f[0] * (ramp[1] + ramp[3] / 2), y + sd[1] * (ramp[0] + ramp[2] / 2) + f[1] * (ramp[1] + ramp[3] / 2), ramp[2], ramp[3])
for o in old["occupied"]:
    if not any(o[0] < x < o[0] + o[2] and o[1] < y < o[1] + o[3] for x, y in HAS): cv2.rectangle(solid, (int(o[0] + 2048), int(o[1] + 2048)), (int(o[0] + o[2] + 2048), int(o[1] + o[3] + 2048)), 255, -1)
cv2.rectangle(solid, (2048 + 538, 2048 - 610), (2048 + 598, 2048 - 540), 255, -1)     # Schießstand
fixed = cv2.dilate(solid, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (15, 15)))     # Straße und schmaler Gehweg
inside = np.array([J(x, -411) for x in range(-610, 613, 20)] + [J(612, z) for z in range(-411, 417, 20)] + [J(x, 416) for x in range(612, -611, -20)] + [J(-610, z) for z in range(416, -412, -20)])
core = mask(); cv2.fillPoly(core, [np.round(inside + 2048).astype(np.int32)], 255); core = cv2.erode(core, np.ones((9, 9)))
fixed |= core
XS, ZS = (-610, -478, -370, -235, -140, -65, 64, 151, 257, 392, 510, 612), (-411, -315, -206, -125, -65, 34, 117, 220, 320, 416)
RIM = [(x, z) for x in XS for z in ZS if x in (-610, 612) or z in (-411, 416)]
grid4 = (cv2.resize(fixed, (1024, 1024), interpolation=cv2.INTER_AREA) > 60)


soft4 = np.where(cv2.resize(cv2.dilate(solid, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (23, 23))), (1024, 1024), interpolation=cv2.INTER_AREA) > 0, 1.5, 0)


def lane(start, goal):
    """Weg von einer Kreuzung am Stadtrand hinaus, zwischen den alten Grundstücken hindurch"""
    import heapq
    s, g = [tuple(int((v + 2048) // 4) for v in p) for p in (start, goal)]
    seen, heap, back = {s: 0}, [(0, s)], {}
    while heap:
        c, q = heapq.heappop(heap)
        if q == g: break
        if c > seen[q]: continue
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                n = (q[0] + dx, q[1] + dy)
                if n == q or not (0 <= n[0] < 1024 and 0 <= n[1] < 1024): continue
                if grid4[n[1], n[0]] and max(abs(n[0] - s[0]), abs(n[1] - s[1])) > 2: continue
                k = c + math.hypot(dx, dy) * (1 + soft4[n[1], n[0]])
                if k < seen.get(n, 1e9): seen[n] = k; back[n] = q; heapq.heappush(heap, (k, n))
    if g not in back: return None, 1e9
    way = [g]
    while way[-1] != s: way.append(back[way[-1]])
    way = np.array(way[::-1], np.float32) * 4 - 2046
    way[0], way[-1] = start, goal
    return cv2.approxPolyDP(way.reshape(-1, 1, 2), 4.0, False).reshape(-1, 2).tolist(), seen[g]


RINGS = np.vstack([smooth([J(x, z) for x in XS], 2.0) for z in (-411, 416)] + [smooth([J(x, z) for z in ZS], 2.0) for x in (-610, 612)])
TAKEN = [RINGS] + [smooth(q, 2.0) for q, _ in TRUNKS]
near_solid = cv2.dilate(solid, np.ones((13, 13)))


def attach(way):
    """way: von innen nach außen. Endet rechtwinklig an der ersten vorhandenen Straße, die in Reichweite kommt."""
    fine = smooth(way, 2.0); net = np.vstack(TAKEN); choice = None
    for i, q in enumerate(fine):
        d = np.linalg.norm(net - q, axis=1); k = d.argmin()
        if d[k] > 28: continue
        seg = q + (net[k] - q) * np.linspace(0, 1, 14)[:, None]
        if choice is None or hit(near_solid, seg[:-3]) < choice[0]: choice = (hit(near_solid, seg[:-3]), i, net[k].tolist())
        if choice[0] == 0 or d[k] < 7: break
    if choice is None: print("kein Anschluss", way[0]); return way
    keep = [q for q in way if np.linalg.norm(fine - np.array(q), axis=1).argmin() < choice[1] - 6]
    return keep + ([fine[choice[1]].tolist()] if choice[1] > 6 else []) + [choice[2]]


used = set(); suburbs = []
def way_out(mark, inner):
    best = None
    for c in sorted(RIM, key=lambda c: math.dist(c, mark))[:6]:
        if c in used or math.dist(c, mark) > 260: continue
        w, cost = lane(J(*c), inner)
        if w and (best is None or cost + math.dist(c, mark) * .8 < best[1]): best = (w, cost + math.dist(c, mark) * .8, c)
    if best is None: print("kein Weg für", mark); return []
    used.add(best[2])
    return attach(best[0][::-1])[1:]
for s in county:
    pts = [p for p in s["points"]]; body = [p[1:] if p[0] == "T" else p for p in pts if p[0] != "J"]
    # Erst der feste Teil, dann die Anschlüsse: So mündet das zweite Ende notfalls in die eigene Straße.
    if pts[0][0] == "J": body = way_out(tuple(pts[0][1:]), body[0])[::-1] + body
    if pts[-1][0] == "J":
        TAKEN.append(smooth(body, 2.0)[:-22])
        body = body + way_out(tuple(pts[-1][1:]), body[-1]); TAKEN.pop()
    suburbs.append({"points": [[round(float(v), 2) for v in p] for p in body], "radius": s.get("radius", 5)})
    TAKEN.append(smooth(body, 2.0))
extra = [{"points": [list(p) for p in f], "radius": 5} for f in FINGERS]


def outline(streets, more, grow):
    m = mask()
    for s in streets: line(m, smooth(s["points"]), grow * 2)
    for q in more: line(m, q, grow * 2)
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (91, 91)))
    c, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE); c = max(c, key=cv2.contourArea)
    return [[int(q[0][0]) - 2048, int(q[0][1]) - 2048] for q in cv2.approxPolyDP(c, 5.0, True)], cv2.contourArea(c)


ring = [smooth([J(x, z) for x in (-610, -478, -370, -235, -140, -65, 64, 151, 257, 392, 510, 612)]) for z in (-411, -315, -206, -125, -65, 34, 117, 220, 320, 416)]
o1, a1 = outline(suburbs, ring, 46); o2, a2 = outline(kuro + extra, [], 44)
print("Flächen: County %.2f km², Kurogane %.2f km² = %.0f %%" % (a1 / 1e6, a2 / 1e6, 100 * a2 / a1))
json.dump({"county": {"outline": o1, "streets": suburbs}, "kurogane": {"outline": o2, "streets": kuro + extra, "junctions": junctions}}, open(os.path.join(ROOT, "assets/town_plan.json"), "w"), separators=(",", ":"))
# Abstand zum Stadtrand, 4 m je Punkt: 128 = Rand, je 2 m ein Schritt, darunter = in der Stadt (county_roads.gd town_gap)
land = mask()
for o in (o1, o2): cv2.fillPoly(land, [np.array(o) + 2048], 255)
gap = cv2.distanceTransform(255 - land, cv2.DIST_L2, 5) - cv2.distanceTransform(land, cv2.DIST_L2, 5)
gap = gap[2::4, 2::4]
cv2.imwrite(os.path.join(ROOT, "assets/town_gap.png"), np.clip(np.round(128 + gap / 2), 0, 255).astype(np.uint8))
for s in suburbs + extra + kuro:
    pts = smooth(s["points"])
    near = hit(cv2.dilate(solid, np.ones((13, 13))), pts)
    if near: print("zu nah am Haus:", near, s["points"][:2])
if len(sys.argv) > 2:
    img = np.full((SIZE, SIZE, 3), (96, 140, 104), np.uint8)
    for o in (o1, o2): cv2.fillPoly(img, [np.array(o) + 2048], (150, 170, 176))
    img[lots > 0] = (120, 150, 200); img[solid > 0] = (60, 90, 170); img[rail > 0] = (90, 90, 160); img[trunk > 0] = (40, 40, 40)
    for q in ring: line(img, q, 12, (70, 70, 70))
    for x in (-610, -478, -370, -235, -140, -65, 64, 151, 257, 392, 510, 612): line(img, smooth([J(x, z) for z in (-411, -315, -206, -125, -65, 34, 117, 220, 320, 416)]), 12, (70, 70, 70))
    for s in suburbs: line(img, smooth(s["points"]), 12, (30, 60, 200))
    for s in kuro: line(img, smooth(s["points"]), s["radius"] * 2, (120, 30, 120))
    for s in extra: line(img, smooth(s["points"]), 12, (200, 60, 30))
    crop = img[1150:3800, 850:3250]
    for v in range(-1100, 1201, 100): cv2.putText(crop, str(v), (v + 2048 - 850, 24), 0, .7, (255, 255, 255), 2); cv2.line(crop, (v + 2048 - 850, 0), (v + 2048 - 850, 2650), (120, 150, 126), 1)
    for v in range(-800, 1701, 100): cv2.putText(crop, str(v), (4, v + 2048 - 1150), 0, .7, (255, 255, 255), 2); cv2.line(crop, (0, v + 2048 - 1150), (2400, v + 2048 - 1150), (120, 150, 126), 1)
    cv2.imwrite(sys.argv[2], cv2.resize(crop, None, fx=.62, fy=.62, interpolation=cv2.INTER_AREA))
