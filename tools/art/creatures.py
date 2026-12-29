"""Monsters and animals. Sheets are 20 columns (idle 4, walk 6, attack 5, death 5)
by 5 facings (front, front-right, right, back-right, back); the rest are mirrored."""
import os, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image
from render3d import *
from characters import ik, PITCH

OUT = os.path.join(os.path.dirname(__file__), '../../assets/sprites/creatures')
TAU = 2*np.pi
ANIMS = [('idle', 4), ('walk', 6), ('attack', 5), ('death', 5)]
GLOW = {'eyeglow': None}

def ell(m, c, s, mat, R=I): m.ell(c, np.asarray(s, float), mat, R)
def box(m, c, s, mat, R=I): m.box(c, np.asarray(s, float), mat, R)
def limb(m, a, b, ra, rb, mat): m.limb(a, b, ra, rb, mat, 0.024)

def base_mats(**colors):
    base = dict(skin='8fa08a', cloth_j='5a4a5a', cloth_p='3c3a48', hair='2a2228', dark='241c28', bone='d8cfb8',
                metal='8d96a3', wood='8a5f38', eyeglow='d8ff70', coreglow='ffb040', rock='77727a', red='a83a32')
    base.update(colors)
    return {k: ramp(c) for k, c in base.items()}

# ---------------- upright monsters ----------------
def humanoid(m, sp, anim, i, n):
    t = i/n; W = sp.get('w', 1.0); lean = sp.get('lean', 0.22); hip = 0.86
    feet = {-1: v(-0.12*W, 0.07, 0.01), 1: v(0.12*W, 0.07, -0.01)}
    hands = {-1: v(-0.24*W, -0.36, 0.14), 1: v(0.24*W, -0.36, 0.14)}
    hang = sp.get('hang', 0.0)
    for s in (-1, 1): hands[s] = hands[s] + v(0, -hang, 0)
    if anim == 'idle':
        hip += 0.014*np.sin(TAU*t); lean += 0.03*np.sin(TAU*t)
        for s in (-1, 1): hands[s] = hands[s] + v(0, 0.02*np.sin(TAU*t+s), 0.02*np.sin(TAU*t))
    elif anim == 'walk':
        for s, off in ((-1, 0.0), (1, 0.5)):
            ph = (t+off) % 1.0
            if ph < 0.6: z, y = 0.46*(0.5-ph/0.6), 0.07
            else:
                q = (ph-0.6)/0.4; z, y = 0.46*(-0.5+(1-np.cos(np.pi*q))/2), 0.07+0.13*np.sin(np.pi*q)
            feet[s] = v(s*0.12*W, y, z)
            hands[s] = hands[s] + v(0, 0.02, -s*0.16*np.sin(TAU*(t+0.25)))
        hip += 0.022*np.cos(2*TAU*t)
    elif anim == 'attack':
        K = [v(-0.30,0.10,0.02), v(-0.30,0.40,-0.06), v(-0.10,0.04,0.54), v(-0.06,-0.22,0.46), v(-0.20,-0.30,0.22)]
        k = K[i]
        for s in (-1, 1): hands[s] = v(s*abs(k[0])*W, k[1], k[2])
        lean += [0.0, -0.20, 0.26, 0.40, 0.14][i]; feet[-1] = v(-0.13*W, 0.07, -0.16); feet[1] = v(0.13*W, 0.07, 0.20)
    else:
        k = i/(n-1); lean -= 0.5*min(1, k*2); hip -= 0.28*min(1, k*2)
        for s in (-1, 1): hands[s] = v(s*(0.24+0.25*k)*W, -0.36+0.6*k, 0.1)
    pelvis = v(0, hip, 0); RT = rx(lean); T = lambda x, y, z: pelvis + RT @ v(x, y, z)
    blocky = sp.get('blocky', False)
    part = (lambda c, s, mat, R=I: box(m, c, np.asarray(s)*0.86, mat, R)) if blocky else (lambda c, s, mat, R=I: ell(m, c, s, mat, R))
    armm = sp.get('arm', 'skin'); leg = sp.get('leg', 'cloth_p'); torso = sp.get('torso', 'cloth_j')
    for s in (-1, 1):
        hj = pelvis + v(s*0.10*W, -0.01, 0); knee, ankle = ik(hj, feet[s], 0.43, 0.42, v(s*0.15, 0, 1))
        limb(m, hj, knee, 0.095*W, 0.072*W, leg); limb(m, knee, ankle, 0.072*W, 0.055*W, leg)
        part(ankle+v(0, -0.015, 0.06), (0.075*W, 0.05, 0.13), sp.get('boot', 'dark'))
    part(T(0, 0.05, 0), (0.15*W, 0.11, 0.11), leg, RT)
    part(T(0, 0.22, 0), (0.15*W, 0.19, 0.11*W**0.5), torso, RT)
    part(T(0, 0.38, -0.01), (0.20*W, 0.17, 0.13*W**0.5), torso, RT)
    for s in (-1, 1):
        sh = T(s*0.22*W, 0.42, 0)
        elbow, hand = ik(sh, T(0, 0.36, 0) + hands[s], 0.30*sp.get('al', 1.0), 0.30*sp.get('al', 1.0), RT @ v(s, -0.3, -0.7))
        part(sh, (0.085*W,)*3, torso)
        limb(m, sh, elbow, 0.062*W, 0.046*W, torso if sp.get('sleeves') else armm); limb(m, elbow, hand, 0.048*W, 0.036*W, armm)
        f = sp.get('fist', 1.0)
        part(hand, (0.050*f,)*3, sp.get('handm', armm))
        if sp.get('claws', True):
            d = norm(hand-elbow)
            for dx in (-0.028, 0.0, 0.028): limb(m, hand+d*0.03+v(dx, 0, 0), hand+d*0.12+v(dx*1.5, -0.03, 0), 0.013, 0.004, 'bone')
        sp.setdefault('_h', {})[s] = (hand, norm(hand-elbow))
    hs = sp.get('head', 1.0); neck = T(0, 0.52, 0.02); RH = rx(lean*0.35)
    hc = neck + RH @ v(0, 0.12*hs, 0.04); H = lambda x, y, z: hc + RH @ (v(x, y, z)*hs)
    limb(m, neck, hc, 0.055*W**0.5, 0.05, armm)
    part(hc, v(0.12, 0.135, 0.12)*hs, sp.get('headm', 'skin'), RH)
    if sp.get('face', True):
        for s in (-1, 1): ell(m, H(s*0.048, 0.012, 0.108), (0.022*hs, 0.018*hs, 0.014*hs), 'eyeglow')
        box(m, H(0, -0.064, 0.105), (0.040*hs, 0.016*hs, 0.012*hs), 'dark', RH)
    if 'extra' in sp: sp['extra'](m, sp, T, H, RT, anim, i)
    if anim == 'death':
        k = i/(n-1); a = max(0, (k-0.15)/0.85)**1.5*np.radians(88); F = rx(-a); shift = v(0, 0.22*np.sin(a), 0.68*np.sin(a))
        m.prims = [(kd, F@c+shift, F@R, s, mat) for kd, c, R, s, mat in m.prims]

