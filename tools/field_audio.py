"""Build the shots, their echoes and the rain from real CC0 recordings.

    git worktree add ../sources origin/sound-sources
    python tools/field_audio.py assets/audio ../sources [name]

The recordings are credited in documentation/ASSETS.md. They live on the branch
sound-sources, because the game itself never needs them. Every clip has its own
seed, so changing one never changes another. check_audio.py measures the result.
"""
import os, subprocess, sys, wave, zlib
import numpy as np
from scipy.signal import butter, fftconvolve, resample_poly, sosfilt, sosfiltfilt
R = 48000
OUT, SRC = sys.argv[1], sys.argv[2]
ONLY = sys.argv[3] if len(sys.argv) > 3 else ""
rng = np.random.default_rng(1)

def filt(x, kind, f, o=2): return sosfilt(butter(o, f, kind, fs=R, output="sos"), x, axis=0)
def lp(x, f, o=2): return filt(x, "low", f, o)
def hp(x, f, o=2): return filt(x, "high", f, o)
def bp(x, a, b, o=2): return filt(x, "band", [a, b], o)
def secs(d): return np.arange(int(d * R)) / R
def wob(k): return rng.uniform(1 - k, 1 + k)
def db(x): return 10 ** (x / 20)
def fit(y, n): return y[:n] if len(y) >= n else np.concatenate([y, np.zeros((n - len(y),) + y.shape[1:])])
def col(e, y): return e[:, None] if y.ndim == 2 else e
def tilt(y, f, g):
    """Shelf: everything above f by g dB."""
    low = sosfiltfilt(butter(1, f, "low", fs=R, output="sos"), y, axis=0); return low + (y - low) * db(g)
def loud(y):
    """Rough loudness: the ear's bias against lows, over the loudest 60 ms."""
    x = hp(y if y.ndim == 1 else y.mean(1) * 1.41, 160, 1); w = int(.06 * R); c = np.concatenate([[0], np.cumsum(x * x)])
    return np.sqrt((c[w:] - c[:-w]).max() / w)
def match(y, target):
    """Same loudness for every take. Rounds off a stray peak instead of turning the clip down."""
    y = y / loud(y) * target; a = np.abs(y); k = .72
    return np.where(a > k, np.sign(y) * (k + (1 - k) * np.tanh((a - k) / (1 - k))), y) * .97
def save(name, y, fade=.2):
    n = int(fade * R)
    if n: y = hp(y, 24, 1); y[-n:] *= col(np.cos(np.linspace(0, np.pi / 2, n)) ** 2, y)
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1 if y.ndim == 1 else 2); w.setsampwidth(2); w.setframerate(R)
        w.writeframes(np.round(np.clip(y, -.99, .99) * 32767).astype("<i2").tobytes())
def make(name, build, fade=.2):
    global rng
    if not name.startswith(ONLY): return
    rng = np.random.default_rng(zlib.crc32(name.encode())); save(name, build(), fade)

KEPT = {}
def load(path):
    if path not in KEPT:
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", f"{SRC}/{path}", "-ar", str(R), "-ac", "2", "-f", "f32le", "-"], capture_output=True, check=True).stdout
        KEPT[path] = np.frombuffer(raw, "<f4").reshape(-1, 2).astype(float)
    return KEPT[path]

# --- The rifles -----------------------------------------------------------
# Where each shot starts, in seconds. `near` stood beside the rifle, `air` further off with the trees in it.
NEAR = {"mosin": ("Mosin Nagant/M_21P", (1.031, 5.017, 9.153, 14.135)), "savage": ("Savage 10 .300 Blackout/T_27P", (.95, 4.966)),
        "tikka": ("Tikka/W_29P", (.575, 5.663)), "1917": ("1917/B_24P", (1.306, 6.729)), "arisaka": ("Arisaka/E_25P", (.522, 4.028))}
AIR = {"mosin": ("Mosin Nagant/M_26P", (1.135, 6.102, 10.74)), "savage": ("Savage 10 .300 Blackout/T_17P", (.86, 4.253)),
       "tikka": ("Tikka/W_24P", (.753, 5.375)), "1917": ("1917/B_16P", (.605, 5.97)), "arisaka": ("Arisaka/E_18P", (.379, 4.485))}
def cut(bank, gun, i, d, low=55):
    """One shot, from the first sample of its front."""
    path, at = bank[gun]; y = load(f"rifles/{path}.wav"); a = int((at[i % len(at)] - .05) * R); y = hp(y[a:a + int((d + .3) * R)], low)
    top = np.abs(y).max(1); first = int(np.argmax(top > top[:int(.2 * R)].max() * .25)); y = y[max(0, first - 12):]
    return fit(y / np.abs(y).max(), int(d * R))
