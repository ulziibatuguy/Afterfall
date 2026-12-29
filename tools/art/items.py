"""Inventory icons (48x48) for materials, ammo, food, gear and quest objects."""
import os
import numpy as np
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), '../../assets/icons/items')
INK = (30, 22, 40, 255)

def shade(c, k):
    c = tuple(int(c[i:i+2], 16) for i in (0, 2, 4))
    return tuple(int(max(0, min(255, v*k + (18 if k > 1 else 0)))) for v in c) + (255,)

def finish(im, name):
    a = np.array(im); a[0,:] = a[-1,:] = a[:,0] = a[:,-1] = 0; solid = a[..., 3] > 0
    for dy, dx in ((0,1),(0,-1),(1,0),(-1,0)):
        edge = ~solid & np.roll(solid, (dy,dx), (0,1))
        a[edge] = INK
    Image.fromarray(a).save(f'{OUT}/{name}.png', optimize=True)

def draw(name, fn):
    im = Image.new('RGBA', (48, 48)); fn(ImageDraw.Draw(im)); finish(im, name)

def poly(d, pts, c, hi=True):
    d.polygon(pts, fill=shade(c, 1.0))
    if hi: d.line(pts[:2] , fill=shade(c, 1.35), width=2)

def orb(d, x, y, r, c):
    d.ellipse([x-r, y-r, x+r, y+r], fill=shade(c, 0.72))
    d.ellipse([x-r+2, y-r+1, x+r-3, y+r-4], fill=shade(c, 1.0))
    d.ellipse([x-r*0.55, y-r*0.6, x-r*0.1, y-r*0.15], fill=shade(c, 1.45))

