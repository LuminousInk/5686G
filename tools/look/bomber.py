"""Carswell: a bomber base with its runway turned to glass. bomber.glb. python3 tools/look/bomber.py <bomber.glb>
Fences, light poles and trucks come from airbase.glb. See scrap.py for the tools."""
import math
import sys

import numpy as np

from cave import boxed, rough
from dome import plain, truss
from reactor import trefoil
from scrap import (BONE, CLOTH, IRON, PAINT, RUBBER, SHEETS, STONE, WIRE, WOOD, X, Y, Z, aim, links, man, rock, rot, save, spike, tyre, words)
from things import Piece, box

VITRINE = 12		# ground burnt to glass
EARTH = ["6d5a44", "5c4b39", "7c6850"]
GLASS = ["1d2a20", "24362a", "2e4434", "151d18"]
CONCRETE = ["6d685d", "5f5a50", "787266"]
SKIN = ["9a9c94", "8b8f89", "a6a89f"]
RIB = "6d706c"
STEEL = ["5d4636", "4f3d31", "664636"]
YELLOW, BLACK, CREAM, RED = "a8832c", "1b1917", "b9ae93", "7a2f24"


def skin(p, field, box_, step, seed):
    from skimage import measure
    ax = [np.arange(a, b + step, step) for a, b in box_]
    g = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    v, f, n, _ = measure.marching_cubes(field(g), 0., spacing=(step,) * 3)
    v = v + [a[0] for a in ax]
    face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (face * n[f].mean(1)).sum() < 0:
        n = -n
    return v, f, n


def rim(seed, h, w=28., d=19.):
    """Ground thrown up in one blow: earth behind, and toward +Z a face that ran like wax and set. Broken runway stands out of it."""
    p = Piece(seed)
    r = p.rng

    def crest(x):
        return h - .9 - .9 * np.abs(np.sin(x * .19 + seed)) - 1.6 * np.clip((np.abs(x) - w * .33) / (w * .17), 0, 1) ** 2 * h / 9

    def field(g):
        x, y, z = g[..., 0], g[..., 1], g[..., 2]
        n = rough(g, seed, .8)
        top = crest(x)
        back = np.clip((-z + 1.5) / (d / 2 - .6 + 1.5), 0, 1)
        front = np.clip((z - 1.) / (d / 2 - 1.6), 0, 1)
        run = .30 * np.sin(x * 1.7 + 1.1 * np.sin(y * .7)) * front		# the face hangs in folds
        y1 = top * (1 - back ** 1.35) * (1 - front ** .85) + n * .55 * (1 - front * .6) + run
        y1 = np.where(z > 1., np.maximum(y1, -.6), y1)
        side = np.abs(x) - w / 2 + .5 + n * .8
        return np.maximum(np.maximum((y - y1) * .7, side), np.maximum(np.abs(z) - d / 2 + .3, -2.4 - y))

    v, f, n = skin(p, field, ((-w / 2 - 1, w / 2 + 1), (-2.8, h + 1.5), (-d / 2 - .6, d / 2 + .6)), .46, seed)
    glass = (v[f][:, :, 2].mean(1) > .9 + .9 * np.sin(v[f][:, :, 0].mean(1) * .8))
    rgb = lambda t: np.array([int(t[i:i + 2], 16) for i in (0, 2, 4)], float)
    for mask, tone, kind in ((~glass, EARTH[0], STONE), (glass, GLASS[1], VITRINE)):
        k = (.5 + .5 * np.sin(v[:, 0] * .9 + v[:, 1] * 1.3 + seed))[:, None]
        boxed(p, v, f[mask], n, rgb(EARTH[1]) * k + rgb(EARTH[2]) * (1 - k) if kind == STONE else rgb(GLASS[0]) * k + rgb(GLASS[2]) * (1 - k), kind)
    for i in range(9):
        x = r.uniform(-.43, .43) * w; z = r.uniform(-1.8, 2.2); y = float(crest(x)) * (1 - max(0, z - 1) / 8)
        t = rot(Y, r.normal() * .5) @ rot(X, r.uniform(-1.2, .5)) @ rot(Z, r.normal() * .4)
        s = np.array([r.uniform(2., 4.2), .42, r.uniform(1.6, 3.)])
        c = np.array([x, y - .25, z]); p.bar(s, CONCRETE[i % 3], STONE, c, t, .05)
        for k in range(5):
            a = c + t @ np.array([s[0] / 2, r.uniform(-.1, .1), r.uniform(-.45, .45) * s[2]])
            p.tube([a, a + t @ np.array([.5, r.normal() * .2, r.normal() * .2]), a + t @ np.array([.8 + .5 * r.random(), r.normal() * .5 - .2, r.normal() * .4])], .016, STEEL[k % 3], IRON, 5)
        if i % 4 == 0:
            plain(p, [], YELLOW, PAINT) if False else None
    for i in range(16):
        x = r.uniform(-.47, .47) * w; z = r.uniform(-.48, -.1) * d
        rock(p, (x, max(0, float(crest(x)) * (1 - ((1.5 - z) / (d / 2 + .9)) ** 1.35)), z), r.uniform(.5, 1.5), seed * 13 + i, EARTH[i % 3])
    return p


