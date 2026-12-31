"""Synthesise the movement, match, menu and weather sounds from noise and decaying tones.

Rifles, impacts and gear are in rifle_audio.py. Usage:
    python tools/sound_design.py assets/audio
"""
import os, sys, wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
R = 48000
OUT = sys.argv[1]
rng = np.random.default_rng(901)
os.makedirs(f"{OUT}/move", exist_ok=True); os.makedirs(f"{OUT}/ui", exist_ok=True)

def filt(x, kind, f, order=2): return sosfilt(butter(order, f, kind, fs=R, output="sos"), x)
def stand(at):
    """Rifles, impacts and gear moved to rifle_audio.py. The generator still stands where they
    left it, so the footsteps and menu sounds come out byte for byte as before."""
    rng.bit_generator.state = {"bit_generator": "PCG64", "state": {"state": at, "inc": 168678710323447357454955047835026792803}, "has_uint32": 0, "uinteger": 0}
def pad(y, n): return np.pad(y, (0, max(0, n - len(y))))[:n]
def lp(x, f, o=2): return filt(x, "low", f, o)
def hp(x, f, o=2): return filt(x, "high", f, o)
def bp(x, a, b, o=2): return filt(x, "band", [a, b], o)
def secs(d): return np.arange(int(d * R)) / R
def noise(d): return rng.normal(size=int(d * R))
def put(out, at, y, g=1.):
    i = int(at * R); m = min(len(y), len(out) - i)
    if m > 0: out[i:i + m] += y[:m] * g
def swell(t, a, d): return np.minimum(1, t / a) * np.exp(-np.maximum(0, t - a) / d)
def save(name, y, peak, fade=.02):
    y = np.asarray(y, float); y = y - y.mean(axis=0)
    y = y / np.abs(y).max() * peak
    if fade:
        f = int(fade * R); ramp = np.linspace(1, 0, f)
        y[-f:] *= ramp if y.ndim == 1 else ramp[:, None]
    y = np.clip(y, -1, 1)
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1 if y.ndim == 1 else 2); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((y * 32767).astype("<i2").tobytes())

# Echo off scattered trunks: dense, dark and dying away.
def forest(d, dark, seed):
    g = np.random.default_rng(seed); n = int(d * R); ir = np.zeros(n)
    for _ in range(int(420 * d)):
        at = g.random() ** 1.5 * d * .96
        ir[int(at * R)] += g.normal() * np.exp(-at / (d * .24))
    late = lp(g.normal(size=n), dark) * np.exp(-np.arange(n) / R / (d * .20)) * .05
    return lp(ir, dark * 1.6) + late

def echo(x, ir, n): y = fftconvolve(x, ir)[:n]; return np.pad(y, (0, n - len(y)))

def ring(freqs, decays, gains, d):
    t = secs(d)
    return sum(g * np.sin(2 * np.pi * f * t + rng.random() * 6) * np.exp(-t / k) for f, k, g in zip(freqs, decays, gains))
def tick(base, d=.09, bright=1., body=.25):
    """Steel on steel: a sharp contact, then a few stiff modes."""
    y = ring(base * np.array([1, 1.71, 2.63, 3.98, 5.4]), np.array([.020, .015, .010, .007, .005]) * (d / .09), np.array([1, .8, .7, .45, .3]) * [1, 1, bright, bright, bright], d)
    y += hp(noise(d), 2200) * np.exp(-secs(d) / .0022) * 1.1 * bright
    y += lp(noise(d), 700) * np.exp(-secs(d) / .012) * body * 5
    return y
def scrape(d, lo, hi, grain=90):
    t = secs(d); u = t / d
    y = bp(noise(d), lo, hi) * (1 + .7 * np.sin(2 * np.pi * grain * t * (1 + .3 * u)))
    return y * np.sin(np.pi * np.clip(u, 0, 1)) ** .7

stand(335221777543945885427747280806447469981)

# --- Movement -------------------------------------------------------------
def crunch(d, count, lo, hi, spread, start=0.):
    """Many small breaks: dry leaves, stems or grit under a boot."""
    y = np.zeros(int(d * R))
    for _ in range(count):
        at = start + abs(rng.normal()) * spread
        k = rng.uniform(.0015, .009); n = secs(k * 6)
        put(y, at, bp(rng.normal(size=len(n)), lo * rng.uniform(.8, 1.4), min(hi, 15000) * rng.uniform(.6, 1), 1) * np.exp(-n / k), rng.uniform(.15, 1))
    return y
def thud(d, f, k): t = secs(d); return np.sin(2 * np.pi * np.cumsum(f * (1 + .9 * np.exp(-t / .012))) / R) * np.minimum(1, t / .003) * np.exp(-t / k)
def rustle(d, lo, hi, wob=14):
    t = secs(d); y = bp(noise(d), lo, hi)
    gate = lp(np.abs(noise(d)), wob * 2); gate /= gate.max()
    return y * gate * np.sin(np.pi * np.clip(t / d, 0, 1)) ** .8

