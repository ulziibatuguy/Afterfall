"""Every weapon as a small 3D model with its grip at the origin.
Guns point along +z, blades and staffs rise along +y.
Writes third-person sheets (8 facings x poses), first-person hands and item icons."""
import os
from multiprocessing import Pool
import numpy as np
from PIL import Image
from render3d import *
from characters import weapon_rots, PITCH

A = os.path.join(os.path.dirname(__file__), '../../assets')
MATS = {
 'w_metal': ramp('98a2b0'), 'w_steel': ramp('c9d2de'), 'w_dark': ramp('423c4c'), 'w_wood': ramp('a0703e'),
 'w_wrap': ramp('6b4a35'), 'w_red': ramp('b8403a'), 'w_brass': ramp('c9a04a'), 'w_olive': ramp('6a7a42'),
 'w_bone': ramp('d8cfb8'), 'w_gold': ramp('e6b83e'), 'w_purple': ramp('54307a'),
 'w_emberglow': ramp('ff8a2a'), 'w_frostglow': ramp('7fd8ff'), 'w_stormglow': ramp('c8b4ff'),
 'w_voidglow': ramp('b25cf0'), 'w_sunglow': ramp('ffd45a'),
}

def B(m, c, s, mat, R=I): m.box(v(*c), s, mat, R)
def E(m, c, s, mat, R=I): m.ell(v(*c), s, mat, R)
def L(m, a, b, ra, rb, mat): m.limb(v(*a), v(*b), ra, rb, mat, 0.012)

def gun(m, body=0.16, barrel=0.04, h=0.028, stock=0.0, mag=0.0, scope=False, double=False, pump=False, wood=False, drum=False, thick=0.014, frame='w_dark'):
    furn = 'w_wood' if wood else 'w_dark'
    B(m, (0,-0.028,-0.006), (0.017,0.050,0.023), furn, rx(0.25))
    z0 = -0.05; end = z0+body
    B(m, (0,0.040,z0+body/2), (0.022,h,body/2), frame)
    for sx in ((-0.017,0.017) if double else (0,)):
        L(m, (sx,0.052,end), (sx,0.052,end+barrel), thick, thick, 'w_metal')
    B(m, (0,0.042+h,z0+body/2), (0.012,0.007,body/2), 'w_metal')
    B(m, (0,0.064+thick,end+barrel-0.012), (0.005,0.012,0.009), 'w_steel')
    if stock:
        B(m, (0,0.022,z0-stock/2), (0.018,0.034,stock/2), furn, rx(-0.12))
        B(m, (0,0.004,z0-stock+0.016), (0.020,0.058,0.017), furn)
    if mag: B(m, (0,0.012-mag/2,0.078), (0.015,mag/2,0.026), 'w_metal', rx(-0.18))
    if drum: E(m, (0,-0.035,0.085), (0.030,0.060,0.060), 'w_metal')
    if pump: B(m, (0,0.022,end+barrel*0.45), (0.026,0.024,0.058), 'w_wood')
    if scope:
        L(m, (0,0.108,-0.01), (0,0.108,0.17), 0.020, 0.020, 'w_dark')
        E(m, (0,0.108,0.186), (0.027,0.027,0.014), 'w_frostglow')
        for z in (0.02,0.13): B(m, (0,0.080,z), (0.007,0.018,0.009), 'w_metal')

def blade_grip(m, lo=-0.07, hi=0.05, mat='w_wrap'):
    L(m, (0,lo,0), (0,hi,0), 0.019, 0.019, mat); E(m, (0,lo,0), (0.026,0.022,0.026), 'w_metal')

