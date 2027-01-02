"""Inner Space Cavern: a show cave that became a shelter, and then a den. cave.glb. python3 tools/look/cave.py <cave.glb>
The two rock masses are as big as the blocks they stand for, and the way between them stays open. See scrap.py for the tools."""
import math
import sys

import numpy as np

from dome import plain
from reactor import trefoil
from scrap import (BONE, CLOTH, IRON, PAINT, RUBBER, STONE, WIRE, WOOD, X, Y, Z, links, man, rag, rock, rot, save, spike, words)
from span import flat
from things import Piece, box

LIME = ["a2957f", "8f8370", "b0a48d"]
FLOW = ["a58a66", "8c7050", "b89c76"]
STEEL = ["55524a", "47443d", "63574a"]
RUST = ["6a4632", "5b4032", "7a4a30"]
YELLOW, BLACK, CREAM, RED = "a8832c", "1b1917", "b9ae93", "7a2f24"


def rough(g, seed, big=1.):
    """Uneven stone: slow swells, then knobs."""
    x, y, z = g[..., 0], g[..., 1], g[..., 2]
    s = seed * 1.7
    return big * (.42 * np.sin(x * .55 + s) * np.sin(z * .43 + s * 2) + .30 * np.sin(y * .9 + z * .31 + s) * np.cos(z * .77 - x * .5) + .16 * np.sin(x * 1.9 + y * 1.3 + s) * np.sin(z * 1.7 + y * .8) + .08 * np.sin(x * 4.1 + z * 3.3) * np.sin(y * 3.7 + s))


def boxed(p, v, f, n, colour, kind=STONE):
    """Add a skin with its picture laid on from the nearest of three sides, each side its own sheet, so the grain never swirls."""
    face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    axis = np.abs(face).argmax(1)
    for a in range(3):
        q = f[axis == a]
        if not len(q):
            continue
        ids, back = np.unique(q, return_inverse=True)
        V = v[ids]
        uv = [V[:, [2, 1]], V[:, [0, 2]], V[:, [0, 1]]][a]
        p.add(V, back.reshape(-1, 3), uv, LIME[0], kind, n=n[ids])
        p.c[-1][:, :3] = np.clip(colour[ids], 0, 255).astype(int)


def mass(seed, side, w=12., h=9., d=28.):
    """A limestone hill cut off by the cave on one side. side is where the cave lies: +1 for +x."""
    p = Piece(seed)
    r = p.rng

    def field(g):
        x, y, z = g[..., 0], g[..., 1], g[..., 2]
        u = x * side			# grows toward the cave
        top = h - .25 - 1.1 * np.clip((-u - 1.) / 5., 0, 1) ** 1.6 - .9 * np.clip((np.abs(z) - 9.) / 5., 0, 1) ** 2
        beds = .20 * np.sign(np.sin(y * 2.3 + .25 * np.sin(z * .5) + seed)) * np.abs(np.sin(y * 2.3 + .25 * np.sin(z * .5) + seed)) ** .4
        n = rough(g, seed)
        out = -u - (w / 2 - .55 - .10 * np.clip(y, 0, 9)) + n * .9 + beds		# the hillside
        ends = np.abs(z) - (d / 2 - .55) + n * .8 + beds
        # the cave's own wall: flowstone, in folds from top to bottom
        fold = .22 * np.sin(z * 2.1 + 1.2 * np.sin(y * .35 + seed)) + .12 * np.sin(z * 5.3 + y * .4)
        inner = u - (w / 2 - .42 - .30 * np.sin(np.clip(y, 0, 6) * .55)) + fold * .8 + n * .30
        cap = y - top + n * .5
        sd = np.maximum(np.maximum(out, ends), np.maximum(inner, cap))
        return np.maximum(sd, -3.2 - y)

    step = .36
    ax = [np.arange(a, b + step, step) for a, b in ((-w / 2 - 1.2, w / 2 + 1.2), (-3.5, h + 1.), (-d / 2 - 1.4, d / 2 + 1.4))]
    from skimage import measure
    g = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    v, f, n, _ = measure.marching_cubes(field(g), 0., spacing=(step,) * 3)
    v = v + [a[0] for a in ax]
    face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (face * n[f].mean(1)).sum() < 0:
        n = -n
    # the cave side is warmer and damp at the foot; ledges hold dark
    rgb = lambda t: np.array([int(t[i:i + 2], 16) for i in (0, 2, 4)], float)
    u = np.clip((v[:, 0] * side - w / 2 + 1.6) / 1.2, 0, 1)[:, None]
    c = rgb(LIME[0]) * (1 - u) + rgb(FLOW[0]) * u
    c *= (.90 + .14 * np.sin(v[:, 1] * 2.3 + seed) * .5 + .10 * np.sin(v[:, 2] * .9 + v[:, 1] * .7))[:, None]
    c *= (1 - .28 * u[:, 0] * np.clip(1 - v[:, 1] / 1.8, 0, 1))[:, None]
    boxed(p, v, f, n, c)
    for i in range(22):
        x, z = -side * r.uniform(-3.5, 4.2), r.uniform(-.40, .40) * d
        u = x * side; rock(p, (x, h - .75 - 1.1 * max(0, (-u - 1.) / 5.) ** 1.6 - .9 * max(0, (abs(z) - 9.) / 5.) ** 2 + r.normal() * .1, z), r.uniform(.5, 1.5), seed * 17 + i, LIME[i % 3])
    for i in range(14):
        z = r.uniform(-.5, .5) * d; rock(p, (-side * (w / 2 + r.uniform(-.2, .5)), -.3, z), r.uniform(.6, 1.7), seed * 23 + i, LIME[i % 3])
    return p


