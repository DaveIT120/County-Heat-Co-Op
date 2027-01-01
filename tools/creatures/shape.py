"""Baukasten für die Kreaturen: weiche Körper aus einem Abstandsfeld, Skelett, Gewichte, Animationen, GLB.
Raum wie glTF: +y oben, +z vorne, Füße auf 0, Meter."""
import json, struct, io
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from skimage.measure import marching_cubes
import fast_simplification
from PIL import Image

V = lambda *a: np.array(a, float)
def rgb(h): return np.array([(int(h[i:i+2], 16)/255)**2.2 for i in (1, 3, 5)])
def rot(rx=0, ry=0, rz=0):
    x, y, z = np.radians([rx, ry, rz]); c, s = np.cos, np.sin
    X = np.array([[1,0,0],[0,c(x),-s(x)],[0,s(x),c(x)]]); Y = np.array([[c(y),0,s(y)],[0,1,0],[-s(y),0,c(y)]]); Z = np.array([[c(z),-s(z),0],[s(z),c(z),0],[0,0,1]])
    return Y@X@Z
def quat(m):
    t = np.trace(m)
    if t > 0:
        s = np.sqrt(t+1)*2; q = [(m[2,1]-m[1,2])/s, (m[0,2]-m[2,0])/s, (m[1,0]-m[0,1])/s, s/4]
    else:
        i = int(np.argmax(np.diag(m))); j, k = (i+1)%3, (i+2)%3
        s = np.sqrt(max(1e-9, 1+m[i,i]-m[j,j]-m[k,k]))*2; q = [0]*4
        q[i] = s/4; q[j] = (m[j,i]+m[i,j])/s; q[k] = (m[k,i]+m[i,k])/s; q[3] = (m[k,j]-m[j,k])/s
    q = np.array(q); return q/np.linalg.norm(q)

class Noise:
    def __init__(s, seed):
        r = np.random.default_rng(seed); s.v = gaussian_filter(r.normal(size=(48,48,48)), 1.0, mode='wrap'); s.v /= s.v.std()
    def __call__(s, p, f): return map_coordinates(s.v, (p*f*1.0).T % 48, order=1, mode='grid-wrap')