def build(name):
    m = Model()
    if name == 'pistol':
        gun(m, 0.19, 0.03, frame='w_metal'); B(m, (0,0.010,0.02), (0.020,0.010,0.080), 'w_dark'); B(m, (0,0.040,-0.015), (0.024,0.020,0.006), 'w_dark')
    elif name == 'revolver':
        gun(m, 0.11, 0.15, wood=True, frame='w_metal'); E(m, (0,0.040,0.03), (0.036,0.036,0.034), 'w_steel')
    elif name == 'smg': gun(m, 0.23, 0.08, mag=0.15, stock=0.10)
    elif name == 'assault_rifle':
        gun(m, 0.27, 0.19, mag=0.14, stock=0.20); B(m, (0,0.042,0.27), (0.028,0.030,0.070), 'w_olive'); B(m, (0,0.095,0.06), (0.010,0.016,0.035), 'w_dark')
    elif name == 'hunting_rifle': gun(m, 0.20, 0.34, stock=0.25, wood=True, frame='w_wood')
    elif name == 'sniper': gun(m, 0.27, 0.38, stock=0.25, scope=True, mag=0.07, frame='w_olive')
    elif name == 'pump_shotgun': gun(m, 0.18, 0.31, stock=0.22, wood=True, pump=True, thick=0.019)
    elif name == 'double_barrel': gun(m, 0.13, 0.33, stock=0.22, wood=True, double=True, thick=0.018, frame='w_brass')
    elif name == 'nail_gun':
        gun(m, 0.18, 0.05, h=0.045, drum=True, frame='w_gold'); B(m, (0,0.040,0.17), (0.014,0.024,0.026), 'w_dark')
    elif name == 'flare_gun':
        gun(m, 0.09, 0.08, h=0.038, thick=0.034, frame='w_red')
    elif name == 'crossbow':
        B(m, (0,-0.028,-0.006), (0.017,0.050,0.023), 'w_wood', rx(0.25))
        B(m, (0,0.035,0.10), (0.020,0.024,0.21), 'w_wood'); B(m, (0,0.015,-0.14), (0.020,0.048,0.06), 'w_wood')
        for s in (-1,1):
            L(m, (0,0.055,0.30), (s*0.13,0.055,0.27), 0.018, 0.015, 'w_metal'); L(m, (s*0.13,0.055,0.27), (s*0.22,0.055,0.19), 0.015, 0.009, 'w_metal')
            L(m, (s*0.22,0.055,0.19), (0,0.062,0.03), 0.005, 0.005, 'w_bone')
        L(m, (0,0.070,0.03), (0,0.070,0.33), 0.009, 0.009, 'w_steel')
    elif name == 'hunting_bow':
        for s in (-1,1):
            L(m, (0,0,0.03), (0,s*0.24,0.02), 0.022, 0.018, 'w_wood'); L(m, (0,s*0.24,0.02), (0,s*0.45,-0.08), 0.018, 0.010, 'w_wood')
            L(m, (0,s*0.45,-0.08), (0,0,-0.10), 0.005, 0.005, 'w_bone')
        L(m, (0,-0.05,0.03), (0,0.05,0.03), 0.027, 0.027, 'w_red')
    elif name == 'hatchet':
        L(m, (0,-0.09,0), (0,0.30,0), 0.018, 0.018, 'w_wood')
        B(m, (0,0.27,0.052), (0.016,0.046,0.062), 'w_metal'); B(m, (0,0.27,0.122), (0.009,0.064,0.015), 'w_steel')
    elif name == 'combat_knife':
        blade_grip(m, -0.06, 0.05, 'w_dark'); B(m, (0,0.062,0), (0.014,0.011,0.040), 'w_metal')
        B(m, (0,0.165,0), (0.007,0.095,0.024), 'w_steel'); B(m, (0,0.262,0.006), (0.007,0.018,0.018), 'w_steel', rx(0.7))
    elif name == 'machete':
        blade_grip(m); B(m, (0,0.06,0), (0.014,0.010,0.034), 'w_metal')
        B(m, (0,0.26,0.004), (0.007,0.20,0.030), 'w_steel'); E(m, (0,0.43,0.016), (0.008,0.085,0.046), 'w_steel')
    elif name == 'crowbar':
        L(m, (0,-0.16,0), (0,0.50,0), 0.019, 0.019, 'w_red')
        L(m, (0,0.50,0), (0,0.565,0.045), 0.019, 0.017, 'w_red'); L(m, (0,0.565,0.045), (0,0.53,0.11), 0.017, 0.010, 'w_metal')
        L(m, (0,-0.16,0), (0,-0.20,-0.03), 0.018, 0.009, 'w_metal')
    elif name in ('baseball_bat', 'nailed_bat'):
        L(m, (0,-0.10,0), (0,0.20,0), 0.019, 0.023, 'w_wrap'); L(m, (0,0.20,0), (0,0.56,0), 0.023, 0.042, 'w_wood')
        E(m, (0,-0.11,0), (0.030,0.020,0.030), 'w_wood'); E(m, (0,0.56,0), (0.042,0.030,0.042), 'w_wood')
        if name == 'nailed_bat':
            for k, y in enumerate((0.34,0.40,0.46,0.52)):
                for a in (k*1.6, k*1.6+3.1):
                    d = v(np.sin(a), 0.1, np.cos(a))
                    m.limb(v(0,y,0)+d*0.03, v(0,y,0)+d*0.095, 0.011, 0.005, 'w_steel', 0.008)
    elif name == 'fire_axe':
        L(m, (0,-0.26,0), (0,0.50,0), 0.020, 0.020, 'w_wood')
        B(m, (0,0.47,0.050), (0.022,0.058,0.072), 'w_red'); B(m, (0,0.47,0.132), (0.010,0.094,0.019), 'w_steel'); B(m, (0,0.47,-0.064), (0.012,0.022,0.046), 'w_red')
    elif name == 'sledgehammer':
        L(m, (0,-0.30,0), (0,0.52,0), 0.020, 0.022, 'w_wood')
        B(m, (0,0.56,0), (0.056,0.062,0.105), 'w_dark')
        for s in (-1,1): B(m, (0,0.56,s*0.120), (0.062,0.068,0.020), 'w_metal')
    elif name == 'spear':
        L(m, (0,-0.66,0), (0,0.68,0), 0.017, 0.017, 'w_wood')
        L(m, (0,0.66,0), (0,0.77,0), 0.020, 0.040, 'w_steel'); L(m, (0,0.77,0), (0,0.93,0), 0.040, 0.004, 'w_steel')
        E(m, (0,0.66,0), (0.032,0.040,0.032), 'w_red')
    elif name == 'katana':
        blade_grip(m, -0.15, 0.06, 'w_dark'); E(m, (0,0.075,0), (0.038,0.012,0.038), 'w_gold')
        for k in range(14):
            t = k/13
            B(m, (0,0.11+t*0.60,0.055*t*t), (0.007,0.030,0.019*(1-0.5*t*t)), 'w_steel', rx(0.20*t))
    elif name == 'pickaxe':
        L(m, (0,-0.20,0), (0,0.48,0), 0.020, 0.020, 'w_wood')
        for s in (-1,1):
            L(m, (0,0.52,0), (0,0.50,s*0.12), 0.030, 0.022, 'w_metal'); L(m, (0,0.50,s*0.12), (0,0.43,s*0.22), 0.022, 0.006, 'w_steel')
    elif name == 'sunblade':
        blade_grip(m, -0.09, 0.05, 'w_gold')
        for s in (-1,1): L(m, (0,0.07,0), (0,0.11,s*0.11), 0.022, 0.009, 'w_gold')
        B(m, (0,0.37,0), (0.010,0.28,0.034), 'w_sunglow'); B(m, (0,0.37,0), (0.012,0.25,0.008), 'w_steel')
        L(m, (0,0.64,0), (0,0.75,0), 0.026, 0.003, 'w_sunglow'); E(m, (0,0.07,0), (0.024,0.028,0.028), 'w_emberglow')
    elif name == 'ember_staff':
        L(m, (0,-0.62,0), (0,0.60,0), 0.021, 0.024, 'w_wood')
        for a in (0, 2.1, 4.2):
            L(m, (0,0.58,0), (0.075*np.sin(a),0.70,0.075*np.cos(a)), 0.016, 0.012, 'w_dark')
        E(m, (0,0.74,0), (0.070,0.075,0.070), 'w_emberglow'); L(m, (0,0.78,0), (0.02,0.90,0), 0.034, 0.004, 'w_sunglow')
    elif name == 'frost_staff':
        L(m, (0,-0.62,0), (0,0.62,0), 0.019, 0.019, 'w_steel')
        B(m, (0,0.75,0), (0.040,0.095,0.040), 'w_frostglow', ry(0.7) @ rz(0.0)); E(m, (0,0.87,0), (0.020,0.055,0.020), 'w_frostglow')
        for s in (-1,1):
            L(m, (0,0.62,0), (s*0.09,0.74,0), 0.020, 0.005, 'w_frostglow'); L(m, (0,0.62,0), (0,0.72,s*0.08), 0.016, 0.004, 'w_frostglow')
    elif name == 'storm_staff':
        L(m, (0,-0.62,0), (0,0.56,0), 0.020, 0.020, 'w_dark')
        for y in (0.42,0.50): E(m, (0,y,0), (0.034,0.016,0.034), 'w_brass')
        for s in (-1,1):
            L(m, (0,0.56,0), (0,0.66,s*0.10), 0.018, 0.014, 'w_brass'); L(m, (0,0.66,s*0.10), (0,0.86,s*0.055), 0.014, 0.006, 'w_brass')
        E(m, (0,0.73,0), (0.050,0.050,0.050), 'w_stormglow'); L(m, (0,0.73,0), (0.03,0.90,0), 0.008, 0.004, 'w_stormglow')
    elif name == 'void_tome':
        B(m, (0.004,0.07,0.03), (0.034,0.115,0.090), 'w_purple'); B(m, (0,0.07,0.042), (0.026,0.102,0.084), 'w_bone')
        B(m, (-0.030,0.07,0.03), (0.006,0.115,0.090), 'w_purple'); E(m, (-0.038,0.07,0.03), (0.008,0.036,0.036), 'w_voidglow')
        B(m, (0.040,0.07,0.03), (0.006,0.115,0.090), 'w_purple'); E(m, (0.048,0.07,0.03), (0.008,0.036,0.036), 'w_voidglow')
        E(m, (0,0.29,0.03), (0.046,0.046,0.046), 'w_voidglow')
    return m

