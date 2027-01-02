"""The Circuit of the Americas, where the Asphalt Comanches run their death race: race.glb. python3 tools/look/race.py <race.glb>
Rigs, tyre walls and road signs come from road.glb. See scrap.py for the tools."""
import math
import sys

import numpy as np

from dome import plain, terrace, truss
from plant import ladder
from scrap import (BONE, CLOTH, IRON, PAINT, RUBBER, SHEETS, STONE, WIRE, WOOD, X, Y, Z, links, man, rag, rot, save, slab, spike, tyre, words)
from span import flat
from things import Piece, box

CONCRETE = ["6a655a", "5d584e", "757064"]
STEEL = ["5d4636", "4f3d31", "664636"]
RED, BLUE, CREAM, YELLOW, BLACK = "8a2a1e", "35506a", "b9ae93", "a8832c", "1b1917"
BACK = rot(Y, math.pi)


def fan(p, at, yaw, seed):
    """Somebody the gang wired into a seat long ago: pipe limbs, a drum for a chest, a skull on top."""
    r = np.random.default_rng(seed)
    t = rot(Y, yaw)
    q = lambda x, y, z: np.asarray(at, float) + t @ np.array([x, y, z])
    tone = [STEEL[0], STEEL[1], "6f5a48", RED, BLUE][seed % 5]
    p.lathe([(0, 0), (.15, 0), (.17, .1), (.17, .42), (.13, .50), (0, .50)], tone, PAINT, 9, q(0, .46, 0), t @ rot(X, r.normal() * .08))
    for s in (-1, 1):
        p.tube([q(s * .09, .48, .05), q(s * .11, .50, .42), q(s * .11, .03, .46)], .035, STEEL[1], IRON, 5)
        if r.random() < .5:
            p.tube([q(s * .17, .88, 0), q(s * .34, 1.15, .1), q(s * (.28 + .15 * r.random()), 1.55, .12)], .028, STEEL[2], IRON, 5)
        else:
            p.tube([q(s * .17, .88, 0), q(s * .28, .66, .12), q(s * .12, .58, .34)], .028, STEEL[2], IRON, 5)
    p.tube([q(0, .94, 0), q(0, 1.06, .01)], .025, STEEL[0], IRON, 5)
    p.put(man(seed % 4 + 1, .021), q(0, 1.14, .02), t @ rot(Y, r.normal() * .5) @ rot(Z, r.normal() * .25), 1.15)


