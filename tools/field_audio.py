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
# What a good game rifle does, as levels in dB per octave over time: a wall of bright noise for
# 85 ms, a breath, and then the land comes back nearly as loud and rolls away. The recordings
# supply every bit of the sound. These curves only say how much of each octave is heard when.
# They were drawn after measuring a clip the player liked. None of its audio is in here.
OCT = ((30, 80), (80, 160), (160, 320), (320, 640), (640, 1250), (1250, 2500), (2500, 5000), (5000, 9000), (9000, 16000))
CRACK = ((0, .004, .03, .078, .100, .130, .200, .400),
         ((-26, -25, -28, -26, -21, -18, -19, -18, -22), (-26, -24, -28, -27, -22, -20, -21, -20, -23), (-29, -25, -28, -28, -24, -23, -20, -21, -27), (-29, -29, -31, -28, -27, -26, -21, -21, -29),
          (-46, -41, -39, -34, -28, -29, -27, -29, -36), (-56, -46, -45, -38, -35, -32, -32, -37, -43), (-62, -56, -52, -46, -43, -41, -42, -47, -54), (-80, -75, -70, -64, -60, -60, -64, -70, -80)))
BLOOM = ((.09, .16, .20, .25, .40, .50, .65, .80, 1., 1.2, 1.4, 1.6, 1.8, 2.2),
         ((-70, -62, -60, -55, -50, -48, -50, -58, -66), (-55, -49, -45, -40, -34, -33, -31, -35, -42), (-50, -46, -39, -36, -28, -25, -26, -32, -39), (-45, -40, -34, -33, -23, -21, -22, -29, -40), (-42, -36, -34, -28, -23, -21, -24, -33, -45),
          (-43, -36, -35, -30, -22, -23, -25, -36, -51), (-49, -39, -35, -32, -24, -24, -29, -42, -57), (-50, -43, -37, -36, -27, -27, -34, -49, -61), (-56, -49, -42, -40, -33, -34, -41, -57, -66), (-62, -54, -44, -45, -39, -39, -49, -64, -70),
          (-68, -60, -50, -50, -43, -45, -55, -70, -76), (-73, -64, -57, -55, -49, -51, -61, -76, -82), (-76, -72, -64, -63, -57, -62, -68, -84, -88), (-90, -88, -84, -82, -78, -82, -88, -98, -99)))
def shape(y, curve, scale=1., tone=(0,) * 9, hold=.008, sway=1.5, shift=0.):
    """Holds each octave of a recording to a curve. Its grain, its slaps and its stereo image stay."""
    n = len(y); t = secs(n / R + .01)[:n]; at, levels = np.array(curve[0]) * scale + shift, np.array(curve[1], float); out = np.zeros_like(y)
    for b, (lo, hi) in enumerate(OCT):
        x = sosfiltfilt(butter(2, [lo, hi], "band", fs=R, output="sos"), y, axis=0); w = int(max(hold, 2.5 / lo) * R) | 1
        e = np.sqrt(fftconvolve((x ** 2).mean(1), np.hanning(w) / np.hanning(w).sum(), "same").clip(1e-14))
        out += x / e[:, None] * db(np.interp(t, at, levels[:, b] + rng.normal(size=len(at)) * sway) + tone[b])[:, None]
    return out
def knee(y, k=.8):
    a = np.abs(y); return np.where(a > k, np.sign(y) * (k + (1 - k) * np.tanh((a - k) / (1 - k))), y) * .97
