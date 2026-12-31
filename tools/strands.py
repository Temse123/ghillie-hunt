"""Draw the yarn cutouts for the strand ghillies (original, no scans).

Red is light on the twisted cord, green picks the second dye, blue is the slope
across the cord. Usage: python tools/strands.py assets/pbr/strands.png
"""
import sys
import numpy as np
from PIL import Image
S = 1024  # twice the final tile
rng = np.random.default_rng(6117)

def path(x0, reach, lean, curl, kink):
    n = int(S * reach * 2.6); t = np.linspace(0, 1, n)
    wob = sum(a * np.sin(2 * np.pi * (f * t + p)) for a, f, p in
              [(curl * rng.uniform(.4, 1), rng.uniform(.5, 1.3), rng.random()), (curl * .5 * rng.uniform(.3, 1), rng.uniform(1.6, 3.2), rng.random()), (kink, rng.uniform(4, 7), rng.random())])
    grow = np.minimum(1, t * 3.2)
    x = x0 + lean * t ** 1.3 + (wob - wob[0]) * grow
    y = t * reach + .5 * kink * np.sin(2 * np.pi * (rng.uniform(3, 6) * t + rng.random())) * grow
    # Loose ends turn back on themselves.
    if rng.random() < .45:
        h = np.clip((t - .82) / .18, 0, 1) ** 2; turn = rng.choice([-1, 1]) * rng.uniform(.02, .07)
        x = x + turn * h * 1.2; y = y - h * rng.uniform(.0, .07)
    return x * S, y * S

def lay(img, x, y, w, level, dye):
    dx, dy = np.gradient(x), np.gradient(y); l = np.hypot(dx, dy) + 1e-6; nx, ny = -dy / l, dx / l
    run = np.cumsum(l)
    taper = np.clip((len(x) - np.arange(len(x))) / (w * 3), .35, 1)
    def cover(k, step=.6):
        u = np.arange(-1, 1 + 1e-6, step / (w * k)); px = x[:, None] + nx[:, None] * u * w * k * taper[:, None]; py = y[:, None] + ny[:, None] * u * w * k * taper[:, None]
        ix = np.round(px).astype(int); iy = np.round(py).astype(int); ok = (ix >= 4) & (ix < S - 4) & (iy >= 0) & (iy < S - 4)
        return u, ix, iy, ok
    # A soft contact shadow on whatever lies underneath.
    _, ix, iy, ok = cover(1.75); m = np.zeros((S, S), bool); m[iy[ok], ix[ok]] = True; img[m, 0] *= .60
    u, ix, iy, ok = cover(1.)
    ply = np.sin(run[:, None] / (w * .92) + u * 2.6)
    v = level * (.50 + .50 * np.sqrt(np.clip(1 - u ** 2, 0, 1))) * (.86 + .14 * ply) * rng.uniform(.94, 1.06)
    for c, val in ((0, v), (1, np.full_like(v, dye)), (2, np.broadcast_to(.5 + .42 * u, v.shape)), (3, np.ones_like(v))): img[iy[ok], ix[ok], c] = val[ok]

def tile(count, root, lean, reach, curl, kink, width, dyed):
    img = np.zeros((S, S, 4))
    for i in range(count):
        f = i / count  # back to front
        x0 = .5 + root * rng.uniform(-1, 1)
        x, y = path(x0, rng.uniform(*reach), (x0 - .5) * lean + rng.uniform(-.09, .09), curl, kink)
        lay(img, x, y, width * rng.uniform(.8, 1.2), .52 + .46 * f, float(rng.random() < dyed) * rng.uniform(.75, 1))
    return img

A = [tile(34, .36, .16, (.50, .97), .050, .0036, 13.5, .20) for _ in range(4)]
A += [tile(24, .16, 1.3, (.52, .97), .052, .0038, 13.5, .24) for _ in range(2)]
A += [tile(9, .20, 1.2, (.55, .97), .085, .006, 12.5, .42)]
A += [tile(38, .37, .1, (.50, .97), .092, .006, 13.5, .16)]
out = np.zeros((1024, 2048, 4))
for k, a in enumerate(A):
    al = a[..., 3:]; p = np.concatenate([a[..., :3] * al, al], 2).reshape(512, 2, 512, 2, 4).mean((1, 3))
    p[..., :3] = np.where(p[..., 3:] > 0, p[..., :3] / np.maximum(p[..., 3:], 1e-4), 0)
    # Bleed the cord into the gaps so mipmaps do not darken the edges.
    known = p[..., 3] > .02; q = p[..., :3].copy()
    for _ in range(24):
        acc = np.zeros_like(q); cnt = np.zeros(known.shape)
        for s, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            kk = np.roll(known, s, ax); acc += np.roll(q, s, ax) * kk[..., None]; cnt += kk
        new = ~known & (cnt > 0); q[new] = acc[new] / cnt[new][:, None]; known = known | new
    q[~known] = p[..., :3][p[..., 3] > .5].mean(0); p[..., :3] = q
    r, c = divmod(k, 4); out[r * 512:r * 512 + 512, c * 512:c * 512 + 512] = p
Image.fromarray((out.clip(0, 1) * 255).round().astype("u1"), "RGBA").save(sys.argv[1], optimize=True)