def grandstand(seed, w=23., h=9., d=12., end=0):
    """Seats in the sun under what is left of a roof. Faces +Z. It stands on a slope, so its footing runs on down."""
    p = Piece(seed)
    r = p.rng
    f = -d / 2
    # footing and front wall
    for k in range(5):
        x = -w / 2 + (k + .5) * w / 5
        p.bar((w / 5 - .04, 5.6, d - .6), CONCRETE[k % 3], STONE, (x, -2.0 - .8, .1), None, .05)
        p.bar((w / 5 - .06, 1.5, .4), CONCRETE[(k + 1) % 3], STONE, (x, .72, f + .2), None, .04)
        board = [RED, BLUE, CREAM, YELLOW, BLACK][int(r.integers(5))]
        if r.random() < .75:
            slab(p, w / 5 - .5, 1.05, .04, (x, .72, f - .03), BACK @ rot(Z, r.normal() * .015), board)
    say = ["RIDE OR ROT", "NO BRAKES", "BLOOD LAP", "LAST ONE EATS"][seed % 4]
    words(p, say, .62, .02, CREAM, PAINT, (r.normal() * 2, .46, f - .085), BACK, (3,))
    rows, rise, run = 9, .52, .88
    terrace(p, w - .3, 1.5, f + 1.3, rows, rise, run, .62, [RED, BLUE][seed % 2])
    p.bar((w - .2, 1.6, d - 1.), CONCRETE[1], STONE, (0, 1.9, .4), rot(X, -math.atan(rise / run)), .04)
    # the crowd
    for k in range(9):
        i = int(r.integers(0, rows - 1)); x = r.uniform(-.45, .45) * w
        fan(p, (x, 1.5 + i * rise + .1, f + 1.3 + i * run), math.pi + r.normal() * .25, seed * 31 + k)
    # catch fence along the front: posts that lean in, mesh in strips
    for k in range(9):
        x = -w / 2 + .1 + k * (w - .2) / 8
        p.tube([(x, 1.4, f + .2), (x, 3.6, f + .2), (x, 4.4, f - .5)], .05, STEEL[0], IRON, 6)
        if k < 8 and r.random() < .7:
            L = (w - .2) / 8
            for y in np.arange(1.7, 3.7, .33):
                p.tube([(x, y, f + .2), (x + L / 2, y + r.normal() * .04 - .05, f + .22), (x + L, y, f + .2)], .010, STEEL[1], WIRE, 3, cap=False)
            for q in np.arange(.33, L, .33):
                p.tube([(x + q, 1.6, f + .2), (x + q, 3.6, f + .2)], .008, STEEL[1], WIRE, 3, cap=False)
    # back wall and the columns that carry the roof
    top = 1.5 + rows * rise
    for k in range(7):
        x = -w / 2 + .3 + k * (w - .6) / 6
        p.bar((.34, h + 3., .5), STEEL[0], PAINT, (x, h / 2 - 1., d / 2 - .5), None, .03)
        if k < 6:
            L = (w - .6) / 6
            for j in range(2):
                if r.random() < .68:
                    p.sheet(L - .06, 2.05, SHEETS[r.integers(7)], PAINT, (x + L / 2, top - .9 + j * 1.95, d / 2 - .2), rot(Z, r.normal() * .03), pitch=.24, fine=3, rise=.25)
            box(p, L, .22, .3, STEEL[1], PAINT, (x + L / 2, h - .5, d / 2 - .5))
    # roof ribs reach out over the seats; the sheets have gone in patches
    for k in range(7):
        x = -w / 2 + .3 + k * (w - .6) / 6
        reach = (8.6 if r.random() < .75 else r.uniform(3., 6.))
        t = np.linspace(0, 1, 7)
        truss(p, np.column_stack([np.full(7, x), h + .5 + .9 * np.sin(t * 1.3), d / 2 - .6 - reach * t]), .55, .06)
        if k < 6:
            L = (w - .6) / 6
            for j in range(4):
                if r.random() < (.72 if j < 2 else .45):
                    p.sheet(L + .1, 2.15, SHEETS[r.integers(7)], PAINT, (x + L / 2, h + .74 + .9 * math.sin((j + 1.) * .28), d / 2 - .6 - 2.1 * (j + 1)), rot(X, math.pi / 2 + .20 - .07 * j) @ rot(Z, r.normal() * .05), pitch=.24, fine=3, rise=.25)
    for k in range(6):
        x, z = r.uniform(-.45, .45) * w, r.uniform(-.1, .4) * d
        links(p, (x, h + .5, z), (x + r.normal() * .2, h + .5 - r.uniform(1., 2.6), z), .09)
    # stairs at the end
    for i in range(10):
        p.bar((1.2, .16, .34), CONCRETE[i % 3], STONE, (w / 2 + .55, .2 + i * .52 - .3, f + 1.2 + i * .88), None, .02)
        p.bar((1.1, .14, .34), CONCRETE[(i + 1) % 3], STONE, (w / 2 + .55, .2 + i * .52 - .04, f + 1.62 + i * .88), None, .02)
    p.tube([(w / 2 + 1.1, 1., f + 1.), (w / 2 + 1.1, 1. + 9 * .52, f + 1. + 9 * .88)], .035, STEEL[2], IRON, 6)
    q = Piece(seed)
    q.put(p, (0, 0, 0), BACK)
    return q


