"""Dust-storm sounds, built only by cutting, slowing, filtering and layering recordings already in the archive.

Usage: python3 build_storm.py <src/archive>
Sources: Wind by IgnasD (CC0), Fantozzi's Footsteps by Fantozzi (CC0), Impact by qubodup and Sci-Fi Sounds by Kenney (CC0),
Thunder / Lightning Ambience by Gregor Quendel (CC-BY 4.0).
"""
import subprocess
import sys
from pathlib import Path

import numpy as np

RATE = 44100
ROOT = Path(sys.argv[1]) / "audio"
DICE = np.random.default_rng(5686)


def read(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", ROOT / "sfx" / f"{name}.ogg", "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def pace(x, speed):
    return np.interp(np.arange(0, len(x) - 1, speed), np.arange(len(x)), x)


def band(x, low, high):
    """Smooth-edged filter over the whole take."""
    f = np.fft.rfft(x)
    hz = np.fft.rfftfreq(len(x), 1 / RATE)
    gate = 1 / (1 + (low / np.maximum(hz, 1)) ** 4) / (1 + (hz / high) ** 4)
    return np.fft.irfft(f * gate, len(x))


def cloud(takes, seconds, speeds, size, gap, low, high):
    """Overlapping windows from the takes, laid round a circle so the loop has no seam."""
    n = int(seconds * RATE)
    out = np.zeros(n)
    pool = [pace(t, s) for t in takes for s in speeds]
    pool = [p / (np.sqrt(np.mean(p**2)) + 1e-9) for p in pool]
    at = 0.0
    while at < seconds:
        p = pool[DICE.integers(len(pool))]
        w = min(int(size * RATE), len(p) - 1)
        start = DICE.integers(0, len(p) - w)
        grain = p[start:start + w] * np.hanning(w) * DICE.uniform(0.55, 1.0)
        out[(int(at * RATE) + np.arange(w)) % n] += grain
        at += gap
    return band(out, low, high)


def write(name, left, right=None, peak=0.8, quality="4"):
    both = np.stack([left, left if right is None else right], 1)
    both *= peak / np.abs(both).max()
    data = both if right is not None else both[:, :1]
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", str(data.shape[1]), "-i", "-", "-c:a", "libvorbis", "-q:a", quality,
                    ROOT / "storm" / f"{name}.ogg"], input=data.astype(np.float32).tobytes(), check=True)


def main():
    (ROOT / "storm").mkdir(exist_ok=True)
    gusts = [read("wind_gust_1"), read("wind_gust_2")]
    sand = [read(f"step_sand_{i}") for i in range(1, 7)]
    metal = [read(f"impact_metal_{i}") for i in range(1, 6)]
    far = [read(f"thunder_far_{i}") for i in range(1, 5)]
    # The wall itself: a freight train that never arrives.
    roar = [cloud(gusts, 24, [.28, .4], 5, .9, 28, 420) + .8 * cloud(far, 24, [.45, .6], 5, 1.6, 22, 180) for _ in range(2)]
    write("roar", *roar)
    write("wind", *[cloud(gusts, 21, [.7, .9, 1.1], 3, .55, 120, 5200) for _ in range(2)])
    # Under a roof: the same wind through gaps in the tin.
    write("moan", *[cloud(gusts, 18, [.5, .62], 3.6, .8, 150, 520) + .35 * cloud(gusts, 18, [1.0], 2.5, 1.1, 640, 800) for _ in range(2)])
    grit = []
    for _ in range(2):
        hiss = cloud(gusts, 11, [1.8, 2.3], 1.1, .16, 2600, 11000)
        ticks = cloud(sand, 11, [1.7, 2.2, 2.9], .12, .021, 2200, 12000)
        grit.append(hiss / np.abs(hiss).max() + .8 * ticks / np.abs(ticks).max())
    write("grit", *grit)
    # A loose sheet: knocks that crowd together, then let go.
    for take in range(3):
        out = np.zeros(int(2.6 * RATE))
        at, gap = .02, .19
        while at < 1.7:
            hit = pace(metal[DICE.integers(5)], DICE.uniform(.62, .95))[:int(.6 * RATE)]
            i = int(at * RATE)
            hit = hit[:len(out) - i]
            out[i:i + len(hit)] += hit * DICE.uniform(.25, 1)
            gap = max(.05, gap * DICE.uniform(.72, 1.12))
            at += gap
        fade = np.minimum(1, np.linspace(6, 0, len(out)))
        write(f"tin_{take + 1}", band(out * fade, 160, 7000))


main()