def pitched(y, k):
    """Slower and deeper above 1, by resampling."""
    return resample_poly(y, int(round(400 * k)), 400, axis=0)
def squeeze(y, depth, hold=.09):
    """Lifts what follows the front, the way ears and a good mix do. depth 0 to 1."""
    e = np.abs(y).max(1) if y.ndim == 2 else np.abs(y)
    e = sosfiltfilt(butter(1, 1 / (hold * 2), "low", fs=R, output="sos"), e).clip(1e-5); e /= e.max()
    return y * col(np.minimum(e ** -depth, db(26)), y)
def thump(d, top, low, decay):
    """The push in the chest that no microphone on a range takes home."""
    t = secs(d); f = low + (top - low) * np.exp(-t / .028)
    return np.sin(2 * np.pi * np.cumsum(f) / R + .4) * np.minimum(1, t / .0015) * np.exp(-t / decay)
# near and air: recordings and level; pitch; thump; how far the decay is lifted; length; brightness above 3 kHz; loudness.
GUNS = [
    dict(near="tikka", also="mosin", air="tikka", pitch=1.04, thump=(150, 52, .16, .62), lift=.34, decay=.42, d=1.7, air_g=.62, top=1., body=.33),
    dict(near="savage", also="mosin", air="mosin", pitch=.96, thump=(185, 66, .10, .50), lift=.26, decay=.26, d=1.35, air_g=.44, top=3., body=.34),
    dict(near="1917", also="arisaka", air="arisaka", pitch=1.16, thump=(120, 41, .26, .95), lift=.42, decay=.62, d=2.2, air_g=.80, top=-.5, body=.39),
    dict(near="mosin", also="savage", air="savage", pitch=.98, thump=(200, 78, .07, .35), lift=.15, decay=.13, d=.9, air_g=.25, top=2., body=.27)]
def shot(i, v, d=None):
    g = GUNS[i]; d = d or g["d"]; n = int(d * R); t = secs(d); k = g["pitch"] * wob(.015)
    near = fit(pitched(cut(NEAR, g["near"], v, d), k), n); also = fit(pitched(cut(NEAR, g["also"], v + 1, d), k * wob(.03)), n)
    air = fit(pitched(cut(AIR, g["air"], v + (v > 1), d + .2), k * wob(.02)), n)
    # A second rifle fills the body but leaves the front to the first.
    y = near + .45 * hp(also, 140) * np.minimum(1, t / .004)[:, None] + g["air_g"] * air * np.minimum(1, t / .002)[:, None]
    y = squeeze(y / np.abs(y).max(), g["lift"]) * np.exp(-np.maximum(0, t - .08) / g["decay"])[:, None]
    a, b, c, level = g["thump"]
    y = np.tanh(tilt(y / loud(y), 3000, g["top"]) * g.get("drive", .62)) + (thump(d, a * wob(.04), b * wob(.03), c) * level * .5)[:, None]
    y = np.tanh(y * 1.25)
    # The first edge stays on top of the pressed body, so it still cracks.
    edge = hp(near, 1800) * np.exp(-t / .006)[:, None]; y += edge / np.abs(edge).max() * .55
    return match(y, g["body"])
def hushed(i, v):
    """A suppressor: the gas comes out as a dull, short cough, with the round's own crack far ahead of it."""
    g = GUNS[i]; d = .95; t = secs(d); y = fit(pitched(cut(NEAR, g["near"], v, d), g["pitch"] * 1.12 * wob(.02)), len(t)) + .5 * fit(pitched(cut(AIR, g["air"], v, d), g["pitch"]), len(t))
    crack = hp(cut(NEAR, "mosin", v, d), 2600) * np.exp(-t / .004)[:, None]
    y = lp(squeeze(y, .30), 1150, 2) * np.minimum(1, t / .0022)[:, None] * np.exp(-np.maximum(0, t - .03) / .085)[:, None]; y /= np.abs(y).max()
    gas = bp(rng.normal(size=(len(t), 2)), 700, 3800, 1) * (np.minimum(1, t / .004) * np.exp(-t / .045))[:, None]
    a, b, c, level = g["thump"]
    y = np.tanh(y * 1.5 + gas * .10 + (thump(d, a * .8, b, c * .5) * level * .55)[:, None]) + crack / np.abs(crack).max() * .17
    return match(y, [.19, .18, .22, 0][i])
def blast(v):
    """What a big brake adds for the one behind it: gas straight back at the ears."""
    d = .6; t = secs(d); y = cut(NEAR, ("savage", "mosin", "mosin")[v], v, d)
    late = np.zeros_like(y); k = int(.0016 * wob(.1) * R); late[k:] = y[:-k][:, ::-1]
    return match(tilt(hp(y + .8 * late, 900), 3500, 3) * np.exp(-t / .055)[:, None], .20)
