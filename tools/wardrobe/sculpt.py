"""Werkstatt für die Uniformen der Anlage: Körper und Platten aus Abstandsfeldern.
Raum wie Godot: +y oben, -z vorne, +x rechts; jedes Teil liegt im Raum seines Gelenks (crew_model.gd)."""
import json, struct
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from skimage.measure import marching_cubes
import fast_simplification
V = lambda *a: np.array(a, float); TAU = 2*np.pi
SLOTS = ['stoff','tasche','panzer','kante','metall','licht','glas','haut','haar','gummi','farbe','messing','weiss','leder','fleisch','knochen']
_r = np.random.default_rng(7); _n = gaussian_filter(_r.normal(size=(48,)*3), 1.0, mode='wrap'); _n /= _n.std()
def noise(p, f): return map_coordinates(_n, (p*f).T % 48, order=1, mode='grid-wrap')
def turn(rx=0, ry=0, rz=0):
    x, y, z = np.radians([rx, ry, rz]); c, s = np.cos, np.sin
    return np.array([[c(y),0,s(y)],[0,1,0],[-s(y),0,c(y)]])@np.array([[1,0,0],[0,c(x),-s(x)],[0,s(x),c(x)]])@np.array([[c(z),-s(z),0],[s(z),c(z),0],[0,0,1]])
L = lambda w: np.sqrt((w*w).sum(-1))
# ---- Formen: alles kantig wie die Figuren im Spiel. Aus Kugeln und Röhren werden Quader und Achtkant-Stäbe.
# Eine Form mit .prims ist eine reine Ansammlung solcher Körper und wird ohne Umweg als sauberes Netz ausgegeben.
def _prim(f, *prims): f.prims = list(prims); return f
def box(c, size, r=.01, t=(0,0,0), taper=1.0):
    c, R, size = V(*c), turn(*t) if np.ndim(t) == 1 else t, V(*size); r = min(r, .011, size.min()*.24); h = size/2-r
    def f(p):
        w = (p-c)@R
        if taper != 1.0: k = 1+(taper-1)*np.clip((w[:,1]/(h[1]+r)+1)/2, 0, 1); w = w/np.stack([k, np.ones_like(k), k], 1)
        q = np.abs(w)-h-r; return L(np.maximum(q, 0))+np.minimum(q.max(1), 0)
    return _prim(f, ('box', c, R, size, r, taper))
def _along(a, b):
    d = b-a; n = np.sqrt(d@d); y = d/max(n, 1e-9); x = np.cross(y, V(0,0,1)) if abs(y[2]) < .9 else np.cross(y, V(0,1,0)); x /= np.sqrt(x@x); return np.stack([x, y, np.cross(x, y)], 1), n
def ell(c, r, t=(0,0,0)): r = V(*r); return box(c, r*2*(.96 if r.max() > .09 else .90), .012, t)
def cap(a, b, ra, rb=None):
    a, b = V(*a), V(*b); rb = ra if rb is None else rb; R, n = _along(a, b); m = (ra+rb)/2
    return box((a+b)/2, (2*ra*.92, n+m*1.1, 2*ra*.92), .010, R, rb/ra)
def cyl(a, b, ra, rb=None, r=.004):
    a, b = V(*a), V(*b); rb = ra if rb is None else rb; d = b-a; n = np.sqrt(d@d); d = d/n
    def f(p): h = (p-a)@d; q = L(p-a-h[:,None]*d); k = np.clip(h/n, 0, 1); x = np.stack([q-(ra+(rb-ra)*k), np.abs(h-n/2)-n/2], 1); return L(np.maximum(x, 0))+np.minimum(x.max(1), 0)
    return _prim(f, ('cyl', a, b, ra, rb))
def ring(c, R, r, axis=(0,1,0), flat=1.0):
    c, n = V(*c), V(*axis)/np.sqrt(V(*axis)@V(*axis)); k = 8 if R > .07 else 6 if R > .03 else 4; x = np.cross(n, V(0,0,1) if abs(n[2]) < .9 else V(0,1,0)); x /= np.sqrt(x@x); y = np.cross(n, x); out = []
    for i in range(k):
        u = TAU*(i+.5)/k; m = np.cos(u)*x+np.sin(u)*y; w = np.cross(n, m); out.append(box(c+m*R*np.cos(np.pi/k)*1.02, (2*r, 2*r*flat, 2*R*np.sin(np.pi/k)+r*1.1), .006, np.stack([m, n, w], 1)))
    return U(0, *out)
