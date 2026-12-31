# Builds the plant atlases used by the world meshes.
#   python tools/foliage.py        (needs pillow and numpy)
# canopy.png  8 tiles: 4 broadleaf twigs, then 4 needle boughs
# meadow.png  8 tiles: 3 grass, seed heads, 2 fern fronds, herb, dead leaves
# Each has a matching _n.png normal map. Stems start at the bottom of a tile.
import math, random, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parent.parent / "assets" / "pbr"
T, SS = 1024, 2
N = T * SS

class Sheet:
    def __init__(self, seed):
        self.r = random.Random(seed)
        self.c = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        self.n = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        self.dc, self.dn = ImageDraw.Draw(self.c), ImageDraw.Draw(self.n)
    def poly(self, pts, col, nrm=(0, 0)):
        pts = [(x * N, y * N) for x, y in pts]
        z = math.sqrt(max(.05, 1 - nrm[0]**2 - nrm[1]**2))
        self.dc.polygon(pts, fill=tuple(int(max(0, min(255, v))) for v in col) + (255,))
        self.dn.polygon(pts, fill=(int(127.5 + 127.5 * nrm[0]), int(127.5 - 127.5 * nrm[1]), int(127.5 + 127.5 * z), 255))
    # A tapered ribbon with a lit side, a shaded side and a base-to-tip colour ramp.
    def ribbon(self, line, w0, w1, base, tip, round_=.55, belly=0.):
        m = len(line)
        for side in (-1, 1):
            for i in range(m - 1):
                q = []
                for k in (i, i + 1):
                    a, b = line[max(k - 1, 0)], line[min(k + 1, m - 1)]
                    dx, dy = b[0] - a[0], b[1] - a[1]
                    l = math.hypot(dx, dy) or 1
                    t = k / (m - 1)
                    w = (w0 + (w1 - w0) * t) * (1 + belly * math.sin(math.pi * t))
                    q.append((line[k], (line[k][0] - dy / l * w * side, line[k][1] + dx / l * w * side), (-dy / l * side, dx / l * side)))
                t = (i + .5) / (m - 1)
                lit = 1.07 if side * (1 if q[0][2][0] < 0 else -1) > 0 else .87
                col = [(base[j] + (tip[j] - base[j]) * t) * lit for j in range(3)]
                self.poly([q[0][0], q[0][1], q[1][1], q[1][0]], col, (q[0][2][0] * round_, q[0][2][1] * round_))
    def done(self):
        out = []
        a = np.asarray(self.c).astype(np.float32)[..., 3:] / 255
        small_a = a.reshape(T, SS, T, SS, 1).mean((1, 3))
        for im in (self.c, self.n):
            v = np.asarray(im).astype(np.float32)[..., :3] * a
            v = v.reshape(T, SS, T, SS, 3).mean((1, 3)) / np.maximum(small_a, 1e-4)
            out.append(v)
        return out[0], out[1], small_a[..., 0]

def curve(x, y, ang, length, bend, m=7):
    pts = [(x, y)]
    for i in range(m - 1):
        ang += bend / (m - 1)
        x += math.sin(ang) * length / (m - 1)
        y -= math.cos(ang) * length / (m - 1)
        pts.append((x, y))
    return pts

def along(line, t):
    f = t * (len(line) - 1); i = min(int(f), len(line) - 2); f -= i
    a, b = line[i], line[i + 1]
    return a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f, math.atan2(b[0] - a[0], a[1] - b[1])

SCANS = None
def scans():
    global SCANS
    if SCANS is None:
        c = Image.open(ROOT / "LeafSet005_2K-PNG_Color.png").convert("RGB")
        n = Image.open(ROOT / "LeafSet005_2K-PNG_NormalGL.png").convert("RGB")
        a = Image.open(ROOT / "LeafSet005_2K-PNG_Opacity.png").convert("L")
        SCANS = [tuple(im.crop(b) for im in (c, n, a)) for b in ((900, 95, 1370, 815), (1520, 60, 2010, 855))]
    return SCANS