def x_hollow(m, sp, T, H, RT, anim, i):
    for x, y in ((-0.09, 0.02), (0.03, -0.05), (0.10, 0.00)): box(m, T(x, y, 0.10), (0.035, 0.09, 0.012), 'cloth_j', RT)
    ell(m, H(0, 0.07, -0.02), (0.12, 0.08, 0.12), 'hair'); ell(m, H(-0.09, -0.02, -0.04), (0.03, 0.10, 0.05), 'hair')
    box(m, T(-0.06, 0.30, 0.13), (0.03, 0.05, 0.01), 'red', RT)

def x_bloater(m, sp, T, H, RT, anim, i):
    swell = 1.0 + (0.12*i/4 if anim == 'attack' else 0.0)
    ell(m, T(0, 0.15, 0.08), v(0.27, 0.25, 0.22)*swell, 'skin', RT)
    for x, y, z, r in ((-0.15, 0.22, 0.25, 0.06), (0.12, 0.06, 0.27, 0.05), (0.06, 0.32, 0.22, 0.04), (-0.19, 0.40, -0.06, 0.07), (0.17, 0.30, -0.13, 0.06)):
        ell(m, T(x, y, z), (r, r, r), 'coreglow')

def x_spitter(m, sp, T, H, RT, anim, i):
    r = 0.085 + (0.04*min(i, 2)/2 if anim == 'attack' else 0.0)
    ell(m, H(0, -0.14, 0.07), (r, r, r), 'coreglow')
    for k in range(4): limb(m, T(0, 0.45-k*0.11, -0.10), T(0, 0.52-k*0.11, -0.26), 0.03, 0.004, 'bone')
    if anim == 'attack' and i == 2: ell(m, H(0, -0.08, 0.30), (0.06, 0.06, 0.08), 'coreglow')