def gantry(seed, w=15.5, h=6.4):
    """The start: a lattice over the track, five dead lights and one that burns, a board of bones. Spans X, faces +Z."""
    p = Piece(seed)
    r = p.rng
    for s in (-1, 1):
        for a in (-.45, .45):
            for b in (-.45, .45):
                p.tube([(s * w / 2 + a, -1.2, b), (s * w / 2 + a, h, b)], .07, STEEL[0], PAINT, 7)
        for k in range(8):
            y = k * .85
            for b in (-.45, .45):
                p.tube([(s * w / 2 - .45, y, b), (s * w / 2 + .45, y + .85, b)], .03, STEEL[1], IRON, 4)
            p.tube([(s * w / 2 - .45, y, .45), (s * w / 2 - .45, y + .85, -.45)], .03, STEEL[1], IRON, 4)
        tyre(p, (s * w / 2, .16, 1.0), None, .42, .26); tyre(p, (s * w / 2 + .1, .42, 1.02), rot(Y, 1.), .42, .26); tyre(p, (s * w / 2 - .05, .68, .98), rot(Y, 2.), .40, .26)
        p.put(man(seed + s, .012), (s * w / 2, h + 1.35, 0), rot(Y, s * .2), 2.4)
        p.tube([(s * w / 2, h, 0), (s * w / 2, h + 1.2, 0)], .05, STEEL[2], IRON, 6)
    for y, b in ((h - 1., -.45), (h - 1., .45), (h, -.45), (h, .45)):
        p.tube([(-w / 2, y, b), (0, y - .06, b), (w / 2, y, b)], .07, STEEL[0], PAINT, 7)
    for k in range(18):
        x = -w / 2 + k * w / 18
        for b in (-.45, .45):
            p.tube([(x, h - 1. + (k % 2), b), (x + w / 18, h - (k % 2), b)], .03, STEEL[1], IRON, 4)
    box(p, 7.6, 1.35, .10, BLACK, PAINT, (0, h - 1.15, .56), None, .01)
    words(p, "DEATH LAP", .92, .03, CREAM, PAINT, (0, h - .94, .63), None, (7,))
    for k in range(20):
        for j in range(2):
            if (k + j) % 2 and r.random() < .93:
                box(p, .38, .2, .02, CREAM, PAINT, (-3.6 + k * .38, h + .2 - .2 * j, .58), None, .003)
            elif r.random() < .93:
                box(p, .38, .2, .02, BLACK, PAINT, (-3.6 + k * .38, h + .2 - .2 * j, .58), None, .003)
    for k in range(5):
        x = -2. + k
        box(p, .62, 1.5, .34, BLACK, PAINT, (x, h - 2.75, .1), None, .04)
        for y in (h - 2.3, h - 1.72):
            p.lathe([(0, .0), (.20, .0), (.20, .12), (.17, .12), (.16, .03), (0, .05)], "5a1512" if r.random() < .8 else "2a2a28", PAINT, 14, (x, y, .27), rot(X, math.pi / 2))
    for x in (-5.8, -4.6, 4.4, 6.):
        links(p, (x, h - 1., .3), (x + .05, h - 1. - r.uniform(1., 1.9), .3), .10)
        p.put(man(int(x * 10) % 7 + 1, .0125), (x, h - 2.9, .32), rot(Y, r.normal() * .4), 1.25)
    for k in range(12):
        x = r.uniform(-.5, .5) * w; spike(p, (x, h, 0), (x + r.normal() * .2, h + r.uniform(.5, 1.1), .2), .04)
    return p


