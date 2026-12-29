"""Foliage painter, 3D-baked props, tileable surface textures, HUD icons,
first-person weapon frames. All original, all generated from this file."""
import os, math
import numpy as np
from PIL import Image, ImageDraw
from render3d import *

A = os.path.join(os.path.dirname(__file__), '../../assets')
ENV, TEX, ICO, VM = A+'/sprites/environment', A+'/textures', A+'/icons', A+'/sprites/viewmodel'

def outline(a, k=0.5):
    solid = a[..., 3] > 0; out = a.copy()
    for dy, dx in ((0,1),(0,-1),(1,0),(-1,0)):
        ns = np.roll(solid,(dy,dx),(0,1)); src = np.roll(a,(dy,dx),(0,1))
        e = ~solid & ns & (out[...,3] == 0)
        out[e, :3] = (src[e, :3]*k).astype(np.uint8); out[e, 3] = 255
    return out

LEAF = [((0,0),(1,0),(1,1),(2,1),(0,1),(-1,1),(1,2)), ((0,0),(-1,0),(0,1),(1,1),(1,0),(0,-1)),
        ((0,0),(1,-1),(2,-1),(1,0),(0,1),(-1,1)), ((0,0),(1,0),(0,1),(-1,0),(0,-1),(2,0))]

def stamp(a, x, y, col, shape):
    h, w = a.shape[:2]
    for dx, dy in shape:
        X, Y = x+dx, y+dy
        if 1 <= X < w-1 and 1 <= Y < h-1: a[Y, X] = (*col, 255)

def canopy(a, rng, clumps, shades, density=0.20):
    for cx, cy, r, z in sorted(clumps, key=lambda c: c[3]):
        for _ in range(int(r*r*density)):
            ang, rad = rng.uniform(0, 6.283), math.sqrt(rng.uniform(0, 1))*r
            x, y = cx+math.cos(ang)*rad, cy+math.sin(ang)*rad*0.82
            nx, ny = (x-cx)/r, (y-cy)/(r*0.82)
            nz = math.sqrt(max(0, 1-nx*nx-ny*ny))
            l = -0.45*nx - 0.70*ny + 0.45*nz + z*0.12 + rng.normal(0, 0.14)
            lv = int(np.digitize(l, [-0.15, 0.2, 0.52, 0.82]))
            stamp(a, int(x), int(y), shades[lv], LEAF[rng.integers(4)])

