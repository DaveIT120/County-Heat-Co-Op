"""python3 tools/wardrobe/make.py [teil…] → facility/wardrobe.glb und facility/wardrobe.gd"""
import sys, os, pickle, hashlib; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from multiprocessing import Pool
import bodies, gear
from sculpt import *
bodies.field(); bodies.suit(); bodies.robe(); bodies.cyber(); bodies.flesh(); gear.heads(); gear.chests(); gear.limbs(); gear.packs()
SIDED = ('arm','hand','leg','shin')
def work(n):
    b = Part.made[n].bake()
    if Part.made[n].joint == 'arm':  # Oberarme oben näher an den Körper: schmalere, menschliche Schultern
        b = [(s, v-np.stack([lean(v[:,1]), v[:,1]*0, v[:,1]*0], 1), *r) for s, v, *r in b]
    return n, b
lean = lambda y: 0*y
def where(p):
    """Abzeichen aufs Blech setzen: von außen auf die Oberfläche zulaufen"""
    out = []; tors = bodies.TORSO
    for (x, y), size, way in p.marks:
        if p.joint == 'arm': o, d = V(.30,x,0), V(-1,0,0)
        else: o, d = V(x,y,.5*way), V(0,0,-way)
        f = (lambda q: np.minimum(p.field(q), tors(q))) if p.joint == 'torso' else p.field; t = 0.0
        for _ in range(160):
            s = float(f((o+d*t)[None])[0])
            if s < .0006: break
            t += max(.0008, min(s, .04)*.8)
        out.append([p.joint, ((o+d*(t-.0035))-(V(float(lean(np.array(o[1]))),0,0) if p.joint == 'arm' else 0)).round(4).tolist(), size, way])
    return out
if __name__ == '__main__':
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'facility'); cache = '/tmp/perf/wr/baked.pkl'; old = pickle.load(open(cache,'rb')) if os.path.exists(cache) else {}
    want = sys.argv[1:]; names = [n for n in Part.made if n not in old or not want or any(n.startswith(w) for w in want)]
    with Pool(4) as pool:
        for n, b in pool.imap_unordered(work, names): old[n] = b
    old = {n: old[n] for n in Part.made}; pickle.dump(old, open(cache,'wb')); out = {}
    for n, p in Part.made.items():
        if p.joint in SIDED: out[n+'_r'] = old[n]; out[n+'_l'] = mirror(old[n])
        else: out[n] = old[n]
    write(os.path.join(root,'wardrobe.glb'), out)
    marks = {n: m for n, p in Part.made.items() if (m := where(p))}
    joint = {n: p.joint for n, p in Part.made.items()}
    open(os.path.join(root,'wardrobe.gd'),'w').write('extends RefCounted\n## Erzeugt von tools/wardrobe/make.py: Gelenk je Uniformteil, Stellen für Abzeichen [Gelenk, Ort, Größe, Richtung]\n\nconst JOINT := '+json.dumps(joint, ensure_ascii=False, separators=(',',':')).replace(',"',',\n\t"')+'\n\nconst MARKS := '+json.dumps(marks, separators=(',',':')).replace('],"','],\n\t"')+'\n')
    top = sorted(((sum(len(s[5]) for s in b), n) for n, b in old.items()), reverse=True)[:12]; print(top)