def bar(d, a, b, w, c):
    d.line([a, b], fill=shade(c, 0.75), width=w)
    d.line([(a[0]-1, a[1]-1), (b[0]-1, b[1]-1)], fill=shade(c, 1.05), width=max(1, w//2))

def log(d):
    d.polygon([(6,28),(30,10),(42,22),(18,40)], fill=shade('7a5232', 1.0)); d.line([(8,29),(31,12)], fill=shade('7a5232', 1.35), width=3)
    d.line([(14,36),(38,19)], fill=shade('7a5232', 0.65), width=3)
    d.ellipse([6,26,20,42], fill=shade('c89a62', 1.0)); d.ellipse([10,30,16,38], outline=shade('c89a62', 0.6), width=1)
def plank(d):
    for i, y in enumerate((10, 20, 30)):
        d.polygon([(5,y+6),(38,y-2),(43,y+3),(10,y+11)], fill=shade('b08654', 1.0 - i*0.1)); d.line([(6,y+6),(38,y-1)], fill=shade('b08654', 1.3))
def stick(d): bar(d, (10,39), (37,9), 5, '96683c'); bar(d, (24,23), (18,18), 3, '96683c')
def stone(d): poly(d, [(8,30),(14,16),(28,10),(40,20),(39,34),(24,40),(12,38)], '8a8590'); d.line([(22,14),(26,26),(38,30)], fill=shade('8a8590', 0.7), width=2)
def ore(d):
    stone(d)
    for x, y in ((18,24),(29,20),(27,32),(14,32)): d.rectangle([x,y,x+4,y+3], fill=shade('d88a4a', 1.1))
def ingot(d):
    poly(d, [(8,24),(16,16),(42,16),(36,24)], 'c4ccd6'); poly(d, [(8,24),(36,24),(34,34),(10,34)], '98a2b0', False); poly(d, [(36,24),(42,16),(40,27),(34,34)], '7a8290', False)
def scrap(d):
    poly(d, [(8,18),(22,10),(26,22),(12,28)], '98a2b0'); poly(d, [(24,24),(40,18),(38,34),(28,36)], 'a8683c')
    d.ellipse([10,28,24,42], fill=shade('7a8290', 1.0)); d.ellipse([15,33,19,37], fill=INK)
def cloth(d):
    poly(d, [(8,14),(36,10),(42,34),(12,40)], 'c4b294'); d.line([(14,20),(36,17)], fill=shade('c4b294', 0.75), width=2); d.line([(16,30),(40,27)], fill=shade('c4b294', 0.75), width=2)
def rags(d): poly(d, [(8,16),(26,8),(30,20),(42,18),(34,40),(26,30),(14,42),(18,28)], '8a7a70')
def leather(d): poly(d, [(12,8),(22,14),(36,8),(34,20),(42,30),(32,32),(34,42),(22,36),(10,42),(14,28),(6,20),(16,18)], '9a6236')
def bone(d):
    bar(d, (13,35), (35,13), 6, 'ddd4bc')
    for x, y in ((10,33),(15,38),(33,10),(38,15)): orb(d, x, y, 5, 'ddd4bc')
def fang(d): poly(d, [(14,10),(30,12),(32,24),(24,40),(22,26),(14,20)], 'e8e0c8')
def chitin(d): d.pieslice([6,8,42,44], 180, 360, fill=shade('5a3858', 1.0)); d.arc([10,12,38,40], 190, 350, fill=shade('5a3858', 1.45), width=3); poly(d, [(6,26),(42,26),(30,38),(18,38)], '442840', False)
def powder(d):
    poly(d, [(12,18),(36,18),(40,40),(8,40)], '8a6a48'); d.rectangle([14,12,34,18], fill=shade('6a4a30', 1.0))
    for x, y in ((20,28),(24,32),(28,27),(23,24),(30,33),(17,34)): d.rectangle([x,y,x+2,y+2], fill=INK)
def herb(d):
    bar(d, (22,42), (25,18), 3, '4a7a34')
    for x, y, r in ((16,26,0),(32,22,1),(20,14,0),(30,12,1),(15,36,0)): d.ellipse([x-7,y-4,x+7,y+4], fill=shade('6fae44', 1.1 - r*0.2))
    orb(d, 26, 8, 4, 'e8e4f4')
def berry(d):
    for x, y in ((17,28),(30,30),(23,18),(33,19),(24,37)): orb(d, x, y, 7, 'c03848')
    poly(d, [(22,12),(32,4),(34,11)], '5a8a3a')
def meat_raw(d): d.ellipse([8,12,36,38], fill=shade('c0505a', 1.0)); d.arc([11,15,32,34], 150, 320, fill=shade('e8a8a0', 1.1), width=3); bar(d, (32,32), (40,40), 5, 'ddd4bc'); orb(d, 41, 41, 4, 'ddd4bc')
def meat_cooked(d): d.ellipse([8,12,36,38], fill=shade('8a4a26', 1.0)); d.arc([11,15,32,34], 150, 320, fill=shade('d8924a', 1.1), width=3); bar(d, (32,32), (40,40), 5, 'ddd4bc'); orb(d, 41, 41, 4, 'ddd4bc')
def water(d):
    d.rounded_rectangle([12,14,36,42], 6, fill=shade('5a7a6a', 1.0)); d.rectangle([19,7,29,14], fill=shade('7a8290', 1.0))
    d.rectangle([16,22,20,38], fill=shade('5a7a6a', 1.35)); d.ellipse([21,24,31,36], fill=shade('6ac0e8', 1.0))
def stew(d):
    d.pieslice([6,6,42,42], 0, 180, fill=shade('8a5a38', 1.0)); d.ellipse([6,19,42,30], fill=shade('a86a30', 1.0))
    for x, y, c in ((14,22,'d8924a'),(23,24,'6fae44'),(31,22,'c0505a')): d.ellipse([x,y,x+5,y+4], fill=shade(c, 1.0))
    for x in (17,25,32): d.line([(x,15),(x+3,11),(x,6)], fill=shade('d8d4e0', 1.0), width=2)
def bandage(d): d.ellipse([8,12,34,38], fill=shade('e0dac8', 1.0)); d.ellipse([17,21,25,29], fill=shade('b8b0a0', 0.8)); poly(d, [(28,32),(42,30),(40,40),(24,38)], 'e0dac8')
def medkit(d):
    d.rounded_rectangle([7,14,41,40], 4, fill=shade('e4e0d4', 1.0)); d.rectangle([18,8,30,14], outline=shade('8a8590', 1.0), width=3)
    d.rectangle([21,19,27,35], fill=shade('3fb56a', 1.0)); d.rectangle([16,24,32,30], fill=shade('3fb56a', 1.0))
def flask(c):
    def f(d):
        d.ellipse([11,18,37,43], fill=shade(c, 0.8)); d.ellipse([14,21,32,38], fill=shade(c, 1.0)); d.rectangle([20,9,28,20], fill=shade('c8d8e0', 1.0))
        d.rectangle([19,5,29,9], fill=shade('8a5f38', 1.0)); d.ellipse([17,24,22,30], fill=shade(c, 1.45))
    return f
def rounds(c, tip, n, w, h):
    def f(d):
        for i in range(n):
            x = 24 - n*(w+2)//2 + i*(w+2)
            d.rectangle([x, 40-h, x+w-1, 40], fill=shade(c, 1.0)); d.rectangle([x, 40-h, x+1, 40], fill=shade(c, 1.35))
            d.polygon([(x,40-h),(x+w//2,32-h),(x+w-1,40-h)], fill=shade(tip, 1.0)); d.rectangle([x,37,x+w-1,40], fill=shade(c, 0.65))
    return f
def arrows(d):
    for o in (-8, 0, 8):
        bar(d, (10+o,40), (30+o,12), 2, 'a0703e'); poly(d, [(28+o,10),(36+o,5),(33+o,15)], 'c4ccd6'); poly(d, [(8+o,34),(14+o,36),(10+o,43),(5+o,41)], 'c04840')
def nails(d):
    for x, y in ((12,10),(22,14),(32,9),(17,22),(28,24)):
        bar(d, (x,y), (x+4,y+18), 2, 'b0bac8'); d.line([(x-3,y),(x+4,y-1)], fill=shade('b0bac8', 1.2), width=3)
def flares(d):
    for x in (13, 26):
        d.rectangle([x,14,x+9,40], fill=shade('c0403a', 1.0)); d.rectangle([x,14,x+2,40], fill=shade('c0403a', 1.35)); d.rectangle([x,36,x+9,40], fill=shade('c9a04a', 1.0)); orb(d, x+5, 11, 4, 'ffd860')
def crystal(c):
    def f(d):
        poly(d, [(22,4),(32,18),(26,42),(17,30),(15,14)], c); poly(d, [(22,4),(23,30),(17,30),(15,14)], c, False)
        d.line([(22,6),(23,28)], fill=shade(c, 1.6), width=2); poly(d, [(31,24),(40,30),(34,42),(28,38)], c); poly(d, [(8,28),(15,30),(17,42),(10,40)], c)
    return f
def core(c):
    def f(d):
        orb(d, 24, 24, 15, c); d.arc([4,16,44,32], 0, 360, fill=shade(c, 1.4), width=2); orb(d, 24, 24, 6, 'fff4e0')
    return f
def string(d):
    for r in (15, 11, 7): d.ellipse([24-r, 24-r, 24+r, 24+r], outline=shade('d8d2c0', 0.75 + r/40), width=3)
    bar(d, (32,34), (42,42), 2, 'd8d2c0')
def feather(d): poly(d, [(10,40),(16,20),(34,6),(38,10),(28,30)], 'd8d4e0'); bar(d, (9,42), (34,11), 2, '8a7a70')
def vest(c, plate):
    def f(d):
        poly(d, [(12,8),(19,8),(24,15),(29,8),(36,8),(40,18),(36,20),(38,42),(10,42),(12,20),(8,18)], c)
        d.line([(24,16),(24,40)], fill=shade(c, 0.6), width=2)
        if plate:
            for y in (22, 31): d.rectangle([13,y,21,y+7], fill=shade('98a2b0', 1.0)); d.rectangle([27,y,35,y+7], fill=shade('98a2b0', 1.0))
        else:
            for y in (24, 30, 36): d.line([(20,y),(28,y)], fill=shade('d8c8a0', 1.0), width=2)
    return f
def keycard(d): d.rounded_rectangle([6,13,42,36], 4, fill=shade('3a6a9a', 1.0)); d.rectangle([11,18,20,26], fill=shade('e6b83e', 1.0)); d.rectangle([23,19,37,22], fill=shade('d8e4f0', 1.0)); d.rectangle([11,29,37,32], fill=INK)
def seal(d):
    orb(d, 24, 22, 15, 'd8a83a'); d.polygon([(24,11),(28,20),(36,21),(29,27),(31,35),(24,30),(17,35),(19,27),(12,21),(20,20)], fill=shade('8a5a20', 1.0))
def radio_log(d):
    d.rounded_rectangle([9,14,39,42], 4, fill=shade('5a6a48', 1.0)); d.line([(33,14),(40,3)], fill=shade('98a2b0', 1.0), width=3)
    d.ellipse([13,20,25,32], fill=shade('2b2530', 1.0)); d.rectangle([29,20,35,24], fill=shade('ffb040', 1.0))
    for x in (13,19,25,31): d.rectangle([x,35,x+3,38], fill=shade('d8d4c8', 1.0))
def page(d):
    poly(d, [(10,6),(33,5),(39,12),(38,43),(11,42)], 'e4d8b8'); d.polygon([(33,5),(39,12),(32,13)], fill=shade('b8a880', 1.0))
    for y in (14,20,26,32,36): d.line([(15,y),(33 if y < 34 else 27,y)], fill=shade('6a5a48', 1.0), width=2)
def key(d): d.ellipse([7,8,25,26], outline=shade('e6b83e', 1.0), width=5); bar(d, (22,23), (40,40), 5, 'e6b83e'); bar(d, (32,32), (37,27), 4, 'e6b83e'); bar(d, (38,38), (43,33), 4, 'e6b83e')

ITEMS = {
 'log': log, 'plank': plank, 'stick': stick, 'stone': stone, 'iron_ore': ore, 'iron': ingot, 'scrap': scrap, 'cloth': cloth,
 'rags': rags, 'leather': leather, 'bone': bone, 'fang': fang, 'chitin': chitin, 'gunpowder': powder, 'herb': herb, 'berry': berry,
 'meat_raw': meat_raw, 'meat_cooked': meat_cooked, 'water': water, 'stew': stew, 'bandage': bandage, 'medkit': medkit,
 'mana_tonic': flask('4a7ae0'), 'herb_tea': flask('6fae44'),
 'ammo_pistol': rounds('c9a04a', 'b8744a', 3, 8, 16), 'ammo_rifle': rounds('c9a04a', '98a2b0', 3, 7, 24),
 'ammo_shell': rounds('b8403a', 'b8403a', 3, 10, 18), 'ammo_arrow': arrows, 'ammo_nail': nails, 'ammo_flare': flares,
 'crystal': crystal('8a7ae0'), 'ember_core': core('e8662a'), 'frost_core': core('5ac0f0'), 'storm_core': core('a890f0'),
 'void_core': core('7a30b8'), 'sun_shard': crystal('f0c040'), 'string': string, 'feather': feather,
 'leather_vest': vest('9a6236', False), 'iron_vest': vest('5a5660', True),
 'keycard': keycard, 'seal': seal, 'radio_log': radio_log, 'diary_page': page, 'dungeon_key': key,
}

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n, f in ITEMS.items(): draw(n, f)
    print('items', len(ITEMS))