def trunk(a, rng, x0, y0, x1, y1, w0, w1, shades, birch=False):
    n = int(abs(y0-y1))+1
    for i in range(n+1):
        t = i/n; y = int(y0+(y1-y0)*t); cx = x0+(x1-x0)*t + math.sin(t*5)*1.5
        w = w0+(w1-w0)*t + (max(0, 0.08-t)*w0*9)
        for x in range(int(cx-w/2), int(cx+w/2)+1):
            u = (x-cx)/max(w,1)+0.5
            lv = 3 if u < 0.22 else 2 if u < 0.52 else 1 if u < 0.80 else 0
            streak = math.sin(x*1.9 + math.sin(y*0.07+x)*2.2)
            if streak > 0.7: lv -= 1
            elif streak < -0.85: lv += 1
            col = shades[max(0, min(4, lv))]
            if birch and math.sin(y*0.41+ (x//5)*2.7) > 0.93: col = (58,48,52)
            if 0 <= x < a.shape[1] and 0 <= y < a.shape[0]: a[y, x] = (*col, 255)

def oak(seed, hexleaf, birch=False):
    rng = np.random.default_rng(seed); a = np.zeros((384,256,4), np.uint8)
    bark = ramp('cfc8b8' if birch else '6e4a34'); leaf = ramp(hexleaf)
    trunk(a, rng, 128, 382, 126, 150, 18 if birch else 30, 8 if birch else 13, bark, birch)
    for bx, by, sy in ((66,150,262),(196,160,240),(92,96,200),(170,100,190),(128,70,170)):
        trunk(a, rng, 127, sy, bx, by, 8 if birch else 11, 3, bark, birch)
    if birch:
        cl = [(128,66,44,1),(94,112,40,0),(166,118,42,0.5),(122,140,48,2),(86,178,34,1),(170,184,36,1),(130,96,40,-1)]
    else:
        cl = [(128,92,62,0),(72,136,52,0.5),(186,132,54,0.2),(130,62,44,1),(96,108,46,-1),(168,86,44,-1),
              (108,180,52,2),(174,190,46,1.5),(56,188,34,1),(204,178,32,1),(134,140,56,1)]
    canopy(a, rng, cl, leaf)
    return outline(a, 0.55)

def pine(seed, hexleaf, snow=False):
    rng = np.random.default_rng(seed); a = np.zeros((384,256,4), np.uint8)
    trunk(a, rng, 128, 382, 128, 60, 22, 4, ramp('5c3d30'))
    leaf = ramp(hexleaf); white = ramp('dfe8f4')
    tiers = 11
    for i in range(tiers-1, -1, -1):
        t = i/(tiers-1); y = 34 + t*270; half = 14 + t*92 + rng.uniform(-6, 6); hgt = 34 + t*26
        for _ in range(int(half*hgt*0.20)):
            u = rng.uniform(-1, 1); vv = rng.uniform(0, 1)
            edge = (1-abs(u)**1.4)
            x = 128 + u*half + rng.uniform(-2,2)
            yy = y - hgt*0.55*edge + vv*hgt*0.55*edge + abs(u)*hgt*0.42
            l = 0.62 - vv*0.9 - u*0.35 + rng.normal(0, 0.16)
            lv = int(np.digitize(l, [-0.2, 0.12, 0.45, 0.75]))
            d = 1 if u > 0 else -1
            col = white[max(2,lv)] if snow and vv < 0.22 else leaf[lv]
            stamp(a, int(x), int(yy), col, ((0,0),(d,0),(d,1),(2*d,1),(2*d,2),(0,1)))
    return outline(a, 0.55)

def dead_tree(seed):
    rng = np.random.default_rng(seed); a = np.zeros((384,256,4), np.uint8); bark = ramp('7a6a62')
    trunk(a, rng, 128, 382, 136, 90, 28, 8, bark)
    def br(x, y, ang, ln, w):
        if ln < 14: return
        ex, ey = x+math.cos(ang)*ln, y-math.sin(ang)*ln
        if ey > y: ey = y-4
        trunk(a, rng, x, y, ex, ey, w, w*0.55, bark)
        br(ex, ey, ang+rng.uniform(0.25,0.7), ln*0.66, w*0.55); br(ex, ey, ang-rng.uniform(0.25,0.7), ln*0.66, w*0.55)
    for y, ang in ((230,2.4),(200,0.7),(150,2.1),(128,0.95),(96,1.75)):
        br(129+(382-y)/292*7, y, ang, rng.uniform(48,66), 9)
    return outline(a, 0.6)

def blades(seed, n, hmin, hmax, hexcol, spread, flower=None, size=128):
    rng = np.random.default_rng(seed); a = np.zeros((size,size,4), np.uint8); g = ramp(hexcol)
    items = sorted([(rng.uniform(0,1), size/2+rng.normal(0,spread), rng.uniform(hmin,hmax), rng.uniform(-0.55,0.55)) for _ in range(n)])
    for z, x, h, bend in items:
        for i in range(int(h)):
            t = i/h; X = int(x + bend*h*t*t); Y = int(size-2-i)
            lv = int(np.clip(round(t*2.6 + z*1.4), 0, 4))
            for dx in range(2 if t < 0.55 else 1):
                if 1 <= X+dx < size-1 and 1 <= Y: a[Y, X+dx] = (*g[lv], 255)
    if flower:
        f = ramp(flower)
        for z, x, h, bend in items[-9:]:
            X, Y = int(x+bend*h), int(size-2-h)
            for dx,dy,l in ((0,-2,4),(0,-1,3),(-2,0,2),(-1,0,3),(1,0,2),(2,0,1),(0,1,2),(0,2,1),(-1,-1,3),(1,1,1),(1,-1,2),(-1,1,2)):
                if 0 <= X+dx < size and 0 <= Y+dy < size: a[Y+dy, X+dx] = (*f[l], 255)
            a[Y, X] = (250, 214, 90, 255)
    return outline(a, 0.6)

def bush(seed, hexleaf, berries=False):
    rng = np.random.default_rng(seed); a = np.zeros((128,128,4), np.uint8)
    canopy(a, rng, [(40,96,28,0),(88,94,30,0),(64,78,32,-1),(62,104,28,2),(30,108,18,1),(100,108,19,1)], ramp(hexleaf), 0.26)
    if berries:
        red = ramp('c23b4e')
        for _ in range(26):
            x, y = int(rng.uniform(24,104)), int(rng.uniform(70,112))
            if a[y,x,3]: stamp(a, x, y, red[int(rng.integers(2,4))], ((0,0),(1,0),(0,1),(1,1)))
    return outline(a, 0.55)

def rock(seed, moss=True):
    rng = np.random.default_rng(seed); m = Model()
    for i in range(6):
        c = v(rng.uniform(-0.45,0.45), rng.uniform(0.05,0.35), rng.uniform(-0.25,0.25))
        s = v(rng.uniform(0.2,0.5), rng.uniform(0.18,0.4), rng.uniform(0.2,0.4))
        R = ry(rng.uniform(0,3)) @ rz(rng.uniform(-0.5,0.5))
        m.box(c, s*0.66, 'rock', R) if i % 2 else m.ell(c, s, 'rock', R)
    if moss:
        for i in range(9):
            m.ell(v(rng.uniform(-0.5,0.3), rng.uniform(0.36,0.52), rng.uniform(-0.1,0.35)), (0.14,0.05,0.11), 'hair_moss')
    return render(m, {'rock': ramp('7d8088'), 'hair_moss': ramp('5d7a35')}, 128, 128, view=rx(0.24), scale=62, origin=(64,121), part_lines=False)

def stump_log():
    m = Model()
    m.limb(v(-0.75,0.19,0.05), v(0.65,0.19,-0.05), 0.20, 0.18, 'bark', 0.03)
    m.ell(v(0.66,0.19,-0.05), (0.07,0.17,0.17), 'wood'); m.ell(v(0.70,0.19,-0.05), (0.05,0.10,0.10), 'cloth_ring')
    m.limb(v(-0.35,0.3,0), v(-0.5,0.55,0.1), 0.06, 0.03, 'bark')
    for x in (-0.4,0.0,0.2): m.ell(v(x,0.37,0.02), (0.16,0.04,0.14), 'hair_moss')
    mats = {'bark': ramp('6e4a34'), 'wood': ramp('c4995f'), 'cloth_ring': ramp('9a7246'), 'hair_moss': ramp('5d7a35')}
    return render(m, mats, 128, 128, view=rx(0.24)@ry(0.3), scale=62, origin=(64,116), part_lines=False)

# ---------- tileable textures ----------
def pnoise(rng, size, cells):
    g = rng.random((cells,cells)); x = np.arange(size)*cells/size
    i = x.astype(int); f = x-i; f = f*f*(3-2*f); j = (i+1) % cells
    top = g[i][:, i]*(1-f) + g[i][:, j]*f
    bot = g[j][:, i]*(1-f) + g[j][:, j]*f
    return top*(1-f[:,None]) + bot*f[:,None]

def fbm(rng, size=128, base=4):
    return (pnoise(rng,size,base)*0.55 + pnoise(rng,size,base*2)*0.3 + pnoise(rng,size,base*6)*0.15)

def pal(idx, hexes):
    t = np.array([[int(h[i:i+2],16) for i in (0,2,4)] for h in hexes], np.uint8)
    return t[np.clip(idx, 0, len(hexes)-1)]

def save_tex(name, rgb): Image.fromarray(rgb, 'RGB').save(f'{TEX}/{name}.png')

def strokes(rng, idx, count, length, delta):
    s = idx.shape[0]
    for _ in range(count):
        x, y = rng.integers(s), rng.integers(s); d = rng.choice((-1,0,1))
        for k in range(rng.integers(2, length)):
            idx[(y-k) % s, (x + (d*k)//3) % s] += delta

def pebbles(rng, rgb, count, hexes):
    s = rgb.shape[0]; t = [tuple(int(h[i:i+2],16) for i in (0,2,4)) for h in hexes]
    for _ in range(count):
        x, y = rng.integers(s), rng.integers(s); r = rng.integers(1,3)
        for dy in range(-r, r+1):
            for dx in range(-r-1, r+2):
                if dx*dx/((r+1)**2) + dy*dy/(r*r) <= 1:
                    rgb[(y+dy)%s, (x+dx)%s] = t[2 if dy < 0 else 0 if dy > 0 else 1]

def textures():
    rng = np.random.default_rng(7); S = 128
    idx = np.digitize(fbm(rng), [0.38,0.5,0.62]) + 1
    strokes(rng, idx, 420, 6, 1); strokes(rng, idx, 300, 5, -1)
    save_tex('grass', pal(idx, ['31502f','3d6134','4a7239','5b833d','6f9645','88a94f']))
    idx = np.digitize(fbm(rng), [0.36,0.5,0.64]); rgb = pal(idx, ['5e4332','6f503a','7e5d42','8d6b4b'])
    pebbles(rng, rgb, 90, ['4c3830','8c7a6a','ab9a86']); save_tex('dirt', rgb)
    idx = np.digitize(fbm(rng), [0.4,0.52,0.64]); rgb = pal(idx, ['33392a','41422d','4f4a30','5c5434'])
    pebbles(rng, rgb, 240, ['5a3d28','7c5a32','9a7538']); save_tex('forest', rgb)
    idx = np.digitize(fbm(rng, base=8), [0.4,0.5,0.6]); rgb = pal(idx, ['35353d','3e3e46','46464e','505058'])
    pebbles(rng, rgb, 130, ['2e2e36','4a4a52','65656c'])
    for _ in range(5):
        x, y = rng.integers(S), rng.integers(S)
        for k in range(46): x = (x + rng.integers(-1,2)) % S; y = (y+1) % S; rgb[y, x] = (30,30,38)
    save_tex('asphalt', rgb)
    for name, plank, hexes, round_ in (('logwall', 32, ['35231f','4f3327','6b4530','835839','9a6c44'], True),
                             ('planks', 21, ['3f2b25','5d412f','75543a','8b6845','a07c52'], False)):
        y = np.arange(S)%plank/plank; y = np.repeat(y[:,None], S, 1)
        l = np.sin(y*math.pi)*3.0 + 0.6 - y*0.8 if round_ else np.full((S,S), 2.4)
        grain = np.repeat(np.repeat(rng.random((S, S//8)), 8, 1), 1, 0)
        idx = np.clip(np.round(l + (grain>0.80)*-0.9 + (grain<0.10)*0.8), 0, 4).astype(int)
        idx[(np.arange(S)%plank) < 2] = 0
        for row in range(S//plank+1):
            x = rng.integers(S); idx[row*plank:(row+1)*plank, x:x+2] = 0
        save_tex(name, pal(idx, hexes))
    idx = np.full((S,S), 2)
    for row in range(8):
        off = rng.integers(16)
        for col in range(8):
            x0 = col*16+off; lv = rng.integers(1,4)
            xs = np.arange(x0, x0+16)%S
            idx[row*16:row*16+16, xs] = lv
            idx[row*16:row*16+16, x0%S] = 0; idx[row*16+13:row*16+16, xs] = 0; idx[row*16, xs] = np.minimum(lv+1,4)
    save_tex('shingles', pal(idx, ['2b222a','48323a','5f3f43','74504c','8c6458']))
    rgb = pal(np.full((S,S),0), ['403c44'])
    for row in range(5):
        x = 0
        while x < S:
            w = int(rng.integers(18,34)); lv = int(rng.integers(1,4)); w = min(w, S-x)
            idx = np.full((23, max(1,w-2)), lv); idx[:3] += 1; idx[-4:] -= 1
            idx += (rng.random(idx.shape) > 0.9).astype(int)
            rgb[row*26:row*26+23, x:x+max(1,w-2)] = pal(idx, ['4a454e','615c64','77727a','8d888c','a29d9c']); x += w
    save_tex('stone', rgb)
    n = fbm(rng); idx = np.digitize(fbm(rng, base=8), [0.4,0.55]) + 1
    rgb = pal(idx, ['35606a','41727a','4f8589','63999a'])
    rust = n > 0.56; rgb[rust] = pal(np.digitize(fbm(rng,base=16)[rust], [0.45,0.55]), ['6b3a2a','8c4a2c','a8632f'])
    save_tex('rustpaint', rgb)
    idx = np.digitize(fbm(rng, base=8), [0.45,0.55]) + 1
    save_tex('metal', pal(idx, ['3a3d46','50545e','666a74','7d818a']))
    im = Image.new('RGB', (S,S), (140,100,62)); d = ImageDraw.Draw(im)
    for y in range(0,S,18): d.line([(0,y),(S,y)], (92,62,42), 2); d.line([(0,y+2),(S,y+2)], (166,124,78))
    for box in ([0,0,S-1,13],[0,S-14,S-1,S-1],[0,0,13,S-1],[S-14,0,S-1,S-1]):
        d.rectangle(box, (110,76,48), (56,38,32), 2)
    d.line([(14,14),(S-15,S-15)], (56,38,32), 16); d.line([(14,14),(S-15,S-15)], (120,84,52), 12)
    for x in (6,S-7):
        for y in (6,S-7): d.ellipse([x-2,y-2,x+2,y+2], (190,190,200), (50,50,60))
    im.save(f'{TEX}/crate.png')
    idx = np.digitize(fbm(rng, base=8), [0.45,0.55]) + 1
    save_tex('cloth', pal(idx, ['5a2f38','74393f','8c4744','a2574a']))

# ---------- HUD icons (32x32, scaled up with nearest filtering) ----------
def icons():
    W = (244,236,220,255)
    def new(): im = Image.new('RGBA',(32,32)); return im, ImageDraw.Draw(im)
    def save(n, im): Image.fromarray(outline(np.array(im), 0.15)).save(f'{ICO}/{n}.png')
    im,d = new(); d.ellipse([7,7,24,24], outline=W, width=2)
    for l in ([(16,3),(16,11)],[(16,21),(16,28)],[(3,16),(11,16)],[(21,16),(28,16)]): d.line(l, W, 2)
    save('fire', im)
    im,d = new(); d.ellipse([4,4,27,27], outline=W, width=2); d.ellipse([12,12,19,19], W); save('aim', im)
    im,d = new(); d.arc([6,6,26,26], 30, 320, W, 3); d.polygon([(20,3),(28,9),(19,13)], W); save('reload', im)
    im,d = new(); d.polygon([(16,4),(27,16),(20,16),(20,27),(12,27),(12,16),(5,16)], W); save('jump', im)
    im,d = new(); d.polygon([(16,27),(27,15),(20,15),(20,4),(12,4),(12,15),(5,15)], W); save('crouch', im)
    im,d = new()
    for x in (6,16): d.line([(x,6),(x+9,16),(x,26)], W, 4)
    save('sprint', im)
    im,d = new(); d.rounded_rectangle([10,13,24,27], 4, W)
    for x,y in ((10,7),(14,4),(18,5),(22,8)): d.rounded_rectangle([x,y,x+2,18], 1, W)
    d.line([(5,15),(11,21)], W, 4); save('interact', im)
    im,d = new(); d.line([(6,28),(21,9)], (190,135,78,255), 4); d.polygon([(13,6),(19,2),(29,10),(28,19),(22,18),(20,12)], W); save('melee', im)
    im,d = new(); d.polygon([(3,16),(10,9),(22,9),(29,16),(22,23),(10,23)], outline=W, width=2); d.ellipse([12,12,20,20], W); save('camera', im)
    im,d = new()
    d.line([(5,10),(24,10)], W, 2); d.polygon([(22,5),(28,10),(22,15)], W)
    d.line([(8,22),(27,22)], W, 2); d.polygon([(10,17),(4,22),(10,27)], W); save('swap', im)
    im,d = new(); d.rectangle([9,7,13,25], W); d.rectangle([19,7,23,25], W); save('pause', im)

# ---------- first person viewmodel (perspective bake) ----------
def viewmodel():
    mats = {'cloth_j': ramp('b4532f'), 'cloth_j2': ramp('82391f'), 'skin': ramp('d9996c'), 'gear': ramp('4a3b32'),
            'dark': ramp('35323f'), 'metal': ramp('8d96a3'), 'wood': ramp('9a6a3a'),
            'flash': [(255,170,50),(255,200,70),(255,222,100),(255,240,170),(255,255,230)]}
    def arm(m, elbow, hand):
        m.limb(elbow, hand, 0.052, 0.034, 'cloth_j', 0.012)
        d = norm(hand-elbow); m.limb(hand-d*0.035, hand-d*0.012, 0.038, 0.038, 'cloth_j2', 0.008)
        m.ell(hand+d*0.012, (0.030,0.029,0.036), 'gear')
        m.limb(hand+v(-0.026,0.004,-0.004), hand+v(-0.020,0.032,-0.055), 0.012, 0.009, 'skin', 0.006)
        for k in range(3): m.limb(hand+v(-0.022,-0.02+k*0.018,-0.02), hand+v(0.022,-0.018+k*0.018,-0.035), 0.0095, 0.0095, 'skin', 0.006)
    def pistol(m, p, R, mag=True, flash=False):
        P = lambda *a: p + R @ v(*a)
        m.box(P(0,0.030,-0.055), (0.019,0.020,0.105), 'dark', R)
        m.box(P(0,0.053,-0.055), (0.014,0.006,0.100), 'metal', R)
        m.box(P(0,0.066,-0.150), (0.003,0.007,0.005), 'metal', R)
        for sx in (-0.009,0.009): m.box(P(sx,0.065,0.035), (0.004,0.007,0.006), 'metal', R)
        m.box(P(0,-0.028,0.015), (0.017,0.050,0.025), 'gear', R @ rx(-0.2))
        if flash:
            m.ell(P(0,0.04,-0.20), (0.035,0.035,0.05), 'flash')
            for dx,dy in ((0.06,0.0),(-0.055,0.01),(0,0.06),(0.035,0.035),(-0.035,0.04)):
                m.limb(P(0,0.04,-0.19), P(dx,0.04+dy,-0.21), 0.016, 0.004, 'flash', 0.008)
    def bake(m, name):
        return render(m, mats, 240, 160, persp=225.0, part_lines=False)
    def gun_frame(off=v(0,0,0), tilt=0.0, flash=False, lhand=None, mag=False):
        m = Model(); base = v(0.070,-0.078,-0.50)+off; R = ry(0.17) @ rx(tilt)
        pistol(m, base, R, flash=flash)
        arm(m, v(0.27,-0.30,-0.36)+off, base+R@v(0.012,-0.035,0.045))
        lh = base+v(-0.030,-0.062,0.015) if lhand is None else lhand
        arm(m, v(-0.24,-0.30,-0.36)+off*0.5, lh)
        if mag: m.box(lh+v(0.015,0.05,-0.02), (0.014,0.048,0.022), 'dark', rz(-0.2))
        return bake(m, 'pistol')
    idle = [gun_frame()]
    shoot = [gun_frame(), gun_frame(v(0,0.022,0.055), 0.20, True), gun_frame(v(0,0.014,0.038), 0.13), gun_frame(v(0,0.004,0.012), 0.04)]
    up = v(-0.02,0.03,0.02)
    reload = [gun_frame(up, 0.15), gun_frame(up, 0.35, lhand=v(-0.08,-0.17,-0.42)), gun_frame(up, 0.42, lhand=v(-0.16,-0.28,-0.42)),
              gun_frame(up, 0.42, lhand=v(-0.11,-0.21,-0.43), mag=True), gun_frame(up, 0.42, lhand=v(-0.01,-0.13,-0.47), mag=True),
              gun_frame(up, 0.35, lhand=v(0.04,-0.11,-0.48), mag=True), gun_frame(up, 0.20, lhand=v(0.04,-0.08,-0.50)), gun_frame(v(0,0.0,0))]
    def hatchet(hand, d):
        m = Model(); d = norm(d); end = hand + d*0.27
        m.limb(hand-d*0.10, end, 0.017, 0.017, 'wood', 0.009)
        fwd = norm(np.cross(d, v(1,0,0.15))); R = np.column_stack([norm(np.cross(d,fwd)), d, fwd])
        m.box(end-d*0.02-fwd*0.045, (0.013,0.036,0.055), 'dark', R); m.box(end-d*0.02-fwd*0.108, (0.007,0.052,0.012), 'metal', R)
        arm(m, hand+v(0.17,-0.22,0.14), hand)
        return bake(m, 'hatchet')
    melee = [hatchet(v(0.17,-0.12,-0.55), v(-0.15,1,-0.15)), hatchet(v(0.22,-0.04,-0.50), v(0.25,1,0.25)),
             hatchet(v(0.17,0.00,-0.55), v(0.0,1,-0.35)), hatchet(v(0.02,-0.07,-0.62), v(-0.45,0.55,-0.85)),
             hatchet(v(-0.09,-0.14,-0.60), v(-0.8,0.1,-0.65)), hatchet(v(0.09,-0.13,-0.57), v(-0.35,0.85,-0.3))]
    for name, frames in (('pistol_idle',idle),('pistol_shoot',shoot),('pistol_reload',reload),('hatchet',melee)):
        s = Image.new('RGBA', (240*len(frames), 160))
        for i,f in enumerate(frames): s.paste(f, (i*240, 0))
        s.save(f'{VM}/{name}.png')

if __name__ == '__main__':
    def S(n, a): (a if isinstance(a, Image.Image) else Image.fromarray(a)).save(f'{ENV}/{n}.png')
    S('oak_a', oak(1,'5c8a35')); S('oak_b', oak(5,'c2842f')); S('birch', oak(9,'9aa53c', True))
    S('pine_a', pine(2,'2f6a48')); S('pine_b', pine(3,'3d7244')); S('dead', dead_tree(4))
    S('bush_a', bush(11,'4f7f38')); S('bush_b', bush(12,'3f6b3c', True))
    for i,(c,h) in enumerate((('6f9a40',44),('87a548',34),('5f8c46',56))): S(f'grass_{i}', blades(20+i, 70, h*0.4, h, c, 14))
    S('flower_white', blades(30, 30, 14, 34, '6a9440', 11, 'e8e4f4')); S('flower_blue', blades(31, 30, 14, 36, '5f8c46', 11, '6a84e0'))
    S('flower_red', blades(32, 30, 14, 32, '6a9440', 10, 'd9483b')); S('reeds', blades(40, 55, 50, 100, '7d8a44', 16))
    for i in range(3): S(f'rock_{i}', rock(50+i, i < 2))
    S('log', stump_log())
    textures(); icons(); viewmodel()
    print('environment done')
