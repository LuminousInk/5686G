"""Near-photoreal surface maps, drawn from scratch. numpy, scipy, Pillow.
python3 tools/look/photo_materials.py [out] [size]
Each surface gives two tileable maps:
  <name>_a  colour (sRGB) + height in alpha
  <name>_n  normal x,y + roughness in blue + cover (dirt, paint or rust mask) in alpha
"""
import sys
import numpy as np
from scipy import ndimage as nd
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else "src/world/look/maps"
N = int(sys.argv[2]) if len(sys.argv) > 2 else 2048
rng = np.random.default_rng(254)


def blur(a, s):
    return nd.gaussian_filter(a, s * N / 2048, mode="wrap")


def noise(beta, lo=1, hi=None, aspect=(1, 1)):
    """Tileable 1/f^beta noise, zero mean, unit deviation."""
    f = np.fft.fftfreq(N) * N
    fy, fx = np.meshgrid(f * aspect[1], f * aspect[0], indexing="ij")
    r = np.hypot(fx, fy)
    amp = np.where(r >= lo, 1 / np.maximum(r, 1) ** (beta * .5 + .5), 0)
    if hi:
        amp *= np.exp(-(r / hi) ** 2)
    z = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * amp).real
    return (z - z.mean()) / z.std()


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = t[..., None] if np.ndim(a) == 3 or np.ndim(b) == 3 or np.size(a) == 3 else t
    return a * (1 - t) + b * t


def warp(a, dx, dy):
    y, x = np.meshgrid(np.arange(N), np.arange(N), indexing="ij")
    return nd.map_coordinates(a, [y + dy, x + dx], order=1, mode="wrap")


def cells(count, jitter=1.0):
    """Worley: nearest distance, second distance and a random id per cell."""
    from scipy.spatial import cKDTree
    k = int(np.sqrt(count))
    gy, gx = np.meshgrid(np.arange(k), np.arange(k), indexing="ij")
    p = np.stack([(gx + .5 + jitter * (rng.random((k, k)) - .5)) / k, (gy + .5 + jitter * (rng.random((k, k)) - .5)) / k], -1).reshape(-1, 2) % 1
    tree = cKDTree(p, boxsize=1)
    y, x = np.meshgrid((np.arange(N) + .5) / N, (np.arange(N) + .5) / N, indexing="ij")
    d, i = tree.query(np.stack([x.ravel(), y.ravel()], -1), k=2, workers=-1)
    return d[:, 0].reshape(N, N), d[:, 1].reshape(N, N), i[:, 0].reshape(N, N), len(p)


def cracks(walks, length, width):
    """Wandering, branching lines."""
    a = np.zeros((N, N), np.float32)
    todo = [(rng.random() * N, rng.random() * N, rng.random() * 2 * np.pi, length, 1.) for _ in range(walks)]
    while todo:
        x, y, d, left, w = todo.pop()
        for _ in range(int(left * N)):
            d += rng.normal(0, .13)
            x = (x + np.cos(d)) % N
            y = (y + np.sin(d)) % N
            a[int(y), int(x)] = max(a[int(y), int(x)], w)
            if rng.random() < 2.2 / N and w > .35:
                todo.append((x, y, d + rng.choice([-1, 1]) * rng.uniform(.5, 1.2), left * .5, w * .7))
    soft = blur(a, width)
    return np.clip(soft / max(soft.max(), 1e-6) * 2.2, 0, 1)


def normal(h, metres, depth):
    """Height 0..1 over `depth` metres, on a tile `metres` wide."""
    k = depth * N / metres
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5 * k
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5 * k
    z = 1 / np.sqrt(gx * gx + gy * gy + 1)
    return -gx * z, gy * z


def hollow(h, s):
    """How deep a point sits under its neighbourhood, 0..1."""
    return np.clip((blur(h, s) - h) * 3, 0, 1)


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c < .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)


def save(name, colour, h, metres, depth, rough, cover):
    h = (h - h.min()) / (h.max() - h.min())
    nx, ny = normal(h, metres, depth)
    dither = rng.random((N, N, 1)) - .5
    a = np.concatenate([srgb(colour), h[..., None]], -1) * 255 + dither
    b = np.stack([nx * .5 + .5, ny * .5 + .5, np.clip(rough, 0, 1), np.clip(cover, 0, 1)], -1) * 255 + dither
    for tail, im in (("a", a), ("n", b)):
        Image.fromarray(np.clip(im + .5, 0, 255).astype(np.uint8), "RGBA").save(f"{OUT}/{name}_{tail}.png", optimize=True)
    print(name, "mean linear", colour.reshape(-1, 3).mean(0).round(3), "rough", rough.mean().round(2))


