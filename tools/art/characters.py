"""Bakes survivor sprite sheets: rows = 8 facings (0 faces camera, 2 faces right),
columns = animation frames, each cell 128x128."""
import json, os, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image
from render3d import *

OUT = os.path.join(os.path.dirname(__file__), '../../assets/sprites/characters')
PITCH = np.radians(14)
TAU = 2*np.pi

LOOKS = {
 'mara':  dict(jacket='b4532f', shirt='d9c9a3', pants='3c4a63', boots='6b4429', skin='d9996c', hair='5a2418', pack='5f6b3a', scarf='d7a63a', gear='4a3b32', style='ponytail'),
 'jonas': dict(jacket='35597a', shirt='b9b4aa', pants='7a6a4c', boots='3d332e', skin='c98d68', hair='6e5a4a', pack='8a5a34', scarf='8f3438', gear='39404a', style='beanie'),
 'idris': dict(jacket='4d6b4a', shirt='8e939b', pants='a5875a', boots='4a3527', skin='8a5a3c', hair='231c22', pack='3f4750', scarf='9a5a2e', gear='2f2c33', style='crop'),
}

def mats_for(lk):
    return {
     'cloth_j': ramp(lk['jacket']), 'cloth_j2': ramp(''.join('%02x' % int(int(lk['jacket'][i:i+2],16)*0.72) for i in (0,2,4))),
     'cloth_s': ramp(lk['shirt']), 'cloth_p': ramp(lk['pants']), 'boots': ramp(lk['boots']),
     'skin': ramp(lk['skin']), 'hair': ramp(lk['hair']), 'pack': ramp(lk['pack']), 'cloth_sc': ramp(lk['scarf']),
     'gear': ramp(lk['gear']), 'metal': ramp('8d96a3'), 'dark': ramp('2b2530'), 'wood': ramp('9a6a3a'),
     'eye': ramp('241c28'), 'lip': ramp('a85a4c'), 'hskin': ramp(lk['skin']), 'hgear': ramp(lk['gear']), 'cross': ramp('3fb56a'),
    }

def ik(root, target, a, b, pole):
    d = target - root; L = np.linalg.norm(d)
    L = min(max(L, abs(a-b)+1e-3), a+b-1e-3); u = norm(d)
    cosA = (a*a + L*L - b*b)/(2*a*L); sinA = np.sqrt(max(0, 1-cosA*cosA))
    p = pole - u*np.dot(pole, u); p = norm(p)
    return root + u*a*cosA + p*a*sinA, root + u*L

def base_pose():
    return dict(hip=0.90, lean=0.04, twist=0.0, head=0.0, root=v(0,0,0), fall=0.0,
                footR=v(-0.11,0.08,0.01), footL=v(0.11,0.08,-0.01),
                handR=v(-0.25,-0.44,0.04), handL=v(0.25,-0.44,0.04),   # relative to chest
                poleR=v(-0.3,0,-1), poleL=v(0.3,0,-1), mag=False)

def gait(p, t, stride, lift, stance, hip, lean, bob, arm, elbow_up, crouch=False):
    for side, key, off in ((-1,'footR',0.0), (1,'footL',0.5)):
        ph = (t+off) % 1.0
        if ph < stance:
            z = stride*(0.5 - ph/stance); y = 0.08
        else:
            s = (ph-stance)/(1-stance)
            z = stride*(-0.5 + (1-np.cos(np.pi*s))/2); y = 0.08 + lift*np.sin(np.pi*s)
        p[key] = v(side*0.11, y, z)
    p['hip'] = hip + bob*np.cos(2*TAU*t + 0.6)
    p['lean'] = lean; p['twist'] = 0.10*np.sin(TAU*t)
    sw = np.sin(TAU*(t+0.25))
    lift_h = elbow_up*1.6
    p['handR'] = v(-0.25, -0.42+lift_h+0.07*abs(sw), -arm*1.15*sw+elbow_up*0.6)
    p['handL'] = v(0.25, -0.42+lift_h+0.07*abs(sw), arm*1.15*sw+elbow_up*0.6)

def aim_hands(p, kick=0.0):
    p['handR'] = v(-0.045, 0.08+kick*0.4, 0.46-kick)
    p['handL'] = v(0.02, 0.05+kick*0.4, 0.44-kick)
    p['poleR'] = v(-1,-0.7,0); p['poleL'] = v(1,-0.7,0)