def arch(seed, w=19., h=7.2):
    """The way in: the circuit's own sign on lattice legs, with what the gang has hung on it. Spans X, faces +Z."""
    p = Piece(seed)
    r = p.rng
    for s in (-1, 1):
        for a in (-.6, .6):
            for b in (-.6, .6):
                p.tube([(s * w / 2 + a, -1.2, b), (s * w / 2 + a * .7, h + 1.6, b * .7)], .10, STEEL[0], PAINT, 8)
        for k in range(8):
            y = k * 1.05
            for b in (-.58, .58):
                p.tube([(s * w / 2 - .58, y, b), (s * w / 2 + .58, y + 1.05, b)], .04, STEEL[1], IRON, 5)
            p.tube([(s * w / 2 - .58, y + 1.05, .58), (s * w / 2 - .58, y, -.58)], .04, STEEL[1], IRON, 5)
        for k in range(3):
            slab(p, 1.7, 1.5, .05, (s * w / 2 + r.normal() * .1, 1. + k * 1.35, .72), rot(Z, r.normal() * .06), [STEEL[0], "4b4f4c", RED][k])
        for k in range(7):
            spike(p, (s * w / 2 + r.uniform(-.7, .7), .5 + k * .55, .75), (s * w / 2 + r.uniform(-1., 1.), .8 + k * .55, 1.5 + .4 * r.random()), .045)
        p.put(man(seed + s + 2, .012), (s * w / 2, h + 2.3, 0), rot(Y, s * .2), 4.2)
    for y in (h - .1, h + 1.9):
        for b in (-.5, .5):
            p.tube([(-w / 2, y, b), (0, y + .05, b), (w / 2, y, b)], .09, STEEL[0], PAINT, 8)
    for k in range(14):
        x = -w / 2 + k * w / 14
        for b in (-.5, .5):
            p.tube([(x, h - .1 + 2 * (k % 2), b), (x + w / 14, h + 1.9 - 2 * (k % 2), b)], .04, STEEL[1], IRON, 5)
    box(p, 13.6, 2.5, .14, BLUE, PAINT, (0, h - .35, .66), None, .01)
    words(p, "CIRCUIT OF THE AMERICAS", .74, .05, CREAM, PAINT, (0, h + 1.12, .78), None, (4, 13))
    words(p, "FIRST WINS REST BURN", .78, .02, RED, PAINT, (.1, h + .02, .76), rot(Z, .012), ())
    for k in range(9):
        x = r.uniform(-.44, .44) * w; L = r.uniform(.8, 2.1)
        links(p, (x, h - .2, .3), (x + r.normal() * .05, h - .2 - L, .3), .11)
        if k % 2:
            tyre(p, (x, h - .5 - L, .3), rot(X, math.pi / 2) @ rot(Y, r.random()), .40, .24)
        else:
            p.put(man(k % 5 + 1, .012), (x, h - .35 - L, .3), rot(Y, r.normal() * .4), 1.5)
    for k in range(10):
        x = r.uniform(-.48, .48) * w; spike(p, (x, h + 1.9, 0), (x + r.normal() * .3, h + 2.7 + r.random(), .2), .05)
    return p


def ramp(seed, w=6., h=.4, d=5.):
    """A jump of plate and sleepers on old tyres, low side toward +Z."""
    p = Piece(seed)
    r = p.rng
    tilt = math.atan((h - .06) / d)
    for k in range(6):
        x = -w / 2 + (k + .5) * w / 6
        slab(p, w / 6 - .03, d, .04, (x, h / 2 + .0, 0), rot(X, -math.pi / 2 + tilt) @ rot(Z, r.normal() * .006), [STEEL[0], "5f5348", YELLOW, "4b4f4c", STEEL[2], "6b4532"][k])
    for z in np.linspace(-d / 2 + .2, d / 2 - 1.2, 4):
        y = h * (.5 - z / d) - .10
        p.bar((.16, w - .1, .14), "54432f", WOOD, (0, max(y, .07), z), rot(Z, math.pi / 2), .01, .01, 4)
    for x in np.linspace(-w / 2 + .5, w / 2 - .5, 6):
        tyre(p, (x, .12, -d / 2 - .25), None, .38, .24)
    for s in (-1, 1):
        for k in range(4):
            spike(p, (s * (w / 2 + .02), .12, -d / 2 + .6 + k * 1.1), (s * (w / 2 + .5), .5 + .3 * r.random(), -d / 2 + .6 + k * 1.1 + r.normal() * .2), .035)
    return p


def stack(seed, w=1.2, h=.9, d=1.1):
    """Race tyres bolted together, burnt on top."""
    p = Piece(seed)
    r = p.rng
    for a in (-1, 1):
        for b in (-1, 1):
            if a == b == 1 and seed % 2:
                continue
            for j in range(4):
                tyre(p, (a * .29 + r.normal() * .02, .11 + j * .215, b * .27 + r.normal() * .02), rot(Y, r.random() * 6) @ rot(X, r.normal() * .03), .29, .21)
    for y in (.3, .62):
        p.tube([(-.60, y, -.56), (.60, y, -.56), (.60, y, .56), (-.60, y, .56)], .016, YELLOW, PAINT, 5, closed=True)
    return p