for i in range(5):
    f = rng.uniform(.92, 1.1)
    heel = lambda k, d=.34: thud(d, 74 * f, .032) * k
    y = crunch(.34, 60, 900, 7000, .040) * .85 + heel(1.15); y += np.roll(crunch(.34, 34, 1200, 8000, .035), int(.085 * R)) * .6
    save(f"move/leaf{i}", y, .74)
    y = crunch(.30, 44, 500, 4200, .024) * .55 + heel(1.7, .30) + lp(noise(.30), 420) * np.exp(-secs(.30) / .022) * 1.8; y += np.roll(crunch(.30, 22, 700, 5000, .02), int(.075 * R)) * .35
    save(f"move/dirt{i}", y, .74)
    t = secs(.5); y = bp(noise(.5), 350, 4200) * swell(t, .012, .07)
    for _ in range(14):
        a = rng.uniform(.03, .32); b = secs(.05); fr = rng.uniform(500, 1700)
        put(y, a, np.sin(2 * np.pi * (fr * b + fr * 7 * b * b)) * np.exp(-b / .011), rng.uniform(.1, .45))
    save(f"move/wet{i}", y, .74)
    # Placed slowly: no heel, a little leaf.
    save(f"move/soft{i}", lp(crunch(.32, 26, 600, 4200, .06), 3800) + thud(.32, 66 * f, .03) * .4, .5)
    save(f"move/crawl{i}", rustle(.62, 500, 4200, 9) + crunch(.62, 30, 700, 5200, .2, .05) * .4, .5)
    save(f"move/brush{i}", rustle(.46, 1500, 9000, 18) + crunch(.46, 26, 2200, 9000, .15, .04) * .35, .6)
for i in range(3):
    y = thud(.55, 58, .06) * 1.8 + lp(noise(.55), 380) * np.exp(-secs(.55) / .035) * 2.4 + crunch(.55, 90, 700, 6500, .06) * .8
    put(y, .05, tick(1500, .07, .4), .05); put(y, .02, rustle(.4, 400, 2600), .5)
    save(f"move/land{i}", y, .86)
    save(f"move/jump{i}", rustle(.3, 500, 3600) * 1.2 + crunch(.3, 34, 800, 6000, .03) * .7 + thud(.3, 80, .03) * .7, .6)
    y = rustle(.55, 280, 2600, 10) * 1.1; put(y, .3, thud(.25, 70, .035), .5); put(y, .27, crunch(.28, 30, 800, 5200, .05), .4)
    save(f"move/down{i}", y, .6)
    save(f"move/up{i}", rustle(.5, 320, 3000, 12) + crunch(.5, 22, 800, 5200, .12, .06) * .4, .55)
t = secs(.95)
save("move/slide", bp(noise(.95), 420, 5200) * swell(t, .04, .3) * (1 + .5 * np.sin(2 * np.pi * 31 * t)) + crunch(.95, 160, 800, 7000, .3) * .5, .78)
stand(322285227672960897729489839359383821549)

# --- Interface ------------------------------------------------------------
def tone(d, f, k, a=.002, h=.18): t = secs(d); return (np.sin(2 * np.pi * f * t) + h * np.sin(4 * np.pi * f * t)) * np.minimum(1, t / a) * np.exp(-t / k)
def tap(d, lo, hi, k): return bp(noise(d), lo, hi) * np.exp(-secs(d) / k)
save("ui/hover", tap(.05, 2200, 6500, .003) + tone(.05, 1500, .006) * .5, .22)
save("ui/click", tap(.10, 900, 5200, .005) * 1.3 + tone(.10, 420, .018) * .9 + tone(.10, 1260, .009) * .35, .55)
y = np.zeros(int(.34 * R)); put(y, 0, tap(.08, 700, 4800, .006), 1.2); put(y, 0, tone(.2, 330, .045), .8); put(y, .055, tone(.28, 495, .075), .85); put(y, .055, tone(.2, 990, .03), .2)
save("ui/confirm", y, .6)
y = np.zeros(int(.22 * R)); put(y, 0, tap(.06, 600, 3000, .006), 1.); put(y, 0, tone(.2, 392, .03), .7); put(y, .045, tone(.17, 262, .045), .8)
save("ui/back", y, .5)
stand(295552394515899654412908521754476337234)
y = np.zeros(int(.4 * R)); put(y, 0, tone(.35, 660, .06, .004), .8); put(y, .09, tone(.3, 880, .08, .004), .7)
save("ui/note", y, .4)
save("ui/tick", tap(.09, 1500, 6000, .003) + tone(.09, 1040, .014), .42)
def hit_low(d, f): return np.tanh(thud(d, f, .28) * 2.2 + lp(noise(d), 240) * np.exp(-secs(d) / .09) * 2.)
def chord(d, notes, a, k):
    t = secs(d); y = np.zeros(len(t))
    for f in notes:
        for det in (.997, 1., 1.004): y += np.tanh(1.6 * np.sin(2 * np.pi * f * det * t + rng.random() * 6)) / len(notes)
    return lp(y, 1500) * np.minimum(1, t / a) * np.exp(-np.maximum(0, t - a) / k)