def drips(seed, L=6.):
    """Ground that melted and set again: low tongues of dark glass, along X."""
    p = Piece(seed)
    r = p.rng

    def field(g):
        x, y, z = g[..., 0], g[..., 1], g[..., 2]
        h = .30 * np.exp(-((x / (L * .42)) ** 4 + (z / (1.1 + .5 * np.sin(x * 1.3 + seed))) ** 4)) * (1 + .25 * np.sin(x * 3.1 + seed) * np.sin(z * 4.)) - .05
        return y - h
    v, f, n = skin(p, field, ((-L / 2 - .4, L / 2 + .4), (-.25, .6), (-2.2, 2.2)), .15, seed)
    keep = (v[f][:, :, 1].max(1) > -.045)
    p.add(v, f[keep], v[:, [0, 2]], GLASS[seed % 3], VITRINE, n=n)
    for i in range(7):
        a = r.random() * 6.28; c = np.array([r.uniform(-.4, .4) * L, .05, r.normal() * .7]); k = r.uniform(.3, .9)
        V = [c + [-.16, 0, 0], c + [.16, 0, .05], c + [.02, 0, .18], c + [r.normal() * .2, k, r.normal() * .2]]
        p.add(V, [[0, 3, 1], [1, 3, 2], [2, 3, 0]], [(0, 0), (.3, 0), (.15, .2), (.15, k)], GLASS[2], VITRINE)
    return p


def hull(p, zs, rad, y0, r, tone, holes=6, sx=1.):
    seg = 30
    V, F, T = [], [], []
    for z, q, y in zip(zs, rad, y0):
        for j in range(seg + 1):
            t = 2 * math.pi * j / seg - math.pi / 2; V.append([q * sx * math.cos(t), y + q * math.sin(t), z]); T.append([t * q, z])
    bad = {(int(r.integers(2, len(zs) - 2)) + d, int(r.integers(3, 27)) + e) for _ in range(holes) for d in range(int(r.integers(1, 4))) for e in range(int(r.integers(2, 4)))}
    for i in range(len(zs) - 1):
        for j in range(seg):
            if (i, j) not in bad:
                a = i * (seg + 1) + j; F += [[a, a + 1, a + seg + 2], [a, a + seg + 2, a + seg + 1]]
    p.add(V, F, T, tone, PAINT)
    for i in range(0, len(zs), 2):
        p.tube([(rad[i] * sx * .975 * math.cos(t), y0[i] + rad[i] * .975 * math.sin(t), zs[i]) for t in np.linspace(0, 2 * math.pi, 25)[:-1]], .05, RIB, PAINT, 5, closed=True)


def blade(p, pts, thick, tone):
    """A flying surface: four corners, with a little body to it."""
    q = np.array(pts, float)
    n = np.cross(q[1] - q[0], q[3] - q[0]); n /= np.linalg.norm(n)
    k = 9
    V, T, F = [], [], []
    for s in (-1, 1):
        for i in range(k + 1):
            for j in range(k + 1):
                u, w = i / k, j / k
                c = q[0] * (1 - u) * (1 - w) + q[1] * u * (1 - w) + q[2] * u * w + q[3] * (1 - u) * w
                V.append(c + n * s * thick * (math.sin(math.pi * min(1, w * 1.0 + .0)) ** .6 * .5 + .02) * (1 - .5 * u)); T.append((u * np.linalg.norm(q[1] - q[0]), w * np.linalg.norm(q[3] - q[0])))
    m = (k + 1) ** 2
    for s in range(2):
        for i in range(k):
            for j in range(k):
                a = s * m + i * (k + 1) + j; t = [[a, a + k + 1, a + k + 2], [a, a + k + 2, a + 1]]
                F += t if s else [x[::-1] for x in t]
    p.add(V, F, T, tone, PAINT)
    p.tube([q[0], q[1]], thick * .28, RIB, PAINT, 7)


