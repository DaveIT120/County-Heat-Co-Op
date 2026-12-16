"""Tileable PBR detail textures for the Zentralamt (County Heat Co-Op).

Every layer is a *detail* map: RGB is a colour multiplier around 0.5 (= x1.0 after the
shader doubles it), so the game keeps the palette from the heist guide and only gains
grain, joints and wear. A is a roughness offset around 0.5. A second strip holds the
matching normal maps (OpenGL, +Y up). Both are written as vertical strips that Godot
imports as Texture2DArray.

Run: python3 make_textures.py <out_dir>
"""
import sys, numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(1704)
yy, xx = np.mgrid[0:N, 0:N] / N          # 0..1 across one tile (v, u)


def band(lo, hi, aspect=(1.0, 1.0), seed=None):
    """Tileable band-limited noise (FFT filtered), normalised to 0..1."""
    r = np.random.default_rng(seed) if seed is not None else rng
    white = r.standard_normal((N, N))
    fy = np.fft.fftfreq(N)[:, None] * N * aspect[0]
    fx = np.fft.fftfreq(N)[None, :] * N * aspect[1]
    f = np.sqrt(fx ** 2 + fy ** 2)
    mask = np.exp(-((np.log(f + 1e-6) - np.log((lo + hi) / 2)) ** 2) / (2 * (np.log(hi / lo) / 2 + 0.3) ** 2))
    mask[0, 0] = 0
    out = np.real(np.fft.ifft2(np.fft.fft2(white) * mask))
    out -= out.min()
    return out / (out.max() + 1e-9)


def fbm(base, octaves=4, aspect=(1.0, 1.0), seed=0):
    total, amp, norm = 0, 1.0, 0
    for o in range(octaves):
        f = base * 2 ** o
        total = total + band(f * 0.7, f * 1.4, aspect, seed + o) * amp
        norm += amp
        amp *= 0.5
    return total / norm


def cells_rows(cols, rows, stagger=0.5, jitter=0.0, seed=0):
    """Running-bond layout: returns (cell id, distance-to-joint in tile units) for a brick-like grid."""
    r = np.random.default_rng(seed)
    row = np.floor(yy * rows).astype(int) % rows
    offsets = (row % 2) * stagger + (r.random(rows)[row] * jitter if jitter else 0)
    u = (xx * cols + offsets) % cols
    col = np.floor(u).astype(int) % cols
    fu, fv = u - np.floor(u), yy * rows - np.floor(yy * rows)
    d = np.minimum(np.minimum(fu, 1 - fu) / cols, np.minimum(fv, 1 - fv) / rows)
    return row * 1000 + col, d


def tone(ids, spread, seed):
    r = np.random.default_rng(seed)
    uniq, inv = np.unique(ids, return_inverse=True)
    return (1.0 + (r.random(len(uniq)) - 0.5) * 2 * spread)[inv].reshape(ids.shape)