def x_brute(m, sp, T, H, RT, anim, i):
    for s in (-1, 1):
        ell(m, T(s*0.28, 0.50, -0.02), (0.14, 0.12, 0.14), 'rock')
        for k in range(3): limb(m, T(s*(0.22+k*0.06), 0.56, -0.04), T(s*(0.26+k*0.09), 0.72-k*0.03, -0.08), 0.03, 0.004, 'bone')
        box(m, T(s*0.10, 0.36, 0.17), (0.09, 0.02, 0.02), 'dark', RT @ rz(s*0.5))

def x_raider(m, sp, T, H, RT, anim, i):
    box(m, H(0, -0.045, 0.085), (0.10, 0.055, 0.055), 'red'); ell(m, H(0, 0.07, -0.01), (0.135, 0.085, 0.135), 'dark')
    box(m, T(0, 0.30, 0.115), (0.13, 0.12, 0.022), 'metal', RT); box(m, T(0, 0.27, -0.16), (0.11, 0.13, 0.06), 'wood', RT)
    hand, d = sp['_h'][-1]; aim = v(0, 0, 1) if anim == 'attack' else norm(v(0, -0.7, 0.7))
    z = aim; x = norm(np.cross(v(0, 1, 0), z)); R = np.column_stack([x, np.cross(z, x), z])
    box(m, hand+R@v(0, 0.02, 0.12), (0.022, 0.035, 0.20), 'dark', R); limb(m, hand+R@v(0, 0.035, 0.30), hand+R@v(0, 0.035, 0.46), 0.017, 0.017, 'metal')
    if anim == 'attack' and i == 2: ell(m, hand+R@v(0, 0.035, 0.53), (0.07, 0.07, 0.09), 'coreglow', R)

def x_golem(m, sp, T, H, RT, anim, i):
    for x, y, w, h, a in ((-0.08, 0.34, 0.012, 0.11, 0.5), (0.06, 0.26, 0.012, 0.09, -0.6), (0.02, 0.38, 0.07, 0.010, 0.2)):
        box(m, T(x, y, 0.17), (w, h, 0.012), 'eyeglow', RT @ rz(a))
    for s in (-1, 1):
        box(m, T(s*0.30, 0.52, -0.03), (0.13, 0.10, 0.12), 'rock', RT @ rz(s*0.3))
        box(m, T(s*0.31, 0.64, -0.03), (0.035, 0.07, 0.035), 'eyeglow', RT @ rz(-s*0.4))