def barrier(seed, L=5., hurt=False):
    """Concrete blocks with the circuit's stripes, and a catch fence above them. Along X."""
    p = Piece(seed)
    r = p.rng
    n = 2
    for k in range(n):
        x = -L / 2 + (k + .5) * L / n
        t = rot(Y, r.normal() * (.10 if hurt else .012)) @ rot(Z, r.normal() * (.05 if hurt else .004))
        v = np.array([(-.32, -.5), (-.32, .12), (-.17, .38), (-.10, .95), (.10, .95), (.17, .38), (.32, .12), (.32, -.5)])
        q = L / n - .04
        for i in range(len(v) - 1):
            a, b = v[i], v[i + 1]
            V = np.array([(-q / 2, a[1], a[0]), (q / 2, a[1], a[0]), (q / 2, b[1], b[0]), (-q / 2, b[1], b[0])])
            for cut in range(4):
                u0, u1 = cut / 4, (cut + 1) / 4
                W = V.copy(); W[[0, 3], 0] = -q / 2 + u0 * q; W[[1, 2], 0] = -q / 2 + u1 * q
                striped = i in (2, 4)
                p.add(W, [[0, 2, 1], [0, 3, 2]] if i < 4 and False else [[0, 1, 2], [0, 2, 3]], W[:, [0, 1]] + [[0, a[0]]] * 4, (RED if cut % 2 else CREAM) if striped else CONCRETE[k], STONE, at=(x, 0, 0), turn=t)
        for s in (-1, 1):
            V = np.column_stack([np.full(len(v), s * q / 2), v[:, 1], v[:, 0]])
            F = [[0, i + 1, i][::s] for i in range(1, len(v) - 1)]
            p.add(V, F, v, CONCRETE[k], STONE, at=(x, 0, 0), turn=t)
    top = 3.1
    for k in range(3):
        x = -L / 2 + .05 + k * (L - .1) / 2
        lean = r.normal() * (.25 if hurt else .04)
        p.tube([(x, .9, 0), (x + lean * .3, top - .6, lean * .5), (x + lean * .5, top, .45 + lean)], .045, STEEL[k], IRON, 6)
    if not hurt:
        for y in np.arange(1.1, top - .5, .28):
            p.tube([(-L / 2, y, 0), (-L / 4, y - .04, .02), (0, y, 0), (L / 4, y - .05, 0), (L / 2, y, 0)], .009, STEEL[1], WIRE, 3, cap=False)
        for x in np.arange(-L / 2 + .25, L / 2, .28):
            p.tube([(x, 1., 0), (x, top - .6, 0)], .007, STEEL[1], WIRE, 3, cap=False)
    return p