def pack(rgb_mult, rough_off, height, strength):
    """rgb_mult ~1.0 -> stored 0.5; rough_off -0.5..0.5 -> stored 0.5 +- ; height -> normal map."""
    det = np.clip(np.dstack([rgb_mult * 0.5] * 3) if rgb_mult.ndim == 2 else rgb_mult * 0.5, 0, 1)
    a = np.clip(0.5 + np.broadcast_to(rough_off, height.shape), 0, 1)
    h = height * strength
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * N / 64
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * N / 64
    n = np.dstack([-gx, gy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    nrm = (n * 0.5 + 0.5)
    return np.dstack([det, a]), nrm


def warm(m, r=1.0, g=1.0, b=1.0):
    return np.dstack([m * r, m * g, m * b])


L = {}

# 0 GENERIC: painted/lacquered surfaces, subtle mottling
n = fbm(6, 4, seed=10)
L["generic"] = pack(0.95 + n * 0.1, (n - 0.5) * 0.15, n, 0.6)

# 1 OAK (1.0 m): straight grain along u with rings and pores
g = fbm(3, 3, aspect=(1.0, 0.08), seed=20)
rings = 0.5 + 0.5 * np.sin((yy * 22 + g * 7.0) * np.pi * 2)
pores = band(60, 120, (1.0, 0.03), 21)
oak = 0.84 + rings ** 2 * 0.22 + (pores > 0.8) * -0.08 + fbm(4, 3, seed=22) * 0.06
L["oak"] = pack(warm(oak, 1.0, 0.98, 0.95), (1 - rings) * 0.08, rings * 0.4 + pores * 0.3, 1.0)

# 2 DARK WOOD (1.0 m): tighter, higher contrast grain
g = fbm(4, 3, aspect=(1.0, 0.07), seed=30)
rings = 0.5 + 0.5 * np.sin((yy * 52 + g * 11.0) * np.pi * 2)
dk = 0.80 + rings * 0.24 + fbm(5, 2, seed=31) * 0.06
L["dark_wood"] = pack(dk, (1 - rings) * 0.06, rings * 0.5, 1.0)

# 3 PLANKS (2.4 m): 15 boards of 0.16 m, staggered butt joints, per-board tone, grain
ids, d = cells_rows(cols=1, rows=15, stagger=0.0, seed=40)
r40 = np.random.default_rng(41)
row = np.floor(yy * 15).astype(int)
shift = r40.random(15)[row]
length = (0.45 + r40.random(15) * 0.4)[row]
u = (xx + shift) % 1.0
board = np.floor(u / length * 1.0)
fu = (u / length) % 1.0
dj = np.minimum(fu, 1 - fu) * length * 2.4               # metres to butt joint
dv = np.minimum(yy * 15 % 1, 1 - yy * 15 % 1) * 0.16    # metres to long seam
seam = np.minimum(dj, dv)
joint = 1 - np.clip((seam - 0.002) / 0.006, 0, 1)
bt = tone(row * 100 + board.astype(int), 0.10, 42)
gr = fbm(5, 3, aspect=(1.0, 0.06), seed=43)
grain = 0.5 + 0.5 * np.sin((yy * 15 * 9 + gr * 7) * np.pi * 2)
wear = fbm(1.5, 3, seed=44)
planks = bt * (0.9 + grain * 0.14) * (1 - joint * 0.45) * (0.95 + wear * 0.1)
L["planks"] = pack(warm(planks, 1.0, 0.99, 0.96), (wear - 0.5) * 0.25 + joint * 0.2, (1 - joint) * 0.6 + grain * 0.15, 1.6)

# 4 PLASTER (2.0 m): soft clouding + trowel sweeps + fine speckle
cl = fbm(2, 4, seed=50)
sw = band(6, 14, (1.0, 0.4), 51)
sp = band(120, 220, seed=52)
pl = 0.92 + cl * 0.1 + sw * 0.03 + (sp - 0.5) * 0.06
L["plaster"] = pack(pl, (cl - 0.5) * 0.1, cl * 0.4 + sp * 0.25 + sw * 0.3, 0.9)

# 5 BRICK (2.2 m): 8 x 19 running bond, recessed mortar, per-brick tone, chips
ids, d = cells_rows(8, 19, 0.5, seed=60)
mortar = 1 - np.clip((d * 2.2 - 0.006) / 0.008, 0, 1)
bt = tone(ids, 0.13, 61)
chips = fbm(12, 3, seed=62)
brick_face = bt * (0.88 + chips * 0.2)
mortar_col = 0.62 + fbm(20, 2, seed=63) * 0.1
br = brick_face * (1 - mortar) + mortar_col * mortar
L["brick"] = pack(br, mortar * 0.25 + (chips - 0.5) * 0.15, (1 - mortar) * (0.8 + chips * 0.3), 2.2)

# 6 ASHLAR (2.4 m): 4 x 8 sandstone blocks, chiselled faces, fine joints
ids, d = cells_rows(4, 8, 0.5, seed=70)
joint = 1 - np.clip((d * 2.4 - 0.003) / 0.006, 0, 1)
bt = tone(ids, 0.06, 71)
chisel = band(30, 70, (1.0, 0.6), 72)
pit = band(150, 250, seed=73)
ash = bt * (0.92 + chisel * 0.08 + (pit - 0.5) * 0.08) * (1 - joint * 0.35)
L["ashlar"] = pack(ash, (pit - 0.5) * 0.2 + joint * 0.15, (1 - joint) * 0.7 + chisel * 0.25 + pit * 0.1, 1.6)

# 7 ZINC (2.4 m): standing seams every 0.6 m, streaks and oxidised patches
seam_d = np.minimum(xx * 4 % 1, 1 - xx * 4 % 1) * 0.6
ridge = np.exp(-(seam_d / 0.012) ** 2)
streak = band(3, 8, (0.15, 1.0), 80)
ox = fbm(2, 3, seed=81)
zn = (0.93 + streak * 0.08 + ox * 0.06) * (1 - ridge * 0.08)
L["zinc"] = pack(zn, (ox - 0.5) * 0.25, ridge * 1.0 + streak * 0.2, 1.3)

# 8 COBBLES (1.92 m): rounded setts in rows, dark sand joints
ids, d = cells_rows(12, 16, 0.5, jitter=0.15, seed=90)
dome = np.clip(d * 1.92 / 0.05, 0, 1) ** 0.6
gap = 1 - np.clip((d * 1.92 - 0.006) / 0.01, 0, 1)
bt = tone(ids, 0.14, 91)
grit = fbm(25, 2, seed=92)
cb = bt * (0.85 + grit * 0.2) * (1 - gap * 0.55)
L["cobble"] = pack(cb, gap * 0.25 + (grit - 0.5) * 0.15, dome * 0.9 + grit * 0.1, 2.4)

# 9 BRASS (0.5 m): brushed streaks + tarnish blotches
br_ = band(60, 200, (0.03, 1.0), 100)
tarn = fbm(3, 4, seed=101)
bs = 0.95 + br_ * 0.08 - np.clip(tarn - 0.6, 0, 1) * 0.5
L["brass"] = pack(warm(bs, 1.0, 0.98, 0.93), (tarn - 0.5) * 0.3 + br_ * 0.1, br_ * 0.25, 0.4)

# 10 IRON (1.0 m): cast / painted metal, mottled with fine pits
mo = fbm(5, 4, seed=110)
pit = band(160, 250, seed=111)
ir = 0.9 + mo * 0.16 - (pit > 0.8) * 0.08
L["iron"] = pack(ir, (mo - 0.5) * 0.3, mo * 0.4 + pit * 0.3, 0.7)

# 11 FABRIC / VELVET (0.25 m): twill weave + pile shading
tw = 0.5 + 0.5 * np.sin((xx * 64 + yy * 64) * np.pi * 2)
wf = 0.5 + 0.5 * np.sin(yy * 128 * np.pi * 2)
pile = fbm(3, 3, seed=120)
fb = 0.9 + tw * 0.08 + wf * 0.04 + pile * 0.08
L["fabric"] = pack(fb, (pile - 0.5) * 0.15, tw * 0.5 + wf * 0.3, 0.8)

# 12 LINO (1.76 m): 4 x 4 tiles with subtle marbling and grout
ids, d = cells_rows(4, 4, 0.0, seed=130)
grout = 1 - np.clip((d * 1.76 - 0.002) / 0.004, 0, 1)
marb = fbm(4, 4, seed=131)
li = tone(ids, 0.05, 132) * (0.93 + marb * 0.12) * (1 - grout * 0.35)
L["lino"] = pack(li, -0.1 + grout * 0.25, (1 - grout) * 0.5 + marb * 0.1, 1.0)

# 13 CARPET WEAVE (0.3 m): dense pile, knots
knot = band(90, 180, seed=140)
pile = fbm(6, 3, seed=141)
cw = 0.9 + knot * 0.12 + pile * 0.06
L["carpet"] = pack(cw, 0.1 + (pile - 0.5) * 0.1, knot * 0.7 + pile * 0.3, 1.2)

# 14 LEAVES (1.0 m): hedge clumps, dark gaps
cl = band(10, 24, seed=150)
lf = band(40, 90, seed=151)
lv = 0.75 + cl * 0.35 + lf * 0.15
L["leaves"] = pack(warm(lv, 0.97, 1.02, 0.95), (1 - cl) * 0.2, cl * 0.8 + lf * 0.4, 2.0)

# 15 PAPER (0.3 m): fibres
fi = band(80, 200, (0.2, 1.0), 160)
pp = 0.97 + fi * 0.05
L["paper"] = pack(pp, 0.0, fi * 0.2, 0.3)

ORDER = ["generic", "oak", "dark_wood", "planks", "plaster", "brick", "ashlar", "zinc", "cobble",
         "brass", "iron", "fabric", "lino", "carpet", "leaves", "paper"]

out = sys.argv[1] if len(sys.argv) > 1 else "."
det = np.concatenate([L[k][0] for k in ORDER], axis=0)
nrm = np.concatenate([L[k][1] for k in ORDER], axis=0)
Image.fromarray((det * 255 + 0.5).astype(np.uint8), "RGBA").save(f"{out}/surface_detail.png")
Image.fromarray((nrm * 255 + 0.5).astype(np.uint8), "RGB").save(f"{out}/surface_normal.png")
# preview sheet (detail * mid-grey tint so the pattern is visible)
tiles = [Image.fromarray((np.clip(L[k][0][:, :, :3], 0, 1) * 255).astype(np.uint8)).resize((192, 192)) for k in ORDER]
sheet = Image.new("RGB", (192 * 8, 192 * 2))
for i, t in enumerate(tiles):
    sheet.paste(t, ((i % 8) * 192, (i // 8) * 192))
sheet.save(f"{out}/surface_preview.png")
ntiles = [Image.fromarray((L[k][1] * 255).astype(np.uint8)).resize((192, 192)) for k in ORDER]
nsheet = Image.new("RGB", (192 * 8, 192 * 2))
for i, t in enumerate(ntiles):
    nsheet.paste(t, ((i % 8) * 192, (i // 8) * 192))
nsheet.save(f"{out}/surface_normal_preview.png")
print("layers", len(ORDER), det.shape, nrm.shape)
