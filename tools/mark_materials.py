"""Rebuild Temple's ground and wall marks: colour with coverage, normal, and AO/roughness/metal.

python tools/mark_materials.py   (NumPy and Pillow; nothing downloaded, same output every time)
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

SIZE = 256
OUT = Path(__file__).resolve().parents[1] / "src/world/marks"
Y, X = np.mgrid[0:SIZE, 0:SIZE] / (SIZE - 1) * 2 - 1
R = np.hypot(X, Y)
ANGLE = np.arctan2(Y, X)


def noise(rng, scale, octaves=4):
    """Smooth noise around 0, roughly -1 to 1. scale is the coarsest lattice."""
    total = np.zeros((SIZE, SIZE))
    for k in range(octaves):
        cells = scale * 2**k
        lattice = Image.fromarray(rng.normal(size=(cells + 3, cells + 3)).astype("float32"), mode="F")
        step = (cells + 3) / (cells + 1)
        big = lattice.resize((round(SIZE * step),) * 2, Image.BICUBIC)
        total += np.asarray(big)[:SIZE, :SIZE] * 0.5**k
    return total / 1.6


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def fade(inner=0.72):
    """Nothing reaches the edge of the square, or the projection shows."""
    return 1 - smooth(inner, 0.97, np.maximum(np.abs(X), np.abs(Y)))


def normal(height, strength):
    dy, dx = np.gradient(height)
    n = np.dstack([-dx * strength, dy * strength, np.ones_like(height)])
    return n / np.linalg.norm(n, axis=2, keepdims=True) * 0.5 + 0.5


def lerp(a, b, t):
    return np.array(a) * (1 - t[..., None]) + np.array(b) * t[..., None]


def oil(rng):
    """A drip that soaked in, darker in the middle, with satellites and a dusted rim."""
    wob = noise(rng, 3)
    pool = 1 - smooth(0.36, 0.62, R + wob * 0.13)
    halo = 1 - smooth(0.50, 0.86, R + wob * 0.17)
    drops = np.zeros_like(R)
    for _ in range(26):
        a, far, big = rng.uniform(0, 2 * np.pi), rng.uniform(0.45, 0.82), rng.uniform(0.012, 0.05)
        drops = np.maximum(drops, 1 - smooth(big * 0.6, big, np.hypot(X - far * np.cos(a), Y - far * np.sin(a))))
    grit = noise(rng, 40, 2)
    cover = np.clip(halo * 0.42 + pool * 0.44 + drops * 0.6 + grit * 0.06 * halo, 0, 0.9) * fade(0.8)
    colour = lerp([0.15, 0.115, 0.08], [0.030, 0.026, 0.024], np.clip(pool + drops, 0, 1))
    wet = np.clip(pool * (0.55 + 0.45 * smooth(-0.2, 0.7, noise(rng, 5))), 0, 1)
    return colour, cover, normal(-pool * 0.5 + grit * 0.12 * (1 - wet), 1.2), 1 - pool * 0.1, 0.86 - wet * 0.50


def crack(rng):
    """Branching breaks in the surface, with dust packed in and lifted lips."""
    big = SIZE * 4
    art = Image.new("L", (big, big))
    pen = ImageDraw.Draw(art)

    def grow(x, y, heading, left, wide):
        while left > 0 and 0.04 * big < x < 0.96 * big and 0.04 * big < y < 0.96 * big:
            step = rng.uniform(14, 34)
            heading += rng.normal(0, 0.34)
            nx, ny = x + np.cos(heading) * step, y + np.sin(heading) * step
            pen.line([x, y, nx, ny], fill=255, width=max(2, round(wide)))
            x, y, left, wide = nx, ny, left - step, wide * 0.985
            if rng.random() < 0.085 and wide > 3:
                grow(x, y, heading + rng.choice([-1, 1]) * rng.uniform(0.6, 1.3), left * rng.uniform(0.3, 0.7), wide * 0.6)

    first = rng.uniform(0, 2 * np.pi)
    for k in range(3):
        grow(big / 2, big / 2, first + k * 2.1 + rng.normal(0, 0.25), big * 0.60, 15)
    line = np.asarray(art.resize((SIZE, SIZE), Image.LANCZOS)) / 255.0
    near = Image.fromarray((line * 255).astype("uint8")).resize((SIZE // 8,) * 2, Image.BOX).resize((SIZE,) * 2, Image.BICUBIC)
    near = np.clip(np.asarray(near) / 255.0 * 2.2, 0, 1)
    grit = noise(rng, 30, 2)
    cover = np.clip(line * 0.92 + near * 0.26 * (0.6 + grit * 0.4), 0, 0.94) * fade(0.78)
    colour = lerp([0.30, 0.25, 0.19], [0.055, 0.045, 0.037], line)
    return colour, cover, normal(-line * 2.2 + near * 0.35, 1.5), 1 - line * 0.65, np.full_like(R, 0.95)


def patch(rng):
    """A square of newer tar with a raised, sealed edge."""
    edge = np.maximum(np.abs(X) / 0.80, np.abs(Y) / 0.62) + noise(rng, 6) * 0.035
    inside = 1 - smooth(0.93, 0.97, edge)
    seal = np.exp(-(((edge - 0.95) / 0.045) ** 2))
    grit = noise(rng, 60, 2)
    worn = smooth(0.1, 1.0, noise(rng, 4))
    cover = np.clip(inside * (0.80 - worn * 0.42) + seal * 0.5, 0, 0.92) * fade(0.9)
    colour = lerp([0.085, 0.080, 0.075], [0.035, 0.033, 0.032], seal) * (1 + grit * 0.16)[..., None]
    return np.clip(colour, 0, 1), cover, normal(seal * 1.1 + inside * 0.5 + grit * 0.16, 1.3), np.ones_like(R), 0.9 - seal * 0.28


def silt(rng):
    """Where a puddle dried: a pale, mud-cracked skin inside a darker tide line."""
    wob = noise(rng, 2)
    reach = R + wob * 0.17
    skin = 1 - smooth(0.60, 0.74, reach)
    rings = sum(np.exp(-(((reach - r) / w) ** 2)) * p for r, w, p in [(0.70, 0.030, 1.0), (0.56, 0.018, 0.5), (0.43, 0.014, 0.35)])
    spots = rng.uniform(-1, 1, (150, 2))
    d = np.sort(np.stack([np.hypot(X - a, Y - b) for a, b in spots]), axis=0)
    gap = (1 - smooth(0.004, 0.022, d[1] - d[0])) * (1 - smooth(0.42, 0.60, reach))
    cover = np.clip(skin * 0.40 + rings * 0.34 + gap * 0.35, 0, 0.85) * fade(0.84)
    colour = lerp(lerp([0.37, 0.30, 0.215], [0.17, 0.13, 0.085], np.clip(rings, 0, 1)), [0.16, 0.12, 0.08], gap)
    return colour, cover, normal(-gap * 1.3 + rings * 0.3, 1.2), 1 - gap * 0.4, np.full_like(R, 0.97)


def rust(rng):
    """Iron bleeding down a wall from a fixing at the top of the square."""
    down = (Y + 1) / 2
    streak = np.zeros_like(R)
    for _ in range(15):
        x, wide, long = rng.normal(0, 0.24), rng.uniform(0.014, 0.06), rng.uniform(0.3, 0.88)
        sway = np.interp(down[:, 0], np.linspace(0, 1, 7), x + rng.normal(0, 0.016, 7))
        body = np.exp(-(((X - sway[:, None]) / wide) ** 2)) * smooth(0.05, 0.11, down) * (1 - smooth(long * 0.35, long, down))
        streak = np.maximum(streak, body * rng.uniform(0.45, 1))
    grain = noise(rng, 24, 3)
    cover = np.clip(streak * (0.72 + grain * 0.16), 0, 0.85) * fade(0.84)
    colour = lerp([0.36, 0.185, 0.085], [0.17, 0.072, 0.035], np.clip(streak * 1.1 - down * 0.5, 0, 1))
    return colour, cover


def soot(rng):
    """Smoke that climbed from the bottom of the square and spread."""
    up = (1 - Y) / 2
    wob = noise(rng, 3)
    plume = np.exp(-((X / (0.22 + up * 0.46) + wob * 0.28) ** 2)) * (1 - smooth(0.34, 0.94, up + wob * 0.10)) * smooth(0.0, 0.08, up)
    cover = np.clip(plume * (0.84 + wob * 0.12), 0, 0.88) * fade(0.84)
    colour = lerp([0.10, 0.085, 0.07], [0.018, 0.016, 0.015], np.clip(plume, 0, 1))
    return colour, cover


def save(name, seed):
    colour, cover, *relief = globals()[name](np.random.default_rng(seed))
    srgb = np.where(colour <= 0.0031308, colour * 12.92, 1.055 * np.clip(colour, 1e-6, 1) ** (1 / 2.4) - 0.055)
    eight = lambda a: np.rint(np.clip(a, 0, 1) * 255).astype("uint8")
    Image.fromarray(eight(np.dstack([srgb, cover]))).save(OUT / f"{name}_color.png", optimize=True)
    if not relief:
        return  # A stain on a wall keeps the wall's own relief.
    bump, ao, rough = relief
    Image.fromarray(eight(bump)).save(OUT / f"{name}_normal.png", optimize=True)
    Image.fromarray(eight(np.dstack([ao, rough, np.zeros_like(rough)]))).save(OUT / f"{name}_orm.png", optimize=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for seed, name in enumerate(["oil", "crack", "patch", "silt", "rust", "soot"], 41):
        save(name, seed)