def tail(seed):
    """The back half of a big jet bomber, its nose driven into the ground, fin and tailplane in the air. Leans toward +X."""
    b = Piece(seed)
    r = b.rng
    zs = np.linspace(-9., 9., 30)		# +9 is the tail
    rad = np.interp(zs, [-9, -2, 4, 9], [1.9, 1.9, 1.5, .55]); y0 = np.interp(zs, [-9, 0, 9], [0, 0, .7])
    hull(b, zs, rad, y0, r, SKIN[0], 9)
    blade(b, [(0, 2.0, 3.6), (0, 8.4, 8.6), (0, 8.6, 10.8), (0, 1.3, 9.0)], .42, SKIN[1])
    for s in (-1, 1):
        blade(b, [(s * .8, 1.2, 5.2), (s * 6.4, 1.9, 8.8), (s * 6.4, 1.9, 10.2), (s * .5, 1.1, 8.6)], .28, SKIN[2])
    for k in range(3):
        b.tube([(.24, 4.6 + k * .55, 7. + k * .25), (.24, 4.6 + k * .55, 9.6)], .07, RED, PAINT, 5); b.tube([(-.24, 4.6 + k * .55, 7. + k * .25), (-.24, 4.6 + k * .55, 9.6)], .07, RED, PAINT, 5)
    words(b, "0417", 1.0, .03, BLACK, PAINT, (.26, 3.1, 7.0), rot(Y, math.pi / 2)); words(b, "0417", 1.0, .03, BLACK, PAINT, (-.26, 3.1, 7.0), rot(Y, -math.pi / 2))
    for k in range(18):
        a = r.random() * 6.28; c = np.array([1.9 * math.cos(a), 1.9 * math.sin(a), -9.]); spike(b, c + [0, 0, .5], c + [r.normal() * .4, r.normal() * .4, -r.uniform(.3, 1.4)], .05, RIB)
    p = Piece(seed)
    p.put(b, (0, 6.1, 0), rot(Z, -.16) @ rot(Y, .2) @ rot(X, -.86))
    for i in range(12):
        a = i * .55; rock(p, (math.cos(a) * 3., .0, -5.4 + math.sin(a) * 2.6), r.uniform(.7, 1.7), seed * 7 + i, EARTH[i % 3])
    return p


def wing(seed):
    """A wing panel with two engines under it, flat on the ground, its root torn open. Along X."""
    p = Piece(seed)
    r = p.rng
    blade(p, [(-7.5, 1.3, -2.8), (8.5, .7, 1.4), (8.7, .7, 3.4), (-7.5, 1.2, 3.2)], .8, SKIN[1])
    for x in (-2.8, 2.6):
        z = -2.8 + (x + 7.5) * .26
        prof = [(.62, -2.1), (.78, -1.9), (.84, -.9), (.80, .6), (.55, 1.9), (.42, 1.9), (.40, 1.0)]
        for s in (-.62, .62):
            p.lathe([(q, y) for q, y in prof], SKIN[(x > 0) * 1], PAINT, 18, (x + s, .78, z - .4), rot(X, math.pi / 2), .02); p.lathe([(0, -1.5), (.30, -1.55), (.62, -1.6)], BLACK, IRON, 16, (x + s, .78, z - .4), rot(X, math.pi / 2))
            for k in range(12):
                a = k * math.pi / 6; c = np.array([x + s, .78, z - .4 - 1.58]); p.tube([c, c + [.6 * math.cos(a), .6 * math.sin(a), .03]], .025, RIB, IRON, 4)
    for k in range(14):
        z = -2.6 + k * .42; spike(p, (-7.3, 1.25 + r.normal() * .1, z), (-7.6 - r.uniform(.2, 1.4), 1.25 + r.normal() * .4, z + r.normal() * .2), .05, RIB)
    return p


