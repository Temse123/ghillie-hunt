"""Build the bolt, magazine, impact, gear and marksman sounds. Shots, echoes, passing rounds and rain come from field_audio.py.

Layers the recordings in tools/recordings with synthesis. Usage:
    python tools/rifle_audio.py assets/audio
Every clip has its own seed, so changing one never changes another.
The bolt and reload follow resources/rifle.gd and the phases in scripts/combat/rifle.gd.
"""
import os, sys, wave, zlib
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve, resample_poly
R = 48000
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1]
ONLY = sys.argv[2] if len(sys.argv) > 2 else ""
for folder in ("rifles", "hits", "gear", "ui", "move"): os.makedirs(f"{OUT}/{folder}", exist_ok=True)
rng = np.random.default_rng(1)
def seed(name):
    global rng
    rng = np.random.default_rng(zlib.crc32(name.encode()))

# --- Tools ----------------------------------------------------------------
def filt(x, kind, f, o=2): return sosfilt(butter(o, f, kind, fs=R, output="sos"), x)
def lp(x, f, o=2): return filt(x, "low", f, o)
def hp(x, f, o=2): return filt(x, "high", f, o)
def bp(x, a, b, o=2): return filt(x, "band", [a, b], o)
def secs(d): return np.arange(int(d * R)) / R
def noise(d): return rng.normal(size=int(d * R))
def pad(y, n): return np.pad(y, (0, max(0, n - len(y))))[:n]
def unit(y): return y / np.abs(y).max()
def put(out, at, y, g=1.):
    i = int(round(at * R)); y = y[max(0, -i):]; i = max(0, i); m = min(len(y), len(out) - i)
    if m > 0: out[i:i + m] += y[:m] * g
def wob(k): return rng.uniform(1 - k, 1 + k)
def soft_ends(y, a=.0004, b=.03):
    y = y.copy(); n = int(a * R); m = int(b * R)
    y[:n] *= np.linspace(0, 1, n); y[-m:] *= np.cos(np.linspace(0, np.pi / 2, m)) ** 2
    return y
def save(name, y, peak, fade=.04):
    y = np.asarray(y, float); n = int(fade * R)
    ramp = np.cos(np.linspace(0, np.pi / 2, n)) ** 2
    y = hp(y.T, 18, 1).T   # No DC and nothing a speaker cannot play.
    y[-n:] *= ramp if y.ndim == 1 else ramp[:, None]
    y = y / np.abs(y).max() * peak if peak else np.clip(y, -1, 1)   # 0 keeps a level set by match().
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1 if y.ndim == 1 else 2); w.setsampwidth(2); w.setframerate(R)
        w.writeframes(np.round(y * 32767).astype("<i2").tobytes())
def loud(y):
    """Rough loudness: the ear's bias against lows, over the loudest 60 ms."""
    x = hp(y if y.ndim == 1 else y.mean(1) * 1.41, 160, 1); w = int(.06 * R)
    c = np.concatenate([[0], np.cumsum(x * x)])
    return np.sqrt((c[w:] - c[:-w]).max() / w)
def match(y, target):
    """Same loudness for every variation. Rounds off a stray peak instead of turning the clip down."""
    y = y / loud(y) * target; a = np.abs(y); knee = .72
    return np.where(a > knee, np.sign(y) * (knee + (1 - knee) * np.tanh((a - knee) / (1 - knee))), y)
def make(name, peak, build, fade=.04):
    if not name.startswith(ONLY): return
    seed(name); save(name, build(), peak, fade)

TAKES = {}
def take(name):
    if name not in TAKES:
        with wave.open(f"{HERE}/recordings/{name}.wav") as w:
            y = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768
        TAKES[name] = hp(unit(y), 70)
    return TAKES[name]
def grain(name, a, b):
    """One contact cut from a recording, trimmed so that its peak is where we put it."""
    return unit(soft_ends(take(name)[int(a * R):int(b * R)], .001, min(.03, (b - a) * .4)))
def land(out, at, y, g):
    """Place a contact by its peak instead of its start."""
    put(out, at - np.abs(y).argmax() / R, y, g)