def sting(parts, d):
    y = np.zeros(int(d * R))
    for at, x, g in parts: put(y, at, x, g)
    w = echo(y, forest(1.8, 2600, 7), len(y))
    return y + .3 * w / np.abs(w).max() * np.abs(y).max()
save("ui/start", sting([(0, hit_low(1.4, 46), 1.), (0, chord(1.9, [110, 164.8, 220], .02, .5), .5), (.34, hit_low(1.4, 46), .8)], 2.4), .7, .2)
save("ui/win", sting([(0, hit_low(1.2, 52), .9), (0, chord(1.2, [146.8, 220, 293.7], .02, .4), .5), (.42, hit_low(1.8, 49), 1.), (.42, chord(2.6, [174.6, 261.6, 349.2, 523.3], .03, .9), .62)], 3.6), .72, .3)
save("ui/lose", sting([(0, hit_low(1.4, 44), 1.), (0, chord(1.6, [146.8, 174.6, 220], .03, .5), .5), (.55, hit_low(2.2, 38), .9), (.55, chord(2.6, [116.5, 146.8, 174.6], .06, .9), .58)], 3.6), .7, .3)
save("ui/down", sting([(0, thud(.9, 48, .22), 1.6), (0, lp(noise(.9), 500) * np.exp(-secs(.9) / .12), 1.4), (.02, chord(1.4, [98, 116.5], .02, .35), .4)], 1.8), .72, .2)

# --- Weather and air ------------------------------------------------------
# No rustle, snap or footfall belongs in these beds. Anything that sounds like
# a person has to be a person.
def loop(y, d):
    """Overlap the end onto the start with equal power, so the bed never seams."""
    n = int(d * R); k = len(y) - n; u = np.linspace(0, np.pi / 2, k)
    out = y[:n].copy(); s = np.sin(u); c = np.cos(u)
    if y.ndim == 2: s = s[:, None]; c = c[:, None]
    out[:k] = y[:k] * s + y[n:] * c
    return out
def slow(d, rate, lo, hi):
    n = int(d * R); k = max(4, int(d * rate)); p = rng.uniform(lo, hi, k + 1)
    x = np.linspace(0, k, n); i = np.minimum(k - 1, x.astype(int)); f = x - i; f = f * f * (3 - 2 * f)
    return p[i] * (1 - f) + p[i + 1] * f
def pair(make): return np.stack([make(), make()], 1)
D = 14.; L = D + 2.
gust = slow(L, .4, .35, 1.)
save("wind", loop(pair(lambda: lp(bp(noise(L), 90, 620, 1), 900) * gust * 1.6 + bp(noise(L), 1400, 4800, 1) * (gust ** 2.2) * slow(L, 1.1, .6, 1.) * .42), D), .5, 0)
save("day", loop(pair(lambda: lp(noise(L), 260, 1) * .5 + bp(noise(L), 3800, 7600, 1) * .10 * slow(L, .5, .5, 1.)), D), .13, 0)
def crickets():
    t = secs(L); y = lp(noise(L), 240, 1) * .30
    for _ in range(5):
        f = rng.uniform(3900, 5200); rate = rng.uniform(13, 19); far = rng.uniform(.2, 1.)
        gate = np.clip(np.sin(2 * np.pi * rate * t + rng.random() * 6), 0, 1) ** 2 * (slow(L, .7, -.6, 1.).clip(0))
        y += np.sin(2 * np.pi * f * t + rng.random() * 6) * gate * far * .075
    return y
save("night", loop(pair(crickets), D), .11, 0)
def rain():
    y = bp(noise(L), 900, 9000, 1) * .5 * slow(L, .5, .8, 1.) + lp(noise(L), 700, 1) * .35
    for _ in range(int(L * 46)):
        n = secs(.018); f = rng.uniform(1500, 5200)
        put(y, rng.uniform(0, L - .05), np.sin(2 * np.pi * f * n) * np.exp(-n / .0028), rng.uniform(.3, 1.7))
    return y
save("rain", loop(pair(rain), D), .6, 0)
def brook():
    y = bp(noise(L), 350, 2600, 1) * .4 * slow(L, 3, .7, 1.) + lp(noise(L), 420, 1) * .5
    for _ in range(int(L * 60)):
        n = secs(rng.uniform(.03, .08)); f = rng.uniform(320, 1500)
        put(y, rng.uniform(0, L - .1), np.sin(2 * np.pi * (f * n + f * rng.uniform(1, 5) * n * n)) * np.sin(np.pi * n / n[-1]) ** 2, rng.uniform(.1, .7))
    return y
save("water", loop(pair(brook), D), .6, 0)
print("done")
