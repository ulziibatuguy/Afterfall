"""Wall and floor textures for towns, the city and the Undercroft (128x128, 64 px/m)."""
import numpy as np
from PIL import Image
from environment import fbm, pal, save_tex, pebbles

S = 128
rng = np.random.default_rng(23)

def blocks(bw, bh, mortar, shades, gap=2, jitter=True):
    rgb = pal(np.zeros((S,S), int), [mortar])
    for row in range(S//bh):
        off = (row % 2) * bw//2 + (int(rng.integers(0, 4)) if jitter else 0)
        for col in range(S//bw):
            lv = int(rng.integers(1, len(shades)-1))
            tile = np.full((bh-gap, bw-gap), lv); tile[:2] += 1; tile[-2:] -= 1
            tile += (rng.random(tile.shape) > 0.93).astype(int) - (rng.random(tile.shape) > 0.93).astype(int)
            xs = (np.arange(bw-gap) + col*bw + off) % S
            rgb[row*bh:row*bh+bh-gap, xs] = pal(np.clip(tile, 0, len(shades)-1), shades)
    return rgb

def cracks(rgb, n, col):
    for _ in range(n):
        x, y = rng.integers(S), rng.integers(S)
        for _k in range(int(rng.integers(12, 40))):
            x = (x + rng.integers(-1, 2)) % S; y = (y + rng.integers(0, 2)) % S; rgb[y, x] = col
    return rgb

save_tex('brick', blocks(32, 16, '5a4a48', ['6a2f2c','84382f','9c4636','b25a40','c46e4c']))
idx = np.digitize(fbm(rng, base=8), [0.42,0.58]) + 1
save_tex('plaster', cracks(pal(idx, ['a89c88','c4b79e','d2c6ac','ded3ba','e8deC6']), 7, (122,110,98)))
idx = np.digitize(fbm(rng, base=8), [0.4,0.5,0.6]) + 1
rgb = pal(idx, ['4a4a52','66676e','74757b','808188','8e8f94']); rgb[::64] = (60,60,68); rgb[:, ::64] = (60,60,68)
pebbles(rng, rgb, 110, ['55565e','94959a','a6a7ac']); save_tex('concrete', cracks(rgb, 9, (52,52,60)))

def facade(name, wall, lit_chance):
    idx = np.digitize(fbm(rng, base=8), [0.45,0.55]) + 1
    rgb = pal(idx, wall)
    for by in (10, 74):
        for bx in (10, 52, 94):
            rgb[by-4:by+46, bx-4:bx+28] = pal(np.full((50,32), 1), wall)[:]
            rgb[by:by+40, bx:bx+24] = (36,38,56)
            if rng.random() < lit_chance: rgb[by:by+40, bx:bx+24] = (232,176,92)
            else:
                for k in range(14): rgb[by+6+k, bx+3+k//2:bx+7+k//2] = (86,96,128)
                if rng.random() < 0.5:  # broken glass
                    for k in range(18): rgb[by+38-k, bx+22-k:bx+24] = (14,12,22)
            rgb[by:by+40, bx+11:bx+13] = (120,110,100); rgb[by+18:by+20, bx:bx+24] = (120,110,100)
            rgb[by+40:by+44, bx-3:bx+27] = (150,142,130); rgb[by+44:by+46, bx-3:bx+27] = (52,48,58)
    save_tex(name, rgb)
facade('facade', ['4e4650','6a5c60','7c6a68','8a7870','988478'], 0.12)
facade('facade_b', ['3a4450','4c5a68','5a6a78','687886','788894'], 0.10)

save_tex('dfloor', cracks(blocks(32, 32, '15121c', ['2a2632','34303e','3e3a4a','4a4556','565062']), 8, (16,14,22)))
save_tex('dwall', cracks(blocks(42, 25, '191420', ['302a3c','40384c','4e455a','5c5268','6c6078']), 6, (20,16,28)))
bone = cracks(blocks(32, 25, '1c1512', ['2e2420','3a2e28','463830','544438','625040']), 5, (20,14,12))
for _ in range(26):
    x, y = int(rng.integers(4, S-20)), int(rng.integers(4, S-8))
    ln = int(rng.integers(8, 18))
    bone[y:y+3, x:x+ln] = (196,184,156); bone[y+3:y+4, x:x+ln] = (110,98,82)
    for ex in (x-2, x+ln): bone[y-1:y+4, ex:ex+3] = (212,202,174)
for _ in range(5):
    x, y = int(rng.integers(6, S-18)), int(rng.integers(6, S-18))
    bone[y:y+9, x:x+11] = (206,196,168); bone[y+9:y+12, x+2:x+9] = (170,160,136)
    bone[y+3:y+6, x+2:x+4] = bone[y+3:y+6, x+7:x+9] = (24,16,14)
save_tex('bonewall', bone)
idx = np.digitize(fbm(rng, base=8), [0.42,0.56]) + 1
cry = pal(idx, ['101422','1a2036','222a46','2c3658','384468'])
for _ in range(34):
    x, y = int(rng.integers(8, S-8)), int(rng.integers(20, S-4)); h = int(rng.integers(8, 20))
    col = [(92,220,240),(160,130,250),(90,160,250)][int(rng.integers(3))]
    for k in range(h):
        w = max(0, (h-k)//4)
        cry[y-k, x-w:x+w+1] = col; cry[y-k, x-w:x] = tuple(int(c*0.6) for c in col); cry[y-k, x] = tuple(min(255, c+70) for c in col)
save_tex('crystalwall', cry)
idx = np.digitize(fbm(rng, base=4), [0.45,0.55]) + 1
ch = pal(idx, ['120818','1e0e2a','2a1438','361a46','442256'])
for _ in range(9):
    x, y = int(rng.integers(S)), int(rng.integers(S))
    for k in range(70):
        x = (x + rng.integers(-1, 2)) % S; y = (y + 1) % S
        ch[y, x] = (220,80,200); ch[y, (x+1) % S] = (120,40,130)
for _ in range(6):
    x, y = int(rng.integers(6, S-16)), int(rng.integers(6, S-20))
    ch[y+1:y+13, x+1:x+9] = (188,176,170); ch[y:y+14, x+3:x+7] = (188,176,170)
    ch[y+4:y+7, x+2:x+4] = ch[y+4:y+7, x+6:x+8] = (20,6,24); ch[y+9:y+12, x+4:x+6] = (20,6,24)
save_tex('choirwall', ch)
idx = np.digitize(fbm(rng), [0.36,0.5,0.64])
rgb = pal(idx, ['4a4448','585256','666064','746e70']); pebbles(rng, rgb, 220, ['3a343c','847c7a','968c86']); save_tex('rubble', rgb)
print('textures2 done')