def brick():
    """Twelve stretchers by thirty-six courses on 2.44 m: real modular brick."""
    W, H, M = 12, 36, 2.44
    wob = noise(2.2, 2, 40) * 1.6 * N / 2048
    wob2 = noise(2.2, 2, 40) * 1.6 * N / 2048
    fine = noise(1.2, 30, 500)
    y, x = np.meshgrid(np.arange(N) + .5, np.arange(N) + .5, indexing="ij")
    y = (y + wob + fine * .5) % N
    row = np.floor(y / N * H).astype(int) % H
    off = (row % 2) * .5 + rng.normal(0, .022, H)[row]
    u = (x + wob2 + fine * .5) / N * W + off
    col = np.floor(u).astype(int) % W
    who = row * W + col
    fu, fv = u - np.floor(u), y / N * H - np.floor(y / N * H)
    px = M / N
    joint = .0052
    # metres in from the nearest joint, with each brick its own size
    grow = rng.normal(0, .0011, W * H)[who]
    ex = np.minimum(fu, 1 - fu) * M / W - joint + grow
    ey = np.minimum(fv, 1 - fv) * M / H - joint + grow * .7
    chip = noise(1.7, 12, 300)
    e = np.minimum(ex, ey) - np.clip(chip - 1.1, 0, 3) * .0028 * step(.02, .0, np.minimum(ex, ey))
    corner = np.hypot(np.clip(.009 - ex, 0, 1), np.clip(.009 - ey, 0, 1))
    e = np.minimum(e, .009 - corner)
    face = step(-.0006, .0032, e)
    # faces: fired clay, slightly tilted, pitted, a few spalled
    r = lambda s: rng.normal(0, s, W * H)[who]
    tilt = r(.10) * (fu - .5) + r(.10) * (fv - .5) + r(.10)
    grain = noise(.9, 60)
    lump = noise(1.9, 8, 160)
    pit = step(1.75, 2.6, noise(.7, 90, 420))
    spall_id = rng.random(W * H)[who] > .955
    spall = spall_id * step(-.3, .6, noise(1.8, 6, 200) + .3)
    top = .80 + tilt * .5 + lump * .022 + grain * .012 - pit * .09 - spall * .22 * (1 + .3 * lump)
    sand = noise(.5, 120)
    lost = step(.9, 1.9, noise(2., 3, 30))
    bed = .30 + sand * .035 + noise(1.8, 10, 200) * .035 - lost * .17
    h = bed * (1 - face) + top * face
    h = nd.gaussian_filter(h, .7, mode="wrap")
    # colour
    tone = rng.choice(5, W * H, p=[.56, .25, .13, .025, .035])
    clay = np.array([[.300, .108, .062], [.250, .086, .052], [.355, .145, .084], [.150, .066, .050], [.380, .190, .120]])[tone][who]
    clay = clay * (1 + r(.075) + .06 * lump + .06 * grain)[..., None]
    fire = step(.2, 1.6, noise(1.7, 5, 60) + r(.7))
    clay = mix(clay, clay * np.array([.50, .47, .52]), fire * .28)
    clay = mix(clay, np.array([.36, .165, .10]) * (1 + .12 * grain)[..., None], spall * .8)
    clay *= (1 - .45 * pit)[..., None]
    mortar = np.array([.43, .375, .305]) * (1 + .13 * sand + .10 * noise(2., 3, 40))[..., None]
    c = mix(mortar, clay, face)
    bloom = step(.9, 2.1, noise(2.1, 2, 50)) * (.5 + .5 * step(-.5, 1, grain))
    c = mix(c, np.array([.50, .46, .41]), bloom * .34)
    soot = step(.1, 2.2, noise(2.4, 1, 30))
    c *= (1 - .22 * soot)[..., None]
    c *= (1 - .55 * hollow(h, 7))[..., None]
    rough = .86 - .07 * face * step(0, 1.5, lump) + .03 * sand * (1 - face)
    save("brick", c, h, M, .011, rough, soot)