def rest(y):
    """Close the last part of a decaying tone, so cutting it off never clicks."""
    n = min(len(y) // 3, int(.030 * R)); y[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2
    return y
def ring(freqs, decays, gains, d):
    t = secs(d)
    return rest(sum(g * np.sin(2 * np.pi * f * t + rng.random() * 6) * np.exp(-t / k) for f, k, g in zip(freqs, decays, gains)))
def tick(base, d=.09, bright=1., body=.25):
    """Steel on steel: a sharp contact, then a few stiff modes."""
    m = base * np.array([1, 1.71, 2.63, 3.98, 5.4]) * rng.uniform(.98, 1.02, 5)
    y = ring(m, np.array([.020, .015, .010, .007, .005]) * (d / .09), np.array([1, .8, .7, .45, .3]) * [1, 1, bright, bright, bright], d)
    y += hp(noise(d), 2200) * np.exp(-secs(d) / .0022) * 1.1 * bright
    y += lp(noise(d), 700) * np.exp(-secs(d) / .012) * body * 5
    return unit(y)
def thud(d, f, k): t = secs(d); return rest(np.sin(2 * np.pi * np.cumsum(f * (1 + .9 * np.exp(-t / .012))) / R) * np.minimum(1, t / .002) * np.exp(-t / k))
def crunch(d, count, lo, hi, spread, start=0.):
    y = np.zeros(int(d * R))
    for _ in range(count):
        at = start + abs(rng.normal()) * spread; k = rng.uniform(.0015, .009); n = secs(k * 6)
        put(y, at, bp(rng.normal(size=len(n)), lo * rng.uniform(.8, 1.4), min(hi, 15000) * rng.uniform(.6, 1), 1) * np.exp(-n / k), rng.uniform(.15, 1))
    return unit(y)
def rustle(d, lo, hi, rate=14):
    """Cloth: folds that catch, slip and let go, each a little scuff of its own."""
    n = int(d * R); y = np.zeros(n); lead = int(.3 * R)
    for low_, high_, speed, g in ((lo, hi * .55, rate, 1.), (lo * 2, hi, rate * 2.2, .55)):
        drag = lp(noise(d + .3), speed)[lead:][:n]; drag = np.clip(drag / drag.std() * .6 + .25, 0, None) ** 1.6
        y += pad(bp(noise(d), low_, high_, 1), n) * drag * g
    for _ in range(int(d * 45)):
        k = secs(rng.uniform(.004, .014)); put(y, rng.uniform(.05, .85) * d, bp(rng.normal(size=len(k)), lo * 1.5, hi * 1.3, 1) * np.sin(np.pi * k / k[-1]) ** 2, rng.uniform(.3, 1.3))
    return unit(y * np.sin(np.pi * np.clip(secs(d) / d, 0, 1)) ** .7)
def slide(d, lo, hi, grit=70):
    """Steel sliding on steel. Speed follows the hand: slow, fast, slow."""
    t = secs(d); speed = np.sin(np.pi * t / d)
    chatter = lp(np.maximum(0, noise(d) - 1.6), 900); chatter /= chatter.max() + 1e-9
    y = bp(noise(d), lo, hi) * (.55 + .45 * np.sin(2 * np.pi * grit * np.cumsum(speed) / R * 1.6)) + bp(noise(d), lo * 1.4, hi) * chatter * 2.2
    return unit(y * speed ** 1.2)

# --- Bolt and magazine ----------------------------------------------------
# Contacts found in the recordings, in seconds: unlock, rear stop, home, lock.
BOLT = [((.030, .10), (.205, .262), (.535, .574), (.575, .69)), ((.098, .16), (.330, .385), (.404, .46), (.545, .69)),
        ((.035, .09), (.235, .295), (.505, .565), (.572, .69))]
STEEL = [1750, 2350, 1380, 2500, 1500]
CYCLE = [1.05, .84, 1.38, .84, 1.05]
RELOAD = [2.18, 2.46, 2.67, 2.2, 2.2]
WEIGHT = [1., .82, 1.28, .85, .8]
# The bolt drawn back and pushed home in the same recordings.
DRAG = [((.262, .375), (.455, .530)), ((.225, .325), (.235, .320)), ((.292, .410), (.385, .440))]
def drag(name, cut, d):
    """A recorded slide, fitted to the time the hand takes."""
    a, b = cut; x = hp(take(name)[int(a * R):int(b * R)], 400); q = int(np.clip(d / (b - a), .75, 1.35) * 100); x = resample_poly(x, q, 100); n = int(d * R)
    while len(x) < n:      # Too short: lay a reversed copy over its end.
        k = min(len(x) // 3, 960); r = np.sin(np.linspace(0, np.pi / 2, k)); z = x[::-1].copy(); z[:k] *= r; x[-k:] *= r[::-1]; x = np.concatenate([x[:-k], x[-k:] + z[:k], z[k:]])
    x = unit(x[:n]); return x * np.sin(np.pi * np.clip(np.arange(n) / n, 0, 1)) ** .5
def work_bolt(y, i, at, span, first=0.):
    """The stroke in RifleView: `at(phase)` gives the time of a phase, `span` its scale.
    Real steel only. Made-up rings and thuds turned it into a wooden toy."""
    r = i if i < 3 else (1 if i == 3 else 2); dull = 3800 if i == 4 else 16000; rec = f"bolt{r}"
    z = np.zeros(len(y)); part = [unit(hp(grain(rec, a, b), 240)) for a, b in BOLT[r]]
    if first <= 0.:
        put(z, at(.0), rustle(.10, 500, 2600), .03)                              # glove closes on the knob
        land(z, at(.135), part[0], .50 * wob(.12))                               # handle up
        put(z, at(.165), drag(rec, DRAG[r][0], at(.440) - at(.165)), .22 * wob(.1))   # pull
        land(z, at(.446), part[1], .78 * wob(.1))                                # rear stop
    put(z, at(.552), drag(rec, DRAG[r][1], at(.795) - at(.552)), .20 * wob(.1))   # push
    land(z, at(.800), part[2], .68 * wob(.1)); land(z, at(.932), part[3], .85 * wob(.08))   # home, and locked
    put(z, at(.97), rustle(.16, 400, 2400), .02)
    y += lp(z, dull) if dull < 16000 else z
def bolt(i):
    P = .62 * CYCLE[i]; y = np.zeros(int((P + .22) * R)); work_bolt(y, i, lambda q: q * P, P); return np.tanh(y * 1.35)
def reload(i, opened):
    T = RELOAD[i]; y = np.zeros(int((T + .10) * R)); s = STEEL[i]; w = WEIGHT[i]
    cuts = [((.060, .12), (1.96, 2.10)), ((.070, .115), (1.92, 2.06)), ((.105, .165), (1.90, 2.00)), ((.295, .365), (1.80, 1.93)), ((.085, .16), (1.835, 1.95))][i]
    poly = i in (1, 3)
    put(y, .015 * T, rustle(.105 * T, 350, 2600), .07)                            # hand leaves the stock
    land(y, .163 * T, grain(f"reload{i}", *cuts[0]), .50); land(y, .165 * T, tick(s * 1.1, .06, .9, .5), 0.084)   # catch
    put(y, .170 * T, slide(.085 * T, 500 if poly else 900, 3200 if poly else 5200, 45), .24)   # drops out of the well
    land(y, .250 * T, unit(rustle(.09, 600, 3500)), .09)
    put(y, .29 * T, rustle(.13 * T, 300, 3000, 10), .15)                          # into the pouch and out again
    land(y, .385 * T, crunch(.08, 9, 900, 4500, .02), .16); land(y, .425 * T, tick(s * 1.9, .05, .7, .5), 0.028)   # rounds shift in the magazine
    put(y, .44 * T, rustle(.12 * T, 350, 2400), .07)
    land(y, .583 * T, tick(s * .95, .05, .5, .9), 0.053)                            # finds the well
    put(y, .588 * T, slide(.070 * T, 600 if poly else 900, 3600 if poly else 5400, 55), .27)
    land(y, .661 * T, grain(f"reload{i}", *cuts[1]), .80); land(y, .662 * T, tick(s * .72, .12, .9, 1.1), 0.140 * w)
    put(y, .69 * T, rustle(.09 * T, 400, 2600), .06)
    if opened:
        def at(q):
            u = np.linspace(0, 1, 400); return T * (.797 + .149 * float(np.interp((q - .49) / .51, u * u * (3 - 2 * u), u)))
        work_bolt(y, i, at, T, .5)
    else: work_bolt(y, i, lambda q: T * (.779 + .17 * q), T)
    return np.tanh(y * 1.3)
for i in range(5):
    for v in range(2): make(f"rifles/bolt{i}{'ab'[v]}", .82, lambda: bolt(i))
    make(f"rifles/reload{i}", .80, lambda: reload(i, False)); make(f"rifles/reopen{i}", .80, lambda: reload(i, True))

# --- Trees answering -----------------------------------------------------
def scatter(y, d, n, k, bright):
    ir = np.zeros(int(d * R)); ir[0] = 1.
    for _ in range(n):
        at = rng.random() ** 1.4 * d; ir[min(len(ir) - 1, int(at * R))] += rng.normal() * np.exp(-at / (d * .26)) * k
    ir[1:] = lp(ir, bright)[1:]; return fftconvolve(y, ir)[:len(y)]

# --- Where a round lands --------------------------------------------------
def strike(d, bright, body, f, k):
    """The slap every hit shares, before the material answers."""
    t = secs(d); return hp(noise(d), 2500) * np.exp(-t / .0018) * bright + lp(noise(d), 1100) * np.exp(-t / .014) * body + thud(d, f, k) * body * .8
def hit(kind):
    d = {"stone": .75, "metal": 1.1, "water": .9}.get(kind, .65); t = secs(d); y = np.zeros(len(t))
    if kind == "dirt": y = np.tanh(strike(d, 1., 2.4, 88 * wob(.1), .045)) + crunch(d, 55, 500, 4200, .13, .035) * .32
    if kind == "snow": y = np.tanh(lp(strike(d, .3, 2.2, 74 * wob(.1), .035), 1500)) + bp(noise(d), 1800, 7000) * np.minimum(1, t / .02) * np.exp(-t / .09) * .10 + crunch(d, 40, 1500, 6000, .10, .04) * .12
    if kind == "wood":
        f = 410 * wob(.15); y = np.tanh(strike(d, 1.4, 1.8, 135, .03)) + ring([f, f * 2.32, f * 3.9, f * 5.6], [.034, .022, .013, .008], [.9, .7, .5, .3], d) * .7
        put(y, .012, crunch(.3, 22, 1200, 7500, .03), .42)
    if kind == "stone":
        y = np.tanh(strike(d, 2.6, 1.1, 170, .02)) + bp(noise(d), 1800, 9000) * np.exp(-t / .011) * .8
        put(y, .02, crunch(.6, 26, 2200, 10000, .16), .30)
        f = np.interp(t, [0, d], [3100 * wob(.2), 1500 * wob(.2)]); z = np.sin(2 * np.pi * np.cumsum(f * (1 + .012 * np.sin(2 * np.pi * 34 * t))) / R)
        y += z * np.minimum(1, t / .015) * np.exp(-t / .13) * .13                 # a sliver whines away
    if kind == "metal":
        f = 690 * wob(.12); y = np.tanh(strike(d, 2., 1.2, 190, .02)) * .9 + ring(f * np.array([1, 2.41, 3.87, 5.13, 7.2]), [.19, .12, .08, .05, .03], [.6, .55, .4, .3, .2], d) * .55
    if kind == "water":
        y = np.tanh(strike(d, .8, 2., 105, .03)) + bp(noise(d), 500, 6000) * np.minimum(1, t / .03) * np.exp(-np.maximum(0, t - .03) / .10) * .45
        for _ in range(26):
            b = secs(.05); f = rng.uniform(500, 1900); put(y, rng.uniform(.10, .62), np.sin(2 * np.pi * (f * b + f * 6 * b * b)) * np.exp(-b / .012), rng.uniform(.04, .24))
    if kind == "body": y = np.tanh(thud(d, 112 * wob(.06), .035) * 1.8 + lp(noise(d), 1000) * np.exp(-t / .013) * 2.6) + pad(rustle(.22, 400, 2400), len(t)) * .22
    return y
for v in range(3):
    make(f"rifles/ground{v}", .85, lambda: hit("dirt"))
    for kind in ("wood", "stone", "snow"): make(f"hits/{kind}{v}", .85, lambda: hit(kind))
for v in range(2):
    for kind in ("metal", "water"): make(f"hits/{kind}{v}", .85, lambda: hit(kind))
make("rifles/flesh", .8, lambda: hit("body"))
def confirm(down):
    """Only the shooter hears this: a dull knock with a small dry tick on top. Down adds one low note."""
    d = .75 if down else .24; y = np.zeros(int(d * R)); t = secs(d)
    y += thud(d, 128, .030) * 1.1 + bp(noise(d), 1700, 5200) * np.exp(-t / .0032) * .55 + ring([1240], [.010], [.35], d)
    if down:
        put(y, .072, thud(.4, 92, .055), 1.); put(y, .072, bp(noise(.05), 1300, 4200) * np.exp(-secs(.05) / .004), .45)
        put(y, .072, ring([392, 587], [.13, .09], [.5, .26], .67) * np.minimum(1, secs(.67) / .004), .8)
    return y
make("ui/hit", .7, lambda: confirm(False)); make("ui/tag", .8, lambda: confirm(True))

# --- Gear and field craft -------------------------------------------------
def dry():
    y = np.zeros(int(.22 * R)); land(y, .012, tick(2300, .05, .7, .2), .35); land(y, .021, tick(1500, .10, 1., .6), 1.); put(y, .021, thud(.09, 190, .012), .35); return y
make("gear/dry", .6, dry)
def casing():
    """Brass on the forest floor: one dull landing, one or two small hops."""
    y = np.zeros(int(.6 * R)); at = .01; g = 1.
    for q in range(int(rng.integers(2, 4))):
        f = 3300 * wob(.05); d = .16
        put(y, at, ring([f, f * 1.52, f * 2.31, f * 3.05], [.009, .008, .006, .004], [.5, .5, .4, .25], d) * (.5 + .5 * g) + crunch(d, 14, 900, 6500, .012) * .8, g)
        at += .13 * wob(.25) * g ** .5; g *= .42
    return y
def stone_land():
    """A pebble in the leaves: loud enough to turn a head, natural enough to be believed."""
    y = np.zeros(int(.95 * R)); at = .01; g = 1.
    for q in range(3):
        d = .24; put(y, at, thud(d, 165 * wob(.15), .016) * 1.2 + lp(noise(d), 1500) * np.exp(-secs(d) / .007) * 1. + crunch(d, 26, 900, 6500, .028) * .75, g)
        at += (.21 - .05 * q) * wob(.2); g *= .45
    return y
def stone_throw():
    d = .42; t = secs(d); y = rustle(d, 400, 3200, 9) * .7; y += bp(noise(d), 500, 1700) * np.exp(-((t - .20) / .05) ** 2) * .55; return y
def dial():
    y = np.zeros(int(.09 * R)); land(y, .008, tick(3100 * wob(.03), .05, 1., .1), .8); land(y, .021, tick(2500 * wob(.03), .04, .7, .2), .4); return y
def handle(up):
    """Rifle to or from the shoulder: sleeve, sling swivel, stock meeting cloth."""
    d = .34; y = pad(rustle(.26, 380, 3000, 11), int(d * R)) * .8
    land(y, .10 * wob(.2), tick(2700 * wob(.05), .05, .8, .1), .11); land(y, .135 * wob(.2), tick(3300 * wob(.05), .04, .8, .1), .06)
    if up: land(y, .17, thud(.12, 96, .024) + lp(noise(.12), 700) * np.exp(-secs(.12) / .012) * .5, .6)
    return y
def glass(up):
    d = .46; y = pad(rustle(.30, 350, 2800, 10), int(d * R)) * .7
    for at in ((.20, .27) if up else (.03, .33)): land(y, at * wob(.05), tick(1900, .05, .35, 1.2), .24)
    if up: land(y, .33, thud(.08, 210, .012), .22)
    else: land(y, .37, thud(.10, 105, .024), .5)
    return y
for v in range(3):
    make(f"gear/casing{v}", .5, casing); make(f"gear/stone_land{v}", .8, stone_land); make(f"gear/dial{v}", .45, dial)
    make(f"gear/raise{v}", .42, lambda: handle(True)); make(f"gear/lower{v}", .34, lambda: handle(False))
make("gear/stone_throw", .45, stone_throw); make("gear/glass_up", .42, lambda: glass(True)); make("gear/glass_down", .42, lambda: glass(False))
def heart():
    y = np.zeros(int(.55 * R)); put(y, 0, lp(thud(.3, 47, .055), 160), 1.); put(y, .0, lp(noise(.05), 260) * np.exp(-secs(.05) / .012), .25); put(y, .205, lp(thud(.28, 56, .040), 190), .62); return y
make("gear/heart", .8, heart)
def breath(kind):
    d = {"in": .62, "out": 1.15}[kind]; t = secs(d); u = t / d; y = np.zeros(len(t)); x = noise(d)
    for k, (f, w, g) in enumerate(((520, 260, .55), (1450, 500, 1.), (2550, 700, .7), (3800, 1300, .32))):
        y += bp(x, f - w * .5, f + w * .5, 1) * g * (1 + .25 * np.sin(np.pi * u + k))
    env = np.sin(np.pi * u ** .72) ** 1.3 if kind == "in" else np.minimum(1, t / .05) * (1 - u) ** 1.7
    return y * env
make("move/breath_in", .26, lambda: breath("in")); make("move/breath_out", .30, lambda: breath("out"))
def crows():
    """Three birds circling, each with its own voice, answered by the trees."""
    y = np.zeros(int(3.4 * R))
    for bird in range(3):
        f0 = rng.uniform(430, 560); at = .05 + .42 * bird + rng.random() * .2; g = [1., .6, .42][bird]
        for q in range(int(rng.integers(3, 5))):
            d = rng.uniform(.24, .34); t = secs(d); u = t / d
            f = f0 * (1 + .16 * np.sin(np.pi * u ** .7) - .14 * u) * (1 + .03 * lp(noise(d), 90) * 12)
            ph = np.cumsum(f) / R; raw = 2 * (ph % 1) - 1 + .45 * (2 * ((ph * .5) % 1) - 1) + noise(d) * .35
            raw *= 1 + .5 * np.sin(2 * np.pi * rng.uniform(58, 74) * t)
            call = bp(raw, 1000, 1750, 1) + .75 * bp(raw, 2100, 3000, 1) + .2 * bp(raw, 480, 800, 1)
            put(y, at, call * np.minimum(1, t / .02) * (1 - u) ** .5, g * wob(.15)); at += d + rng.uniform(.10, .24)
    return scatter(y, .5, 60, .09, 3500)
for v in range(2): make(f"gear/crows{v}", .7, crows)

# --- The marksman's own cues ----------------------------------------------
def tone(d, f, k, a=.004): t = secs(d); return rest((np.sin(2 * np.pi * f * t) + .12 * np.sin(4 * np.pi * f * t)) * np.minimum(1, t / a) * np.exp(-t / k))
def squelch(d): t = secs(d); return bp(noise(d), 700, 2700) * np.minimum(1, t / .003) * np.minimum(1, (d - t) / .006)
def cue(d, parts):
    y = np.zeros(int(d * R))
    for at, x, g in parts: put(y, at, x, g)
    return y
make("ui/range", .34, lambda: cue(.22, [(0, tick(2600, .04, .7, .1), .5), (.03, tone(.16, 1760, .035, .002), .6)]))
make("ui/mark", .36, lambda: cue(.34, [(0, squelch(.035), .35), (.05, tone(.2, 988, .035), .8), (.13, tone(.2, 988, .045), .6), (.27, squelch(.03), .2)]))
make("ui/contract", .55, lambda: cue(1.5, [(0, squelch(.07), .20), (.09, thud(.7, 62, .13), 1.), (.09, lp(noise(.3), 300) * np.exp(-secs(.3) / .05), .6), (.09, tone(1.35, 220, .24), .22), (.34, thud(.7, 55, .15), .9), (.34, tone(1.15, 165, .24), .24), (.62, squelch(.04), .10)]))
make("ui/medal", .5, lambda: cue(1.9, [(0, tick(1900, .08, .8, .3), .30), (.0, thud(.4, 74, .09), .7), (.0, ring([440, 663, 1108, 1763], [.36, .28, .16, .08], [.5, .34, .15, .06], 1.9), .7), (.14, ring([660, 994, 1660], [.42, .30, .14], [.42, .24, .09], 1.75), .7)]))
print("done")