def tooth(p, at, L, R, r, up=False, tone=None):
    """A stalactite, or a stalagmite."""
    n = 7
    t = np.linspace(0, 1, n)
    prof = [(R * (1 - q) ** 1.3 * (1 + .16 * math.sin(q * 19 + L * 5)) + .012, (q if up else -q) * L) for q in t]
    prof = [(R * 1.9, -.10 if up else .10)] + prof
    if not up:
        prof = prof[::-1]
    p.lathe(prof, tone or FLOW[int(r.integers(3))], STONE, 9, at, None, .03)


def vault(seed, w=12.6, d=23.):
    """The cave's ceiling, over the way between the masses, with stone hanging from it and a hole the sky comes through. Its floor is at y 0 and its middle at z 0."""
    p = Piece(seed)
    r = p.rng
    hole = (.4, -5.2, 2.0)

    def under(x, z):
        return 5.7 + .9 * np.cos(x * .36) - .55 * np.abs(np.sin(z * .33 + .7)) + .25 * np.sin(x * 1.3 + z * .9)

    def field(g):
        x, y, z = g[..., 0], g[..., 1], g[..., 2]
        n = rough(g, seed + 3)
        top = 9.3 - .05 * x ** 2 * .6 + n * .5
        low = under(x, z) + n * .35
        sd = np.maximum(y - top, low - y)
        sd = np.maximum(sd, np.abs(x) - w / 2 + n * .3)
        sd = np.maximum(sd, np.abs(z) - d / 2 + n * .8 + .8 * np.sin(x * .8 + seed))
        cut = np.hypot(x - hole[0], (z - hole[1]) * .8) - hole[2] - n * .9 - (y - 6.) * .18
        return np.maximum(sd, -cut)

    from skimage import measure
    step = .34
    ax = [np.arange(a, b + step, step) for a, b in ((-w / 2 - .8, w / 2 + .8), (3.6, 10.6), (-d / 2 - 2., d / 2 + 2.))]
    g = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    v, f, n, _ = measure.marching_cubes(field(g), 0., spacing=(step,) * 3)
    v = v + [a[0] for a in ax]
    face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (face * n[f].mean(1)).sum() < 0:
        n = -n
    down = np.clip(-n[:, 1], 0, 1)[:, None]
    rgb = lambda t: np.array([int(t[i:i + 2], 16) for i in (0, 2, 4)], float)
    boxed(p, v, f, n, (rgb(LIME[0]) * (1 - down) + rgb(FLOW[1]) * down) * (.92 + .12 * np.sin(v[:, 2] * 1.1 + v[:, 0]))[:, None])
    for i in range(150):
        x, z = r.uniform(-4.4, 4.4), r.uniform(-.46, .46) * d
        if math.hypot(x - hole[0], (z - hole[1]) * .8) < hole[2] + .7:
            continue
        near = abs(x) / 4.4
        L = r.uniform(.25, .9) * (1 + 1.3 * near ** 2) * (1.7 if r.random() < .08 else 1)
        y = float(under(x, z)) + .25
        tooth(p, (x, y, z), min(L, y - (2.5 if near > .75 else 3.3)), r.uniform(.05, .16) * (.7 + L * .5), r)
    for k in range(5):
        a = k * 1.3 + r.random(); x, z = hole[0] + math.cos(a) * 1.9, hole[1] + math.sin(a) * 2.3
        q = [(x, 6.8, z)] + [(x + r.normal() * .1, 6.8 - j * .6, z + r.normal() * .1) for j in range(1, int(r.integers(4, 8)))]
        p.tube(q, .022, "54432f", WOOD, 5, taper=np.linspace(1, .4, len(q)))
    return p