def x_warden(m, sp, T, H, RT, anim, i):
    for s in (-1, 1):
        ell(m, T(s*0.29, 0.52, 0), (0.15, 0.11, 0.15), 'metal'); limb(m, T(s*0.31, 0.58, 0), T(s*0.43, 0.76, -0.03), 0.035, 0.004, 'metal')
        box(m, T(s*0.10, 0.02, 0.11), (0.07, 0.11, 0.022), 'metal', RT)
    box(m, T(0, 0.32, 0.13), (0.15, 0.15, 0.035), 'metal', RT); ell(m, T(0, 0.31, 0.168), (0.062, 0.075, 0.035), 'coreglow')
    for dx in (-0.035, 0.035): box(m, T(dx, 0.31, 0.205), (0.006, 0.08, 0.006), 'dark', RT)
    box(m, H(0, 0.035, 0.0), (0.135, 0.125, 0.135), 'metal'); box(m, H(0, 0.02, 0.138), (0.090, 0.018, 0.008), 'coreglow')
    box(m, H(0, 0.19, 0.0), (0.02, 0.07, 0.10), 'red')
    box(m, T(0, 0.18, -0.17), (0.21, 0.38, 0.018), 'red', RT @ rx(0.14))
    hand, d = sp['_h'][-1]; up = norm(d + v(0, 0.9, 0.3)); end = hand + up*0.62
    limb(m, hand - up*0.2, end, 0.028, 0.028, 'wood'); box(m, end, (0.10, 0.10, 0.17), 'metal'); box(m, end, (0.105, 0.03, 0.175), 'coreglow')

# ---------------- floating things ----------------
def wraith(m, sp, anim, i, n):
    t = i/n; bob = 0.07*np.sin(TAU*t); lean = 0.15 + (0.25 if anim == 'walk' else 0.0); reach = 0.0
    if anim == 'attack': reach = [0, -0.2, 0.6, 0.8, 0.3][i]; lean = 0.15 + 0.3*max(0, reach)
    k = i/(n-1) if anim == 'death' else 0.0
    base = v(0, 0.30 + bob - 0.3*k, 0); RT = rx(lean); T = lambda x, y, z: base + RT @ v(x, y, z)
    for j in range(9):
        a = j/8.0; sway = 0.06*np.sin(TAU*t + j*0.8)*(1-a)
        ell(m, T(sway, a*0.82, -0.10*(1-a)), (0.05+0.17*a, 0.10, 0.04+0.11*a), 'cloth_j')
    for x in (-0.13, 0.0, 0.14): limb(m, T(x, 0.35, 0), T(x*1.6+0.05*np.sin(TAU*t+x*9), -0.05, -0.20), 0.05, 0.005, 'cloth_p')
    ell(m, T(0, 1.05, 0.0), (0.17, 0.18, 0.17), 'cloth_j'); ell(m, T(0, 1.03, 0.09), (0.11, 0.13, 0.10), 'dark')
    for s in (-1, 1):
        ell(m, T(s*0.045, 1.05, 0.19), (0.022, 0.026, 0.014), 'eyeglow')
        sh = T(s*0.22, 0.86, 0); hand = T(s*(0.36-0.2*max(0, reach)), 0.52+0.35*max(0, reach)+0.04*np.sin(TAU*t+s), 0.16+0.34*reach)
        elbow = (sh+hand)/2 + v(s*0.10, -0.05, -0.06)
        limb(m, sh, elbow, 0.085, 0.05, 'cloth_j'); limb(m, elbow, hand, 0.04, 0.022, 'bone')
        for dx in (-0.03, 0.01, 0.04): limb(m, hand, hand+v(dx, -0.11, 0.06), 0.012, 0.003, 'bone')
    if k > 0:
        m.prims = [(kd, v(c[0]*(1+k*0.6), c[1]*(1-0.75*k), c[2]), R, s*(1-0.6*k), mat) for kd, c, R, s, mat in m.prims]