def U(k, *fs):
    def f(p):
        o = fs[0](p)
        for g in fs[1:]: o = np.minimum(o, g(p))
        return o
    return _prim(f, *[q for g in fs for q in g.prims]) if all(hasattr(g, 'prims') for g in fs) else f
def cut(a, b, k=.004): return lambda p: np.maximum(a(p), -b(p))
def both(a, b, k=.004): return lambda p: np.maximum(a(p), b(p))
def grow(a, t):
    f = lambda p: a(p)-t
    if hasattr(a, 'prims'): f = _prim(f, *[(q[0], q[1], q[2], np.maximum(q[3]+2*t, .002), q[4], q[5]) if q[0] == 'box' else ('cyl', q[1], q[2], q[3]+t, q[4]+t) if q[0] == 'cyl' else q for q in a.prims])
    return f
def _solid(q):
    """Netz eines Grundkörpers, Quader mit gebrochenen Kanten"""
    if q[0] == 'cyl':
        _, a, b, ra, rb = q; R, n = _along(a, b); v = [(a if j == 0 else b)+R@(V(np.cos(TAU*(i+.5)/8),0,np.sin(TAU*(i+.5)/8))*(ra if j == 0 else rb)) for j in (0,1) for i in range(8)]+[a, b]; t = []
        for i in range(8): j = (i+1)%8; t += [[i,j,8+j],[i,8+j,8+i],[16,i,j],[17,8+i,8+j]]
        return np.array(v), t
    if q[0] == 'prism':
        _, P, ax, u, w, z0, z1, r = q
        P = P[[np.abs(P[i]-P[i-1]).sum() > 1e-5 for i in range(len(P))]]; area = np.sum(P[:,0]*np.roll(P[:,1],-1)-np.roll(P[:,0],-1)*P[:,1]); P = P if area > 0 else P[::-1]; n = len(P); I = []
        for i in range(n): a = P[i]-P[i-1]; b = P[(i+1)%n]-P[i]; a = a/np.sqrt(a@a); b = b/np.sqrt(b@b); m = np.array([-a[1]-b[1], a[0]+b[0]]); m = m/max(1e-6, np.sqrt(m@m)); I.append(P[i]+m*r/max(.5, m@np.array([-a[1], a[0]])))
        sg = np.sign(z1-z0); v, t, rings = [], [], ((P,z0),(P,z1-sg*r),(np.array(I),z1))
        for Q, z in rings:
            for c in Q: x = np.zeros(3); x[u], x[w], x[ax] = c[0], c[1], z; v.append(x)
        for k in range(2):
            for i in range(n): j = (i+1)%n; t += [[k*n+i,k*n+j,k*n+n+j],[k*n+i,k*n+n+j,k*n+n+i]]
        left = list(range(n)); Q = np.array(I); guard = 0
        cr = lambda a, b, c: (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        while len(left) > 3 and guard < 200:
            guard += 1
            for k in range(len(left)):
                a, b, c = left[k-1], left[k], left[(k+1)%len(left)]
                if cr(Q[a],Q[b],Q[c]) <= 1e-12: continue
                if any(cr(Q[a],Q[b],Q[x]) > 0 and cr(Q[b],Q[c],Q[x]) > 0 and cr(Q[c],Q[a],Q[x]) > 0 for x in left if x not in (a,b,c)): continue
                t.append([2*n+a,2*n+b,2*n+c]); left.pop(k); break
            else: break
        t.append([2*n+x for x in left[:3]]); return np.array(v), t
    _, c, R, size, r, taper = q; h = size/2; v, t = [], []
    def put(pts):
        k = len(v); 
        for w in pts: w = w.copy(); g = 1+(taper-1)*(w[1]/h[1]+1)/2; w[0] *= g; w[2] *= g; v.append(c+R@w)
        for i in range(1, len(pts)-1): t.append([k, k+i, k+i+1])
    for ax in range(3):
        u, w = (ax+1)%3, (ax+2)%3
        for s in (-1,1):
            o = []
            for a, b in ((-1,-1),(1,-1),(1,1),(-1,1)): z = np.zeros(3); z[ax] = s*h[ax]; z[u] = a*(h[u]-r); z[w] = b*(h[w]-r); o.append(z)
            put(o)
            for s2 in (-1,1):
                o = []
                for (i1, j1, e) in ((h[ax], h[u]-r, -1), (h[ax], h[u]-r, 1), (h[ax]-r, h[u], 1), (h[ax]-r, h[u], -1)): z = np.zeros(3); z[ax] = s*i1; z[u] = s2*j1; z[w] = e*(h[w]-r); o.append(z)
                put(o)
    for x in (-1,1):
        for y in (-1,1):
            for z in (-1,1): put([V(x*h[0],y*(h[1]-r),z*(h[2]-r)), V(x*(h[0]-r),y*h[1],z*(h[2]-r)), V(x*(h[0]-r),y*(h[1]-r),z*h[2])])
    return np.array(v), t
def half(n, d): n = V(*n)/np.sqrt(V(*n)@V(*n)); return lambda p: p@n-d
def sym(f): return lambda p: f(np.stack([np.abs(p[:,0]), p[:,1], p[:,2]], 1))
def poly(pts, axis=2, side=-1):
    """Prisma über einem Umriss; axis 2: Umriss in x,y und nur vorn (side -1) oder hinten (1); axis 0: Umriss in z,y."""
    P = np.array(pts, float); u, w = (0,1) if axis == 2 else (2,1) if axis == 0 else (0,2)
    def f(p):
        q = p[:, [u,w]]; d = np.full(len(q), 1e9); s = np.ones(len(q))
        for i in range(len(P)):
            a, b = P[i], P[i-1]; e = b-a; v = q-a; h = np.clip((v@e)/max(1e-12, e@e), 0, 1); d = np.minimum(d, ((v-h[:,None]*e)**2).sum(1))
            c = np.stack([q[:,1] >= a[1], q[:,1] < b[1], e[0]*v[:,1] > e[1]*v[:,0]]); s = np.where(c.all(0) | (~c).all(0), -s, s)
        d = s*np.sqrt(d); return np.maximum(d, -side*p[:,axis]) if side else d
    f.flat = ([P], axis, side); return f
def line(pts, w, axis=2, side=-1):
    P = np.array(pts, float); u, v_ = (0,1) if axis == 2 else (2,1)
    def f(p):
        q = p[:, [u,v_]]; d = np.full(len(q), 1e9)
        for a, b in zip(P[:-1], P[1:]): e = b-a; v = q-a; h = np.clip((v@e)/max(1e-12, e@e), 0, 1); d = np.minimum(d, L(v-h[:,None]*e))
        return np.maximum(d-w, -side*p[:,axis]) if side else d-w
    out = []
    for i, (a, b) in enumerate(zip(P[:-1], P[1:])): e = (b-a)/max(1e-9, np.sqrt((b-a)@(b-a))); n = np.array([-e[1], e[0]])*w; x = e*w*.5; out.append(np.array([a-x-n, b+x-n, b+x+n, a-x+n]))
    f.flat = (out, axis, side); return f
def _clip(P, k, lim, sign):
    out = []
    for i in range(len(P)):
        a, b = P[i-1], P[i]; ia, ib = sign*(lim-a[k]) >= 0, sign*(lim-b[k]) >= 0
        if ia != ib: t = (lim-a[k])/(b[k]-a[k]); out.append(a+(b-a)*t)
        if ib: out.append(b)
    return out
def skin(f, out, region, r=.008, deep=.012):
    """Platte auf der Form f: out Dicke darüber, region begrenzt sie. Auf Quadern als exaktes Prisma."""
    g = lambda p: np.maximum(np.maximum(f(p)-out, region(p)), -(f(p)+deep))
    if hasattr(f, 'prims') and len(f.prims) <= 3 and hasattr(region, 'flat') and region.flat[2]:
        q = max(f.prims, key=lambda q: q[3].prod() if q[0] == 'box' else 0); polys, ax, side = region.flat
        if q[0] == 'box' and np.allclose(q[2], np.eye(3)):
            u, w = (0,1) if ax == 2 else (2,1); face = q[1][ax]+side*q[3][ax]/2; prims = []
            for P in polys:
                P = [x for x in P]
                for k, c in ((0,u),(1,w)):
                    for sg in (-1,1): P = _clip(P, k, q[1][c]+sg*(q[3][c]/2+max(out,0)*.0-.004), sg) if P else P
                if len(P) >= 3: prims.append(('prism', np.array(P), ax, u, w, face-side*deep, face+side*out, min(.006, abs(out)*.35)))
            if prims: return _prim(g, *prims)
    return g
def band(y0, y1): return lambda p: np.abs(p[:,1]-(y0+y1)/2)-abs(y1-y0)/2
def wrinkle(f, *_): return f

class Part:
    made = {}
    def __init__(s, name, joint): s.name, s.joint, s.solid, s.marks, s.shapes = name, joint, [], [], []; Part.made[name] = s
    def add(s, slot, f, lo, hi, tris=400, grid=.005):
        if hasattr(f, 'prims'):
            for q in f.prims: s.solid.append((SLOTS.index(slot), None, *map(np.array, _solid(q)), 0, f if q[0] == 'prism' else 0))
            s.shapes.append(f); return s
        s.solid.append((SLOTS.index(slot), f, V(*lo), V(*hi), tris, grid)); return s
    # kleine harte Teile ohne Abstandsfeld
    def raw(s, slot, v, t): s.solid.append((SLOTS.index(slot), None, np.array(v, float), np.array(t, int), 0, 0)); return s
    def rod(s, slot, a, b, ra, rb=None, n=8):
        n = min(n, 8); a, b = V(*a), V(*b); rb = ra if rb is None else rb; d = (b-a)/np.sqrt((b-a)@(b-a)); x = np.cross(d, V(0,0,1) if abs(d[2]) < .9 else V(1,0,0)); x /= np.sqrt(x@x); y = np.cross(d, x)
        v = [c+r*(np.cos(TAU*i/n)*x+np.sin(TAU*i/n)*y) for c, r in ((a,ra),(b,rb)) for i in range(n)]+[a, b]; t = []
        for i in range(n): j = (i+1)%n; t += [[i,j,n+j],[i,n+j,n+i],[2*n,j,i],[2*n+1,n+i,n+j]]
        return s.raw(slot, v, t)
    def brick(s, slot, c, size, t=(0,0,0)):
        R = turn(*t); z = V(*size)/2; v = [V(*c)+R@(z*V(x,y,w)) for y in (-1,1) for x, w in ((-1,-1),(1,-1),(1,1),(-1,1))]
        return s.raw(slot, v, [[0,1,2],[0,2,3],[4,6,5],[4,7,6],[0,5,1],[0,4,5],[1,6,2],[1,5,6],[2,7,3],[2,6,7],[3,4,0],[3,7,4]])
    def lens(s, c, d, r, slot='licht', rim='gummi', long=.02, n=12):
        """Linse mit Fassung: c Mitte der Scheibe, d Blickrichtung"""
        c, d = V(*c), V(*d)/np.sqrt(V(*d)@V(*d)); s.rod(rim, c-d*long, c, r*1.28, r*1.28, n); s.rod(slot, c-d*.002, c+d*.002, r, r*.96, n); return s.rod('glas', c, c+d*.0032, r*.5, r*.46, max(6, n-4))
    def mark(s, at, size, way): s.marks.append((at, size, way)); return s
    def field(s, p):
        o = np.full(len(p), 9.0)
        for f in s.shapes: o = np.minimum(o, f(p))
        for q in s.solid:
            if q[1] is not None:
                near = ((p > q[2]-.05) & (p < q[3]+.05)).all(1)
                if near.any(): o[near] = np.minimum(o[near], q[1](p[near]))
        return o
    def bake(s):
        out = []
        for slot, f, lo, hi, tris, grid in s.solid:
            if f is None:
                f2 = grid if callable(grid) else None
                v, t = lo, hi; q = v[t]; m = v.mean(0); n = np.cross(q[:,1]-q[:,0], q[:,2]-q[:,0]); g = L(n) > 1e-12; q, n = q[g], n[g]; w = L(n); n /= w[:,None]; back = (n*(q.mean(1)-m)).sum(1) < 0 if f2 is None else f2(q.mean(1)+n*.0015)-f2(q.mean(1)-n*.0015) < 0; q[back] = q[back][:,::-1]; n[back] *= -1
                edge = np.repeat((w < w.max()*.12)*.8, 3); p = q.reshape(-1,3); n = np.repeat(n, 3, 0); ao = 1-.34*np.clip(1-s.field(p+n*.03)/.03, 0, 1); out.append((slot, p, n, ao, edge, np.arange(len(p)).reshape(-1,3))); continue
            ax = [np.arange(lo[i], hi[i]+grid, grid) for i in range(3)]; g = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1,3)
            d = np.concatenate([f(c) for c in np.array_split(g, max(1, len(g)//300000))]).reshape([len(a) for a in ax])
            d = np.pad(d, 1, constant_values=grid)
            if d.min() >= 0: print('LEER', s.name, SLOTS[slot]); continue
            v, t, _, _ = marching_cubes(d, 0.0, spacing=(grid,)*3); v += lo-grid; t = t.astype(np.int32)
            tris = int(tris*.66)+20
            if len(t) > tris: v, t = fast_simplification.simplify(v.astype(np.float32), t, 1-tris/len(t), agg=5); v = v.astype(float)
            q = v[t]; n = np.cross(q[:,1]-q[:,0], q[:,2]-q[:,0]); g = L(n) > 1e-12; q, n = q[g], n[g]; n /= L(n)[:,None]; m = q.mean(1)
            if (f(m+n*grid*.3)-f(m-n*grid*.3)).sum() < 0: q = q[:,::-1]; n = -n
            p = q.reshape(-1,3); n = np.repeat(n, 3, 0); ao = 1-.34*np.clip(1-s.field(p+n*.03)/.03, 0, 1); out.append((slot, p, n, ao, np.zeros(len(p)), np.arange(len(p)).reshape(-1,3)))
        return out
def mirror(solid): return [(sl, v*V(-1,1,1), n*V(-1,1,1), a, e, t[:,::-1]) for sl, v, n, a, e, t in solid]

def write(path, baked):
    """baked: {name: [(slot, v, n, ao, edge, t)…]} → GLB, ein Knoten je Teil"""
    out = bytearray(); views, acc, meshes, nodes = [], [], [], []; total = 0
    def put(a, typ, ct, target, mm=False, norm=False):
        while len(out)%4: out.append(0)
        b = a.tobytes(); views.append({"buffer":0,"byteOffset":len(out),"byteLength":len(b),"target":target}); out.extend(b); r = {"bufferView":len(views)-1,"componentType":ct,"count":len(a),"type":typ}
        if norm: r["normalized"] = True
        if mm: r["min"] = a.min(0).tolist(); r["max"] = a.max(0).tolist()
        acc.append(r); return len(acc)-1
    F = np.float32
    for name, solids in baked.items():
        v = np.concatenate([s[1] for s in solids]); n = np.concatenate([s[2] for s in solids]); c = np.concatenate([np.stack([np.full(len(s[1]), s[0]*16+8), s[3]*255, s[4]*255, np.full(len(s[1]), 255)], 1) for s in solids]).clip(0,255).astype(np.uint8)
        k = 0; t = []
        for s in solids: t.append(s[5]+k); k += len(s[1])
        t = np.concatenate(t); total += len(t)
        b = np.abs(n).argmax(1); uv = np.where(b[:,None] == 0, v[:,[2,1]], np.where(b[:,None] == 1, v[:,[0,2]], v[:,[0,1]]))
        key = np.concatenate([np.round(v*1e5), np.round(n*200), c], 1); _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True); v, n, c, uv, t = v[first], n[first], c[first], uv[first], back.reshape(-1)[t]
        meshes.append({"name":name,"primitives":[{"attributes":{"POSITION":put(v.astype(F),"VEC3",5126,34962,True),"NORMAL":put(n.astype(F),"VEC3",5126,34962),"TEXCOORD_0":put(uv.astype(F),"VEC2",5126,34962),"COLOR_0":put(c,"VEC4",5121,34962,norm=True)},"indices":put(t.reshape(-1).astype(np.uint32),"SCALAR",5125,34963)}]}); nodes.append({"name":name,"mesh":len(meshes)-1})
    while len(out)%4: out.append(0)
    doc = {"asset":{"version":"2.0","generator":"County Heat tools/wardrobe"},"scene":0,"scenes":[{"nodes":list(range(len(nodes)))}],"nodes":nodes,"meshes":meshes,"accessors":acc,"bufferViews":views,"buffers":[{"byteLength":len(out)}]}
    j = json.dumps(doc, separators=(',',':')).encode(); j += b' '*(-len(j)%4)
    open(path,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(j)+len(out))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(out),b'BIN\0')+bytes(out)); print(len(nodes), 'Teile', total, 'Dreiecke', len(out)//1024, 'KB')