GUNS = ['pistol','revolver','smg','assault_rifle','hunting_rifle','sniper','pump_shotgun','double_barrel','nail_gun','flare_gun','crossbow','hunting_bow']
MELEE = ['hatchet','combat_knife','machete','crowbar','baseball_bat','nailed_bat','fire_axe','sledgehammer','spear','katana','pickaxe','sunblade']
MAGIC = ['ember_staff','frost_staff','storm_staff','void_tome']
ALL = GUNS + MELEE + MAGIC
def klass(n): return 'gun' if n in GUNS else ('melee' if n in MELEE else 'magic')

def placed(model, R, p, fat=1.0):
    out = Model()
    for k, c, Rm, s, mat in model.prims:
        s2 = np.where(np.asarray(s) < 0.05, np.asarray(s)*fat, s)
        out.prims.append((k, p + R @ c, R @ Rm, s2, mat))
    return out

def sheet(name):
    base = build(name); rots = weapon_rots(klass(name))
    im = Image.new('RGBA', (128*len(rots), 1024))
    for col, R in enumerate(rots):
        m = placed(base, R, v(0,0,0), 1.22)
        for d in range(8):
            im.paste(render(m, MATS, 128, 128, view=rx(PITCH) @ ry(d*np.pi/4), scale=61.0, origin=(64,64), part_lines=False), (col*128, d*128))
    im.save(f'{A}/sprites/weapons/{name}.png', optimize=True)