def tower(seed, h=23.):
    """Race control: a stair in a concrete shaft, a glass cab on top with the glass gone, and the gang's colours hung down it."""
    p = Piece(seed)
    r = p.rng
    n = 8
    for k in range(n):
        y = k * (h - 4.) / n
        for s in (-1, 1):
            p.bar((.45, (h - 4.) / n - .03, 3.6), CONCRETE[(k + (s > 0)) % 3], STONE, (s * 1.9, y + (h - 4.) / n / 2, 0), None, .03)
        p.bar((3.4, .22, 3.3), CONCRETE[k % 3], STONE, (0, y + .1, 0), None, .03)
        z0, z1 = (-1.3, 1.3) if k % 2 else (1.3, -1.3)
        for i in range(7):
            p.bar((1.4, .10, .42), CONCRETE[2], STONE, ((-.8 if k % 2 else .8), y + .3 + i * .33, z0 + (z1 - z0) * i / 6), None, .01)
        for z in (-1.7, 1.7):
            p.tube([(-1.7, y + 1.2, z), (1.7, y + 1.2, z)], .035, STEEL[2], IRON, 5)
    p.bar((5.2, 5., 5.), CONCRETE[1], STONE, (0, -2.4, 0), None, .06)
    y = h - 4.
    p.bar((7.6, .4, 7.), CONCRETE[0], STONE, (0, y + .2, 0), None, .05)
    for a in range(8):
        t = a * math.pi / 4 + math.pi / 8
        p.tube([(3.5 * math.cos(t), y + .3, 3.2 * math.sin(t)), (3.9 * math.cos(t), y + 3.2, 3.6 * math.sin(t))], .08, STEEL[0], PAINT, 7)
    for k, (x, z, L, yaw) in enumerate([(0, 3.1, 7., 0), (0, -3.1, 7., math.pi), (3.45, 0, 6., math.pi / 2), (-3.45, 0, 6., -math.pi / 2)]):
        q = rot(Y, yaw)
        box(p, L, .95, .12, [RED, CREAM][k % 2], PAINT, (x, y + .4, z), q, .01)
        for i in range(6):
            u = -L / 2 + i * L / 5; c = np.array([x, 0, z]) + q @ np.array([u, 0, 0])
            p.tube([c + [0, y + 1.3, 0], c * [1.08, 0, 1.08] + [0, y + 3.1, 0]], .035, STEEL[1], IRON, 5)
    p.bar((8.8, .35, 8.2), "4a463d", STONE, (0, y + 3.35, 0), rot(Z, .02), .05)
    for k in range(3):
        x = -2. + k * 2; p.tube([(x, y + 3.5, 0), (x + r.normal() * .3, y + 3.5 + [3.4, 5.2, 2.6][k], 0)], .035, STEEL[k], IRON, 5)
    box(p, 1.6, .9, .25, BLACK, PAINT, (-2.4, y + 3.6, 3.), rot(X, -.1), .03)
    for s in (-1, 1):
        rag(p, (s * 1.9, y + .1, 1.86), 1.5, 8.5, RED if s < 0 else "2b2724", None, seed + s, .35)
    words(p, "RACE CONTROL", .6, .04, CREAM, PAINT, (0, y + .58, 3.18), None, (2, 8))
    ladder(p, 0, 1.95, .3, h - 4., rot(Y, math.pi / 2))
    for k in range(7):
        x = r.uniform(-4, 4); spike(p, (x, y + .3, 3.6), (x + r.normal() * .3, y + 1. + r.random(), 4.5), .04)
    return p


def mast(seed, h=15.5):
    """A floodlight mast, some of its lamps hanging by their wires."""
    p = Piece(seed)
    r = p.rng
    p.bar((1.3, 2.2, 1.3), CONCRETE[0], STONE, (0, -.5, 0), None, .05)
    p.tube([(0, .5, 0), (.02, h * .5, 0), (.10, h, .02)], .20, "77736a", PAINT, 10, taper=[1., .8, .55])
    for y in (h - .9, h - .05):
        p.bar((.12, 4.2, .12), STEEL[0], PAINT, (.1, y, .15), rot(Z, math.pi / 2), .01)
    for j in range(2):
        for k in range(6):
            if r.random() < .15:
                continue
            x, y = -1.75 + k * .7 + .1, h - .9 + j * .85
            hang = r.random() < .2
            t = rot(X, .45 + (1. if hang else 0)) @ rot(Y, r.normal() * .1)
            p.lathe([(0, -.05), (.16, -.02), (.27, .22), (.28, .26), (.25, .25), (.14, .03), (0, .02)], "6d706c", PAINT, 12, (x, y - (.35 if hang else 0), .32), t @ rot(X, math.pi / 2))
    for y in np.arange(1.5, h - 1, .42):
        p.tube([(-.22, y, 0), (.22, y, 0)], .014, STEEL[1], IRON, 4)
    return p