def leaf(s, x, y, ang, size, tone, tilt):
    c, n, a = s.r.choice(scans())
    h = max(8, int(size * N)); w = max(6, int(h * c.width / c.height * s.r.uniform(.66, .92)))
    c, n, a = (im.resize((w, h), Image.LANCZOS) for im in (c, n, a))
    pad = Image.new("L", (2 * h, 2 * h)); pad.paste(a, (h - w // 2, 0))
    pc = Image.new("RGB", pad.size, (70, 95, 45)); pc.paste(c, (h - w // 2, 0))
    pn = Image.new("RGB", pad.size, (128, 128, 255)); pn.paste(n, (h - w // 2, 0))
    deg = -math.degrees(ang)
    pad, pc, pn = (im.rotate(deg, Image.BICUBIC) for im in (pad, pc, pn))
    v = np.asarray(pc).astype(np.float32)
    # Scan greens are pulled towards a duller olive, then graded per leaf.
    lum = v @ np.array([.3, .59, .11], np.float32)
    v = v * .62 + lum[..., None] * .38
    v = np.clip(v * np.array(tone, np.float32), 0, 255)
    q = np.asarray(pn).astype(np.float32) / 127.5 - 1
    ca, sa = math.cos(-ang), math.sin(-ang)
    nx = q[..., 0] * ca - q[..., 1] * sa + tilt[0]
    ny = q[..., 0] * sa + q[..., 1] * ca + tilt[1]
    q = np.stack([nx, ny, np.full_like(nx, .9)], -1)
    q /= np.linalg.norm(q, axis=-1, keepdims=True)
    mask = pad.point(lambda p: 255 if p > 110 else 0)
    at = (int(x * N) - h, int(y * N) - h)
    s.c.paste(Image.fromarray(v.astype(np.uint8)).convert("RGBA"), at, mask)
    s.n.paste(Image.fromarray(((q + 1) * 127.5).astype(np.uint8)).convert("RGBA"), at, mask)

def broadleaf(seed):
    s = Sheet(seed); r = s.r
    wood, young = (74, 60, 44), (92, 88, 52)
    stem = curve(.5, .995, r.uniform(-.1, .1), .80, r.uniform(-.3, .3), 12)
    twigs = [(stem, .30, 1.)]
    count = 9 + seed % 3
    for i in range(count):
        t = .16 + .74 * i / count
        x, y, a = along(stem, t)
        side = 1 if i % 2 else -1
        ln = (.42 - .27 * t) * r.uniform(.8, 1.12)
        twigs.append((curve(x, y, a + side * r.uniform(.65, 1.05), ln, -side * r.uniform(.1, .55)), .1, .9))
    leaves = []
    for line, start, _ in twigs:
        length = sum(math.dist(line[i], line[i + 1]) for i in range(len(line) - 1))
        m = max(4, int(length / .037))
        for i in range(m + 1):
            t = start + (1 - start) * i / m
            x, y, a = along(line, min(t, .999))
            side = 1 if i % 2 else -1
            off = 0 if i == m else side * r.uniform(.5, 1.25)
            leaves.append((r.random(), x, y, a + off, r.uniform(.082, .128) * (1 - .18 * t)))
    leaves.sort()
    for line, _, _ in twigs[:1]: s.ribbon(line, .0056, .0016, wood, young)
    for k, (d, x, y, a, size) in enumerate(leaves):
        if k == len(leaves) // 2:
            for line, _, _ in twigs[1:]: s.ribbon(line, .0030, .0010, wood, young)
        lit = .50 + .62 * d
        warm = r.uniform(-.07, .11) + (.22 if r.random() < .06 else 0)
        leaf(s, x, y, a, size, (lit * (1 + warm), lit, lit * (.80 - warm)), (r.uniform(-.34, .34), r.uniform(-.34, .34)))
    return s.done()

def needles(s, line, length, width, lit, dens, old=.0):
    r = s.r
    total = sum(math.dist(line[i], line[i + 1]) for i in range(len(line) - 1))
    m = max(6, int(total * dens))
    for i in range(m):
        t = (i + r.random()) / m
        x, y, a = along(line, min(t, .999))
        for side in (-1, 1):
            ang = a + side * r.uniform(.35, 1.12) * (1 - .45 * t)
            ln = length * r.uniform(.72, 1.15) * (1 - .3 * max(0, t - .6))
            g = lit * r.uniform(.72, 1.18)
            hue = r.random()
            base = ((44 + 10 * hue) * g, (62 + 8 * hue) * g, (36 - 4 * hue) * g)
            tip = ((74 + 26 * hue) * g, (98 + 14 * hue) * g, (54 - 6 * hue) * g)
            if r.random() < old: base = tip = (112 * g, 84 * g, 46 * g)
            s.ribbon(curve(x, y, ang, ln, -side * r.uniform(.0, .35), 3), width, width * .25, base, tip, .7)

def bough(seed, sparse=False):
    s = Sheet(seed); r = s.r
    bark = (80, 62, 46)
    stem = curve(.5, .998, r.uniform(-.05, .05), .93, r.uniform(-.22, .22), 14)
    subs = []
    count = 29 if not sparse else 22
    for i in range(count):
        t = .05 + .90 * i / count
        x, y, a = along(stem, t)
        side = 1 if i % 2 else -1
        ln = (.44 * (1 - t) ** .72 + .05) * r.uniform(.78, 1.1) * (min(1, .45 + t * 2.4))
        line = curve(x, y, a + side * r.uniform(.72, .98), ln, -side * r.uniform(.15, .55), 8)
        subs.append((.55 + .3 * r.random(), line, .0032))
        for j in range(int(ln / .052)):
            u = .22 + .68 * (j + r.random() * .5) / max(1, ln / .052)
            if u > .95: continue
            xx, yy, aa = along(line, u)
            sd = 1 if j % 2 else -1
            subs.append((r.random(), curve(xx, yy, aa + sd * r.uniform(.55, .9), ln * (.42 - .25 * u) + .025, -sd * .3, 5), .0018))
    subs.sort(key=lambda q: q[0])
    needles(s, stem, .019, .0013, .62, 420)
    for d, line, w in subs:
        s.ribbon(line, w, w * .3, bark, (96, 88, 54))
        needles(s, line, .0205 if not sparse else .026, .00125, .55 + .62 * d, 460 if not sparse else 330, .035)
    s.ribbon(stem, .0065, .0018, bark, (92, 78, 52))
    needles(s, stem[8:], .02, .0013, 1.05, 380)
    return s.done()

def grass(seed, heads=0, dry=.2):
    s = Sheet(seed); r = s.r
    blades = sorted((r.random(), i) for i in range(46 if not heads else 24))
    for d, i in blades:
        x = .5 + r.uniform(-.23, .23)
        lean = (x - .5) * 1.1 + r.uniform(-.20, .20)
        ln = r.uniform(.46, .99) * (.9 if heads else 1)
        bend = lean * r.uniform(.5, 2.2) + r.uniform(-.25, .25)
        lit = .55 + .52 * d
        if r.random() < dry: base, tip = (112, 98, 58), (176, 156, 100)
        else:
            h = r.random()
            base, tip = (58 + 14 * h, 72 + 6 * h, 34), (98 + 34 * h, 116 + 12 * h, 52 + 10 * h)
        base = [v * lit * .72 for v in base]; tip = [v * lit * 1.08 for v in tip]
        s.ribbon(curve(x, 1., lean * .55, ln, bend, 12), r.uniform(.0042, .0088), .0006, base, tip, .5, .35)
    for i in range(heads):
        x = .5 + r.uniform(-.17, .17); lean = (x - .5) * .9 + r.uniform(-.1, .1)
        line = curve(x, 1., lean * .5, r.uniform(.72, .93), lean + r.uniform(-.2, .3), 14)
        s.ribbon(line, .0026, .0013, (104, 104, 58), (176, 160, 104), .5)
        for j in range(44):
            t = .70 + .295 * j / 44
            xx, yy, a = along(line, t); sd = 1 if j % 2 else -1
            g = r.uniform(.74, 1.12)
            s.ribbon(curve(xx, yy, a + sd * r.uniform(.2, .75), r.uniform(.018, .034) * (1.15 - .55 * (t - .7) / .3), -sd * .3, 4), .0021, .0004, (138 * g, 116 * g, 70 * g), (196 * g, 174 * g, 118 * g), .6, .9)
    return s.done()

def frond(seed, tired=False):
    s = Sheet(seed); r = s.r
    stem = curve(.5, .998, 0, .93, r.uniform(-.14, .14), 20)
    m = 34
    for i in range(m, 0, -1):
        t = .13 + .86 * i / (m + .5)
        for sd in (-1, 1):
            x, y, a = along(stem, t)
            ln = .40 * min(1, (1 - t) * 1.18) ** .9 * min(1, .5 + 1.7 * (t - .13)) * r.uniform(.9, 1.06) + .006
            line = curve(x, y, a + sd * r.uniform(1.18, 1.32), ln, -sd * r.uniform(.12, .42), 9)
            g = r.uniform(.78, 1.12); h = r.random()
            brown = tired and r.random() < .55
            lo = (118 * g, 82 * g, 40 * g) if brown else ((52 + 12 * h) * g, 74 * g, 30 * g)
            hi = (168 * g, 124 * g, 62 * g) if brown else ((88 + 24 * h) * g, 118 * g, 48 * g)
            k = max(3, int(ln / .0125))
            for j in range(k):
                u = (j + .4) / k
                xx, yy, aa = along(line, u)
                for q in (-1, 1):
                    f = r.uniform(.88, 1.1)
                    s.ribbon(curve(xx, yy, aa + q * 1.02, .034 * (1 - u * .78) * (.45 + ln * 1.5) + .004, -q * .35, 4), .0052 * (1 - .5 * u), .0012, [v * f for v in lo], [v * f for v in hi], .45, .5)
            s.ribbon(line, .0016, .0007, lo, hi)
    s.ribbon(stem, .0052, .0012, (84, 70, 38), (112, 124, 58))
    return s.done()

def herb(seed):
    s = Sheet(seed); r = s.r
    for i in range(6):
        x = .5 + (i - 2.5) * .045
        line = curve(x, 1., (i - 2.5) * .11, r.uniform(.6, .93), (i - 2.5) * r.uniform(.0, .16), 10)
        s.ribbon(line, .0034, .0014, (70, 78, 40), (104, 118, 58))
        for j in range(11):
            t = .14 + .84 * j / 11
            xx, yy, a = along(line, t); sd = 1 if j % 2 else -1
            lit = r.uniform(.62, 1.08)
            leaf(s, xx, yy, a + sd * r.uniform(.55, 1.2), .125 * (1.12 - .55 * t) * r.uniform(.8, 1.15), (lit * .96, lit * 1.02, lit * .72), (r.uniform(-.3, .3), r.uniform(-.3, .3)))
    return s.done()

def fallen(seed):
    s = Sheet(seed); r = s.r
    for gx in range(4):
        for gy in range(4):
            tone = r.choice([(1.55, .92, .55), (1.8, 1.18, .62), (1.2, .74, .48), (1.45, 1.12, .66), (.95, .66, .5)])
            g = r.uniform(.72, 1.05)
            a = r.choice([0, math.pi]) + r.uniform(-.25, .25)
            up = 1 if math.cos(a) > 0 else -1
            leaf(s, (gx + .5) / 4, (gy + .5) / 4 + up * .105, a, .215, [v * g for v in tone], (r.uniform(-.2, .2), r.uniform(-.2, .2)))
    return s.done()

JOBS = {"canopy": [(broadleaf, (3,)), (broadleaf, (11,)), (broadleaf, (22,)), (broadleaf, (31,)), (bough, (5,)), (bough, (9,)), (bough, (14, True)), (bough, (23, True))],
        "meadow": [(grass, (2, 0, .12)), (grass, (6, 0, .22)), (grass, (8, 0, .6)), (grass, (12, 9, .3)), (frond, (4,)), (frond, (7, True)), (herb, (15,)), (fallen, (18,))]}

def bleed(rgb, a):
    # Spread edge colours into the clear area so mipmaps do not darken cutouts.
    out, w = rgb * a[..., None], a.copy()
    base, bw = out, w
    pyramid = []
    while base.shape[0] > 1:
        pyramid.append((base, bw))
        h, k = base.shape[0] // 2, base.shape[1] // 2
        base = base.reshape(h, 2, k, 2, 3).sum((1, 3)); bw = bw.reshape(h, 2, k, 2).sum((1, 3))
    fill = base / np.maximum(bw, 1e-5)[..., None]
    for c, w in reversed(pyramid):
        fill = fill.repeat(2, 0).repeat(2, 1)[:c.shape[0], :c.shape[1]]
        m = np.clip(w, 0, 1)[..., None]
        fill = np.where(w[..., None] > 1e-4, c / np.maximum(w, 1e-5)[..., None], fill) * m + fill * (1 - m)
    return fill

def work(job): return job[0](*job[1])
if __name__ == "__main__":
    names = sys.argv[1:] or list(JOBS)
    with ProcessPoolExecutor(4) as pool:
        for name in names:
            tiles = list(pool.map(work, JOBS[name]))
            row = lambda i, k: np.concatenate([t[k] for t in tiles[i:i + 4]], 1)
            c, n, a = (np.concatenate([row(0, k), row(4, k)], 0) for k in range(3))
            flat = np.zeros_like(n) + np.array([127.5, 127.5, 255.])
            Image.fromarray(np.dstack([bleed(c, a), a * 255]).clip(0, 255).astype(np.uint8)).save(ROOT / f"{name}.png", optimize=False)
            Image.fromarray((n * a[..., None] + flat * (1 - a[..., None])).clip(0, 255).astype(np.uint8)).save(ROOT / f"{name}_n.png")
            print(name, "coverage", [round(float(t[2].mean()), 3) for t in tiles])