def plaster():
    """Lime paint over a concrete drum. 3.2 m. Cover is the paint that is left; colour holds both."""
    M = 3.2
    broad, mid, fine, grit = noise(2.4, 1, 20), noise(1.9, 4, 90), noise(1.3, 30, 400), noise(.5, 150)
    trowel = noise(1.7, 3, 90, aspect=(1, 3.2))
    split = cracks(9, .55, 1.0)
    hair = cracks(26, .22, .6) * .6
    # paint lets go along cracks and in drifts
    near = np.clip(blur(split, 16) * 9, 0, 1)
    edge = mid * .55 + broad * .5 + fine * .28 + near * 1.15 + noise(1.1, 12, 200) * .22
    bare = step(1.52, 1.62, edge)
    lip = np.clip(blur(bare, 3.5) - bare, 0, 1)
    under = .42 + grit * .030 + fine * .030 + mid * .02 - step(1.5, 2.4, noise(.8, 50, 260)) * .12
    skin = .66 + trowel * .018 + fine * .010 + grit * .006 + lip * .07
    h = skin * (1 - bare) + under * bare - split * .30 - hair * .09
    wash = np.array([.60, .57, .505]) * (1 + .030 * mid + .035 * trowel + .02 * fine)[..., None]
    old = np.array([.47, .405, .31])
    wash = mix(wash, old, step(-.4, 2.2, broad + .6 * mid) * .55)
    stone = np.array([.245, .222, .190]) * (1 + .15 * fine + .12 * grit + .12 * mid)[..., None]
    c = mix(wash, stone, bare)
    # water runs carry soot down; stretched noise, strongest in narrow bands
    runs = noise(1.5, 1, 260, aspect=(1, 16))
    lanes = step(.3, 1.9, noise(1.8, 2, 60, aspect=(1, 40)))
    dirt = np.clip(step(.1, 1.9, runs) * lanes * 1.1 + .35 * step(.5, 2.2, mid + broad * .5), 0, 1)
    c = mix(c, c * np.array([.44, .40, .35]), dirt * .62)
    c = mix(c, np.array([.075, .062, .05]), np.clip(split * .85 + hair * .5, 0, 1))
    c *= (1 - .5 * hollow(h, 5))[..., None]
    rough = .80 + .08 * bare - .06 * (1 - bare) * step(0, 2, broad) + .03 * grit
    save("plaster", c, h, M, .0075, rough, 1 - bare)


def iron():
    """Painted plate going to rust. 2 m. Cover is the paint left. Painted part is neutral, for tinting."""
    M = 2.0
    broad, mid, fine, grit = noise(2.3, 1, 24), noise(1.8, 5, 120), noise(1.2, 30, 500), noise(.5, 160)
    eat = mid * .62 + broad * .55 + fine * .36
    bare = step(.95, 1.06, eat)
    bloom = np.clip(blur(bare, 26) * 1.5, 0, 1)
    scale = np.clip(noise(1.4, 16, 300), -2, 2)
    blister = step(1.1, 2., noise(1.5, 24, 200)) * np.clip(blur(bare, 12) * 2, 0, 1) * (1 - bare)
    h = (.70 + fine * .004 + blister * .10) * (1 - bare) + (.44 + scale * .055 + grit * .03) * bare
    paint = np.array([.56, .56, .56]) * (1 + .05 * mid + .05 * broad)[..., None]
    chalk = step(-.2, 1.8, broad)
    paint = mix(paint, np.array([.66, .65, .63]), chalk * .4)
    rust = np.array([.235, .088, .036]) * (1 + .28 * scale * .5 + .14 * grit)[..., None]
    rust = mix(rust, np.array([.075, .040, .028]), step(.2, 1.4, noise(1.7, 6, 120)) * .75)
    rust = mix(rust, np.array([.40, .175, .06]), step(1., 2., noise(1.3, 20, 260)) * .5)
    runs = step(.2, 1.8, noise(1.4, 1, 300, aspect=(1, 14))) * np.clip(blur(np.roll(bare, int(N * .02), 0), 40) * 2.2, 0, 1)
    paint = mix(paint, paint * np.array([.62, .36, .20]), np.clip(runs * .8 + bloom * .32, 0, 1))
    c = mix(paint, rust, bare)
    c *= (1 - .5 * hollow(h, 5))[..., None]
    rough = (.46 + .18 * chalk + .06 * mid * .4 + .2 * bloom) * (1 - bare) + (.88 + .05 * grit) * bare
    save("iron", c, h, M, .0035, rough, 1 - bare)


