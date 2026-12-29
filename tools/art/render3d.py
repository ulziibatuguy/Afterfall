"""Tiny analytic 3D renderer that bakes posed models into shaded pixel art.
Primitives are oriented ellipsoids and boxes; output is palette-ramp shaded with
selective outlines, so every frame and facing shares identical proportions."""
import numpy as np
from PIL import Image

def rx(a):
    c, s = np.cos(a), np.sin(a); return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def ry(a):
    c, s = np.cos(a), np.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def rz(a):
    c, s = np.cos(a), np.sin(a); return np.array([[c,-s,0],[s,c,0],[0,0,1]])
I = np.eye(3)
def v(*a): return np.array(a, float)
def norm(a): return a / (np.linalg.norm(a) + 1e-9)

def ramp(hexcol):
    """Five hue-shifted shades: shadows drift to blue-violet, lights to warm."""
    b = np.array([int(hexcol[i:i+2], 16) for i in (0, 2, 4)], float)
    cool, warm = v(46, 36, 82), v(255, 236, 190)
    out = [b*0.40*0.75 + cool*0.25, b*0.66*0.86 + cool*0.14, b,
           b*0.82 + warm*0.18, b*0.64 + warm*0.36]
    return [tuple(int(x) for x in np.clip(c, 0, 255)) for c in out]

class Model:
    def __init__(self): self.prims = []
    def ell(self, c, s, mat, R=I): self.prims.append(('e', np.asarray(c,float), R, np.asarray(s,float), mat))
    def box(self, c, s, mat, R=I): self.prims.append(('b', np.asarray(c,float), R, np.asarray(s,float), mat))
    def limb(self, a, b, ra, rb, mat, step=0.018):
        a, b = np.asarray(a,float), np.asarray(b,float)
        n = max(2, int(np.linalg.norm(b-a)/step)+1)
        for i in range(n+1):
            t = i/n; r = ra + (rb-ra)*t
            self.ell(a+(b-a)*t, (r,r,r), mat)

LIGHT = norm(v(-0.55, 0.65, 0.52))
GRAIN = {'cloth': 0.07, 'hair': 0.22, 'rock': 0.30, 'bark': 0.34, 'pack': 0.10}

def _hash(ix, iy, iz):
    h = np.sin(ix*127.1 + iy*311.7 + iz*74.7) * 43758.5453
    return h - np.floor(h)

