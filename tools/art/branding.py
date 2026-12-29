import os
import numpy as np
from PIL import Image
from render3d import ramp, rx, ry
from characters import build, pose, mats_for, LOOKS
from render3d import render
from environment import outline
A = os.path.join(os.path.dirname(__file__), '../../assets')
F = {'A':['01110','10001','10001','11111','10001','10001','10001'],'F':['11111','10000','10000','11110','10000','10000','10000'],
     'T':['11111','00100','00100','00100','00100','00100','00100'],'E':['11111','10000','10000','11110','10000','10000','11111'],
     'R':['11110','10001','10001','11110','10100','10010','10001'],'L':['10000','10000','10000','10000','10000','10000','11111']}
rng = np.random.default_rng(2); word = 'AFTERFALL'; s = 4
a = np.zeros((7*s+12, len(word)*6*s+8, 4), np.uint8)
cols = [(255,226,160),(246,190,96),(226,140,62),(188,92,50),(130,58,48)]
for i, ch in enumerate(word):
    for y, row in enumerate(F[ch]):
        for x, bit in enumerate(row):
            if bit == '1':
                for dy in range(s):
                    for dx in range(s):
                        Y, X = 4+y*s+dy, 4+i*6*s+x*s+dx
                        lv = min(4, (y*s+dy)*5//(7*s))
                        if rng.random() > 0.035 or y < 3: a[Y, X] = (*cols[lv], 255)
                        a[Y+4, X+2] = a[Y+4, X+2] if a[Y+4, X+2, 3] else (40,22,34,255)
Image.fromarray(outline(a, 0.3)).save(f'{A}/icons/logo.png')
hero = render(build(LOOKS['mara'], pose('idle',0,6)), mats_for(LOOKS['mara']), 128, 128, view=rx(0.2)@ry(0.45), scale=61, origin=(64,119))
head = hero.crop((34,4,94,64)).resize((360,360), Image.NEAREST)
y = np.linspace(0,1,432)[:,None,None]
bg = (np.array([236,150,80])*(1-y) + np.array([46,36,82])*y).repeat(432,1).astype(np.uint8)
icon = Image.fromarray(bg, 'RGB').convert('RGBA'); icon.alpha_composite(head, (36, 62))
icon.resize((432,432), Image.NEAREST).save(f'{A}/icons/app_icon.png')
Image.fromarray(bg, 'RGB').save(f'{A}/icons/icon_background.png')
fg = Image.new('RGBA', (432,432))
fg.alpha_composite(hero.crop((34,4,94,64)).resize((288,288), Image.NEAREST), (72, 84))
fg.save(f'{A}/icons/icon_foreground.png')