def pose(anim, i, n):
    p = base_pose(); t = i/n
    if anim == 'idle':
        b = np.sin(TAU*t); p['hip'] = 0.90+0.008*b
        p['handR'] = v(-0.25,-0.44+0.010*b,0.04); p['handL'] = v(0.25,-0.44+0.010*b,0.04)
    elif anim == 'walk': gait(p, t, 0.54, 0.12, 0.60, 0.885, 0.07, 0.016, 0.20, 0.02)
    elif anim == 'run':  gait(p, t, 0.82, 0.24, 0.40, 0.855, 0.22, 0.030, 0.26, 0.17)
    elif anim == 'sprint': gait(p, t, 1.02, 0.34, 0.32, 0.840, 0.38, 0.034, 0.36, 0.20)
    elif anim == 'crouch_idle':
        b = np.sin(TAU*t)
        p.update(hip=0.56+0.008*b, lean=0.48, head=-0.3)
        p['footR']=v(-0.14,0.08,0.20); p['footL']=v(0.14,0.08,-0.22)
        p['handR']=v(-0.21,-0.10,0.22); p['handL']=v(0.21,-0.04,0.28)
    elif anim == 'crouch_walk':
        gait(p, t, 0.44, 0.10, 0.62, 0.57, 0.50, 0.012, 0.12, 0.10); p['head'] = -0.3
    elif anim == 'jump':
        hips = [0.66, 0.92, 0.90, 0.88, 0.90, 0.68][i]
        fy = [0.08, 0.10, 0.34, 0.38, 0.18, 0.08][i]
        hy = [-0.40, -0.05, 0.22, 0.12, -0.10, -0.34][i]
        p.update(hip=hips, lean=[0.35,0.05,0.12,0.10,0.06,0.30][i])
        p['footR']=v(-0.12,fy,0.14 if 0<i<5 else 0.08); p['footL']=v(0.12,fy*0.6+0.03,-0.12)
        p['handR']=v(-0.34,hy,0.06); p['handL']=v(0.34,hy,0.06)
    elif anim == 'aim':
        aim_hands(p); p['hip']=0.875+0.005*np.sin(TAU*t)
        p['footR']=v(-0.15,0.08,-0.14); p['footL']=v(0.14,0.08,0.16); p['lean']=0.10
    elif anim == 'aim_walk':
        gait(p, t, 0.42, 0.10, 0.62, 0.865, 0.11, 0.010, 0, 0); p['twist']=0; aim_hands(p)
    elif anim == 'shoot':
        aim_hands(p, [0.0, 0.085, 0.05, 0.015][i]); p['hip']=0.875
        p['footR']=v(-0.15,0.08,-0.14); p['footL']=v(0.14,0.08,0.16)
        p['lean']=[0.10,0.02,0.05,0.09][i]
    elif anim == 'reload':
        aim_hands(p)
        p['handR']=v(-0.09,0.00,0.34)
        lh = [v(0.02,0.0,0.34), v(0.10,-0.08,0.28), v(0.17,-0.30,0.12), v(0.19,-0.36,0.08),
              v(0.12,-0.18,0.24), v(-0.02,-0.07,0.33), v(-0.05,0.0,0.34), v(0.0,0.04,0.38)][i]
        p['handL']=lh; p['mag'] = 2 <= i <= 5; p['head']=0.22
        p['footR']=v(-0.13,0.08,-0.08); p['footL']=v(0.13,0.08,0.10)
    elif anim == 'melee':
        k = [v(-0.32,0.24,-0.04), v(-0.30,0.46,-0.22), v(-0.20,0.38,0.22), v(0.05,0.02,0.46), v(0.16,-0.22,0.30), v(-0.18,-0.14,0.18)][i]
        p['handR']=k; p['handL']=v(0.32,0.02,0.18)
        p['twist']=[-0.3,-0.55,-0.1,0.35,0.5,0.15][i]; p['lean']=[0.0,-0.10,0.12,0.34,0.36,0.14][i]
        p['hip']=[0.89,0.90,0.86,0.81,0.80,0.87][i]; p['poleR']=v(-1,-0.2,-0.4)
        p['footR']=v(-0.14,0.08,-0.18); p['footL']=v(0.14,0.08,0.20)
    elif anim == 'cast':
        p['handR']=[v(-0.24,-0.20,0.14), v(-0.28,0.20,0.00), v(-0.22,0.30,0.10), v(-0.10,0.14,0.44), v(-0.09,0.12,0.47), v(-0.20,-0.12,0.30)][i]
        p['handL']=[v(0.22,-0.30,0.10), v(0.20,-0.06,0.20), v(0.14,0.04,0.30), v(0.06,0.06,0.42), v(0.06,0.04,0.42), v(0.20,-0.24,0.18)][i]
        p['lean']=[0.04,-0.08,-0.10,0.20,0.24,0.10][i]; p['poleR']=v(-1,-0.6,-0.2); p['poleL']=v(1,-0.6,-0.2)
        p['footR']=v(-0.15,0.08,-0.14); p['footL']=v(0.14,0.08,0.18)
    elif anim == 'interact':
        k = np.sin(np.pi*i/(n-1))
        p.update(hip=0.90-0.20*k, lean=0.04+0.50*k, head=0.1*k)
        p['handR']=v(-0.25,-0.44,0.04)*(1-k)+v(-0.10,-0.14,0.48)*k
        p['footL']=v(0.12,0.08,0.02+0.18*k)
    elif anim == 'hurt':
        k = [1.0, 0.65, 0.25][i]
        p.update(lean=-0.30*k, head=-0.35*k, hip=0.90-0.06*k, twist=0.35*k)
        p['handR']=v(-0.36,0.0*k-0.05,0.16*k); p['handL']=v(0.16,0.02,0.22*k)
    elif anim == 'death':
        k = i/(n-1)
        p.update(hip=0.90-0.30*min(1,k*2.2), lean=-0.25*min(1,k*2), head=-0.4*k)
        p['fall'] = max(0, (k-0.2)/0.8)**1.6 * np.radians(90)
        p['handR']=v(-0.25-0.22*k,-0.44+0.70*k,0.04); p['handL']=v(0.25+0.22*k,-0.44+0.62*k,0.04)
        p['footL']=v(0.11+0.06*k,0.08,0.12*min(1,k*3))
    return p