def ruin(seed, w=32., h=6., d=25.):
    """What the blast left of a hangar: the side walls, the arches bent over one way, roof sheets hung on them like washing. Open to +Z."""
    p = Piece(seed)
    r = p.rng
    a, b = w / 2 - .4, d / 2 - .3
    for s in (-1, 1):
        for k in range(8):
            z = -b + (k + .5) * 2 * b / 8; H = [3.1, 2.7, 3.2, 1.9, 2.8, 1.2, 2.2, 1.5][k] * (1 if s < 0 else .8)
            p.bar((.45, H + 1.6, 2 * b / 8 - .05), CONCRETE[(k + (s > 0)) % 3], STONE, (s * a, (H - 1.6) / 2, z), rot(Z, r.normal() * .02), .05)
            for j in range(4):
                q = np.array([s * a, H, z + r.uniform(-1.2, 1.2)]); p.tube([q, q + [r.normal() * .1, .4, 0], q + [-.4 - .4 * r.random(), .7 + .5 * r.random(), r.normal() * .2]], .018, STEEL[j % 3], IRON, 5)
    p.bar((w - .6, 1.9 + 1.6, .45), CONCRETE[0], STONE, (0, .15, -b), None, .05)
    for k in range(7):
        x = -a + 1.5 + k * (2 * a - 3) / 6
        p.bar((.4, h - .6 - 1.1 * (k % 3), .4), STEEL[k % 3], PAINT, (x, (h - .6 - 1.1 * (k % 3)) / 2, -b + .4), rot(Z, .05 + r.normal() * .04), .03)
    # arches: each leans further than the last, toward +x
    for k in range(7):
        z = -b + .8 + k * (2 * b - 1.6) / 6
        lean = .25 + .10 * k
        top = h - .5 - .32 * k
        stop = [1., 1., .82, 1., .62, .78, .5][k]
        t = np.linspace(0, math.pi, 21)
        pts = np.column_stack([-np.cos(t) * a, 1.2 + np.sin(t) ** .8 * (top - 1.2) * (1 - .25 * np.clip(-np.cos(t), 0, 1)), z + np.sin(t) * lean * 1.6 + r.normal() * .1])
        pts = pts[: max(4, int(21 * stop))]
        truss(p, pts, .45, .07)
    for k in range(6):
        for j in range(13):
            if r.random() < (.20 if j < 7 else .42):
                continue
            t = math.pi * (j + 1.) / 14; z = -b + .8 + (k + .5) * (2 * b - 1.6) / 6; top = h - .6 - .32 * k
            c = np.array([-math.cos(t) * a, 1.2 + math.sin(t) ** .8 * (top - 1.2) * (1 - .25 * max(0, -math.cos(t))), z + math.sin(t) * (.25 + .1 * k) * 1.6])
            droop = r.normal() * .06 + (.8 if r.random() < .10 else 0)
            p.sheet(3.5, 3.7, SHEETS[int(r.integers(7))] if r.random() < .5 else "77736a", PAINT, c, rot(Z, (t - math.pi / 2) * -.42) @ rot(X, math.pi / 2 - droop) @ rot(Y, 0) @ rot(Z, math.pi / 2), pitch=.3, fine=2, rise=.3, bend=.2)
    for i in range(20):
        x, z = r.uniform(-.9, .9) * a, r.uniform(-.85, .75) * b
        if abs(x) < 3 and z > -4:
            continue
        p.bar((r.uniform(1., 3.4), .25, r.uniform(.8, 2.)), CONCRETE[i % 3], STONE, (x, .12, z), rot(Y, r.random() * 6) @ rot(X, r.normal() * .2), .04)
    for k in range(6):
        x = r.uniform(-.8, .8) * a; links(p, (x, 3.6, r.uniform(-8, 4)), (x + .2, 2.2, r.uniform(-8, 4)), .08) if False else None
    words(p, "HANGAR 7", 1.0, .04, CREAM, PAINT, (-5., 2.35, -b + .28), rot(Z, -.05), (2, 4))
    return p


def bomb(seed):
    """Something that was never dropped, on its loading cart. Nose to +Z."""
    p = Piece(seed)
    for z in (-.9, 1.1):
        for s in (-1, 1):
            tyre(p, (s * .62, .30, z), rot(Z, math.pi / 2), .30, .16)
        p.tube([(-.62, .30, z), (.62, .30, z)], .05, STEEL[0], IRON, 7)
    for s in (-1, 1):
        p.bar((.12, .14, 3.1), YELLOW, PAINT, (s * .42, .48, .1), None, .02)
    for z in (-.8, .1, 1.):
        p.bar((1.0, .12, .18), YELLOW, PAINT, (0, .60, z), None, .02)
    prof = [(0, 1.95), (.10, 1.93), (.26, 1.78), (.38, 1.45), (.43, .9), (.43, -.9), (.36, -1.4), (.24, -1.8), (.0, -1.82)]
    p.lathe(prof, "77796f", PAINT, 26, (0, 1.08, 0), rot(X, math.pi / 2), .004)
    for z, t in ((.95, YELLOW), (-.75, RED)):
        p.lathe([(.433, -.06), (.440, -.06), (.440, .06), (.433, .06)], t, PAINT, 26, (0, 1.08, z), rot(X, math.pi / 2))
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4; d = np.array([math.cos(a), math.sin(a), 0])
        q = np.array([[0, 1.08, -1.0] + d * .40, [0, 1.08, -1.25] + d * .86, [0, 1.08, -2.0] + d * .86, [0, 1.08, -1.9] + d * .2])
        blade(p, q[[0, 1, 2, 3]], .05, "77796f")
    trefoil(p, (.44, 1.1, .2), .17, rot(Y, math.pi / 2), YELLOW); trefoil(p, (-.44, 1.1, .2), .17, rot(Y, -math.pi / 2), YELLOW)
    p.tube([(0, .5, 1.6), (0, .42, 2.3), (.1, .06, 3.0)], .05, YELLOW, PAINT, 7)
    return p