def choir(m, sp, anim, i, n):
    t = i/n; bob = 0.06*np.sin(TAU*t)
    reach = [0, -0.3, 0.7, 1.0, 0.4][i] if anim == 'attack' else 0.0
    k = i/(n-1) if anim == 'death' else 0.0
    base = v(0, 0.18+bob-0.15*k, 0); T = lambda x, y, z: base + v(x, y, z)
    for j in range(11):
        a = j/10.0; sway = 0.05*np.sin(TAU*t + j*0.7)*(1-a)
        ell(m, T(sway, a*1.0, 0), (0.34-0.14*a, 0.10, 0.24-0.10*a), 'cloth_j')
    for x, z in ((-0.30, 0.06), (-0.14, -0.14), (0.06, 0.14), (0.20, -0.12), (0.32, 0.04)):
        limb(m, T(x*0.7, 0.20, z), T(x*1.55+0.07*np.sin(TAU*t+x*11), -0.16, z*2.2), 0.075, 0.008, 'cloth_p')
    ell(m, T(0, 1.12, 0), (0.24, 0.22, 0.17), 'cloth_p')
    ell(m, T(0, 0.92, 0.16), (0.09, 0.11, 0.06), 'coreglow')
    for x, y, r, tilt in ((0, 1.46, 1.0, 0.0), (-0.22, 1.24, 0.70, 0.45), (0.22, 1.26, 0.70, -0.45)):
        c = T(x, y + 0.03*np.sin(TAU*t + x*13), 0.06)
        ell(m, c, v(0.105, 0.145, 0.085)*r, 'bone', rz(tilt))
        for s in (-1, 1): ell(m, c+rz(tilt)@(v(s*0.038, 0.022, 0.078)*r), v(0.024, 0.034, 0.014)*r, 'dark')
        ell(m, c+rz(tilt)@(v(0, -0.066, 0.076)*r), v(0.030, 0.038+0.02*max(0, reach), 0.014)*r, 'eyeglow')
    for j in range(9):
        a = -0.35 + j*(np.pi+0.7)/8 + 0.08*np.sin(TAU*t)
        p = T(0.50*np.cos(a), 1.40+0.42*np.sin(a), -0.10)
        box(m, p, (0.020, 0.090, 0.014), 'eyeglow', rz(a-np.pi/2))
    for s in (-1, 1):
        for high in (0, 1):
            sh = T(s*0.22, 1.14-0.18*high, 0)
            hand = T(s*(0.62-0.30*max(0, reach)-0.1*high), 0.92+0.36*(1-high)*max(0, reach)-0.36*high+0.05*np.sin(TAU*t+s+high*2), 0.14+0.42*reach)
            elbow = (sh+hand)/2 + v(s*0.14, 0.04, -0.10)
            limb(m, sh, elbow, 0.060, 0.038, 'cloth_j'); limb(m, elbow, hand, 0.032, 0.018, 'bone')
            for dx in (-0.035, 0.0, 0.035): limb(m, hand, hand+v(dx+s*0.04, -0.10, 0.07), 0.012, 0.003, 'bone')
    if k > 0:
        rng = np.random.default_rng(5)
        m.prims = [(kd, v(c[0]+rng.normal()*0.3*k, c[1]*(1-0.8*k), c[2]+rng.normal()*0.2*k), R, s*(1-0.5*k), mat) for kd, c, R, s, mat in m.prims]