def pits(seed, w=19., h=4.6, d=7.):
    """Three pit garages with the gang living in them. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    p.bar((w + .4, 3.2, d + .4), CONCRETE[1], STONE, (0, -1.56, 0), None, .05)
    box(p, w, h, .3, CONCRETE[0], STONE, (0, 0, -d / 2 + .15))
    for k in range(4):
        x = -w / 2 + .25 + k * (w - .5) / 3
        p.bar((.5, h, d), CONCRETE[k % 3], STONE, (x, h / 2, 0), None, .04)
    p.bar((w + .6, .4, d + 1.4), CONCRETE[2], STONE, (0, h + .1, .4), None, .05)
    for k in range(3):
        L = (w - .5) / 3; x = -w / 2 + .25 + (k + .5) * L
        drop = [3.2, .7, 1.9][k]
        for i in range(int(drop / .17)):
            box(p, L - .6, .15, .05, [RED, BLUE, "4a4d49"][k], PAINT, (x, h - .35 - i * .17, d / 2 - .2 + .012 * (i % 2)), rot(Z, .01 * (k - 1) + r.normal() * .003), .004)
        box(p, L, .8, .14, BLACK, PAINT, (x, h - .25, d / 2 + .2), None, .01)
        words(p, "PIT %d" % (k + 1), .55, .03, YELLOW, PAINT, (x - .6, h - .12, d / 2 + .36), None, ())
        box(p, L - .5, .06, d - .5, "1c1a18", RUBBER, (x, .0, 0))
        box(p, 1.8, .85, .7, STEEL[k], PAINT, (x - 1.4, .05, -d / 2 + .7), None, .02)
        for i in range(5):
            tyre(p, (x + 1.6 + .1 * r.normal(), .14 + i * .22, -d / 2 + .9), rot(Y, r.random() * 6), .33, .21)
        for i in range(4):
            a = np.array([x + r.uniform(-1.8, 1.8), h - .1, r.uniform(-1, 2.)]); links(p, a, a - [0, r.uniform(.6, 1.6), 0], .09)
    for k in range(13):
        x = r.uniform(-.48, .48) * w; spike(p, (x, h + .3, d / 2 + .9), (x + r.normal() * .2, h + 1. + .5 * r.random(), d / 2 + 1.5), .04)
    # the back: doors, slit windows, pipes, and what the gang has to say
    for k in range(6):
        x = -w / 2 + 1.6 + k * (w - 3.2) / 5
        p.bar((.34, h, .28), CONCRETE[(k + 1) % 3], STONE, (x - 1.5, h / 2, -d / 2 - .1), None, .03)
        if k in (1, 4):
            box(p, 1.1, 2.2, .08, [RED, "4a4d49"][k % 2], PAINT, (x, 0, -d / 2 - .04), rot(Y, .0), .01); box(p, 1.3, .12, .2, STEEL[0], IRON, (x, 2.24, -d / 2 - .06))
        else:
            box(p, 2., .62, .08, BLACK, RUBBER, (x, 3.1, -d / 2 - .03)); box(p, 2.2, .10, .24, CONCRETE[2], STONE, (x, 3.0, -d / 2 - .1))
            for q in range(5):
                p.tube([(x - .8 + q * .4, 3.1, -d / 2 - .09), (x - .8 + q * .4, 3.72, -d / 2 - .09)], .018, STEEL[1], IRON, 4)
    for x in (-w / 2 + .5, 2.2, w / 2 - 1.):
        p.tube([(x, h, -d / 2 - .2), (x, .3, -d / 2 - .2), (x + .1, .1, -d / 2 - .5)], .06, STEEL[2], IRON, 7)
    for k in range(4):
        p.sheet(1.8, r.uniform(1.4, 2.2), SHEETS[r.integers(7)], PAINT, (-5.6 + k * 1.7, .0, -d / 2 - .35 - .1 * (k % 2)), BACK @ rot(X, -.12) @ rot(Z, r.normal() * .06), pitch=.24, fine=3, rise=.25)
    words(p, "LOSERS FEED THE FIRE", .62, .012, CREAM, PAINT, (1.2, 1.7, -d / 2 - .27), BACK @ rot(Z, .02), ())
    p.sheet(3.2, 2.1, SHEETS[2], PAINT, (w / 2 - 2., h + .3, d / 2 - 1.), rot(X, -.3), pitch=.24, fine=3, rise=.25)
    rag(p, (-w / 2 + 2.4, h + .1, d / 2 + 1.14), 1.6, 2.9, RED, None, seed, .3)
    return p


def colours(seed, h=6.2, checked=True):
    """The chequered flag, and the gang's, on a pole of pipe."""
    p = Piece(seed)
    r = p.rng
    p.tube([(0, -.4, 0), (0, h, 0)], .045, STEEL[0], IRON, 7)
    tyre(p, (0, .1, 0), None, .36, .22)
    n, m = 12, 8
    at = lambda i, j: np.array([.05 + i * 2.1 / n, h - .1 - j * 1.35 / m - .10 * (i / n) ** 2, .16 * math.sin(i * .8 + seed) * (i / n) + .05 * math.sin(j * .9 + i * .5)])
    for i in range(n):
        for j in range(m):
            if i > n - 3 and r.random() < .35:
                continue
            q = [at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)]
            tone = (CREAM if (i // 2 + j // 2) % 2 else BLACK) if checked else RED
            p.add(q, [[0, 2, 1], [0, 3, 2]], [(i * .17, j * .17), (i * .17 + .17, j * .17), (i * .17 + .17, j * .17 + .17), (i * .17, j * .17 + .17)], tone, CLOTH)
            p.add(np.array(q) + [0, 0, -.006], [[0, 1, 2], [0, 2, 3]], [(i * .17, j * .17), (i * .17 + .17, j * .17), (i * .17 + .17, j * .17 + .17), (i * .17, j * .17 + .17)], tone, CLOTH)
    p.put(man(seed % 5 + 1, .0125), (0, h + .12, 0), None, 1.3)
    return p


def tally(seed, w=7., h=4.2):
    """The board that says who is still racing."""
    p = Piece(seed)
    r = p.rng
    for x in (-w / 2 + .5, w / 2 - .5):
        p.bar((.24, h + 3.8, .24), STEEL[0], PAINT, (x, (h + 2.4) / 2 - .7, -.2), None, .02)
        p.tube([(x, 2.6, -.3), (x, -.1, -2.2)], .06, STEEL[1], IRON, 6)
    box(p, w, h, .16, BLACK, PAINT, (0, 2.2, 0), None, .02)
    words(p, "ALIVE", .62, .02, CREAM, PAINT, (-w / 4, 2.2 + h - .85, .10)); words(p, "DEAD", .62, .02, RED, PAINT, (w / 4, 2.2 + h - .85, .10))
    plain(p, [(np.array([0, 2.2 + h / 2, .10]), (.06, h - .5, .02), 0), (np.array([0, 2.2 + h - 1.05, .10]), (w - .5, .05, .02), 0)], CREAM, PAINT)
    for side, n in ((-1, 7), (1, 31)):
        for k in range(n):
            g, i = divmod(k, 5)
            x = side * w / 4 + (-1.25 + (g % 3) * 1.05) ; y = 2.2 + h - 1.7 - (g // 3) * .85
            tone = CREAM if side < 0 else RED
            if i < 4:
                flat(p, (.05, .55, .015), tone, (x + i * .17, y, .10), rot(Z, r.normal() * .06))
            else:
                flat(p, (.05, .85, .015), tone, (x + .25, y, .112), rot(Z, 1.0 + r.normal() * .05))
    for k in range(6):
        p.put(man(seed + k, .0135), (-w / 2 + .6 + k * (w - 1.2) / 5, 2.2 + h + .22, 0), rot(Y, r.normal() * .4), 1.5)
    return p


RACE = {
    "seats_a": lambda: grandstand(4), "seats_b": lambda: grandstand(5), "seats_c": lambda: grandstand(6), "seats_d": lambda: grandstand(7),
    "gantry": lambda: gantry(3), "arch": lambda: arch(3), "ramp": lambda: ramp(4), "stack_a": lambda: stack(4), "stack_b": lambda: stack(5),
    "barrier_a": lambda: barrier(3), "barrier_b": lambda: barrier(4, hurt=True), "tower": lambda: tower(6), "mast": lambda: mast(7), "pits": lambda: pits(8),
    "flag_a": lambda: colours(3), "flag_b": lambda: colours(4, checked=False), "tally": lambda: tally(5),
}

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in RACE.items()})