def render(model, mats, w, h, view=I, scale=62.0, origin=None, persp=None, part_lines=True, mark=()):
    """view rotates world into camera space (x right, y up, z to viewer).
    persp=focal length in pixels switches to a perspective camera at the origin."""
    origin = origin or (w/2, h-7)
    zbuf = np.full((h, w), -1e9)
    nbuf = np.zeros((h, w, 3)); mbuf = np.full((h, w), -1); gbuf = np.zeros((h, w))
    names = list(mats.keys())
    for kind, c, R, s, mat in model.prims:
        cc = view @ c; M = view @ R
        rad = np.max(s) if kind == 'e' else np.linalg.norm(s)
        if persp:
            zc = -cc[2]
            if zc - rad < 0.03: zc = rad + 0.03
            sx, sy = w/2 + cc[0]/zc*persp, h/2 - cc[1]/zc*persp
            pr = rad/(zc-rad*0.9)*persp + 2
        else:
            sx, sy, pr = origin[0]+cc[0]*scale, origin[1]-cc[1]*scale, rad*scale+2
        x0, x1 = max(0, int(sx-pr)), min(w, int(sx+pr)+1)
        y0, y1 = max(0, int(sy-pr)), min(h, int(sy+pr)+1)
        if x0 >= x1 or y0 >= y1: continue
        px, py = np.meshgrid(np.arange(x0,x1)+0.5, np.arange(y0,y1)+0.5)
        n = px.size
        if persp:
            O = np.zeros((3,n))
            D = np.stack([(px.ravel()-w/2)/persp, -(py.ravel()-h/2)/persp, -np.ones(n)])
        else:
            O = np.stack([(px.ravel()-origin[0])/scale, (origin[1]-py.ravel())/scale, np.full(n, 10.0)])
            D = np.zeros((3,n)); D[2] = -1
        o = M.T @ (O - cc[:,None]); d = M.T @ D
        if kind == 'e':
            o2, d2 = o/s[:,None], d/s[:,None]
            A = (d2*d2).sum(0); B = 2*(o2*d2).sum(0); C = (o2*o2).sum(0)-1
            disc = B*B-4*A*C; hit = disc >= 0
            if not hit.any(): continue
            t = (-B-np.sqrt(np.where(hit, disc, 0)))/(2*A)
            p = o + d*t
            nl = p/(s[:,None]**2)
        else:
            d = np.where(np.abs(d) < 1e-9, 1e-9, d)
            t1 = (-s[:,None]-o)/d; t2 = (s[:,None]-o)/d
            lo = np.minimum(t1,t2); hi = np.maximum(t1,t2)
            t = lo.max(0); hit = t <= hi.min(0)
            if not hit.any(): continue
            p = o + d*t
            ax = lo.argmax(0); nl = np.zeros((3,n))
            nl[ax, np.arange(n)] = -np.sign(d[ax, np.arange(n)])
        z = O[2] + D[2]*t
        zz = z.reshape(y1-y0, x1-x0); hm = hit.reshape(zz.shape)
        win = hm & (zz > zbuf[y0:y1, x0:x1])
        if not win.any(): continue
        nc = (M @ nl); nc /= (np.linalg.norm(nc, axis=0) + 1e-9)
        cell = np.floor(p/0.035)
        g = _hash(cell[0], cell[1], cell[2]).reshape(zz.shape)
        zbuf[y0:y1, x0:x1][win] = zz[win]
        nbuf[y0:y1, x0:x1][win] = nc.T.reshape(y1-y0, x1-x0, 3)[win]
        mbuf[y0:y1, x0:x1][win] = names.index(mat)
        gbuf[y0:y1, x0:x1][win] = g[win]
    mbuf[0,:] = mbuf[-1,:] = mbuf[:,0] = mbuf[:,-1] = -1
    solid = mbuf >= 0
    ndl = (nbuf @ LIGHT)
    inten = np.clip(ndl, 0, 1)*0.82 + 0.16 + 0.08*nbuf[..., 1]
    level = np.digitize(inten, [0.24, 0.43, 0.74, 0.91])
    for i, name in enumerate(names):
        g = GRAIN.get(name.split('_')[0], 0)
        if g:
            sel = mbuf == i
            level[sel & (gbuf < g/2)] -= 1
            level[sel & (gbuf > 1-g/2)] += 1
    # contact occlusion and interior lines from depth steps
    for dy, dx in ((0,1),(0,-1),(1,0),(-1,0)):
        zs = np.roll(zbuf, (dy,dx), (0,1))
        step = solid & (zs - zbuf > 0.075)
        if part_lines: level[step] -= 2
    level = np.clip(level, 0, 4)
    for i, name in enumerate(names):
        if 'glow' in name:  # emissive: never falls into shadow
            sel = mbuf == i
            level[sel] = np.where(inten[sel] > 0.35, 4, 3)
    table = np.array([mats[n] for n in names])  # (mats, 5, 3)
    rgb = np.zeros((h, w, 3))
    rgb[solid] = table[mbuf[solid], level[solid]]
    rim = solid & (nbuf[..., 0] > 0.55) & (nbuf[..., 2] < 0.6) & (ndl < 0.15)
    rgb[rim] = rgb[rim]*0.55 + v(120, 160, 215)*0.45
    alpha = np.where(solid, 255, 0)
    for name in mark:  # alpha 250 tags pixels the runtime keeps above the held weapon
        alpha[mbuf == names.index(name)] = 250
    out = np.dstack([rgb, alpha])
    # selective outline: tinted by the neighbouring material, never pure black
    for dy, dx in ((0,1),(0,-1),(1,0),(-1,0)):
        ns = np.roll(solid, (dy,dx), (0,1)); nm = np.roll(mbuf, (dy,dx), (0,1))
        edge = ~solid & ns & (out[..., 3] == 0)
        if edge.any():
            out[edge, :3] = table[nm[edge], 0]*0.55
            out[edge, 3] = 255
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), 'RGBA')