def build(lk, p):
    m = Model()
    pelvis = v(0, p['hip'], 0) + p['root']
    RT = ry(p['twist']) @ rx(p['lean'])
    T = lambda x,y,z: pelvis + RT @ v(x,y,z)
    chest = T(0, 0.34, 0)
    # legs
    for side, key in ((-1,'footR'), (1,'footL')):
        hipj = pelvis + v(side*0.095, -0.01, 0)
        knee, ankle = ik(hipj, p[key]+p['root'], 0.43, 0.42, v(side*0.12, 0, 1))
        m.limb(hipj, knee, 0.100, 0.076, 'cloth_p'); m.limb(knee, ankle, 0.078, 0.062, 'cloth_p')
        m.ell(knee+v(0,0,0.045), (0.050,0.058,0.040), 'gear')
        m.limb(ankle+v(0,0.09,0), ankle, 0.064, 0.070, 'boots')
        m.ell(ankle+v(0,-0.025,0.05), (0.070,0.052,0.125), 'boots')
        m.box(ankle+v(0,-0.065,0.045), (0.066,0.014,0.118), 'dark')
    # hips, belt, torso
    m.ell(T(0,0.02,0), (0.150,0.100,0.108), 'cloth_p', RT)
    m.ell(T(0,0.19,0), (0.150,0.170,0.108), 'cloth_j', RT)
    m.ell(T(0,0.34,0.0), (0.182,0.160,0.122), 'cloth_j', RT)
    m.ell(T(0,0.085,0), (0.160,0.036,0.118), 'gear', RT)
    m.box(T(0,0.085,0.116), (0.028,0.024,0.008), 'metal', RT)
    m.box(T(0.11,0.055,0.095), (0.040,0.048,0.030), 'gear', RT)
    m.box(T(0,0.29,0.119), (0.040,0.150,0.012), 'cloth_s', RT)     # open front
    for sx in (-1,1):
        m.box(T(sx*0.048,0.27,0.124), (0.008,0.165,0.010), 'cloth_j2', RT)
        m.box(T(sx*0.105,0.25,0.108), (0.045,0.040,0.016), 'cloth_j2', RT)  # pocket
        m.box(T(sx*0.118,0.36,0.108), (0.020,0.125,0.016), 'gear', RT)      # pack strap
    m.ell(T(0,0.485,0.012), (0.108,0.052,0.100), 'cloth_sc', RT)
    m.ell(T(0.03,0.435,0.095), (0.048,0.062,0.030), 'cloth_sc', RT)
    # backpack with bedroll
    m.box(T(0,0.27,-0.170), (0.128,0.150,0.070), 'pack', RT)
    m.ell(T(0,0.39,-0.170), (0.135,0.065,0.080), 'pack', RT)
    m.box(T(0,0.19,-0.250), (0.085,0.060,0.022), 'pack', RT)
    m.box(T(0,0.255,-0.276), (0.012,0.012,0.008), 'metal', RT)
    m.limb(T(-0.140,0.480,-0.155), T(0.140,0.480,-0.155), 0.058, 0.058, 'cloth_s')
    for sx in (-0.07,0.07): m.box(T(sx,0.480,-0.155), (0.012,0.064,0.064), 'gear', RT)
    if lk.get('cross'):
        for sx, sy in ((0.020,0.052), (0.052,0.018)):
            m.box(T(-0.085,0.33,0.122), (sx,sy,0.006), 'cross', RT)
    # holster
    if True:
        m.box(T(-0.165,-0.04,0.01), (0.030,0.080,0.042), 'gear', RT)
        m.box(T(-0.170,0.045,0.0), (0.020,0.030,0.024), 'dark', RT)
    # arms
    hands = {}
    for side, hk, pk in ((-1,'handR','poleR'), (1,'handL','poleL')):
        sh = T(side*0.200, 0.405, 0)
        target = chest + ry(p['twist']) @ p[hk]
        elbow, hand = ik(sh, target, 0.285, 0.265, RT @ p[pk])
        m.ell(sh, (0.074,0.072,0.074), 'cloth_j')
        m.limb(sh, elbow, 0.064, 0.050, 'cloth_j'); m.limb(elbow, hand, 0.050, 0.038, 'cloth_j')
        m.ell(elbow+(hand-elbow)*0.82, (0.046,0.046,0.046), 'cloth_j2')
        m.ell(hand, (0.045,0.048,0.048), 'hskin'); m.ell(hand+v(0,0.008,-0.01), (0.043,0.040,0.043), 'hgear')
        hands[side] = (hand, norm(hand-elbow))
    # head
    neck = T(0, 0.50, 0)
    RH = ry(p['twist']*0.3) @ rx(p['lean']*0.35 + p['head'])
    hc = neck + RH @ v(0, 0.140, 0.008)
    H = lambda x,y,z: hc + RH @ v(x,y,z)
    m.limb(neck+v(0,-0.02,0), hc, 0.050, 0.050, 'skin')
    m.ell(hc, (0.122,0.136,0.124), 'skin', RH)
    for sx in (-1,1):
        m.box(H(sx*0.046,0.004,0.121), (0.014,0.020,0.008), 'eye', RH)
        m.box(H(sx*0.050,0.040,0.120), (0.026,0.007,0.008), 'hair', RH)
        m.ell(H(sx*0.122,-0.005,0.0), (0.020,0.034,0.026), 'skin', RH)
    m.ell(H(0,-0.026,0.122), (0.018,0.024,0.020), 'skin', RH)
    st = lk['style']
    if st != 'beanie':
        m.box(H(0,-0.068,0.110), (0.026,0.006,0.008), 'lip', RH)
    if st == 'ponytail':
        m.ell(H(0,0.040,-0.028), (0.142,0.128,0.132), 'hair', RH)
        m.ell(H(-0.045,0.100,0.082), (0.095,0.045,0.052), 'hair', RH @ rz(0.35))
        m.ell(H(0.070,0.092,0.072), (0.065,0.042,0.050), 'hair', RH @ rz(-0.5))
        for sx in (-1,1): m.ell(H(sx*0.122,-0.02,0.02), (0.028,0.095,0.050), 'hair', RH)
        m.ell(H(0,0.07,-0.145), (0.042,0.036,0.036), 'cloth_sc', RH)
        sway = v(0.02*np.sin(p['twist']*8),0,0)
        m.limb(H(0,0.06,-0.165), H(0,-0.06,-0.215)+sway, 0.055, 0.050, 'hair')
        m.limb(H(0,-0.06,-0.215)+sway, H(0,-0.19,-0.180)+sway, 0.050, 0.018, 'hair')
    elif st == 'beanie':
        m.ell(H(0,0.066,-0.010), (0.140,0.108,0.140), 'cloth_sc', RH)
        m.ell(H(0,0.050,-0.004), (0.142,0.034,0.142), 'gear', RH)
        m.ell(H(0,-0.02,-0.055), (0.130,0.100,0.090), 'hair', RH)
        m.ell(H(0,-0.082,0.062), (0.090,0.064,0.074), 'hair', RH)
        m.box(H(0,-0.058,0.132), (0.030,0.007,0.008), 'lip', RH)
    else:
        m.ell(H(0,0.052,-0.020), (0.132,0.106,0.130), 'hair', RH)
        m.ell(H(0,0.108,0.030), (0.085,0.048,0.085), 'hair', RH)
        m.ell(H(0,-0.092,0.058), (0.080,0.046,0.070), 'hair', RH)
        m.box(H(0,-0.064,0.124), (0.026,0.007,0.010), 'lip', RH)
    if p['mag']:
        hl = hands[1][0]; m.box(hl+v(0,0.04,0.02), (0.016,0.050,0.024), 'metal')
    if p['fall'] > 0:
        F = rx(-p['fall']); shift = v(0, 0.21*np.sin(p['fall']), 0.70*np.sin(p['fall']))
        m.prims = [(k, F@c+shift, F@R, s, mat) for k,c,R,s,mat in m.prims]
    else:
        F, shift = I, v(0,0,0)
    m.hand = F@hands[-1][0]+shift; m.chest = F@chest+shift; m.forearm = F@hands[-1][1]
    return m