def floorstones(seed):
    """Stalagmites and broken stone for the foot of a cave wall, along Z, 5 metres of it. The wall is on -x."""
    p = Piece(seed)
    r = p.rng
    for i in range(16):
        x = r.random() ** 2 * 1.0; z = r.uniform(-2.5, 2.5); L = r.uniform(.25, 1.7) * (1.2 - x * .7)
        tooth(p, (x, -.05, z), L, r.uniform(.10, .26) * (.6 + L * .4), r, True)
    for i in range(9):
        rock(p, (r.random() * 1.1, .05, r.uniform(-2.5, 2.5)), r.uniform(.2, .6), seed * 11 + i, FLOW[i % 3])
    return p


def frame(seed, w=9., h=2., d=4.):
    """The shelter's steel portal under the rock: a lintel nine metres wide, its lamps and its sign. Base at y 0. Faces +Z. Legs run down to the floor."""
    p = Piece(seed)
    r = p.rng
    p.bar((w, h - .3, d - .3), "6a655a", STONE, (0, h / 2, 0), None, .06)
    for z in (d / 2 - .1, -d / 2 + .1):
        p.bar((.30, w, .22), STEEL[0], PAINT, (0, .15, z), rot(Z, math.pi / 2), .02); p.bar((.30, w, .22), STEEL[1], PAINT, (0, h - .15, z), rot(Z, math.pi / 2), .02)
    for s in (-1, 1):
        for z in (d / 2 - .2, -d / 2 + .2):
            p.bar((.42, 7.6, .40), STEEL[0], PAINT, (s * (w / 2 - .32), -3.5, z), None, .03)
            for y in np.arange(-6., 0, .8):
                p.lathe([(0, .03), (.025, .03), (.04, 0)], RUST[0], IRON, 7, (s * (w / 2 - .32), y, z + .2), rot(X, math.pi / 2))
        box(p, .5, 1.15, .06, BLACK, PAINT, (s * (w / 2 - .33), -3.6, d / 2 + .03), None, .01)
        trefoil(p, (s * (w / 2 - .33), -2.85, d / 2 + .075), .19, np.eye(3), YELLOW)
    box(p, 5.6, 1.25, .10, YELLOW, PAINT, (0, .38, d / 2 + .02), None, .01)
    words(p, "FALLOUT SHELTER", .40, .03, BLACK, PAINT, (0, 1.0, d / 2 + .09), None, (9,))
    words(p, "CAPACITY 240", .26, .02, BLACK, PAINT, (-.6, .55, d / 2 + .08), None, ())
    words(p, "NOBODY IS HOME", .25, .012, RED, PAINT, (1.3, .44, d / 2 + .10), rot(Z, .07), ())
    for x in (-3.6, 3.6):
        p.lathe([(0, 0), (.13, 0), (.15, .05), (.12, .22), (0, .26)], "c8a860", BONE, 12, (x, -.02, d / 2 - .3), rot(X, math.pi))
        for a in range(4):
            p.tube([(x + .15 * math.cos(a * 1.57), 0, d / 2 - .3 + .15 * math.sin(a * 1.57)), (x + .15 * math.cos(a * 1.57), -.30, d / 2 - .3 + .15 * math.sin(a * 1.57))], .010, STEEL[1], IRON, 4)
    for k in range(5):
        x = r.uniform(-3.5, 3.5); links(p, (x, 0, r.uniform(-1, 1)), (x + .05, -r.uniform(.5, 1.3), 0), .07)
    return p


