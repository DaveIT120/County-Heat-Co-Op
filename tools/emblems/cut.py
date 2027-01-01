"""Schneidet die Abzeichen aus den Übersichtsbildern und packt sie in facility/emblems.png (10 x 10 Felder zu 128).
Aufruf: python3 cut.py einheiten1.png einheiten2.png gruppen.png rat.png stiftung.svg
Reihenfolge wie in facility/teams.gd: UNITS (64), GROUPS (21), COUNCIL (13), Stiftung (1)."""
import sys, io, os
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
CELL = 128
def pieces(path, want, skip=0):
    im = Image.open(path).convert('RGB'); a = np.asarray(im).astype(int); ink = a.min(2) < 225
    lab, n = ndimage.label(ndimage.binary_fill_holes(ink)); out = []
    for i, box in enumerate(ndimage.find_objects(lab)):
        h, w = box[0].stop-box[0].start, box[1].stop-box[1].start
        if 88 <= h <= 150 and 88 <= w <= 150: out.append((box[0].start, box[1].start, h, w, lab[box] == i+1))
    rows = []
    for p in sorted(out):
        if rows and p[0]-rows[-1][0][0] < 60: rows[-1].append(p)
        else: rows.append([p])
    res = []
    for r in rows:
        for y, x, h, w, m in sorted(r, key=lambda p: p[1]):
            h = min(h, w+4); m = m[:h]; tile = im.crop((x, y, x+w, y+h)); mask = Image.fromarray((ndimage.binary_opening(m, iterations=2)*255).astype('uint8'))
            tile = tile.resize((CELL-4, CELL-4), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.2, 60, 2)); mask = mask.resize((CELL-4, CELL-4), Image.LANCZOS)
            t = Image.new('RGBA', (CELL, CELL), (0, 0, 0, 0)); t.paste(tile, (2, 2), mask); res.append(t)
    assert len(res) == want, (path, len(res), want); return res
tiles = pieces(sys.argv[1], 32)+pieces(sys.argv[2], 32)+pieces(sys.argv[3], 21)+pieces(sys.argv[4], 13)
import cairosvg
logo = Image.open(io.BytesIO(cairosvg.svg2png(url=sys.argv[5], output_width=240, output_height=240))).convert('RGBA')
ring = Image.new('RGBA', (256, 256), (0, 0, 0, 0)); big = Image.new('L', (256, 256), 0)
from PIL import ImageDraw
ImageDraw.Draw(big).ellipse((2, 2, 253, 253), fill=255); ring.paste((236, 238, 238, 255), (0, 0, 256, 256), big); ring.alpha_composite(logo, (8, 8)); tiles.append(ring.resize((CELL, CELL), Image.LANCZOS))
sheet = Image.new('RGBA', (CELL*10, CELL*10), (0, 0, 0, 0))
for i, t in enumerate(tiles): sheet.paste(t, (i%10*CELL, i//10*CELL))
here = os.path.dirname(os.path.abspath(__file__)); sheet.save(os.path.join(here, '..', '..', 'facility', 'emblems.png'), optimize=True)
def main(t):
    a = np.asarray(t).astype(float); p = a[a[:, :, 3] > 200][:, :3]; s = p.max(1)-p.min(1); q = p[(s > 60)]
    if len(q) < 300: q = p[(p.max(1) > 60) & (p.max(1) < 210)]
    if not len(q): return '#606468'
    k = q//24; u, c = np.unique(k, axis=0, return_counts=True); m = q[(k == u[c.argmax()]).all(1)].mean(0); return '#%02x%02x%02x' % tuple(int(v) for v in m)
print(' '.join(main(t) for t in tiles))