ANIMS = {  # name: (frames, fps, loops)
 'idle':(6,6,True), 'walk':(8,11,True), 'run':(8,13,True), 'sprint':(8,15,True),
 'crouch_idle':(4,4,True), 'crouch_walk':(8,9,True), 'jump':(6,10,False),
 'aim':(4,4,True), 'aim_walk':(8,10,True), 'shoot':(4,16,False), 'reload':(8,6,False),
 'melee':(6,13,False), 'cast':(6,11,False), 'interact':(6,10,False), 'hurt':(3,9,False), 'death':(8,8,False),
}

SCALE, ORIGIN = 61.0, (64, 119)

def frame(args):
    look, anim, d, i = args
    lk = LOOKS[look] if look in LOOKS else NPCS[look]; n = ANIMS[anim][0]
    m = build(lk, pose(anim, i, n))
    view = rx(PITCH) @ ry(d*TAU/8)
    return render(m, mats_for(lk), 128, 128, view=view, scale=SCALE, origin=ORIGIN, mark=('hskin','hgear'))

def anchors(anim):
    """Where the right hand lands in each cell, and whether it is nearer than the chest."""
    n = ANIMS[anim][0]; out = []
    for d in range(8):
        view = rx(PITCH) @ ry(d*TAU/8)
        for i in range(n):
            m = build(LOOKS['mara'], pose(anim, i, n))
            c = view @ m.hand; dz = (view @ (m.hand - m.chest))[2]
            out.append([int(round(ORIGIN[0]+c[0]*SCALE)), int(round(ORIGIN[1]-c[1]*SCALE)), 1 if dz > -0.03 else 0])
    return out