def asphalt():
    """Old road: stone in worn binder, sealed and open cracks, blown silt. 4 m. Cover is silt."""
    M = 4.0
    d1, d2, who, n = cells(150000)
    big1, big2, bwho, bn = cells(36000)
    g = np.clip((d2 - d1) * N * .30, 0, 1)
    gb = np.clip((big2 - big1) * N * .22, 0, 1)
    shown = rng.random(n)[who] > .30
    bshown = rng.random(bn)[bwho] > .62
    broad, mid, fine, grit = noise(2.5, 1, 14), noise(1.9, 4, 80), noise(1.2, 30, 400), noise(.4, 200)
    worn = step(-1.2, 1.4, broad + .5 * mid)
    stone = np.maximum(g * shown * (.55 + .45 * rng.random(n)[who]), gb * bshown * (.7 + .3 * rng.random(bn)[bwho]))
    binder = .34 + fine * .035 + grit * .02
    h = np.maximum(binder, .36 + stone * (.26 + .22 * worn))
    split = cracks(7, .9, 1.9)
    crazed1, crazed2, _, _ = cells(900)
    gator = step(.0042, .0012, (crazed2 - crazed1) + fine * .0009) * step(.5, 1.5, noise(2.4, 1, 12))
    gap = np.clip(split + gator * .9, 0, 1)
    h -= gap * .42
    kinds = np.array([[.115, .108, .098], [.165, .152, .134], [.082, .080, .078], [.21, .192, .165], [.13, .100, .078]])
    sc = np.where((gb * bshown > g * shown)[..., None], kinds[rng.integers(0, 5, bn)][bwho], kinds[rng.integers(0, 5, n)][who])
    tar = np.array([.062, .058, .054]) * (1 + .15 * mid)[..., None]
    tar = mix(tar, np.array([.120, .113, .103]), worn * .8)
    c = mix(tar, sc * (1 + .08 * fine)[..., None], step(.25, .7, stone) * (.35 + .6 * worn))
    c = mix(c, np.array([.020, .018, .016]), gap * .8)
    lay = broad * .5 + mid * .65 + noise(1.6, 10, 200) * .35
    silt = np.clip(step(.9, 2.7, lay + (.55 - h) * 2.2 + gap * 1.1), 0, 1)
    dust = np.array([.285, .215, .140]) * (1 + .08 * grit + .06 * fine)[..., None]
    c = mix(c, dust, silt * .62)
    h = np.maximum(h, .30 + silt * .22 + fine * .012)
    c *= (1 - .40 * hollow(h, 4))[..., None]
    rough = .86 + .05 * silt - .10 * worn * (1 - silt) + .03 * grit
    save("asphalt", c, h, M, .011, rough, silt)


def earth():
    """Dry Texas ground: crusted silt, pebbles, wind ripple, straw. 4 m. Cover is stones."""
    M = 4.0
    broad, mid, fine, grit = noise(2.5, 1, 14), noise(2., 4, 80), noise(1.3, 30, 400), noise(.4, 200)
    d1, d2, who, n = cells(9000)
    size = rng.random(n) ** 3.2
    rad = (.0016 + .0105 * size)[who]
    keep = (rng.random(n) > .45)[who]
    lump = 1 + .25 * noise(1.5, 30, 300)
    dome = np.sqrt(np.clip(1 - (d1 / (rad * lump)) ** 2, 0, 1)) * keep
    c1, c2, _, _ = cells(420)
    crust = step(.0050, .0012, (c2 - c1) + fine * .001) * step(.3, 1.3, noise(2.4, 1, 10))
    h = .40 + mid * .050 + broad * .03 + fine * .020 + grit * .010 - crust * .10 + dome * (.05 + .30 * size[who])
    soil = np.array([.262, .178, .108]) * (1 + .10 * mid + .07 * fine + .07 * grit)[..., None]
    soil = mix(soil, np.array([.345, .265, .178]), step(-.3, 1.7, broad) * .6)
    rock = np.array([[.34, .29, .225], [.23, .185, .14], [.42, .37, .30], [.19, .165, .145]])[rng.integers(0, 4, n)][who]
    on = step(.05, .35, dome)
    c = mix(soil, rock * (1 + .10 * fine)[..., None], on * .9)
    c = mix(c, c * .45, crust * .7)
    straw = cracks(260, .018, .55)
    c = mix(c, np.array([.43, .345, .195]), np.clip(straw, 0, 1) * .75)
    h += straw * .03
    c *= (1 - .48 * hollow(h, 5))[..., None]
    rough = .93 - .08 * on + .02 * grit
    save("earth", c, h, M, .030, rough, on)


