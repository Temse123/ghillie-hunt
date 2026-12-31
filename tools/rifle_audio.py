"""Build the rifle, impact, gear and marksman sounds.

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

# --- The shot -------------------------------------------------------------
# Energy in each octave and how long it lasts. A shot is bright for a few
# milliseconds and then darkens as the gas cloud slows down.
OCT = [(32, 64), (64, 125), (125, 250), (250, 500), (500, 1000), (1000, 2000), (2000, 4000), (4000, 8000), (8000, 17000)]
#   lvl: octave levels, k: decay in ms, pulse: length of the pressure wave in ms,
#   low: (from, to, decay, level) of the chest thump, crack: hard front, body: weight behind it, steel: pitch of the action
GUNS = [
    # Alder: a full, round sporter with a clean crack.
    dict(lvl=[.10, .34, .80, 1.0, 1.0, .92, .80, .66, .46], k=[150, 130, 92, 66, 48, 34, 23, 14, 8], pulse=1.5, low=(150, 60, .100, .85), crack=1.0, steel=1750, drive=1.5, body=.44, rec=.55, brake=0),
    # Merlin: short barrel and a brake. Sharp, tight and quick to stop.
    dict(lvl=[.05, .22, .62, .84, 1.0, 1.15, 1.1, .98, .74], k=[95, 80, 58, 44, 33, 26, 18, 12, 8], pulse=.9, low=(190, 74, .062, .80), crack=1.1, steel=2350, drive=1.7, body=.46, rec=.50, brake=1),
    # Cairn: a magnum. The most air, the longest push and a second shove behind it.
    dict(lvl=[.18, .52, 1.05, 1.1, .95, .84, .74, .62, .46], k=[240, 200, 140, 98, 68, 46, 30, 17, 9], pulse=2.5, low=(140, 52, .150, 1.15), crack=1.15, steel=1380, drive=1.9, body=.54, rec=.60, brake=2),
    # The two extra sounds from the settings page: Dry and Muted.
    dict(lvl=[.05, .20, .5, .8, .95, 1.0, .9, .74, .55], k=[60, 55, 44, 34, 26, 20, 14, 10, 7], pulse=1.0, low=(200, 88, .045, .7), crack=1.2, steel=2500, drive=1.4, body=.36, rec=.45, brake=0),
    dict(lvl=[.12, .40, .8, .8, .6, .40, .25, .14, .07], k=[120, 105, 80, 60, 46, 36, 26, 16, 9], pulse=3.2, low=(105, 52, .10, .9), crack=.22, steel=1500, drive=1.1, body=.3, rec=.40, brake=0)]
def pulse(ms):
    """The pressure wave at the muzzle: straight up, then a longer, shallower dip."""
    t = secs(ms * .007); T = ms / 1000
    return (1 - t / T) * np.exp(-t / T)
def shockwave(ms):
    """A bullet above the speed of sound: up, down and up again in a fraction of a millisecond."""
    n = max(4, int(ms / 1000 * R)); return np.concatenate([np.linspace(1, -1, n), np.linspace(-.35, 0, n // 2)])
def shot(i, d=1.15):
    g = GUNS[i]; t = secs(d); y = np.zeros(len(t))
    for (a, b), lvl, k in zip(OCT, g["lvl"], g["k"]):
        n = bp(noise(d), a, b); n /= n[:int(.3 * R)].std()
        y += n * lvl * wob(.12) * np.exp(-t / (k * wob(.10) / 1000)) * np.minimum(1, t / min(.004, .18 / a)) * .42
    # Straight from the muzzle, then off the ground, then the gas behind it.
    front = np.zeros(len(t))
    for at, k in ((0, 1.), (.0036 * wob(.15), .55), (.0085 * wob(.15), .34), (.0165 * wob(.2), .2)): put(front, at, pulse(g["pulse"] * wob(.08)), k)
    if g["brake"]:
        for q in range(3): put(front, .0012 + .0009 * q * g["brake"], pulse(g["pulse"] * .6), .32)
    a, b, k, level = g["low"]; f = b * wob(.03) + (a - b) * np.exp(-t / .020)
    low_end = np.sin(2 * np.pi * np.cumsum(f) / R + .5) * np.minimum(1, t / .0012) * np.exp(-t / k) * level
    if g["brake"] == 2: put(low_end, .052 * wob(.1), low_end.copy(), .34)
    # The recording carries the grain of real gas and trees.
    rec = take(f"report{i}"); rec = rec[max(0, int(np.argmax(np.abs(rec) > .2)) - 40):]
    q = 48 + int(rng.integers(-2, 3)); rec = hp(pad(resample_poly(rec, 48, q), len(t)), 170) * np.minimum(1, t / .003) * np.exp(-t / (.05 + .05 * g["pulse"]))
    y *= 1 + 1.6 * np.exp(-t / .013)
    y = np.tanh((y + front * 1.3 + low_end * 1.05 + unit(rec) * g["rec"]) * g["drive"])
    # The hard edge goes on top of the pressed body, so it stays an edge.
    edge = np.zeros(len(t))
    put(edge, 0, shockwave(.16), 1.); put(edge, .0021 * wob(.2), shockwave(.14), -.5)
    edge += hp(noise(d), 3000, 3) * np.exp(-t / .0021) * .42 + bp(noise(d), 1500, 6000) * np.exp(-t / .0065) * .22
    y = y * g["body"] / loud(y) + edge * g["crack"] * .85
    act = np.zeros(len(t)); put(act, .0145 * wob(.1), tick(g["steel"], .13, .9, .1), .055); put(act, .034 * wob(.1), tick(g["steel"] * .63, .11, .6, .1), .03)
    return match((y + act) * np.exp(-np.maximum(0, t - .55) / .16), g["body"] * .74) * .97
for i in range(5):
    for v in range(3): make(f"rifles/report{i}{'abc'[v]}", 0, lambda: shot(i), .1)

# --- Through the air ------------------------------------------------------
def travel(y, metres, seat=1.):
    """What is left of a shot after some metres of air, ground and trunks."""
    n = len(y) + int(.55 * R); size = 2 ** int(np.ceil(np.log2(2 * n)))
    f = np.fft.rfftfreq(size, 1 / R); k = f / 1000
    air = metres / 100 * (.35 * k + .55 * k ** 1.55)                  # still, damp air
    wood = metres / 100 * 2.0 * np.sqrt(np.maximum(k, .02))            # leaves and trunks
    ground = 5.5 * min(1., metres / 120) * np.exp(-(np.log2(np.maximum(f, 1) / 340) / .75) ** 2)
    y = np.fft.irfft(np.fft.rfft(y, size) * 10 ** (-np.minimum(90, air + wood + ground) / 20), size)[:n]
    # Every trunk on the way hands on a late copy. The front blurs with distance.
    spread = .004 + metres * .00022; hits = int(10 + metres * .55); ir = np.zeros(int(.5 * R)); ir[0] = 1.
    for _ in range(hits):
        at = rng.exponential(spread) + .0012
        if at < .49: ir[int(at * R)] += rng.normal() * min(1.4, .35 + metres / 260) * np.exp(-at / (spread * 2.2)) / np.sqrt(hits) * 1.4
    ir[0] = 0.; ir = hp(ir, 260); ir[0] = 1.     # Lows bend round a trunk, so only the rest scatters.
    return .90 * lp(match(fftconvolve(y, ir)[:n], .26), 16000 if metres < 100 else 7000)
for i in range(3):
    for name, metres in (("mid", 65), ("far", 140), ("dist", 270)):
        for v in range(3): make(f"rifles/{name}{i}{'abc'[v]}", 0, lambda: travel(shot(i), metres), .15)

# --- What the valley answers ----------------------------------------------
def answer(place, seed_ch):
    """An echo built octave by octave, because leaves, walls and snow each swallow different ones."""
    d = {"woods": 2.6, "open": 3.6, "built": 2.0, "snow": 1.7}[place]
    ir = np.zeros(int(d * R)); t = secs(d)
    rt = {"woods": [1.5, 1.5, 1.35, 1.15, .95, .70, .45, .26], "open": [2.6, 2.4, 1.9, 1.5, 1.1, .75, .4, .2],
          "built": [.9, .9, .85, .8, .75, .62, .48, .30], "snow": [1.1, .9, .62, .42, .30, .20, .12, .07]}[place]
    lvl = {"woods": [.6, .8, 1., 1., .8, .5, .28, .12], "open": [1., 1., .8, .55, .36, .2, .1, .04],
           "built": [.45, .6, .8, 1., 1., .8, .55, .3], "snow": [1., .9, .7, .45, .25, .13, .05, .02]}[place]
    per = {"woods": 1500, "open": 420, "built": 2600, "snow": 700}[place]
    for (a, b), r60, g in zip(OCT, rt, lvl):
        x = np.zeros(len(ir)); at = (rng.random(int(per * d)) ** 1.25 * d * R).astype(int); np.add.at(x, at, rng.normal(size=len(at)))
        x = bp(x, a, b); x /= np.sqrt((x ** 2).mean()) + 1e-9
        ir += x * g * 10 ** (-3 * t / r60) * np.minimum(1, t / {"woods": .030, "open": .085, "built": .004, "snow": .018}[place])
    ir /= np.abs(ir).max()
    # Echoes you can pick out: walls close by, or a far slope.
    if place == "built":
        for q in range(7): put(ir, .017 + .0213 * q * wob(.12) + .004 * seed_ch, soft_ends(lp(noise(.006), 6500 - 600 * q), .0002, .003), .30 * .72 ** q)
    hills = {"woods": ((.24, .20), (.47, .11)), "open": ((.36, .55), (.71, .42), (1.18, .28), (1.74, .15)), "built": ((.33, .16),), "snow": ((.52, .16),)}[place]
    for at, g in hills:
        # A slope answers with a quick rise and a long, darkening fall.
        n = .45 + at * .35; u = secs(n); k = .035 + at * .045
        bump = lp(noise(n), 1500 - 620 * min(1.6, at), 3) * np.minimum(1, u / (.012 + .02 * at)) * np.exp(-u / k)
        put(ir, at * wob(.05) + .012 * seed_ch, soft_ends(unit(bump), .0004, .1), g)
    return ir
def tail(place):
    # A short, level burst: the octaves of the echo decide its colour, not the shot.
    t = secs(.04); src = noise(.04) * np.exp(-t / .007)
    side = [fftconvolve(src, answer(place, c)) for c in (0, 1)]
    both = np.stack([pad(s, int({"woods": 2.7, "open": 3.7, "built": 2.1, "snow": 1.8}[place] * R)) for s in side], 1)
    both /= np.sqrt((hp(both.T, 160)[:, :R] ** 2).mean(1))     # Sides level with each other.
    return match(both, .16) * np.minimum(1, np.arange(len(both)) / R / .004)[:, None]
for place in ("woods", "open", "built", "snow"):
    for v in range(3): make(f"rifles/tail_{place}{v}", 0, lambda: tail(place), .4)

# --- Bolt and magazine ----------------------------------------------------
# Contacts found in the recordings, in seconds: unlock, rear stop, home, lock.
BOLT = [((.030, .10), (.205, .262), (.535, .574), (.575, .69)), ((.098, .16), (.330, .385), (.404, .46), (.545, .69)),
        ((.035, .09), (.235, .295), (.505, .565), (.572, .69))]
STEEL = [1750, 2350, 1380, 2500, 1500]
CYCLE = [1.05, .84, 1.38, .84, 1.05]
RELOAD = [2.18, 2.46, 2.67, 2.2, 2.2]
WEIGHT = [1., .82, 1.28, .85, .8]
def work_bolt(y, i, at, span, first=0.):
    """The stroke in RifleView: `at(phase)` gives the time of a phase, `span` its scale."""
    r = i if i < 3 else (1 if i == 3 else 2); s = STEEL[i]; w = WEIGHT[i]; dull = 3800 if i == 4 else 16000
    z = np.zeros(len(y)); part = [grain(f"bolt{r}", a, b) for a, b in BOLT[r]]
    if first <= 0.:
        put(z, at(.0), rustle(.10, 500, 2600), .04)                              # glove closes on the knob
        put(z, at(.03), slide(max(.03, at(.13) - at(.03)), 1200, 4200, 40), .10)  # handle lifts
        land(z, at(.135), part[0], .46 * wob(.12)); land(z, at(.137), tick(s * .92, .07, .8, .35), .24)
        put(z, at(.165), slide(at(.440) - at(.165), 900, 6200, 85), .27 * wob(.1))  # pull
        land(z, at(.235), tick(s * 1.6, .04, 1., .05), .10)                       # case breaks free
        land(z, at(.395), ring([3900, 5250, 7100], [.030, .022, .012], [1, .6, .4], .12), .05)  # and rings off the ejector
        land(z, at(.446), part[1], .72 * wob(.1)); land(z, at(.448), tick(s * .74, .10, .9, .9), .36)
    put(z, at(.552), slide(at(.795) - at(.552), 1000, 5600, 95), .25 * wob(.1))   # push
    land(z, at(.625), tick(s * 1.25, .05, .8, .3), .15 * wob(.2))                 # round leaves the magazine
    land(z, at(.800), part[2], .62 * wob(.1)); land(z, at(.802), tick(s * .86, .08, .9, .6), .28)
    put(z, at(.815), slide(max(.03, at(.925) - at(.815)), 1300, 4600, 50), .12)
    land(z, at(.932), part[3], .85 * wob(.08)); land(z, at(.935), tick(s * .55, .14, .7, 1.2), .46 * w); put(z, at(.93), thud(.2, 118 / w, .028), .34 * w)
    put(z, at(.97), rustle(.16, 400, 2400), .03)
    y += lp(z, dull) if dull < 16000 else z
def bolt(i):
    P = .62 * CYCLE[i]; y = np.zeros(int((P + .22) * R)); work_bolt(y, i, lambda q: q * P, P); return np.tanh(y * 1.35)
def reload(i, opened):
    T = RELOAD[i]; y = np.zeros(int((T + .10) * R)); s = STEEL[i]; w = WEIGHT[i]
    cuts = [((.060, .12), (1.96, 2.10)), ((.070, .115), (1.92, 2.06)), ((.105, .165), (1.90, 2.00)), ((.295, .365), (1.80, 1.93)), ((.085, .16), (1.835, 1.95))][i]
    poly = i in (1, 3)
    put(y, .015 * T, rustle(.105 * T, 350, 2600), .07)                            # hand leaves the stock
    land(y, .163 * T, grain(f"reload{i}", *cuts[0]), .50); land(y, .165 * T, tick(s * 1.1, .06, .9, .5), .30)   # catch
    put(y, .170 * T, slide(.085 * T, 500 if poly else 900, 3200 if poly else 5200, 45), .24)   # drops out of the well
    land(y, .250 * T, thud(.09, 210 if poly else 160, .02) + .4 * unit(rustle(.09, 600, 3500)), .09)
    put(y, .29 * T, rustle(.13 * T, 300, 3000, 10), .15)                          # into the pouch and out again
    land(y, .385 * T, crunch(.08, 9, 900, 4500, .02), .16); land(y, .425 * T, tick(s * 1.9, .05, .7, .5), .10)   # rounds shift in the magazine
    put(y, .44 * T, rustle(.12 * T, 350, 2400), .07)
    land(y, .583 * T, tick(s * .95, .05, .5, .9), .19)                            # finds the well
    put(y, .588 * T, slide(.070 * T, 600 if poly else 900, 3600 if poly else 5400, 55), .27)
    land(y, .661 * T, grain(f"reload{i}", *cuts[1]), .80); land(y, .662 * T, tick(s * .72, .12, .9, 1.1), .50 * w); put(y, .660 * T, thud(.22, 125 / w, .030), .52 * w)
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

# --- A round going past ---------------------------------------------------
def scatter(y, d, n, k, bright):
    ir = np.zeros(int(d * R)); ir[0] = 1.
    for _ in range(n):
        at = rng.random() ** 1.4 * d; ir[min(len(ir) - 1, int(at * R))] += rng.normal() * np.exp(-at / (d * .26)) * k
    ir[1:] = lp(ir, bright)[1:]; return fftconvolve(y, ir)[:len(y)]
def snap(close):
    d = .55; t = secs(d); y = np.zeros(len(t))
    put(y, 0, shockwave(.22), 2.2); put(y, .0031 * wob(.3), shockwave(.22), -.9)
    y += hp(noise(d), 2400, 3) * np.exp(-t / .0016) * 1.3
    if close:
        # The air closes behind it, falling in pitch as it goes.
        f = np.interp(t, [0, .05, .35], [4600, 2600, 900]) * wob(.08)
        hiss = bp(noise(d), 900, 7000) * np.minimum(1, t / .008) * np.exp(-np.maximum(0, t - .008) / .06)
        y += hiss * .34 + np.sin(2 * np.pi * np.cumsum(f * (1 + .02 * lp(noise(d), 60) * 20)) / R) * np.exp(-t / .04) * .16
        return scatter(y, .28, 60, .22, 5200)
    return lp(scatter(y, .40, 120, .34, 3600), 7000)
for v in range(3):
    make(f"rifles/snap{v}", .92, lambda: snap(True)); make(f"rifles/crack{v}", .85, lambda: snap(False))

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
        put(y, at, ring([f, f * 1.52, f * 2.31, f * 3.05], [.030, .022, .014, .008], [.8, .7, .5, .25], d) * (.5 + .5 * g) + crunch(d, 9, 900, 5200, .012) * .5, g)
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
