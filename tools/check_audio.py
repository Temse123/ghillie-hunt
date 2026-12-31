"""Measure the clips made by rifle_audio.py and fail on anything a listener would call broken.

    python tools/check_audio.py assets/audio
"""
import glob, os, sys, wave
import numpy as np
from scipy.signal import butter, sosfilt
bad = []
def read(path):
    with wave.open(path) as w:
        return np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()) / 32768, w.getframerate()
def measure(path):
    y, r = read(path); m = y.mean(1); name = os.path.relpath(path, sys.argv[1])[:-4]
    env = np.sqrt(np.convolve(m * m, np.ones(480) / 480, "same")); db = 20 * np.log10(env / env.max() + 1e-9)
    top = np.abs(m).max(); front = np.argmax(np.abs(m) > top * .1); peak = np.argmax(np.abs(m) > top * .8)
    s = np.abs(np.fft.rfft(m)) ** 2; f = np.fft.rfftfreq(len(m), 1 / r)
    x = sosfilt(butter(1, 160, "high", fs=r, output="sos"), y, axis=0); c = np.concatenate([[0], np.cumsum((x ** 2).sum(1))]); n = int(.06 * r)
    out = dict(peak=np.abs(y).max(), loud=10 * np.log10(np.max(c[n:] - c[:-n]) / n), attack=(peak - front) / r * 1000, tail=np.where(db > -40)[0][-1] / r,
        centre=(s * f).sum() / s.sum(), high=10 * np.log10(s[f > 2000].sum() / s.sum()), low=10 * np.log10(s[f < 150].sum() / s.sum()))
    # Clips may start hard, like the thing they imitate, but must end in silence.
    ends = np.abs(y[-8:]).max()
    if ends > .002: bad.append(f"{name} ends open {ends:.3f}")
    if abs(m.mean()) > .004: bad.append(f"{name} has DC {m.mean():.4f}")
    if (np.abs(y) > .9995).sum() > 0: bad.append(f"{name} clips")
    return name, out, m
def likeness(a, b):
    """1 for the same take, near 0 for two that only share a style."""
    n = min(len(a), len(b), 9600); a = a[:n]; b = b[:n]
    return np.abs(np.correlate(a, b[480:-480], "valid")).max() / np.sqrt((a * a).sum() * (b * b).sum())
clips = {}
for path in sorted(p for d in ("rifles", "hits", "gear") for p in glob.glob(f"{sys.argv[1]}/{d}/*.wav")) + [f"{sys.argv[1]}/ui/{k}.wav" for k in ("hit", "tag", "range", "mark", "contract", "medal")]:
    name, o, m = measure(path); clips[name] = (o, m)
    print(f"{name:24} peak {o['peak']:.2f}  loud {o['loud']:6.1f} dB  attack {o['attack']:6.1f} ms  -40 dB at {o['tail']:.2f} s  centre {o['centre']:5.0f} Hz  >2k {o['high']:6.1f}  <150 {o['low']:6.1f}")
for i in range(3):
    row = []
    for band in ("report", "mid", "far", "dist"):
        takes = [f"rifles/{band}{i}{v}" for v in "abc"]
        like = max(likeness(clips[takes[a]][1], clips[takes[b]][1]) for a, b in ((0, 1), (0, 2), (1, 2)))
        spread = np.ptp([clips[t][0]["loud"] for t in takes]); row.append(np.mean([clips[t][0]["high"] for t in takes]))
        print(f"{band}{i}: closest two takes {like:.2f} alike, loudness within {spread:.1f} dB")
        if like > .93: bad.append(f"{band}{i} takes too alike")
        if spread > 2.: bad.append(f"{band}{i} takes differ in level by {spread:.1f} dB")
    if sorted(row, reverse=True) != row: bad.append(f"rifle {i} does not dull with distance {row}")
print("\n".join(bad) if bad else "PASS clips"); sys.exit(bool(bad))