# ---------------- four legs ----------------
def quad(m, sp, anim, i, n):
    t = i/n; H, L, R = sp['h'], sp['len'], sp['r']
    lunge = [0, -0.10, 0.24, 0.30, 0.10][i] if anim == 'attack' else 0.0
    bob = 0.012*np.sin(TAU*t) if anim == 'idle' else (0.03*np.cos(2*TAU*t) if anim == 'walk' else 0.0)
    head_dip = [0, -0.05, 0.14, 0.20, 0.05][i] if anim == 'attack' else (0.05*np.sin(TAU*t) if anim == 'idle' else 0.0)
    body = v(0, H+bob, lunge*0.6)
    for fz, side, off in ((1, -1, 0.0), (1, 1, 0.5), (-1, -1, 0.5), (-1, 1, 0.0)):
        hip = body + v(side*R*0.62, -R*0.25, fz*L*0.66); foot = v(side*R*0.68, 0.03, fz*L*0.70)
        if anim == 'walk':
            ph = (t+off) % 1.0; st = sp.get('stride', 0.34)
            if ph < 0.55: foot[2] += st*(0.5-ph/0.55)
            else:
                q = (ph-0.55)/0.45; foot[2] += st*(-0.5+q); foot[1] += 0.14*np.sin(np.pi*q)
        if anim == 'attack' and fz > 0: foot[2] += lunge; foot[1] += 0.10*max(0, lunge*3)
        ll = (hip[1]-0.03)*0.56
        knee, ankle = ik(hip, foot, ll, ll, v(0, 0, -1 if fz > 0 else 1))
        limb(m, hip, knee, R*0.42, sp['leg']*1.3, 'skin'); limb(m, knee, ankle, sp['leg']*1.15, sp['leg'], 'skin')
        ell(m, ankle+v(0, 0, 0.025), (sp['leg']*1.35, sp['leg'], sp['leg']*1.8), 'dark')
    ell(m, body, (R, R*sp.get('deep', 1.0), L), 'skin')
    ell(m, body+v(0, R*0.12, L*0.52), (R*sp.get('chest', 1.08), R*1.08, L*0.52), sp.get('mane', 'skin'))
    ell(m, body+v(0, R*0.05, -L*0.55), (R*0.95, R*0.98, L*0.46), 'skin')
    ell(m, body+v(0, -R*0.45, 0), (R*0.75, R*0.55, L*0.8), 'bone' if sp.get('belly') else 'skin')
    nb = body+v(0, R*0.4, L*0.78); hd = nb+v(0, sp['neck']-head_dip, sp['neck']*0.55+lunge*0.3+0.05)
    hs = sp['head']
    limb(m, nb, hd, R*0.62, hs*0.78, sp.get('mane', 'skin'))
    ell(m, hd, (hs, hs*0.92, hs*1.05), 'skin')
    snout = hd+v(0, -hs*0.25, hs*sp.get('snout', 1.6))
    limb(m, hd+v(0, -hs*0.15, hs*0.4), snout, hs*0.55, hs*0.36, 'skin'); ell(m, snout+v(0, 0.005, hs*0.22), (hs*0.22,)*3, 'dark')
    if anim == 'attack' and i in (2, 3): box(m, snout+v(0, -hs*0.45, -hs*0.2), (hs*0.3, hs*0.14, hs*0.55), 'red', rx(0.35))
    for s in (-1, 1):
        ell(m, hd+v(s*hs*0.55, hs*0.28, hs*0.72), (hs*0.17,)*3, 'eyeglow' if sp.get('glow') else 'dark')
        base = hd+v(s*hs*0.55, hs*0.65, -hs*0.1)
        limb(m, base, base+v(s*hs*0.4, hs*sp.get('ear', 0.9), -hs*0.2), hs*0.30, hs*0.06, 'skin')
        if sp.get('antlers'):
            a = hd+v(s*hs*0.35, hs*0.8, 0); b = a+v(s*0.14, 0.20, -0.03); c = b+v(s*0.06, 0.18, 0.05)
            limb(m, a, b, 0.022, 0.016, 'bone'); limb(m, b, c, 0.016, 0.006, 'bone'); limb(m, b, b+v(s*-0.03, 0.14, 0.08), 0.012, 0.004, 'bone')
            limb(m, (a+b)/2, (a+b)/2+v(s*0.02, 0.08, 0.12), 0.012, 0.004, 'bone')
        if sp.get('tusks'): limb(m, snout+v(s*hs*0.36, -hs*0.2, 0), snout+v(s*hs*0.62, hs*0.35, hs*0.15), hs*0.14, hs*0.03, 'bone')
    if sp.get('mane'):
        for k in range(5): limb(m, body+v(0, R*0.9, L*(0.7-k*0.3)), body+v(0, R*1.25, L*(0.62-k*0.3)), 0.04, 0.008, sp['mane'])
    wag = 0.05*np.sin(TAU*t)
    tb = body+v(0, R*0.35, -L*0.95)
    limb(m, tb, tb+v(wag, sp['tailup'], -sp['tail']), sp['tail']*0.20, sp['tail']*0.06, 'skin')
    if sp.get('belly'): ell(m, tb+v(0, 0.01, -0.02), (R*0.35,)*3, 'bone')
    if anim == 'death':
        k = i/(n-1); a = max(0, (k-0.1)/0.9)**1.3*np.radians(90); F = rz(a); shift = v(H*np.sin(a)*0.8, -(1-np.cos(a))*0.02, 0)
        m.prims = [(kd, F@c+shift, F@Rm, s, mat) for kd, c, Rm, s, mat in m.prims]