def timber():
    """Sawn boards left out for years: grey, split, grain along u. 2 m."""
    M = 2.0
    grain, fibre, broad, fine = noise(1.7, 2, 700, (1, .05)), noise(.9, 20, 1000, (1, .03)), noise(2.3, 1, 16), noise(1., 60)
    y = np.meshgrid(np.arange(N), np.arange(N), indexing="ij")[0]
    knot1, _, _, _ = cells(22)
    bow = np.exp(-(knot1 / .035) ** 2)
    rings = np.sin(y / N * 2 * np.pi * 46 + grain * 1.3 + broad * 2.2 + bow * 9)
    split = step(1.55, 2.25, noise(1.5, 3, 420, (1, .025)) + .25 * fibre)
    knot = step(.011, .006, knot1 + fine * .0006)
    h = .62 + .07 * rings + .05 * fibre + .03 * grain - split * .42 - knot * .10
    grey, warm = np.array([.285, .255, .215]), np.array([.215, .135, .075])
    c = mix(grey, warm, step(-.1, 1.6, broad + .5 * grain))
    c = c * (1 + .13 * fibre + .10 * rings)[..., None]
    c = mix(c, c * .30, np.clip(split + knot * .6, 0, 1))
    stain = step(.5, 1.6, noise(2.1, 3, 90, (1, .25)))
    c = mix(c, c * np.array([.55, .48, .42]), stain * .55)
    c *= (1 - .45 * hollow(h, 4))[..., None]
    save("timber", np.clip(c, 0.004, 1), h, M, .006, .84 + .05 * split + .02 * fine, split)


def granite():
    """Sunset-red Texas granite, sawn blocks 0.8 by 0.4 m in running bond. 3.2 m. Cover is soot and runs."""
    M, W, H = 3.2, 4, 8
    y, x = np.meshgrid(np.arange(N) / N, np.arange(N) / N, indexing="ij")
    wob = noise(2.2, 2, 40) * .0005
    row = np.floor((y + wob) * H).astype(int)
    u = (x + wob) * W + .5 * (row % 2)
    col = np.floor(u).astype(int) % W
    fu, fv = u - np.floor(u), (y + wob) * H - row
    # Metres to the nearest joint, with the odd knocked corner.
    off = np.minimum(np.minimum(fu, 1 - fu) * M / W, np.minimum(fv, 1 - fv) * M / H)
    chip = np.maximum(0, noise(1.6, 8, 160) - 1.1) * .010
    face = step(.0025, .0095, off - chip)
    d1, d2, who, n = cells(150000)
    kind = rng.random(n)
    feld = np.array([.50, .235, .165]) * (1 + .30 * (rng.random((n, 1)) - .5))
    tone = np.where(kind[:, None] < .56, feld, np.where(kind[:, None] < .84, np.array([.47, .41, .36]), np.array([.10, .085, .08])))
    c = tone[who]
    c = c * (1 + .10 * noise(1., 40))[..., None]
    each = rng.random((H, W))[row % H, col]
    hue = rng.random((H, W))[(row + 3) % H, col]
    c = c * (.82 + .34 * each)[..., None]
    c = mix(c, c.mean(-1, keepdims=True) * np.array([1.10, .96, .88]), .25 + .35 * hue)
    fine, mid, broad = noise(1.1, 60), noise(1.9, 5, 120), noise(2.4, 1, 14)
    h = face * (.70 + .025 * fine + .02 * mid + .05 * (each - .5)) + (1 - face) * (.30 + .03 * fine)
    mortar = np.array([.27, .235, .195]) * (1 + .12 * fine)[..., None]
    c = mix(mortar, c, face)
    runs = step(.3, 1.9, noise(1.4, 1, 300, (14, 1)) + .4 * broad)
    c = mix(c, c * np.array([.52, .47, .43]), runs * .55)
    bloom = step(1.2, 2.2, mid + .4 * broad)
    c = mix(c, np.array([.50, .43, .36]), bloom * .28)
    c *= (1 - .55 * hollow(h, 5))[..., None]
    save("granite", np.clip(c, .004, 1), h, M, .010, .66 + .12 * runs + .04 * fine + .2 * (1 - face), runs)