class Creature:
    def __init__(s, name, seed=1):
        s.name, s.bones, s.order, s.parts, s.hard, s.clips, s.n = name, {}, [], [], [], [], Noise(seed)
        s.rough_bump = 0.004; s.bump_f = 60.0; s.mats = {}; s.tris = 11000; s.grid = 0.016; s.shape = None; s.paint = None; s.soft = 0.045
    def bone(s, name, parent, *at): s.bones[name] = (parent, V(*at)); s.order.append(name)
    def at(s, b): return s.bones[b][1]
    # --- weiche Teile
    def limb(s, b, a, e, ra, re, col, k=0.03, flat=1.0): s.parts.append(('limb', b, V(*a), V(*e), ra, re, rgb(col), k, flat))
    def ball(s, b, c, r, col, k=0.04, turn=(0,0,0)): s.parts.append(('ball', b, V(*c), V(*r) if np.ndim(r) else V(r,r,r), rot(*turn), None, rgb(col), k, 1))
    def carve(s, b, c, r, col, k=0.02, turn=(0,0,0)): s.parts.append(('cut', b, V(*c), V(*r) if np.ndim(r) else V(r,r,r), rot(*turn), None, rgb(col), k, 1))
    def dist(s, q, p):
        t = q[0]
        if t == 'limb':
            _, _, a, e, ra, re, _, _, flat = q
            d = e-a; h = np.clip(((p-a)@d)/max(1e-9, d@d), 0, 1); w = p-a-h[:,None]*d
            if flat != 1.0: w = w*np.array([1,1,1/flat])
            return (np.linalg.norm(w, axis=1)-(ra+(re-ra)*h))*min(1.0, flat)
        w = (p-q[2])@q[4]; r = q[3]
        k0 = np.linalg.norm(w/r, axis=1); k1 = np.linalg.norm(w/(r*r), axis=1)
        return k0*(k0-1)/np.maximum(k1, 1e-6)
    def field(s, p):
        out = np.full(len(p), 9.0); lo = p
        for q in s.parts:
            if q[0] == 'limb':
                c = (q[2]+q[3])/2; far = np.linalg.norm(q[3]-q[2])/2+max(q[4], q[5])+0.14
            else: c = q[2]; far = q[3].max()+0.14
            near = np.where(np.abs(p-c).max(axis=1) < far)[0]
            if not len(near): continue
            d = s.dist(q, p[near]); k = q[7]; o = out[near]
            if q[0] == 'cut':
                h = np.clip(0.5-0.5*(o+d)/k, 0, 1); out[near] = o*(1-h)-d*h+k*h*(1-h)
            else:
                h = np.clip(0.5+0.5*(d-o)/k, 0, 1); out[near] = d*(1-h)+o*h-k*h*(1-h)
        out = out+s.rough_bump*(s.n(p, s.bump_f)+0.6*s.n(p+3, s.bump_f*2.3))
        if s.shape is not None: out = s.shape(p, out)
        return out
    def body(s):
        lo = np.min([np.minimum(q[2], q[3] if q[0]=='limb' else q[2])-(max(q[4],q[5]) if q[0]=='limb' else q[3].max()) for q in s.parts if q[0]!='cut'], axis=0)-0.06
        hi = np.max([np.maximum(q[2], q[3] if q[0]=='limb' else q[2])+(max(q[4],q[5]) if q[0]=='limb' else q[3].max()) for q in s.parts if q[0]!='cut'], axis=0)+0.06
        ax = [np.arange(lo[i], hi[i], s.grid) for i in range(3)]
        g = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3)
        f = np.concatenate([s.field(c) for c in np.array_split(g, max(1, len(g)//400000))]).reshape([len(a) for a in ax])
        v, t, _, _ = marching_cubes(f, 0.0, spacing=(s.grid,)*3); v += lo; t = t[:, ::-1]
        if len(t) > s.tris: v, t = fast_simplification.simplify(v.astype(np.float32), t.astype(np.int32), 1-s.tris/len(t)); v = v.astype(float)
        e = 0.006; n = np.stack([s.field(v+e*np.eye(3)[i])-s.field(v-e*np.eye(3)[i]) for i in range(3)], 1); n /= np.maximum(1e-9, np.linalg.norm(n, axis=1))[:,None]
        fn = np.cross(v[t[:,1]]-v[t[:,0]], v[t[:,2]]-v[t[:,0]]); 
        if (fn*n[t].mean(axis=1)).sum() < 0: t = t[:, ::-1]
        # Farbe und Gewichte aus den nächsten Teilen
        col = np.zeros((len(v),3)); tot = np.zeros(len(v)); W = np.zeros((len(v), len(s.order)))
        for q in s.parts:
            d = np.abs(s.dist(q, v)) if q[0]=='cut' else np.maximum(0, s.dist(q, v))
            c = np.exp(-(d/0.012)**1.0)*(1.6 if q[0]=='cut' else 1); col += c[:,None]*q[6]; tot += c
            if q[0] != 'cut': i = s.order.index(q[1]); W[:,i] = np.maximum(W[:,i], np.exp(-d/s.soft*2.2))
        col /= np.maximum(1e-9, tot)[:,None]
        ao = np.ones(len(v))
        for h, a in ((0.03,0.45),(0.09,0.5)): ao *= 1-a*np.clip(1-s.field(v+n*h)/h, 0, 1)
        col = col*(0.86+0.14*np.clip(s.n(v, 9), -2, 2)[:,None])*(0.94+0.10*np.clip(s.n(v, 31), -2, 2)[:,None])*ao[:,None]
        if s.paint is not None: col = s.paint(v, n, col)
        return v, n, np.clip(col, 0, 1), W, t
    # --- harte Teile
    def _put(s, b, v, t, col, mat):
        v, t = np.array(v, float), np.array(t, int); p = v[t].reshape(-1,3); n = np.cross(p[1::3]-p[0::3], p[2::3]-p[0::3]); n /= np.maximum(1e-12, np.linalg.norm(n, axis=1))[:,None]
        s.hard.append((b, p, np.repeat(n, 3, 0), np.tile(rgb(col), (len(p),1)) if isinstance(col, str) else np.tile(col, (len(p),1)), mat))
    def cone(s, b, a, e, ra, re=0.0, col='#d8ccb0', mat='knochen', n=6, bend=(0,0,0)):
        a, e = V(*a), V(*e); d = e-a; L = np.linalg.norm(d); d = d/L; x = np.cross(d, V(0,0,1) if abs(d[2])<0.9 else V(1,0,0)); x /= np.linalg.norm(x); y = np.cross(d, x); bend = V(*bend)
        R = 4 if np.any(bend) else 1; ring = []
        for i in range(R+1):
            h = i/R; c = a+(e-a)*h+bend*h*h; r = ra+(re-ra)*h
            ring += [c+r*(np.cos(TAU*k/n)*x+np.sin(TAU*k/n)*y) for k in range(n)]
        t = []
        for i in range(R):
            for k in range(n): A, B = i*n+k, i*n+(k+1)%n; t += [[A,B,B+n],[A,B+n,A+n]]
        ring.append(a); t += [[len(ring)-1, (k+1)%n, k] for k in range(n)]; ring.append(e+bend); t += [[len(ring)-1, R*n+k, R*n+(k+1)%n] for k in range(n)]
        s._put(b, ring, t, col, mat)
    def orb(s, b, c, r, col, mat='auge', n=8):
        r = V(*r) if np.ndim(r) else V(r,r,r); v, t = [], []
        for i in range(n//2+1):
            for k in range(n): u, w = np.pi*i/(n//2), TAU*k/n; v.append(V(*c)+r*V(np.sin(u)*np.cos(w), np.cos(u), np.sin(u)*np.sin(w)))
        for i in range(n//2):
            for k in range(n): A, B = i*n+k, i*n+(k+1)%n; t += [[A,B,B+n],[A,B+n,A+n]]
        s._put(b, v, t, col, mat)
    def box(s, b, c, size, col, mat='stein', turn=(0,0,0), taper=1.0):
        R = rot(*turn); z = V(*size)/2; v = []
        for sy in (-1,1):
            for sx, sz in ((-1,-1),(1,-1),(1,1),(-1,1)): q = taper if sy>0 else 1; v.append(V(*c)+R@(z*V(sx*q,sy,sz*q)))
        s._put(b, v, [[0,1,2],[0,2,3],[4,6,5],[4,7,6],[0,5,1],[0,4,5],[1,6,2],[1,5,6],[2,7,3],[2,6,7],[3,4,0],[3,7,4]], col, mat)
    # --- Bewegung: f(t 0..1) -> ({Knochen: (rx,ry,rz) Grad}, (x,y,z) Verschiebung der Wurzel)
    def clip(s, name, secs, f, loop=True): s.clips.append((name, secs, f, loop))
    def save(s, path):
        prim = {}
        if s.parts:
            v, n, c, W, t = s.body(); W = W if W.shape[1]>3 else np.pad(W,((0,0),(0,4-W.shape[1]))); top = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, top, 1); w /= np.maximum(1e-9, w.sum(1))[:,None]; top = np.minimum(top, len(s.order)-1)
            ax = np.abs(n[t].mean(1)).argmax(1); uv = {}; vv, tt = [], []; key = {}
            for tri, a in zip(t, ax):
                row = []
                for i in tri:
                    k = (int(i), int(a))
                    if k not in key: key[k] = len(vv); vv.append(k)
                    row.append(key[k])
                tt.append(row)
            idx = np.array([k[0] for k in vv]); a = np.array([k[1] for k in vv]); P = v[idx]
            U = np.where(a[:,None]==0, P[:,[2,1]], np.where(a[:,None]==1, P[:,[0,2]], P[:,[0,1]]))*V(1,-1)*s.uv
            prim['haut'] = [P, n[idx], c[idx], top[idx], w[idx], np.array(tt), U]
        for b, p, n, c, m in s.hard:
            j = np.zeros((len(p),4), int); j[:,0] = s.order.index(b); w = np.zeros((len(p),4)); w[:,0] = 1; U = (p[:,[0,1]]+p[:,[2,2]])*s.uv
            t = np.arange(len(p)).reshape(-1,3)
            if m in prim:
                o = prim[m]; t = t+len(o[0]); prim[m] = [np.concatenate(z) for z in zip(o, [p,n,c,j,w,t,U])]
            else: prim[m] = [p,n,c,j,w,t,U]
        out = bytearray(); views, acc = [], []
        def put(a, typ, ct, target=None, mm=False):
            while len(out)%4: out.append(0)
            b = a.tobytes(); views.append({"buffer":0,"byteOffset":len(out),"byteLength":len(b),**({"target":target} if target else {})}); out.extend(b)
            r = {"bufferView":len(views)-1,"componentType":ct,"count":len(a),"type":typ}
            if mm: r["min"] = np.atleast_1d(a.min(0)).tolist(); r["max"] = np.atleast_1d(a.max(0)).tolist()
            acc.append(r); return len(acc)-1
        F = np.float32; mats, tex, img, prims = [], [], [], []
        def image(pic):
            f = io.BytesIO(); pic.save(f, 'PNG'); 
            while len(out)%4: out.append(0)
            b = f.getvalue(); views.append({"buffer":0,"byteOffset":len(out),"byteLength":len(b)}); out.extend(b); img.append({"bufferView":len(views)-1,"mimeType":"image/png","name":s.name+"_%d"%len(img)}); tex.append({"source":len(img)-1}); return len(tex)-1
        for m, (p,n,c,j,w,t,U) in prim.items():
            q = s.mats.get(m, {}); mat = {"name":m,"doubleSided":q.get('two', False),"pbrMetallicRoughness":{"roughnessFactor":q.get('rough',0.8),"metallicFactor":q.get('metal',0.0),"baseColorFactor":[1,1,1,q.get('alpha',1.0)]}}
            if 'grain' in q:
                shade, bumps = q['grain']; mat["pbrMetallicRoughness"]["baseColorTexture"] = {"index":image(shade)}; mat["normalTexture"] = {"index":image(bumps),"scale":q.get('bump',1.0)}
            if 'glow' in q: mat["emissiveFactor"] = list(np.clip(rgb(q['glow']),0,1)); mat["extensions"] = {"KHR_materials_emissive_strength":{"emissiveStrength":q.get('power',2.0)}}
            if q.get('alpha',1) < 1: mat["alphaMode"] = "BLEND"
            mats.append(mat); c4 = np.concatenate([np.clip(1.25*np.clip(c,0,1)**0.72,0,1), np.ones((len(c),1))],1)
            prims.append({"attributes":{"POSITION":put(p.astype(F),"VEC3",5126,34962,True),"NORMAL":put(n.astype(F),"VEC3",5126,34962),"TEXCOORD_0":put(U.astype(F),"VEC2",5126,34962),"COLOR_0":put(c4.astype(F),"VEC4",5126,34962),"JOINTS_0":put(j.astype(np.uint16),"VEC4",5123,34962),"WEIGHTS_0":put(w.astype(F),"VEC4",5126,34962)},"indices":put(t.reshape(-1).astype(np.uint32),"SCALAR",5125,34963),"material":len(mats)-1})
        nodes = []; index = {b:i for i,b in enumerate(s.order)}
        for b in s.order:
            par, h = s.bones[b]; nodes.append({"name":b,"translation":(h-(s.at(par) if par else 0)).tolist()})
        for b in s.order:
            if s.bones[b][0]: nodes[index[s.bones[b][0]]].setdefault("children",[]).append(index[b])
        ibm = np.array([np.block([[np.eye(3), -s.at(b)[:,None]],[np.zeros((1,3)), np.ones((1,1))]]).T for b in s.order]).astype(F).reshape(-1,16)
        roots = [index[b] for b in s.order if not s.bones[b][0]]
        nodes.append({"name":"Koerper","mesh":0,"skin":0}); anim = []
        for name, secs, f, loop in s.clips:
            N = max(2, int(secs*18)); T = np.linspace(0,1,N+1); frames = [f(x) for x in T]; time = put((T*secs).astype(F),"SCALAR",5126,None,True); ch, sm = [], []
            for b in s.order:
                Q = np.array([quat(rot(*fr[0].get(b,(0,0,0)))) for fr in frames])
                for i in range(1,len(Q)):
                    if Q[i]@Q[i-1] < 0: Q[i] = -Q[i]
                sm.append({"input":time,"output":put(Q.astype(F),"VEC4",5126)}); ch.append({"sampler":len(sm)-1,"target":{"node":index[b],"path":"rotation"}})
            base = s.at(s.order[0]); sm.append({"input":time,"output":put(np.array([base+V(*fr[1]) for fr in frames]).astype(F),"VEC3",5126)}); ch.append({"sampler":len(sm)-1,"target":{"node":0,"path":"translation"}})
            anim.append({"name":name,"channels":ch,"samplers":sm})
        while len(out)%4: out.append(0)
        ib = put(ibm,"MAT4",5126)
        doc = {"asset":{"version":"2.0","generator":"County Heat tools/creatures"},"extensionsUsed":["KHR_materials_emissive_strength"],"scene":0,"scenes":[{"nodes":roots+[len(nodes)-1]}],"nodes":nodes,"meshes":[{"name":s.name,"primitives":prims}],"skins":[{"joints":list(range(len(s.order))),"inverseBindMatrices":ib,"skeleton":0}],"materials":mats,"animations":anim,"accessors":acc,"bufferViews":views,"buffers":[{"byteLength":len(out)}]}
        if img: doc["textures"] = tex; doc["images"] = img
        j = json.dumps(doc, separators=(',',':')).encode(); j += b' '*(-len(j)%4)
        open(path,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(j)+len(out))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(out),b'BIN\0')+bytes(out))
        print(s.name, 'Dreiecke', sum(len(q[5]) for q in prim.values()), 'Teile', len(prim), 'Höhe %.2f' % max(q[0][:,1].max() for q in prim.values()))
TAU = 2*np.pi

def grain(kind, size=256, seed=3):
    """Kachelbare Struktur: (Helligkeit, Normalen)"""
    r = np.random.default_rng(seed); g = lambda s: (lambda z: z/z.std())(gaussian_filter(r.normal(size=(size,size)), s, mode='wrap'))
    ridge = lambda z, w: np.exp(-(np.abs(z)/w)**1.3)
    if kind == 'haut': h = 0.5*g(1.2)+0.8*g(3)-1.6*ridge(g(6),0.10)-0.8*ridge(g(3),0.08)
    elif kind == 'stein': h = 0.9*g(0.7)+0.6*g(2.5)-3.0*ridge(g(14),0.03)-1.2*(g(2)>1.7)
    elif kind == 'tuch': y, x = np.mgrid[0:size,0:size]*TAU/size; h = 1.1*np.sin((x+y)*32)+0.5*g(1.0)+0.5*g(8)
    elif kind == 'glatt': h = 0.16*g(0.7)-1.5*ridge(g(18),0.012)
    elif kind == 'teer': h = 1.5*g(5)+0.6*g(2)+0.8*ridge(g(9),0.2)
    elif kind == 'fleisch': h = 0.9*g((5,1.1))+1.2*ridge(g(8),0.10)+0.5*g(2)
    elif kind == 'schuppen':
        y, x = np.mgrid[0:size,0:size]*TAU/size; h = 1.6*np.maximum(np.abs(np.sin(x*8))*np.abs(np.sin(y*8)), np.abs(np.cos(x*8))*np.abs(np.cos(y*8)))*2+0.5*g(1.5)-1.5*(g(9)>1.1)
    else: h = 1.2*g((0.8,14))+0.5*g(1.0)-2.2*ridge(g((2,20)),0.05)
    h = h-h.mean(); shade = np.clip(222+24*h, 70, 255).astype(np.uint8)
    gx = (np.roll(h,-1,1)-np.roll(h,1,1))*0.5; gy = (np.roll(h,-1,0)-np.roll(h,1,0))*0.5
    n = np.stack([-gx, gy, np.ones_like(h)*1.1],-1); n /= np.linalg.norm(n,axis=-1)[...,None]
    return Image.fromarray(np.stack([shade]*3,-1)), Image.fromarray(((n*0.5+0.5)*255).astype(np.uint8))