# ---------------- eight legs ----------------
def spider(m, sp, anim, i, n):
    t = i/n; k = i/(n-1) if anim == 'death' else 0.0
    lunge = [0, -0.08, 0.22, 0.28, 0.08][i] if anim == 'attack' else 0.0
    y = 0.42 + (0.015*np.sin(TAU*t) if anim != 'death' else -0.20*k)
    c = v(0, y, lunge)
    ell(m, c+v(0, 0.06, -0.30), (0.27, 0.23, 0.33), 'skin'); ell(m, c+v(0, -0.02, 0.12), (0.18, 0.13, 0.18), 'cloth_j')
    for a, b in ((0.0, -0.20), (-0.09, -0.36), (0.09, -0.36)): ell(m, c+v(a, 0.27, b), (0.05, 0.03, 0.07), 'red')
    for s in (-1, 1):
        for ex, ey in ((0.04, 0.05), (0.10, 0.02), (0.05, -0.01)): ell(m, c+v(s*ex, ey, 0.28), (0.022,)*3, 'eyeglow')
        limb(m, c+v(s*0.05, -0.05, 0.27), c+v(s*0.03, -0.18, 0.33), 0.032, 0.006, 'bone')
        for j in range(4):
            base = c+v(s*0.13, -0.03, 0.20-j*0.11)
            spread = (1.5-j)
            foot = v(s*(0.70-0.04*abs(spread)), 0.03, base[2]+spread*0.30)
            knee = v(s*0.46, y+0.34, base[2]+spread*0.19)
            if anim == 'walk':
                ph = (t + (0.5 if (j+(s > 0)) % 2 else 0.0)) % 1.0
                foot[2] += 0.20*(0.5-ph*2) if ph < 0.5 else 0.20*(-0.5+(ph-0.5)*2)
                if ph >= 0.5: foot[1] += 0.14*np.sin(np.pi*(ph-0.5)*2); knee[1] += 0.05
            if anim == 'attack' and j == 0: foot = v(s*0.34, 0.10+[0, 0.5, 0.7, 0.3, 0.1][i], 0.55+lunge)
            if k > 0:
                foot = foot*(1-k) + v(s*0.18, y+0.34, base[2])*k; knee = knee*(1-k*0.6) + v(s*0.40, y+0.20, base[2])*k*0.6
            limb(m, base, knee, 0.052, 0.038, 'skin'); limb(m, knee, foot, 0.036, 0.012, 'skin')

def H_(**kw):
    def f(m, anim, i, n): humanoid(m, dict(kw), anim, i, n)
    return f
def Q(**kw):
    def f(m, anim, i, n): quad(m, kw, anim, i, n)
    return f