def icon(name):
    base = build(name)
    if name == 'hunting_bow': view = rz(-0.65) @ ry(np.pi/2)
    elif klass(name) == 'gun': view = rz(0.55) @ ry(np.pi/2)
    else: view = rz(-0.72) @ ry(np.pi/2)
    m = placed(base, view, v(0,0,0), 1.55)
    lo = np.min([c[:2] - np.abs(R @ np.diag(s))[:2].sum(1) for _,c,R,s,_ in m.prims], axis=0)
    hi = np.max([c[:2] + np.abs(R @ np.diag(s))[:2].sum(1) for _,c,R,s,_ in m.prims], axis=0)
    scale = min(44.0 / max(hi - lo), 112.0); mid = (lo+hi)/2
    origin = (24 - mid[0]*scale, 24 + mid[1]*scale)
    render(m, MATS, 48, 48, scale=scale, origin=origin, part_lines=False).save(f'{A}/icons/items/{name}.png', optimize=True)

def first_person(name):
    arms = dict(MATS)
    arms.update({'cloth_j': ramp('b4532f'), 'cloth_j2': ramp('82391f'), 'skin': ramp('d9996c'), 'gear': ramp('4a3b32')})
    def arm(m, elbow, hand):
        m.limb(elbow, hand, 0.052, 0.034, 'cloth_j', 0.012)
        d = norm(hand-elbow); m.limb(hand-d*0.035, hand-d*0.012, 0.038, 0.038, 'cloth_j2', 0.008)
        m.ell(hand+d*0.012, (0.030,0.029,0.036), 'gear')
        for k in range(3): m.limb(hand+v(-0.022,-0.02+k*0.018,-0.02), hand+v(0.022,-0.018+k*0.018,-0.035), 0.0095, 0.0095, 'skin', 0.006)
    k = klass(name); base = build(name)
    if k == 'gun' and name != 'hunting_bow':  # the stock sits behind the camera
        base.prims = [p for p in base.prims if p[1][2] > -0.07]
    elif name not in ('void_tome', 'hunting_bow'):
        top = max(p[1][1] + np.abs(p[2] @ np.diag(p[3]))[1].sum() for p in base.prims)
        sq = min(1.0, 0.40/top)
        base.prims = [(kd, v(c[0], c[1]*sq, c[2]), R, v(sz[0], sz[1]*(sq if sz[1] > 0.06 else 1), sz[2]), mt) for kd,c,R,sz,mt in base.prims]
    if name == 'hunting_bow':
        hand = v(-0.02,-0.11,-0.62); R = ry(np.pi+0.35) @ rz(-0.25)
        m = placed(base, R, hand, 1.0); arm(m, v(-0.26,-0.30,-0.40), hand); arm(m, v(0.28,-0.30,-0.40), v(0.07,-0.10,-0.48))
    elif k == 'gun':
        long_gun = name in ('assault_rifle','hunting_rifle','sniper','pump_shotgun','double_barrel','crossbow','smg')
        hand = v(0.085,-0.100,-0.46) if long_gun else v(0.070,-0.095,-0.48)
        R = ry(np.pi+0.34) @ rx(-0.04); m = placed(base, R, hand)
        arm(m, v(0.27,-0.30,-0.34), hand)
        arm(m, v(-0.24,-0.30,-0.34), hand + (R @ v(0,-0.02,0.20 if long_gun else -0.005)) + v(-0.03,-0.015,0))
    else:
        big = name in ('spear','ember_staff','frost_staff','storm_staff','sledgehammer','fire_axe')
        hand = v(0.20,-0.19,-0.60) if big else v(0.17,-0.15,-0.56)
        d = norm(v(-0.45,0.72,-0.75) if name == 'spear' else v(-0.34,0.86,-0.48))
        z = norm(np.cross(v(1,0,0.2), d)); z = -z if z[2] > 0 else z
        R = np.column_stack([norm(np.cross(d,z)), d, z])
        if name == 'void_tome': R = ry(-0.6) @ rx(0.25); hand = v(0.12,-0.19,-0.52)
        m = placed(base, R, hand); arm(m, hand+v(0.17,-0.22,0.14), hand)
    render(m, arms, 240, 160, persp=225.0, part_lines=False).save(f'{A}/sprites/viewmodel/{name}.png', optimize=True)

def one(name):
    sheet(name); icon(name)
    if name not in ('pistol', 'hatchet'): first_person(name)

if __name__ == '__main__':
    for d in ('sprites/weapons', 'icons/items', 'sprites/viewmodel'): os.makedirs(f'{A}/{d}', exist_ok=True)
    with Pool(2) as pool: pool.map(one, ALL)
    print('weapons', len(ALL))