def leaf(seed, w=3.6, h=4.2):
    """One leaf of the blast door, off its hinge and leaning on the rock. Faces +Z."""
    p = Piece(seed)
    t = rot(X, -.22) @ rot(Z, .03)
    q = lambda x, y, z: t @ np.array([x, y, z])
    p.bar((w, h, .34), STEEL[0], PAINT, q(0, h / 2, 0), t, .04)
    for x in np.linspace(-w / 2 + .25, w / 2 - .25, 4):
        p.bar((.16, h - .3, .14), STEEL[1], PAINT, q(x, h / 2, .22), t, .02)
    for y in (.6, h / 2, h - .6):
        p.bar((.18, w - .2, .16), STEEL[1], PAINT, q(0, y, .22), t @ rot(Z, math.pi / 2), .02)
        for s in (-1, 1):
            p.tube([q(s * w / 2, y, .1), q(s * (w / 2 + .28), y, .1)], .07, "7c7a72", IRON, 9)
    a = np.linspace(0, 2 * math.pi, 21)[:-1]
    p.tube([q(.3 + .42 * math.cos(k), 2.1 + .42 * math.sin(k), .44) for k in a], .035, RED, PAINT, 7, closed=True)
    for k in range(3):
        p.tube([q(.3, 2.1, .44), q(.3 + .42 * math.cos(k * 2.09), 2.1 + .42 * math.sin(k * 2.09), .44)], .025, RED, PAINT, 6)
    for k in range(9):
        x = -1.2 + k * .28; p.tube([q(x, 3.3, .19), q(x + .12, 2.5 - .2 * (k % 3), .185)], .012, "9a9488", IRON, 4)
    return p


def bunk(seed, w=1., h=1.3, d=2.):
    """Two steel bunks, one over the other, and what was slept on. Along Z."""
    p = Piece(seed)
    r = p.rng
    for x in (-w / 2 + .04, w / 2 - .04):
        for z in (-d / 2 + .04, d / 2 - .04):
            p.tube([(x, 0, z), (x, h, z)], .024, ["6d706c", RUST[1]][seed % 2], PAINT, 7)
    for y in (.34, 1.0):
        for x in (-w / 2 + .04, w / 2 - .04):
            p.tube([(x, y, -d / 2 + .04), (x, y - .01, 0), (x, y, d / 2 - .04)], .022, "6d706c", PAINT, 6)
        for z in np.linspace(-d / 2 + .1, d / 2 - .1, 9):
            p.tube([(-w / 2 + .04, y, z), (0, y - .05, z), (w / 2 - .04, y, z)], .007, STEEL[1], WIRE, 3, cap=False)
        if y < .5 or seed % 3:
            p.bar((w - .16, .13, d - .16), ["7f7866", "6a5f50", "84765e"][(seed + int(y)) % 3], CLOTH, (r.normal() * .03, y + .06, 0), rot(Y, r.normal() * .03), .05)
            p.bar((w - .3, .10, .34), "978c76", CLOTH, (0, y + .16, -d / 2 + .3), rot(Y, r.normal() * .2), .045)
            rag(p, (.02, y + .15, d / 2 - .62), .8, .62, ["5a4a3c", "4d5548", RED][seed % 3], rot(X, -1.5), seed, .2)
    for z in (-d / 2 + .04, d / 2 - .04):
        for y in (h - .02, .7):
            p.tube([(-w / 2 + .04, y, z), (w / 2 - .04, y, z)], .018, "6d706c", PAINT, 6)
    if seed % 2:
        p.put(man(seed, .012), (.1, .52, -d / 2 + .34), rot(Y, .5) @ rot(X, -1.2), 1.1)
    return p