def weapon_rots(cls):
    """Weapon orientations (character space), one per column of its sprite sheet."""
    if cls == 'gun':
        return [rx(0.9), I, rx(-0.22), rx(-0.45) @ rz(0.6)]
    if cls == 'magic':
        return [rx(0.12), rx(-0.35), rx(-0.7), rx(0.2), rx(1.15), rx(1.35), rx(0.7)]
    out = [rx(1.9)]
    for i in range(6):
        m = build(LOOKS['mara'], pose('melee', i, 6))
        d = norm(m.forearm + v(0,0.9,0.25))
        z = -norm(np.cross(d, v(1,0,0)))
        out.append(np.column_stack([norm(np.cross(d, z)), d, z]))
    return out

def bake(look, anims, pool, folder):
    os.makedirs(folder, exist_ok=True)
    for anim in anims:
        n = ANIMS[anim][0]
        frames = pool.map(frame, [(look, anim, d, i) for d in range(8) for i in range(n)])
        sheet = Image.new('RGBA', (128*n, 1024))
        for k, im in enumerate(frames):
            sheet.paste(im, ((k % n)*128, (k//n)*128))
        sheet.save(f'{folder}/{anim}.png', optimize=True)

NPCS = {
 'bram': dict(jacket='7a5a3a', shirt='b9b4aa', pants='4a4438', boots='3d332e', skin='c98d68', hair='b0a89c', pack='5a4a34', scarf='6a7a4a', gear='39322c', style='beanie'),
 'sena': dict(jacket='d8d4c8', shirt='6a8aa0', pants='3f5a66', boots='4a3527', skin='a5704a', hair='1f1820', pack='8a3f3f', scarf='3f8a6a', gear='4a4a52', style='ponytail', cross=True),
 'rook': dict(jacket='3a3440', shirt='7a2f2f', pants='2f2c33', boots='241f22', skin='d9996c', hair='8f2a22', pack='2f2c33', scarf='c0392b', gear='1f1c22', style='crop'),
}

if __name__ == '__main__':
    with Pool(2) as pool:
        for look in LOOKS:
            bake(look, ANIMS, pool, f'{OUT}/{look}')
            print(look, 'done')
        for look in NPCS:
            bake(look, ['idle'], pool, f'{OUT}/{look}')
    meta = {a: {'frames': n, 'fps': f, 'loop': l, 'a': anchors(a)} for a,(n,f,l) in ANIMS.items()}
    json.dump(meta, open(f'{OUT}/animations.json','w'), separators=(',',':'))