def limestone():
    """Rubble and dressed limestone in rough courses, with lime plaster left in patches. 3.2 m. Cover is the plaster."""
    M, H = 3.2, 11
    y, x = np.meshgrid(np.arange(N) / N, np.arange(N) / N, indexing="ij")
    broad, mid, fine = noise(2.5, 1, 14), noise(1.9, 5, 120), noise(1.1, 60)
    wob = noise(2.1, 2, 50) * .0022
    edges = np.concatenate([[0], np.cumsum(rng.uniform(.6, 1.4, H))]); edges /= edges[-1]
    yy = (y + wob) % 1
    row = np.clip(np.searchsorted(edges, yy, side="right") - 1, 0, H - 1)
    dv = np.minimum(yy - edges[row], edges[row + 1] - yy) * M
    du, pid = np.zeros_like(x), np.zeros_like(x)
    for r in range(H):
        k = rng.integers(6, 11)
        cut = np.concatenate([[0], np.cumsum(rng.uniform(.5, 1.6, k))]); cut /= cut[-1]
        xx = (x + noise(2.1, 2, 50)[0:1] * .0 + wob * 1.3 + rng.random()) % 1
        c = np.clip(np.searchsorted(cut, xx, side="right") - 1, 0, k - 1)
        here = row == r
        du[here] = (np.minimum(xx - cut[c], cut[c + 1] - xx) * M)[here]
        pid[here] = (r * 20 + c)[here]
    pid = pid.astype(int)
    off = np.minimum(du, dv) - np.maximum(0, mid - .2) * .006 - np.maximum(0, fine) * .0012
    # Rounded stones in wide, raked joints.
    face = step(.002, .026, off)
    face = face ** .6
    each, hue = rng.random(H * 20)[pid], rng.random(H * 20)[pid]
    pale, honey, grey = np.array([.60, .505, .375]), np.array([.53, .385, .235]), np.array([.43, .39, .33])
    c = mix(pale, honey, step(.35, .95, hue))
    c = mix(c, grey, step(.72, .95, each) * .8)
    c = c * (.80 + .32 * each + .07 * mid + .05 * fine)[..., None]
    pits = step(1.15, 2.2, noise(.9, 25, 500)) * face
    h = face * (.50 + .16 * each + .035 * mid + .02 * fine) + (1 - face) * .22 - pits * .10
    mortar = np.array([.46, .395, .30]) * (1 + .10 * fine + .08 * mid)[..., None]
    c = mix(mortar, c, step(.25, .6, face))
    lay = broad * .8 + mid * .45
    lime = step(.95, 1.02, lay + .05 * fine)
    rim = np.clip(blur(lime, 5) * 2, 0, 1) * (1 - lime)
    c = mix(c, c * .62, rim * .6)
    c = mix(c, np.array([.66, .60, .495]) * (1 + .05 * mid + .03 * fine)[..., None], lime)
    h = np.maximum(h, lime * (.80 + .02 * mid + .01 * fine))
    runs = step(.4, 2., noise(1.4, 1, 300, (14, 1)) + .4 * broad)
    c = mix(c, c * np.array([.50, .46, .41]), runs * .55)
    moss = step(1.0, 2.2, noise(2.0, 3, 200) + (.5 - h))
    c = mix(c, np.array([.20, .185, .13]), moss * .35)
    c *= (1 - .62 * hollow(h, 7))[..., None]
    save("limestone", np.clip(c, .004, 1), h, M, .045, .90 - .05 * lime + .02 * fine, lime)


if __name__ == "__main__":
    import os
    os.makedirs(OUT, exist_ok=True)
    for make in (brick, plaster, iron, asphalt, earth, timber, granite, limestone):
        if len(sys.argv) < 4 or make.__name__ in sys.argv[3:]:
            make()