def board(seed):
    """The show cave's sign by the road, two poles and a panel. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    for x in (-2.7, 2.7):
        p.bar((.24, 6., .24), RUST[1], PAINT, (x, 2.2, -.15), rot(Z, r.normal() * .01), .02)
    box(p, 6.6, 2.7, .14, "35506a", PAINT, (0, 2.1, 0), rot(Z, -.02), .02)
    for y in (2.15, 4.72):
        p.bar((.08, 6.5, .05), CREAM, PAINT, (0, y, .09), rot(Z, math.pi / 2 - .02), .005)
    words(p, "INNER SPACE", .66, .04, CREAM, PAINT, (0, 3.78, .12), rot(Z, -.02), (4,))
    words(p, "CAVERN", .70, .04, CREAM, PAINT, (-.95, 2.82, .12), rot(Z, -.02), ())
    words(p, "72 DEGREES ALL YEAR", .28, .02, YELLOW, PAINT, (-.3, 2.30, .10), rot(Z, -.02), (11,))
    a = np.array([(1.9, 2.9), (2.55, 2.9), (2.55, 2.62), (3.05, 3.12), (2.55, 3.62), (2.55, 3.34), (1.9, 3.34)])
    V = np.column_stack([a, np.full(7, .115)]); p.add(V, [[0, 1, 5], [0, 5, 6], [2, 3, 4]], a, YELLOW, PAINT, n=np.tile([0, 0, 1.], (7, 1)))
    for k in range(7):
        x, y = r.uniform(-2.9, 2.9), r.uniform(2.3, 4.6); p.lathe([(0, 0), (.04, 0), (.07, .006)], BLACK, RUBBER, 7, (x, y, .078), rot(X, math.pi / 2))
    for s in (-1, 1):
        p.lathe([(0, 0), (.10, 0), (.19, .2), (.17, .21), (.08, .03), (0, .03)], "6d706c", PAINT, 11, (s * 1.8, 5.2, .7), rot(X, 2.5)); p.tube([(s * 1.8, 4.85, 0), (s * 1.8, 5.25, .6)], .02, STEEL[1], IRON, 5)
    return p


def booth(seed):
    """Tickets. A hut with a shuttered window, 2.4 by 2.2 metres. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    for s, yaw, L in ((0, 0, 2.4), (1, math.pi / 2, 2.2), (2, math.pi, 2.4), (3, -math.pi / 2, 2.2)):
        t = rot(Y, yaw); off = 1.1 if L == 2.4 else 1.2
        for i in range(int(2.5 / .2)):
            if s == 0 and 5 <= i <= 9:
                for q in (-1, 1):
                    p.bar((.5, .19, .03), ["8f8672", "82796a", "77634a"][i % 3], WOOD, t @ np.array([q * .95, .1 + i * .2 - .3, off]), t, .005)
                continue
            p.bar((L, .19, .03), ["8f8672", "82796a", "77634a"][int(r.integers(3))], WOOD, t @ np.array([0, .1 + i * .2 - .3, off]), t @ rot(Z, r.normal() * .006), .005)
    box(p, 1.5, 1.0, .02, BLACK, RUBBER, (0, .9, 1.08))
    p.bar((1.8, .07, .5), "6b5842", WOOD, (0, .88, 1.25), rot(Z, .03), .01)
    p.sheet(3.0, 2.9, "7c5f48", PAINT, (0, 2.26, 1.45), rot(X, -math.pi / 2 + .12), pitch=.2, fine=3, rise=.2)
    box(p, 1.9, .5, .05, RED, PAINT, (0, 1.95, 1.16), rot(Z, .02), .01)
    words(p, "TICKETS", .32, .02, CREAM, PAINT, (0, 2.06, 1.20), rot(Z, .02), (2,))
    p.put(man(3, .012), (.45, 1.0, 1.28), rot(Y, .3), 1.05)
    return p


