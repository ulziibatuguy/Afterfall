"""Synthesises every sound and the ambient score; no external samples."""
import os, wave
import numpy as np
OUT = os.path.join(os.path.dirname(__file__), '../../assets/audio'); R = 22050
rng = np.random.default_rng(3)
def T(d): return np.arange(int(R*d))/R
def noise(d): return rng.uniform(-1,1,int(R*d))
def lp(x, fc):
    a = np.exp(-2*np.pi*fc/R); y = np.empty_like(x); s = 0.0
    for i,v in enumerate(x): s = (1-a)*v + a*s; y[i] = s
    return y
def env(x, attack, decay):
    t = np.arange(len(x))/R; return x*np.minimum(1, t/max(attack,1e-4))*np.exp(-t/decay)
def save(n, x, peak=0.8):
    x = x/(np.abs(x).max()+1e-9)*peak
    with wave.open(f'{OUT}/{n}.wav','wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x*32767).astype(np.int16).tobytes())
def loopable(x, f=1.0):
    n = int(R*f); k = np.linspace(0,1,n); y = x[:-n].copy(); y[:n] = y[:n]*k + x[-n:]*(1-k); return y

save('shot', env(noise(0.5),0.001,0.06) + env(lp(noise(0.5),600),0.001,0.18)*2 + env(np.sin(2*np.pi*90*T(0.5)),0.001,0.07), 0.95)
def click(f, d=0.08): return env(noise(d)*0.6+np.sin(2*np.pi*f*T(d)),0.001,0.012)
def seq(parts, dur):
    x = np.zeros(int(R*dur))
    for at, s in parts: i = int(R*at); x[i:i+len(s)] += s[:len(x)-i]
    return x
save('reload', seq([(0.02,click(900)),(0.22,click(500)),(0.78,click(700)),(0.98,click(1500)),(1.08,click(1100))],1.3), 0.6)
save('empty', click(2000), 0.4)
save('swing', env(lp(noise(0.3),1400)-lp(noise(0.3),300),0.09,0.06), 0.5)
save('hit', env(lp(noise(0.2),900),0.001,0.04)+env(np.sin(2*np.pi*140*T(0.2)),0.001,0.05), 0.8)
save('can', env(sum(np.sin(2*np.pi*f*T(0.4)) for f in (1180,1710,2630,3900))+noise(0.4),0.001,0.09), 0.6)
for i in range(3):
    save(f'step_grass{i}', env(lp(noise(0.14),2200+i*500)-lp(noise(0.14),500),0.008,0.035), 0.35)
    save(f'step_wood{i}', env(np.sin(2*np.pi*(120+i*18)*T(0.12))+lp(noise(0.12),700),0.002,0.025), 0.45)
t = T(0.7); save('door', env(np.sign(np.sin(2*np.pi*(70*t+25*np.sin(5*t))))*0.4+lp(noise(0.7),500),0.05,0.25), 0.45)
save('crate', seq([(0.0,env(lp(noise(0.2),700),0.001,0.05)),(0.12,click(300)),(0.3,env(np.sin(2*np.pi*880*T(0.4)),0.005,0.12)*0.5),(0.38,env(np.sin(2*np.pi*1320*T(0.4)),0.005,0.14)*0.5)],0.8), 0.6)
save('hurt', env(np.sin(2*np.pi*(210-110*T(0.3))*T(0.3))+lp(noise(0.3),800)*0.6,0.004,0.09), 0.7)
save('ui', env(np.sin(2*np.pi*660*T(0.1)),0.002,0.03), 0.35)
save('radio', seq([(0,lp(noise(1.6),3000)-lp(noise(1.6),600)),(0.1,env(np.sin(2*np.pi*1040*T(0.2)),0.01,0.3)),(0.45,env(np.sin(2*np.pi*780*T(0.2)),0.01,0.3))],1.6)*np.linspace(1,0.15,int(R*1.6)), 0.4)
t = T(13); gust = 0.55+0.45*np.sin(2*np.pi*t/6)*np.sin(2*np.pi*t/4)
wind = lp(noise(13),420)*gust
for at in (1.2, 3.9, 4.3, 7.6, 10.1, 10.45):
    d = 0.16; u = T(d); f = 2600+rng.uniform(-500,900)
    chirp = np.sin(2*np.pi*(f*u + 3500*u*u))*np.sin(np.pi*u/d)**2
    i = int(at*R); wind[i:i+len(chirp)] += chirp*0.06
    wind[i+int(R*0.2):i+int(R*0.2)+len(chirp)] += chirp*0.04
save('ambience', loopable(wind), 0.35)
c = lp(noise(5),900)*0.25
for _ in range(90):
    i = rng.integers(len(c)-600); c[i:i+600] += env(noise(600/R),0.0005,0.004)*rng.uniform(0.2,1)
save('fire', loopable(c, 0.5), 0.6)
# slow pad score: Am - F - C - G, 32 s seamless loop with a sparse plucked motif
def hz(n): return 440*2**((n-69)/12)
music = np.zeros(int(R*32))
for k, chord in enumerate(((45,57,60,64),(41,53,57,60),(48,55,60,64),(43,55,59,62))):
    d = 9.5; t = T(d); e = np.minimum(1, t/2.2)*np.minimum(1, (d-t)/2.2)
    s = sum(np.sin(2*np.pi*hz(n)*t)+0.5*np.sin(2*np.pi*hz(n)*1.004*t)+0.18*np.sin(4*np.pi*hz(n)*t) for n in chord)*e
    i = int(k*8*R); idx = (np.arange(len(s))+i) % len(music); np.add.at(music, idx, s*0.16)
    for j, n in enumerate((chord[3]+12, chord[2]+12, chord[1]+12)):
        p = env(np.sin(2*np.pi*hz(n)*T(2.5))+0.3*np.sin(6*np.pi*hz(n)*T(2.5)),0.004,0.6)
        np.add.at(music, (np.arange(len(p))+int((k*8+1.5+j*1.75)*R)) % len(music), p*0.28)
save('music', lp(music, 3200), 0.5)
def sweep(f0, f1, d): t = T(d); return np.sin(2*np.pi*(f0*t + (f1-f0)*t*t/(2*d)))
save('bow', env(sweep(420,120,0.22)+lp(noise(0.22),2500)*0.5,0.002,0.05), 0.55)
save('cast_fire', env(lp(noise(0.6),900)*2+sweep(90,260,0.6),0.04,0.18), 0.7)
save('cast_ice', env(sweep(1800,2600,0.5)*0.5+sweep(2700,3900,0.5)*0.3+noise(0.5)*0.15,0.01,0.12), 0.45)
save('zap', env(np.sign(sweep(1400,120,0.35))*0.5+noise(0.35)*(np.sin(2*np.pi*37*T(0.35))>0),0.001,0.09), 0.55)
save('void', env(sweep(220,55,0.8)+sweep(227,57,0.8)+lp(noise(0.8),400),0.08,0.3), 0.7)
save('boom', env(lp(noise(1.0),350)*4+sweep(110,30,1.0),0.002,0.28)+env(noise(1.0),0.001,0.05)*0.6, 0.95)
def voice(f0, f1, d, rough):
    x = np.sign(sweep(f0,f1,d))*0.5+sweep(f0*1.5,f1*1.4,d)*0.4
    return lp(x*(1+rough*np.sin(2*np.pi*31*T(d))),1100)+lp(noise(d),600)*0.4
save('growl', env(voice(110,70,0.7,0.8),0.08,0.3), 0.6)
save('die', env(voice(190,60,0.6,0.5),0.01,0.18), 0.65)
save('bark', seq([(0.0,env(voice(260,190,0.14,0.3),0.005,0.05)),(0.18,env(voice(300,200,0.16,0.3),0.005,0.05))],0.4), 0.6)
save('roar', env(voice(85,45,1.6,0.9)+voice(128,66,1.6,0.6),0.15,0.6), 0.95)
save('spit', env(lp(noise(0.3),1800)-lp(noise(0.3),400)+sweep(300,90,0.3),0.005,0.07), 0.55)
save('craft', seq([(0.0,click(420,0.1)),(0.12,click(520,0.1)),(0.26,env(np.sin(2*np.pi*990*T(0.3)),0.004,0.09)*0.6)],0.6), 0.55)
save('pickup', env(sweep(620,1240,0.12),0.002,0.05), 0.4)
save('heal', seq([(0.0,env(np.sin(2*np.pi*523*T(0.4)),0.01,0.15)),(0.1,env(np.sin(2*np.pi*659*T(0.4)),0.01,0.15)),(0.2,env(np.sin(2*np.pi*784*T(0.5)),0.01,0.2))],0.8), 0.45)
save('quest', seq([(j*0.11,env(np.sin(2*np.pi*f*T(0.6))+0.25*np.sin(4*np.pi*f*T(0.6)),0.008,0.22)) for j,f in enumerate((392,523,659,784))],1.0), 0.5)
save('deny', env(np.sign(np.sin(2*np.pi*150*T(0.15))),0.002,0.05), 0.25)
c = lp(noise(9),240)*(0.7+0.3*np.sin(2*np.pi*T(9)/4.5))
for at in (1.1, 2.9, 4.2, 6.4, 7.8):
    d = env(sweep(1500,800,0.09),0.002,0.025)*0.5; i = int(at*R); c[i:i+len(d)] += d; c[i+int(R*0.24):i+int(R*0.24)+len(d)] += d*0.3
save('cave', loopable(c), 0.4)
# driving low pulse for fights: 8 s loop
b = np.zeros(int(R*8))
for k in range(32):
    kick = env(sweep(120,45,0.22),0.002,0.07); i = int(k*0.25*R); 
    if k % 2 == 0: np.add.at(b, (np.arange(len(kick))+i) % len(b), kick)
    n = (38,38,38,41,36,36,43,41)[(k//4) % 8]
    p = env(np.sign(np.sin(2*np.pi*hz(n)*T(0.22)))*0.35+np.sin(4*np.pi*hz(n)*T(0.22))*0.3,0.004,0.09)
    np.add.at(b, (np.arange(len(p))+i) % len(b), p)
    if k % 4 == 2: h = env(noise(0.12),0.001,0.03)*0.35; np.add.at(b, (np.arange(len(h))+i) % len(b), h)
save('battle', lp(b, 2600), 0.55)
print('audio ok')
