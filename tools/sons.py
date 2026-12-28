"""Tous les sons du jeu, synthétisés avec numpy (aucun fichier tiers). Usage : python3 tools/sons.py"""
import os, wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
SR = 32000; OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio"); os.makedirs(OUT, exist_ok=True)
R = np.random.default_rng(7)
T = lambda d: np.arange(int(d * SR)) / SR
noise = lambda d: R.normal(size=int(d * SR))
def filt(x, lo=None, hi=None, o=2):
    if lo and hi: s = butter(o, [lo, hi], "band", fs=SR, output="sos")
    elif lo: s = butter(o, lo, "high", fs=SR, output="sos")
    else: s = butter(o, hi, "low", fs=SR, output="sos")
    return sosfilt(s, x)
def env(d, a=.003, k=6.0): t = T(d); return np.minimum(t / a, 1) * np.exp(-k * t / d)
def sweep(d, f0, f1, p=1.0): t = T(d); f = f0 + (f1 - f0) * (t / d) ** p; return np.sin(2 * np.pi * np.cumsum(f) / SR)
def modes(d, fs, amps, ks): t = T(d); return sum(a * np.sin(2 * np.pi * f * t + R.uniform(0, 6)) * np.exp(-k * t) for f, a, k in zip(fs, amps, ks))
def mix(*xs): n = max(len(x) for x in xs); o = np.zeros(n); [o.__setitem__(slice(0, len(x)), o[:len(x)] + x) for x in xs]; return o
def at(x, t): return np.concatenate([np.zeros(int(t * SR)), x])
def save(name, x, peak=.85, sr=SR, fade=.01):
    x = np.asarray(x); n = int(fade * SR); x = x.copy(); x[-n:] *= np.linspace(1, 0, n); x = np.tanh(x / (np.abs(x).max() + 1e-9) * 1.3) / np.tanh(1.3) * peak
    with wave.open(f"{OUT}/{name}.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((x * 32767).astype("<i2").tobytes())
def voice(d, f0, f1, form, rough=.3, vib=0):
    """Cri : dent de scie bruitée passée dans deux formants."""
    t = T(d); f = np.linspace(f0, f1, len(t)) * (1 + vib * np.sin(2 * np.pi * 7 * t)) * (1 + rough * .15 * filt(noise(d), hi=60)); ph = np.cumsum(f) / SR
    s = 2 * (ph % 1) - 1 + rough * noise(d) * .5
    return sum(filt(s, c * .8, c * 1.25) for c in form) * np.sin(np.pi * np.clip(t / d, 0, 1)) ** .5

save("clic", filt(noise(.03), 1500, 6000) * env(.03), .5)
save("pas", mix(filt(noise(.12), 120, 900) * env(.12, k=8), at(filt(noise(.07), 1500, 5000) * env(.07) * .25, .02)), .6)
save("saut", mix(sweep(.16, 170, 340) * env(.16, k=4) * .6, filt(noise(.12), 300, 1500) * env(.12) * .4), .5)
save("glisse", filt(noise(.6), 300, 2400) * np.sin(np.pi * T(.6) / .6) ** .7, .6)
save("ruee", filt(noise(.28), 400, 3000) * np.sin(np.pi * T(.28) / .28) ** 2, .6)
save("souffle", filt(noise(.2), 700, 4200) * np.sin(np.pi * T(.2) / .2) ** 3, .55)
save("tinte", modes(.35, [1870, 2950, 4400, 6100], [1, .7, .5, .3], [14, 18, 24, 30]) + np.pad(filt(noise(.02), 3000) * env(.02), (0, int(.35 * SR) - int(.02 * SR))) * .6, .6)
save("impact", mix(sweep(.14, 190, 60) * env(.14, k=5), filt(noise(.09), 200, 2600) * env(.09) * .8), .85)
save("roche", mix(sweep(.12, 150, 55) * env(.12), filt(noise(.22), 500, 5200) * env(.22, k=7) * .8, *[at(filt(noise(.04), 900, 4000) * env(.04) * .35, t) for t in (.10, .17, .22, .31)]), .8)
save("minerai", mix(modes(.55, [1230, 1960, 3110, 4870, 6500], [1, .8, .7, .4, .3], [9, 11, 14, 18, 22]), filt(noise(.1), 600, 5000) * env(.1) * 1.1, sweep(.08, 220, 90) * env(.08)), .8)
save("filon_casse", mix(sweep(.3, 130, 40) * env(.3) * 1.3, filt(noise(.5), 300, 4500) * env(.5, k=6), *[at(modes(.4, [1500 * k, 2300 * k, 3700 * k], [.3, .25, .2], [10, 13, 17]), .05 + .07 * i) for i, k in enumerate((1, 1.19, 1.5, 2))]), .9)
save("parade", modes(.9, [980, 1570, 2480, 3920, 5300], [1, .9, .8, .5, .4], [4, 5, 6, 9, 12]) + np.pad(filt(noise(.04), 2000) * env(.04), (0, int(.9 * SR) - int(.04 * SR))), .85)
save("aie", voice(.28, 430, 250, (700, 1500), .35), .7); save("grogne", voice(.4, 150, 105, (420, 950), .5), .6)
save("degaine", filt(noise(.22), 2500, 9000) * (T(.22) / .22) * env(.22, k=2) + modes(.22, [2600, 4100], [.3, .2], [9, 12]), .45)
save("mange", mix(*[at(filt(noise(.07), 500, 3800) * env(.07), t) for t in (0, .15, .31, .46)]), .6)
arp = lambda fs, dt, d, k=5: mix(*[at(modes(d, [f, f * 2, f * 3.01], [1, .35, .15], [k, k * 1.6, k * 2.5]), i * dt) for i, f in enumerate(fs)])
save("soin", arp([523, 659, 784], .07, .5), .45); save("ramasse", arp([880, 1320], .045, .18, 16), .45); save("valide", arp([587, 880], .08, .35, 8), .5)
save("piece", modes(.3, [2637, 3951, 5920], [1, .6, .35], [15, 18, 24]), .5); save("cloche", modes(1.1, [1568, 2349, 4180], [1, .5, .3], [4, 6, 10]) + np.concatenate([np.zeros(int(.16 * SR)), modes(.94, [1318, 1975, 3520], [1, .5, .3], [4, 6, 10])]), .5)
save("fanfare", arp([392, 523, 659, 784, 1047], .10, .9, 3.2), .6)
save("enclume", mix(modes(1.0, [845, 1390, 2245, 3560, 5210, 7300], [1, .9, .9, .6, .4, .3], [5, 6, 7, 10, 13, 18]), sweep(.09, 260, 80) * env(.09) * 1.4, filt(noise(.03), 1500) * env(.03)), .9)
save("trempe", filt(noise(1.6), 1800, 9000) * np.exp(-2.2 * T(1.6)) * (1 + .5 * filt(noise(1.6), hi=25) * 8).clip(.2, 2) + filt(noise(1.6), 200, 700) * np.exp(-5 * T(1.6)) * .6, .75)
save("soufflet", filt(noise(.5), 150, 1100) * np.sin(np.pi * T(.5) / .5) ** 1.4, .6)
save("feu", mix(sweep(.4, 60, 160) * env(.4, .1, 3) * .7, filt(noise(.9), 200, 2200) * np.sin(np.pi * T(.9) / .9)), .7)
save("explosion", mix(sweep(.9, 110, 28, .5) * env(.9, k=4) * 1.8, filt(noise(1.2), hi=1800) * env(1.2, k=5) * 1.6, filt(noise(.15), 1500) * env(.15) * .6), .98)
save("saut_slime", sweep(.2, 140, 420, 2) * env(.2, .02, 3) + filt(noise(.2), 300, 1200) * env(.2) * .3, .55)
save("cri_rat", mix(voice(.13, 1500, 2100, (2400, 3900), .3), at(voice(.16, 1900, 1300, (2400, 3900), .3), .15)), .55)
save("cri_chauve_souris", mix(*[at(sweep(.05, 4600, 3300) * env(.05, .004, 3), t) for t in (0, .07, .14, .24)]), .4)
save("cri_slime", mix(*[at(sweep(.12, 160 + 60 * i, 330 + 80 * i, 2) * env(.12, .02, 3), .11 * i) for i in range(3)]), .5)
clac = lambda: modes(.08, [R.uniform(700, 1000), R.uniform(1500, 2200)], [1, .6], [55, 70]) + np.pad(filt(noise(.01), 1500), (0, int(.08 * SR) - int(.01 * SR))) * .3
save("cri_squelette", mix(*[at(clac(), t) for t in (0, .08, .15, .25, .31, .36)]), .6); save("mort_os", mix(*[at(clac() * R.uniform(.5, 1), t) for t in np.sort(R.uniform(0, .75, 13))]), .75)
save("cri_zombie", voice(1.0, 95, 70, (380, 820, 2100), .7, .03), .65); save("mort_bete", mix(voice(.32, 520, 170, (700, 1400), .5), at(filt(noise(.2), 200, 1500) * env(.2) * .6, .1)), .6)

# --- ambiances en boucle : nappe modale + gouttes + souffle. Bouclage par fondu croisé.
def loopify(x, f): n = int(f * SR); y = x[:-n].copy(); w = np.linspace(0, 1, n); y[:n] = y[:n] * w ** .5 + x[-n:] * (1 - w) ** .5; return y
def ambiance(name, root, scale, air, goutte, extra=None, D=26, bright=1.0):
    d = D + 3; t = T(d); x = np.zeros(len(t))
    for i, s in enumerate((0, 7, 12)):
        f = root * 2 ** (s / 12); x += (np.sin(2 * np.pi * f * t + 1.5 * np.sin(2 * np.pi * .07 * (i + 1) * t)) + .35 * np.sin(4 * np.pi * f * 1.002 * t)) * (.5 + .5 * np.sin(2 * np.pi * t * (.031 + .017 * i) + i * 2)) * (.30 / (1 + i * .5))
    tt = 1.0
    while tt < d - 5:
        f = root * 4 * 2 ** (R.choice(scale) / 12) * R.choice([1, 2]); n = modes(4.5, [f, f * 2.0, f * 2.99], [1, .3 * bright, .12 * bright], [1.1, 1.8, 3]) * np.minimum(T(4.5) / .06, 1); x += np.pad(at(n * R.uniform(.05, .13), tt), (0, len(x)))[:len(x)]; tt += R.uniform(1.1, 3.4)
    x += filt(noise(d), air[0], air[1]) * (.6 + .4 * np.sin(2 * np.pi * .05 * t)) * air[2]
    for _ in range(goutte):
        p = R.uniform(0, d - .5); f = R.uniform(900, 1900); x += np.pad(at(sweep(.07, f, f * 1.7) * env(.07) * R.uniform(.04, .13), p), (0, len(x)))[:len(x)]
    if extra is not None: x += extra(t)
    ir = noise(1.6) * np.exp(-3.2 * T(1.6)); wet = fftconvolve(x, filt(ir, 150, 3500))[:len(x)]; x = x + wet / np.abs(wet).max() * np.abs(x).max() * .55
    save(name, loopify(x, 3), .7, fade=.0001)
MIN = [0, 3, 5, 7, 10]; MAJ = [0, 2, 4, 7, 9]
ambiance("ambiance_0", 65.4, MIN, (150, 500, .10), 26); ambiance("ambiance_1", 73.4, [0, 2, 3, 7, 9], (300, 900, .05), 34, bright=1.6)
ambiance("ambiance_2", 58.3, [0, 1, 5, 7, 8], (200, 600, .14), 6); ambiance("ambiance_3", 69.3, [0, 2, 6, 7, 11], (900, 2600, .03), 18, bright=2.2)
ambiance("ambiance_4", 49.0, [0, 1, 3, 6, 7], (40, 160, .7), 0, lambda t: filt(R.normal(size=len(t)), 700, 3000) * (R.random(len(t)) < .0006) * 9)
def feu(t): c = np.zeros(len(t)); i = R.integers(0, len(t), 260); c[i] = R.uniform(.3, 1, 260); return filt(np.convolve(c, np.exp(-np.arange(400) / 60) * R.normal(size=400), "same"), 900, 6000) * .35
ambiance("ambiance_forge", 98.0, MAJ, (120, 420, .13), 0, feu, bright=1.1)
print(len(os.listdir(OUT)), "sons")
save("page", mix(filt(noise(.26), 900, 7000) * np.sin(np.pi * T(.26) / .26) ** 1.5 * (.6 + .4 * filt(noise(.26), hi=40) * 6), at(filt(noise(.05), 300, 2500) * env(.05) * .5, .2)), .45)
save("livre", mix(sweep(.12, 120, 60) * env(.12) * .8, filt(noise(.1), 200, 1800) * env(.1) * .7, at(filt(noise(.2), 1200, 7000) * np.sin(np.pi * T(.2) / .2) ** 2 * .35, .05)), .55)