def rails(seed, L=6.):
    """A handrail for visitors, along Z, one length of it down."""
    p = Piece(seed)
    r = p.rng
    for k in range(5):
        z = -L / 2 + k * L / 4; p.tube([(0, -.3, z), (r.normal() * .03 + (.35 if k == 3 else 0), 1.0 - (.2 if k == 3 else 0), z)], .028, RUST[k % 3], IRON, 6)
    for y in (.55, 1.0):
        p.tube([(0, y, -L / 2), (0, y, -L / 4), (.02, y - .03, 0), (.35 * y, y - .18 * y, L / 4), (0, y, L / 2)], .024, RUST[1], IRON, 6)
    return p


def fungus(seed, n=26):
    """Pale shelves and caps that give off their own light."""
    p = Piece(seed)
    r = p.rng
    for i in range(n):
        a, q = r.random() * 6.28, abs(r.normal()) * .55; x, z = math.cos(a) * q, math.sin(a) * q
        h = r.uniform(.06, .34) * (1.3 - q); R = r.uniform(.04, .13)
        p.tube([(x, -.03, z), (x + r.normal() * .02, h * .6, z + r.normal() * .02), (x + r.normal() * .03, h, z)], .013 + R * .12, "8a9a86", BONE, 6)
        p.lathe([(R, h - R * .25), (R * 1.05, h - R * .1), (R * .8, h + R * .35), (R * .35, h + R * .6), (0, h + R * .65)], ["6fb0a0", "7fbfae", "5a9a8e"][i % 3], BONE, 11, (x, 0, z), None, .01)
        p.lathe([(0, h - R * .1), (R * .95, h - R * .22)], "b5d8c8", BONE, 11, (x, 0, z))
    return p


def den(seed):
    """Where the ghouls sleep: bedding dragged into a heap, bones, a boot."""
    p = Piece(seed)
    r = p.rng
    for i in range(7):
        a = i * .9; d = .25 + .5 * (i % 3) / 2
        p.bar((r.uniform(.6, 1.1), .14, r.uniform(1.1, 1.8)), ["6a5f50", "7f7866", "584d40"][i % 3], CLOTH, (math.cos(a) * d, .07 + .11 * (i // 2), math.sin(a) * d), rot(Y, r.random() * 3) @ rot(X, r.normal() * .12), .06)
    for i in range(9):
        rag(p, (r.normal() * .5, .55 + r.random() * .2, r.normal() * .5), .9, .7, ["5a4a3c", "4d5548", "6b3a30"][i % 3], rot(Y, r.random() * 6) @ rot(X, -1.1), seed * 5 + i, .3)
    for i in range(3):
        p.put(man(seed + i, .012), (math.cos(i * 2.2) * 1.0, .10, math.sin(i * 2.2) * 1.0), rot(Y, r.random() * 6) @ rot(Z, .5), 1.1)
    for i in range(18):
        a = r.random() * 6.28; c = np.array([math.cos(a), 0, math.sin(a)]) * r.uniform(.6, 1.6) + [0, .04, 0]; d = np.array([math.cos(a * 3), r.normal() * .1, math.sin(a * 3)]) * r.uniform(.1, .22)
        p.tube([c - d, c - d * .8, c, c + d * .8, c + d], .014, "b5a684", BONE, 6, taper=[1.7, 1.1, .8, 1.1, 1.7])
    return p


CAVE = {
    "mass_w": lambda: mass(3, 1), "mass_e": lambda: mass(5, -1), "vault": lambda: vault(4), "stones_a": lambda: floorstones(3), "stones_b": lambda: floorstones(6),
    "frame": lambda: frame(4), "leaf": lambda: leaf(5), "bunk_a": lambda: bunk(3), "bunk_b": lambda: bunk(4), "bunk_c": lambda: bunk(5), "board": lambda: board(6),
    "booth": lambda: booth(7), "rails": lambda: rails(8), "fungus_a": lambda: fungus(3), "fungus_b": lambda: fungus(9, 15), "den": lambda: den(4),
}

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in CAVE.items()})