# crack: how long the wall stands, against 85 ms. land: how long the shot's own share of the roll lasts. tone: dB per octave band.
GUNS = [
    dict(near="tikka", also="mosin", air="tikka", pitch=1.0, crack=1., land=1., tone=(0, 0, 0, 0, 0, 0, 0, 0, 0), thump=(150, 62, .050, .10), body=.30),
    dict(near="savage", also="mosin", air="mosin", pitch=.93, crack=.72, land=.72, tone=(-5, -3, -2, 0, 1, 1, 2, 3, 3), thump=(190, 78, .032, .06), body=.30),
    dict(near="1917", also="arisaka", air="arisaka", pitch=1.09, crack=1.28, land=1.3, tone=(5, 5, 4, 2, 0, 0, -1, -1, -2), thump=(125, 48, .085, .22), body=.34),
    dict(near="mosin", also="savage", air="savage", pitch=.95, crack=.62, land=.45, tone=(-4, -2, 0, 1, 1, 1, 1, 1, 1), thump=(200, 85, .025, .05), body=.26)]
def wall(g, v, n, k):
    """Several real shots on top of each other, a few thousandths apart: one dense tearing crack."""
    y = np.zeros((n, 2)); order = (g["near"], "mosin", g["also"], g["air"], "mosin", g["near"])
    for q, (name, at) in enumerate(zip(order, (0., .0021, .013, .024, .041, .060))):
        x = fit(pitched(cut(AIR if q in (1, 3, 4) else NEAR, name, v + q, n / R), k * wob(.03)), n); m = int(at * (1 + .2 * (rng.random() - .5)) * R)
        y[m:] += (x if q % 2 == 0 else x[:, ::-1])[:n - m] * (1., .8, .6, .7, .7, .5)[q]
    return y
def land(g, v, n, k, curve=BLOOM, **more):
    """The country answering: what the far microphones heard after the shot itself had passed."""
    y = np.zeros((n, 2))
    for q, name in enumerate((g["air"], ("arisaka", "1917", "tikka")[v])):
        x = cut(AIR, name, v + q, n / R + .3); x = fit(pitched(x, k * wob(.03)), n); y += x if q == 0 else .7 * x[:, ::-1]
    return shape(y, curve, hold=.030, **more)
SOFTER = .6   # The player asked for 40% less crack. The echo and the push underneath keep their level.
def distant(i, v, d=None):
    """The shot that travel() sends across the valley. Its rounded peaks are lost on the way."""
    g = GUNS[i]; d = d or 1.9 * g["land"]; n = int(d * R); k = g["pitch"] * wob(.015)
    y = shape(wall(g, v, n, k), CRACK, g["crack"], g["tone"])
    near = fit(pitched(cut(NEAR, g["near"], v, d), k), n); y += hp(near, 300) * np.exp(-secs(d) / .003)[:, None] * .30   # the very first edge
    a, b, c, w = g["thump"]; rest = .28 * land(g, v, n, k, scale=g["land"], tone=g["tone"]) + (thump(d, a * wob(.04), b * wob(.03), c) * w)[:, None]
    full = g["body"] / loud(y + rest); return knee((knee(y * full) * SOFTER + rest * full))
def even(y, hold=.0016, much=.65):
    """Takes single spikes out of dense noise, octave by octave. Left in, they crackle."""
    out = lp(y, 300, 1); rest = y - out
    for lo, hi in ((300, 1200), (1200, 4500), (4500, 16000)):
        x = sosfiltfilt(butter(1, [lo, hi], "band", fs=R, output="sos"), rest, axis=0); e = (x ** 2).mean(1); w = np.hanning(int(hold * 2 * R) | 1); wide = np.hanning(int(.024 * R) | 1)
        fast = fftconvolve(e, w / w.sum(), "same").clip(1e-14); slow = fftconvolve(e, wide / wide.sum(), "same").clip(1e-14)
        out = out + x * np.minimum((slow / fast) ** (much / 2), 2.)[:, None]
    return out