def post(seed):
    """The base's board at the edge of the fallout. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    for x in (-2.9, 2.9):
        p.bar((.5, 3.9, .5), CONCRETE[0], STONE, (x, 1.45, 0), rot(Z, r.normal() * .02), .04)
    box(p, 6.0, 1.9, .16, "35506a", PAINT, (0, 1.15, 0), rot(Z, .012), .02)
    words(p, "CARSWELL", .56, .04, CREAM, PAINT, (-.1, 2.22, .11), rot(Z, .012), (3,)); words(p, "AIR FORCE BASE", .32, .03, CREAM, PAINT, (0, 1.66, .11), rot(Z, .012), (7,)); words(p, "PEACE THROUGH STRENGTH", .19, .02, YELLOW, PAINT, (0, 1.30, .10), rot(Z, .012), (5, 14))
    words(p, "GLASS AHEAD  TURN BACK", .22, .012, RED, PAINT, (.1, 2.02, .135), rot(Z, .09), ())
    p.bar((.9, .9, .03), YELLOW, PAINT, (2.1, 3.5, .02), rot(Z, .74), .005); trefoil(p, (2.1, 3.5, .05), .27, np.eye(3), BLACK)
    for k in range(5):
        x = r.uniform(-2.6, 2.6); y = r.uniform(1.4, 2.9); p.lathe([(0, 0), (.04, 0), (.07, .006)], BLACK, RUBBER, 7, (x, y, .09), rot(X, math.pi / 2))
    for s in (-1, 1):
        p.put(man(seed + s, .012), (s * 2.9, 3.52, 0), rot(Y, s * .25), 1.5)
    return p


def slab(seed, w=5.5, d=5.5):
    """One bay of the runway, heaved up on edge, with what was painted on it."""
    p = Piece(seed)
    r = p.rng
    t = rot(Y, r.normal() * .2) @ rot(X, -.38 - .2 * r.random()) @ rot(Z, r.normal() * .12)
    c = np.array([0, .42, 0])
    p.bar((w, .45, d), CONCRETE[seed % 3], STONE, c, t, .05, rough=.006)
    plain(Piece(1), [(np.zeros(3), (.1, .1, .1), 0)], CREAM, PAINT)
    q = c + t @ np.array([0, .235, 0])
    if seed % 2:
        for s in (-1.4, 1.4):
            p.bar((.8, .012, d * .8), CREAM, PAINT, q + t @ np.array([s, 0, 0]), t, .003)
    for k in range(9):
        a = c + t @ np.array([-w / 2 + k * w / 8, 0, -d / 2]); p.tube([a, a + t @ np.array([0, .1, -.5]), a + t @ np.array([r.normal() * .3, .3 + r.random() * .4, -.9])], .018, STEEL[k % 3], IRON, 5)
    for i in range(7):
        rock(p, (r.uniform(-.5, .5) * w, .05, -d / 2 + r.normal() * .5), r.uniform(.3, .9), seed * 5 + i, CONCRETE[i % 3])
    return p


BASE = {
    "rim_6": lambda: rim(3, 6.), "rim_8": lambda: rim(4, 8.), "rim_10": lambda: rim(5, 10.), "rim_12": lambda: rim(6, 12.), "drips_a": lambda: drips(3), "drips_b": lambda: drips(7, 4.5),
    "tail": lambda: tail(4), "wing": lambda: wing(5), "ruin": lambda: ruin(6), "bomb": lambda: bomb(2), "post": lambda: post(4), "slab_a": lambda: slab(3), "slab_b": lambda: slab(6, 4.5, 5.),
}

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in BASE.items()})
