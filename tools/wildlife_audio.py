"""Synthesise the bird and animal calls in assets/audio/wild (original, no samples)."""
import sys, wave
import numpy as np
from scipy.signal import butter, sosfilt
R = 44100
rng = np.random.default_rng(812)

def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=R, output="sos"), x)

def note(dur, f0, f1, f2=None, trill=0., rate=0., harm=(1., .22, .06), attack=.006, release=.5):
    n = int(dur * R); t = np.arange(n) / R; u = t / dur
    f = f0 + (f1 - f0) * u if f2 is None else np.interp(u, [0, .45, 1], [f0, f1, f2])
    f = f * (1 + trill * np.sin(2 * np.pi * rate * t))
    ph = 2 * np.pi * np.cumsum(f) / R
    y = sum(a * np.sin(ph * (k + 1)) for k, a in enumerate(harm))
    env = np.minimum(1, t / attack) * np.clip((1 - u) / release, 0, 1) ** 1.3
    return y * env

def mix(parts, dur, tail=.35):
    out = np.zeros(int((dur + tail) * R))
    for at, y, gain in parts:
        i = int(at * R); m = min(len(y), len(out) - i)
        if m > 0: out[i:i + m] += y[:m] * gain
    # A short woodland scatter so the call sits outdoors.
    for d, g in ((.031, .16), (.057, .12), (.093, .09), (.147, .06), (.21, .04)):
        k = int(d * R); out[k:] += band(out, 700, 5200)[:-k] * g
    return out

def save(name, y, peak):
    y = y / np.abs(y).max() * peak
    f = int(.02 * R); y[-f:] *= np.linspace(1, 0, f)
    with wave.open(f"{sys.argv[1]}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((y * 32767).astype("<i2").tobytes())

# Blackbird-like rattle: hard "chink" notes that hurry and then fall away.
for v in range(3):
    parts, at, gap = [], 0., .118 - .01 * v
    for i in range(13 + v):
        f = (3350 + 260 * v) * (1 + .16 * np.sin(i * .55)) * rng.uniform(.97, 1.03)
        parts.append((at, note(rng.uniform(.045, .062), f * 1.24, f, f * .82, harm=(1, .42, .2, .08), attack=.002), rng.uniform(.75, 1) * (1 if i < 9 else .9 ** (i - 8))))
        at += gap; gap = max(.066, gap * .945)
    save(f"alarm{v}", mix(parts, at), .82)

def wings(beats, hz, dur, lo, hi):
    n = int(dur * R); t = np.arange(n) / R
    y = np.zeros(n)
    for b in range(beats):
        f = hz * rng.uniform(.9, 1.1)
        gate = np.clip(np.sin(2 * np.pi * f * t + rng.uniform(0, 6)), 0, 1) ** 2.4
        y += band(rng.normal(size=n), lo, hi) * gate * np.exp(-t * rng.uniform(2.1, 3.4)) * np.minimum(1, t / .015)
    return y
for v in range(2): save(f"wings{v}", wings(5, 19 + v * 3, 1.15, 500, 5200), .6)

# Quiet contact song: short whistled phrases, each different.
for v in range(4):
    parts, at = [], 0.
    for i in range(rng.integers(4, 8)):
        f = rng.uniform(2500, 4700); d = rng.uniform(.07, .19)
        parts.append((at, note(d, f, f * rng.uniform(.82, 1.25), f * rng.uniform(.85, 1.12), trill=rng.choice([0, .03, .06]), rate=rng.uniform(22, 38), harm=(1, .1), attack=.015), rng.uniform(.5, 1)))
        at += d + rng.uniform(.02, .11)
    save(f"song{v}", mix(parts, at), .5)

def rasp(dur, f0, f1, lo, hi, noise):
    n = int(dur * R); t = np.arange(n) / R; u = t / dur
    ph = 2 * np.pi * np.cumsum(f0 + (f1 - f0) * u) / R
    saw = sum(np.sin(ph * k) / k for k in range(1, 24))
    y = np.tanh(2.2 * band(saw + noise * rng.normal(size=n), lo, hi))
    return y * np.minimum(1, t / .008) * np.clip((1 - u) / .55, 0, 1)

# Cock pheasant: two-note crow, then cackles over a heavy wing whirr.
for v in range(2):
    parts = [(0, rasp(.15, 620, 700, 700, 2600, .7), .8), (.17, rasp(.30, 760, 560, 700, 3000, .8), 1)]
    at = .56
    for i in range(7):
        parts.append((at, rasp(.075, 700 - i * 18, 590 - i * 14, 700, 2600, .7), .62 * .92 ** i)); at += .125 + .008 * i
    parts.append((.10, wings(3, 11 + v, 1.7, 160, 2400) * .5, .9))
    save(f"pheasant{v}", mix(parts, 1.8), .85)

# Roe bark: one or two hoarse coughs.
for v in range(2):
    parts = [(0, rasp(.23, 330, 215, 260, 1700, 1.1), 1)]
    if v: parts.append((.46, rasp(.19, 310, 210, 260, 1600, 1.1), .8))
    save(f"bark{v}", mix(parts, .75, .5), .85)

# Tawny owl after dark: a long hoot, a pause, then a wavering answer.
def hoot(dur, f, wob):
    n = int(dur * R); t = np.arange(n) / R; u = t / dur
    ph = 2 * np.pi * np.cumsum(f * (1 + .05 * np.sin(np.pi * u)) * (1 + wob * np.sin(2 * np.pi * 9 * t))) / R
    y = np.sin(ph) + .16 * np.sin(2 * ph) + .05 * np.sin(3 * ph) + .02 * band(rng.normal(size=n), 400, 1800)
    return y * np.sin(np.pi * u) ** .6
for v in range(2):
    f = 640 + 60 * v
    save(f"owl{v}", mix([(0, hoot(.62, f, .0), .9), (1.35, hoot(.12, f * .96, 0), .45), (1.62, hoot(1.05, f * 1.02, .022), 1)], 2.8, .8), .5)

# Woodpecker drumming on a hollow trunk, and a crow a long way off.
parts, at, gap = [], 0., .062
for i in range(17):
    n = int(.06 * R); t = np.arange(n) / R
    knock = sum(a * np.sin(2 * np.pi * h * t) * np.exp(-t / k) for h, k, a in ((690, .012, 1), (1240, .008, .6), (2100, .004, .4)))
    parts.append((at, knock, .5 + .5 * np.sin(np.pi * (i + 2) / 19))); at += gap; gap *= .985
save("peck0", mix(parts, at, .7), .55)
save("crow0", mix([(i * .52, rasp(.27, 560 - i * 10, 430 - i * 12, 600, 2600, .55), 1 - .1 * i) for i in range(3)], 1.6, .8), .5)