def ceiling(y, top):
    """Turns loud moments down for a few thousandths of a second. Never bends the wave itself."""
    a = np.abs(y).max(1); k = int(.0015 * R); m = a.copy()
    for q in (k // 4, k // 2, k): m = np.maximum(m, np.maximum(np.roll(m, q), np.roll(m, -q)))
    w = np.hanning(2 * k + 1); g = fftconvolve(np.minimum(1, top / m.clip(1e-9)), w / w.sum(), "same"); g[:k] = g[k]; return y * g[:, None]
def shot(i, v):
    """Close by: the crack, the push and the short natural fall of the recording. Next to no echo."""
    g = GUNS[i]; d = .75 * g["land"] ** .5; n = int(d * R); t = secs(d + .01)[:n]; k = g["pitch"] * wob(.015)
    y = tilt(even(shape(wall(g, v, n, k), CRACK, g["crack"], g["tone"])), 5000, -2.5)
    near = fit(pitched(cut(NEAR, g["near"], v, d), k), n); y += hp(near, 300) * np.exp(-t / .003)[:, None] * .18
    air = fit(pitched(cut(AIR, g["air"], v, d + .2), k), n); y += air * (np.minimum(1, t / .03) * np.exp(-t / .16))[:, None] * .30
    a, b, c, w = g["thump"]; y += (thump(d + .01, a * wob(.04), b * wob(.03), c)[:n] * w)[:, None]
    return ceiling(y / loud(y) * g["body"] * SOFTER, .80)
def hushed(i, v):
    """A suppressor: the gas comes out as a dull, short cough, with the round's own crack far ahead of it."""
    g = GUNS[i]; d = .95; t = secs(d); y = fit(pitched(cut(NEAR, g["near"], v, d), g["pitch"] * 1.12 * wob(.02)), len(t)) + .5 * fit(pitched(cut(AIR, g["air"], v, d), g["pitch"]), len(t))
    crack = hp(cut(NEAR, "mosin", v, d), 2600) * np.exp(-t / .004)[:, None]
    y = lp(squeeze(y, .30), 1150, 2) * np.minimum(1, t / .0022)[:, None] * np.exp(-np.maximum(0, t - .03) / .085)[:, None]; y /= np.abs(y).max()
    gas = bp(rng.normal(size=(len(t), 2)), 700, 5200, 1) * (np.minimum(1, t / .004) * np.exp(-t / .045))[:, None]
    a, b, c, level = g["thump"]
    y = np.tanh(y * 1.5 + gas * .10 + (thump(d, a * .8, b, c * .5) * level * .55)[:, None]) + crack / np.abs(crack).max() * .17
    return match(y, [.19, .18, .22, 0][i])
def blast(v):
    """What a big brake adds for the one behind it: gas straight back at the ears."""
    d = .6; t = secs(d); y = cut(NEAR, ("savage", "mosin", "mosin")[v], v, d)
    late = np.zeros_like(y); k = int(.0016 * wob(.1) * R); late[k:] = y[:-k][:, ::-1]
    return match(tilt(hp(y + .8 * late, 900), 3500, 3) * np.exp(-t / .055)[:, None], .20 * SOFTER)
for v in range(3):
    for i in range(4): make(f"rifles/report{i}{'abc'[v]}", lambda: shot(i, v), .25)
    for i in range(3): make(f"rifles/hush{i}{'abc'[v]}", lambda: hushed(i, v))
    make(f"rifles/report4{'abc'[v]}", lambda: hushed(0, v)); make(f"rifles/blast{v}", lambda: blast(v))

# --- Across the valley ----------------------------------------------------
def travel(i, v, metres):
    """Air takes the top, trunks smear the front, and the land's own roll takes over."""
    d = {65: 1.7, 140: 2.2, 270: 2.8}[metres]; g = GUNS[i]; n = int(d * R); t = secs(d); far = metres / 270
    y = fit(distant(i, v).mean(1), n)
    roll = fit(pitched(cut(AIR, g["air"], v + 1, d + .2), g["pitch"] * 1.05 * wob(.03)).mean(1), n)
    roll = squeeze(roll, .10 + .18 * far); roll *= np.minimum(1, t / (.004 + .05 * far)) * np.exp(-t / (.45 + .55 * far) / (1.2 if i == 2 else .8 if i == 1 else 1.))
    y = y / loud(y) * SOFTER + roll / loud(roll) * (.35 + .75 * far)
    size = 2 ** int(np.ceil(np.log2(2 * n))); f = np.fft.rfftfreq(size, 1 / R); k = f / 1000
    loss = metres / 100 * (.35 * k + .55 * k ** 1.55 + 1.9 * np.sqrt(np.maximum(k, .02)))
    y = np.fft.irfft(np.fft.rfft(y, size) * db(-np.minimum(90, loss)), size)[:n]
    ir = np.zeros(int(.5 * R)); spread = .004 + metres * .00022; hits = int(12 + metres * .5)
    for _ in range(hits):
        at = rng.exponential(spread) + .0012
        if at < .49: ir[int(at * R)] += rng.normal() * min(1.3, .35 + metres / 280) * np.exp(-at / (spread * 2.2)) / np.sqrt(hits) * 1.3
    ir = hp(ir, 260); ir[0] += 1.
    return match(fftconvolve(y, ir)[:n], .255 * (.66 + .30 * far))
for i in range(3):
    for name, metres in (("mid", 65), ("far", 140), ("dist", 270)):
        for v in range(3): make(f"rifles/{name}{i}{'abc'[v]}", lambda: travel(i, v, metres), .5)

# --- What the land answers ------------------------------------------------
# Each place: recordings, seconds, how the roll is stretched and delayed, its tone per octave and its level.
TAILS = {"woods": (1, 2.6, 1., 0., (0,) * 9, 0.), "open": (2, 3.9, 1.55, .03, (5, 4, 3, 2, 1, 0, -2, -4, -6), -1.),
         "built": (0, 1.7, .55, -.03, (-6, -4, -2, 0, 1, 2, 3, 4, 4), -4.), "snow": (0, 1.9, .62, 0., (6, 6, 5, 3, 0, -4, -9, -14, -18), -2.)}
def tail(place, v):
    gun, d, scale, shift, tone, g = TAILS[place]; n = int(d * R); t = secs(d)
    y = land(GUNS[gun], v, n, wob(.03), scale=scale, shift=shift, tone=tone) * db(g)
    if place == "open":      # A far slope answers once more.
        m = int(1.05 * wob(.06) * R); y[m:] += lp(y[:-m][:, ::-1], 1300, 1) * .30
    if place == "built":     # Walls hand it back and forth.
        for q in range(6):
            m = int((.019 + .0235 * q * wob(.1)) * R); y[m:] += lp(y[:-m], 6000 - 700 * q, 1) * .34 * .74 ** q * (1, -1)[q % 2]
    return knee(y * np.minimum(1, t / .02)[:, None] * 1.25)
for place in TAILS:
    for v in range(3): make(f"rifles/tail_{place}{v}", lambda: tail(place, v), .6)

# --- A round going past ---------------------------------------------------
def rip(y, k, f):
    """The tearing edge of a shot: everything bright, gone in a few hundredths of a second."""
    z = hp(y, f) * np.exp(-secs(len(y) / R + .01)[:len(y)] / k)[:, None]; return z / np.abs(z).max()
def snap(close, v):
    """The same kind of front, heard from under the bullet's path, with the trees answering."""
    d = .6; t = secs(d); y = rip(cut(NEAR, ("mosin", "savage", "mosin")[v], v, d), .010, 1100)
    y = y + rip(cut(AIR, "mosin", v, d), .050 if close else .085, 900) * (.35 if close else .55)
    if close:                # The air closes behind it.
        y += lp(bp(rng.normal(size=(len(t), 2)), 1200, 7000, 1), 6000) * (np.minimum(1, t / .006) * np.exp(-t / .055))[:, None] * .05
    else: y = lp(y, 7500, 1)
    y = y.mean(1); return y / np.abs(y).max() * (.95 if close else .88)
for v in range(3): make(f"rifles/snap{v}", lambda: snap(True, v)); make(f"rifles/crack{v}", lambda: snap(False, v))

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