for v in range(3):
    for i in range(4): make(f"rifles/report{i}{'abc'[v]}", lambda: shot(i, v), .25)
    for i in range(3): make(f"rifles/hush{i}{'abc'[v]}", lambda: hushed(i, v))
    make(f"rifles/report4{'abc'[v]}", lambda: hushed(0, v)); make(f"rifles/blast{v}", lambda: blast(v))

# --- Across the valley ----------------------------------------------------
def travel(i, v, metres):
    """Air takes the top, trunks smear the front, and the land's own roll takes over."""
    d = {65: 1.7, 140: 2.2, 270: 2.8}[metres]; g = GUNS[i]; n = int(d * R); t = secs(d); far = metres / 270
    y = fit(shot(i, v).mean(1), n)
    roll = fit(pitched(cut(AIR, g["air"], v + 1, d + .2), g["pitch"] * 1.05 * wob(.03)).mean(1), n)
    roll = squeeze(roll, .30 + .22 * far); roll *= np.minimum(1, t / (.004 + .05 * far)) * np.exp(-t / (.45 + .55 * far) / (1.2 if i == 2 else .8 if i == 1 else 1.))
    y = y / loud(y) + roll / loud(roll) * (.35 + .75 * far)
    size = 2 ** int(np.ceil(np.log2(2 * n))); f = np.fft.rfftfreq(size, 1 / R); k = f / 1000
    loss = metres / 100 * (.35 * k + .55 * k ** 1.55 + 1.9 * np.sqrt(np.maximum(k, .02)))
    y = np.fft.irfft(np.fft.rfft(y, size) * db(-np.minimum(90, loss)), size)[:n]
    ir = np.zeros(int(.5 * R)); spread = .004 + metres * .00022; hits = int(12 + metres * .5)
    for _ in range(hits):
        at = rng.exponential(spread) + .0012
        if at < .49: ir[int(at * R)] += rng.normal() * min(1.3, .35 + metres / 280) * np.exp(-at / (spread * 2.2)) / np.sqrt(hits) * 1.3
    ir = hp(ir, 260); ir[0] += 1.
    return match(fftconvolve(y, ir)[:n], .255)
for i in range(3):
    for name, metres in (("mid", 65), ("far", 140), ("dist", 270)):
        for v in range(3): make(f"rifles/{name}{i}{'abc'[v]}", lambda: travel(i, v, metres), .5)

# --- What the land answers ------------------------------------------------
# Recorded echoes: which shot, where the echo begins, how slowly it may fade, tone.
TAILS = {"woods": (("tikka", "arisaka", "1917"), 2.9, .75, 70, 5200, -2.), "open": (("1917", "arisaka", "tikka"), 3.9, 1.25, 50, 3400, -4.),
         "built": (("savage", "mosin", "savage"), 2.0, .38, 110, 9000, 2.), "snow": (("mosin", "tikka", "mosin"), 1.8, .34, 45, 1500, -7.)}