CREATURES = {  # name: (cell, scale, builder, materials)
 'hollow': (128, 1.0, H_(extra=x_hollow, lean=0.34, hang=0.05), base_mats()),
 'bloater': (128, 1.05, H_(extra=x_bloater, w=1.45, lean=0.08, torso='skin', head=0.85), base_mats(skin='a3ac68', cloth_p='4a3a30', coreglow='d6f23c', eyeglow='ffe060')),
 'spitter': (128, 1.0, H_(extra=x_spitter, w=0.78, lean=0.55, al=1.2, torso='skin'), base_mats(skin='8a7aa8', cloth_p='3a2c44', coreglow='9cf24a', eyeglow='ff70d0')),
 'brute': (160, 1.32, H_(extra=x_brute, w=1.55, lean=0.30, head=0.75, fist=2.3, al=1.15, torso='skin', claws=False), base_mats(skin='b07e6c', cloth_p='38303c', rock='6e6470', eyeglow='ff5a30')),
 'raider': (128, 1.0, H_(extra=x_raider, lean=0.10, sleeves=True, claws=False, handm='dark'), base_mats(skin='c98d68', cloth_j='4a4650', cloth_p='52492f', coreglow='ffd860', eyeglow='f0e8d0')),
 'golem': (160, 1.34, H_(extra=x_golem, w=1.5, lean=0.20, blocky=True, torso='rock', arm='rock', leg='rock', boot='rock', headm='rock', head=0.9, fist=2.6, claws=False, al=1.1), base_mats(rock='817a86', eyeglow='5cf0e0', dark='4a4450')),
 'warden': (192, 1.62, H_(extra=x_warden, w=1.38, lean=0.08, torso='metal', arm='metal', leg='metal', boot='dark', headm='metal', face=False, claws=False, fist=1.7), base_mats(metal='6c6a74', coreglow='ff9428', red='7a2430')),
 'wraith': (128, 1.3, lambda m, a, i, n: wraith(m, {}, a, i, n), base_mats(cloth_j='3a3658', cloth_p='2a2844', bone='b8c4d8', eyeglow='70f4ff', dark='0e0c1a')),
 'choir': (256, 1.90, lambda m, a, i, n: choir(m, {}, a, i, n), base_mats(cloth_j='38224e', cloth_p='241636', bone='e4dcc8', eyeglow='ff5ad8', coreglow='ffb0f0', dark='120a1c')),
 'wolf': (112, 1.05, Q(h=0.56, len=0.46, r=0.19, neck=0.22, head=0.125, leg=0.036, tail=0.40, tailup=-0.08, snout=1.7, ear=1.1, mane='hair', glow=True), base_mats(skin='6c6a74', hair='46424e', eyeglow='ffc828', bone='d8d0c0')),
 'boar': (112, 1.0, Q(h=0.52, len=0.48, r=0.28, neck=0.02, head=0.17, leg=0.045, tail=0.16, tailup=0.05, snout=1.3, ear=0.7, mane='hair', tusks=True, stride=0.26, chest=1.15), base_mats(skin='6e4c3c', hair='33231f')),
 'deer': (128, 1.0, Q(h=0.82, len=0.45, r=0.19, neck=0.44, head=0.11, leg=0.030, tail=0.13, tailup=0.08, snout=1.6, ear=1.3, antlers=True, belly=True, stride=0.40), base_mats(skin='a8703f', bone='e0d4b8')),
 'rabbit': (64, 1.0, Q(h=0.17, len=0.14, r=0.095, neck=0.06, head=0.075, leg=0.022, tail=0.06, tailup=0.05, snout=0.9, ear=2.3, belly=True, stride=0.16), base_mats(skin='a48a70', bone='e8e0d4')),
 'spider': (96, 0.9, lambda m, a, i, n: spider(m, {}, a, i, n), base_mats(skin='4a3848', cloth_j='5e4658', red='c0402c', eyeglow='ff3c2c')),
 'broodmother': (192, 1.95, lambda m, a, i, n: spider(m, {}, a, i, n), base_mats(skin='3c2438', cloth_j='542c46', red='e0a020', eyeglow='b8ff30')),
}

def frame(args):
    name, d, anim, i, n = args
    cell, scale, builder, mats = CREATURES[name]
    m = Model(); builder(m, anim, i, n)
    if scale != 1.0:
        m.prims = [(k, c*scale, R, np.asarray(s)*scale, mat) for k, c, R, s, mat in m.prims]
    return render(m, mats, cell, cell, view=rx(PITCH) @ ry(d*TAU/8), scale=61.0, origin=(cell/2, cell-9))

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[1:] or list(CREATURES)
    cols = sum(n for _, n in ANIMS)
    with Pool(2) as pool:
        for name in names:
            cell = CREATURES[name][0]
            jobs = [(name, d, a, i, n) for d in range(5) for a, n in ANIMS for i in range(n)]
            sheet = Image.new('RGBA', (cell*cols, cell*5))
            for k, im in enumerate(pool.map(frame, jobs, chunksize=4)):
                sheet.paste(im, ((k % cols)*cell, (k//cols)*cell))
            sheet.save(f'{OUT}/{name}.png', optimize=True)
            print(name, end=' ', flush=True)