def tail(place, v):
    guns, d, fade, low, high, top = TAILS[place]; t = secs(d); n = len(t)
    y = cut(AIR, guns[v], v, d + .4, low)[int(.085 * R):]; y = fit(y, n)
    # The roll is lifted until the range's own wind would show, then it is let go.
    y = squeeze(y, .38, .14) * np.exp(-t / fade)[:, None]; y = tilt(lp(y, high, 1), 1800, top); y += lp(y, 260, 1) * {"woods": 2.2, "open": 3.2, "built": 1.2, "snow": 3.}[place]; y /= np.sqrt((y[:R // 2] ** 2).mean(0))
    if place == "open":      # A far slope answers, and a second one behind it.
        for at, k in ((.62, .42), (1.25, .26)):
            m = int(at * wob(.06) * R); y[m:] += lp(y[:-m][:, ::-1], 1100 - 300 * at, 1) * k
    if place == "built":     # Walls hand it back and forth.
        for q in range(6):
            m = int((.019 + .0235 * q * wob(.1)) * R); y[m:] += lp(y[:-m], 6000 - 700 * q, 1) * .34 * .74 ** q * (1, -1)[q % 2]
    # The ground's own low roll, which small microphones miss, follows the recorded fall.
    e = np.sqrt(lp((y ** 2).mean(1), 12, 1).clip(0)); roll = bp(rng.normal(size=(n, 2)), 42, 135, 2); roll /= np.sqrt((roll ** 2).mean())
    y += roll * e[:, None] * {"woods": .55, "open": .85, "built": .30, "snow": .75}[place]
    return match(y * np.minimum(1, t / {"woods": .018, "open": .05, "built": .004, "snow": .02}[place])[:, None], .165)
for place in TAILS:
    for v in range(3): make(f"rifles/tail_{place}{v}", lambda: tail(place, v), .6)

# --- Rain -----------------------------------------------------------------
# Three places to stand in it. All have one loudness, so none hides a step better.
FOREST, HEAVY, CLOSE = "rain/536843_2061858-hq.ogg", "rain/859934_7217527-hq.ogg", "rain/451151_612689-hq.ogg"
D = 27.
def level(y): return y / np.sqrt((hp(y, 300, 1) ** 2).mean())
def calm(y, most=5.):
    """A single fat drop on the microphone may stand out, but not jump out."""
    e = np.abs(y).max(1); k = int(.006 * R); from_ = np.sqrt((y ** 2).mean()) * most
    top = e.copy()
    for s in (k // 4, k // 2, k): top = np.maximum(top, np.maximum(np.roll(top, s), np.roll(top, -s)))
    g = np.minimum(1, from_ / top.clip(1e-9)); w = np.hanning(k * 2); g = fftconvolve(np.concatenate([g[-k:], g, g[:k]]), w / w.sum(), "same")[k:-k]; return y * g[:, None]
def stretch(path, a, b, n, piece=4.):
    """Endless rain out of a short recording: random pieces laid over each other at equal power, closed to a ring."""
    src = load(path)[int(a * R):int(b * R)]; m = int(min(piece, (b - a) * .6) * R); m -= m % 2; out = np.zeros((n, 2)); w = np.sin(np.pi * (np.arange(m) + .5) / m)[:, None]
    count = int(np.ceil(n / (m // 2))); last = -1
    for q in range(count):
        at = int(rng.integers(0, len(src) - m))
        while last >= 0 and abs(at - last) < R * .7: at = int(rng.integers(0, len(src) - m))
        last = at; p = src[at:at + m]; p = p / np.sqrt((p ** 2).mean()).clip(1e-9)
        if rng.random() < .5: p = p[:, ::-1]
        np.add.at(out, (int(q * n / count) + np.arange(m)) % n, p * w)
    return out
def ring_run(a, d):
    """A straight run of the long forest recording, its end folded into its start."""
    src = load(FOREST); n = int(d * R); x = int(3 * R); i = int(a * R); y = src[i:i + n].copy(); r = np.linspace(0, np.pi / 2, x)[:, None]
    y[:x] = y[:x] * np.sin(r) + src[i + n:i + n + x] * np.cos(r); return y
def around(y, f):
    """Filter a ring without a seam."""
    return f(np.concatenate([y[-R:], y, y[:R]]))[R:-R]
def rain(place):
    n = int(D * R)
    wash = lambda a: level(calm(around(ring_run(a, D), lambda x: hp(x, 110)), 4.))
    if place == "open":      # Grass and soil, a broad soft sheet with fine patter close by.
        y = wash(182) * .55 + level(calm(around(stretch(HEAVY, 2.5, 11.5, n), lambda x: tilt(hp(x, 120), 5000, -5)), 4.)) * .62 + level(calm(stretch(CLOSE, .3, 17.9, n, 5.), 5.)) * .42
        y = around(y, lambda x: tilt(x - .55 * bp(x, 4600, 5700, 1), 6500, -3))   # the plastic under that microphone rang here
    if place == "woods":     # Leaves overhead take the hiss and give back heavy, separate drops.
        y = wash(100) + level(calm(stretch(CLOSE, .3, 17.9, n, 5.), 7.)) * .30
        y = around(y, lambda x: tilt(x, 5500, -2.5) + .35 * lp(x, 420, 1))
    if place == "roof":      # Boards overhead: every drop knocks, the field outside is dull.
        drops = level(calm(stretch(HEAVY, 2.5, 11.5, n, 3.), 7.)) + .7 * wash(300); t = secs(.09)
        # Many short, crowded modes: wood that knocks. A few long ones would hum.
        knock = 0.
        for q in range(8):    # Each board answers a little differently.
            board = bp(rng.normal(size=(len(t), 2)), 130, 900, 1) * (np.exp(-t / .008) + .25 * np.exp(-t / .022))[:, None]
            knock = knock + np.roll(around(drops, lambda x: fftconvolve(hp(x, 900), board, axes=0)[:len(x)]), int(rng.integers(0, n)), axis=0)
        y = level(knock) * .8 + level(around(drops, lambda x: lp(x, 1500, 1))) * .5 + level(around(drops, lambda x: bp(x, 2000, 7000, 1))) * .22
    return calm(y, 5.)
def weight(y):
    """BS.1770 loudness, as close as two filters get."""
    return np.sqrt((tilt(hp(y, 60), 1700, 4) ** 2).mean(0).sum())
for place in ("open", "woods", "roof"): make(f"rain_{place}", lambda: (lambda y: y / weight(y) * .0875)(rain(place)), 0)
print("done")
