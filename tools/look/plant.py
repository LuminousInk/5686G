"""Poseidon Refinery, the Ordo Machina's cathedral: plant.glb. python3 tools/look/plant.py <plant.glb>
The halls, tanks, stacks and pumps keep the sizes that interiors/plant_layout.gd gives them. See scrap.py for the tools."""
import math
import sys

import numpy as np

from dome import plain
from scrap import (BONE, CLOTH, IRON, PAINT, RUBBER, SACK, STONE, WIRE, X, Y, Z, aim, blend, carve, drums, ell, fire_drum, limb, rag, rot, rubble, save, tyre, words)
from span import flat, heads
from things import Piece, box

WALL = ["8a7864", "7d6c5a", "94826c"]
TRIM = "a3937a"
STEEL = ["4b4740", "56504a", "403c37"]
RUST = ["6a4632", "5b4032", "7a4a30"]
RED = "7e1f1b"
CREAM = "b9a988"
DARK = "141513"
BRASS = "8a7440"


def ring(p, at, r, w, tone, kind=IRON, seg=20, turn=None):
    p.lathe([(r - w, -w), (r + w, -w), (r + w, w), (r - w, w), (r - w, -w)], tone, kind, seg, at, turn)


def upright(p, *a, **k):
    """A turned wall whose streaks run down it, not round it."""
    p.lathe(*a, **k); p.t[-1] = p.t[-1][:, ::-1].copy()


def ladder(p, x, z, y0, y1, turn, w=.42, cage=True):
    """Rungs and hoops up a wall or a stack. x and z are where its middle stands, before the turn."""
    at = lambda a, b, c: turn @ np.array([a, b, c])
    for s in (-1, 1):
        p.tube([at(x + s * w / 2, y0, z), at(x + s * w / 2, y1, z)], .025, STEEL[0], IRON, 5)
    for y in np.arange(y0 + .3, y1, .6):
        flat(p, (.03, w, .03), STEEL[1], at(x, y, z), turn @ rot(Z, math.pi / 2), IRON)
    if cage:
        for y in np.arange(y0 + 2.4, y1, 1.8):
            p.tube([at(x + .36 * math.cos(a), y, z + .08 + .55 * math.sin(a)) for a in np.linspace(0, math.pi, 8)], .016, STEEL[0], IRON, 4)
        for a in (.5, 1.57, 2.64):
            p.tube([at(x + .36 * math.cos(a), y0 + 2.4, z + .08 + .55 * math.sin(a)), at(x + .36 * math.cos(a), y1, z + .08 + .55 * math.sin(a))], .012, STEEL[0], IRON, 4)


def deck(p, y, r0, r1, rail=True):
    """A ring of grating round a stack, with a handrail."""
    p.lathe([(r0, y), (r1, y), (r1, y + .10), (r0, y + .10), (r0, y)], RUST[1], IRON, 24)
    n = 12
    for i in range(n):
        a = i * 2 * math.pi / n; c, s = math.cos(a), math.sin(a)
        p.tube([(r0 * c, y - .8, r0 * s), (r1 * c, y, r1 * s)], .04, STEEL[0], IRON, 4)
        if rail:
            p.tube([(r1 * c, y, r1 * s), (r1 * c, y + 1.1, r1 * s)], .03, RUST[2], IRON, 4)
    if rail:
        for h in (.6, 1.1):
            p.tube([(r1 * math.cos(a), y + h, r1 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 25)[:-1]], .028, RUST[2], IRON, 4, closed=True)


def chimney(p, base, h, r, lit=False):
    """A banded stack of riveted plate. base is where it stands."""
    n = 14
    for i in range(n):
        y0, y1 = base + h * i / n, base + h * (i + 1) / n
        tone = RUST[i % 3] if i < n / 2 else (RED if i % 2 else CREAM)
        a, b = [r * (1 - .16 * k / n) for k in (i, i + 1)]
        upright(p, [(a, y0), (b, y1)], tone, PAINT if i >= n / 2 else IRON, 26)
        ring(p, (0, y1, 0), b + .01, .035, STEEL[0], IRON, 26)
    top = base + h
    b = r * .84
    p.lathe([(b, top), (b * 1.16, top + .5), (b * 1.16, top + .8), (b * .98, top + .8), (b * .9, top - 1.5), (0, top - 1.5)], STEEL[2], IRON, 26)
    for k in (.47, .93):
        deck(p, base + h * k, r * (1 - .16 * k), r * (1 - .16 * k) + 1.)
    ladder(p, 0, r + .10, base + .3, top - .5, rot(Y, math.pi * .25), cage=h > 10)
    if lit:		# a ring of burners
        for a in np.linspace(0, 2 * math.pi, 9)[:-1]:
            p.tube([(b * .8 * math.cos(a), top - 1., b * .8 * math.sin(a)), (b * .8 * math.cos(a), top + 1.3, b * .8 * math.sin(a))], .07, "2a2623", IRON, 6)


def arch_window(p, t, x, y, e, w, h, r):
    """A tall round-headed window of steel sash. t turns it to its wall, e is the wall's face."""
    R = w / 2
    spring = h - R
    at = lambda a, b, c: t @ np.array([x + a, y + b, e + c])
    out = [(-R, 0), (R, 0)] + [(R * math.cos(k), spring + R * math.sin(k)) for k in np.linspace(0, math.pi, 13)]
    V = [at(a, b, -.02) for a, b in out]
    p.add(V, [[0, i, i + 1] for i in range(1, len(out) - 1)], out, DARK, RUBBER)
    # a moulded surround
    edge = [(-R - .14, 0)] + [((R + .14) * math.cos(k), spring + (R + .14) * math.sin(k)) for k in np.linspace(math.pi, 0, 13)] + [(R + .14, 0)]
    for a, b in zip(edge[:-1], edge[1:]):
        L = math.hypot(b[0] - a[0], b[1] - a[1]); q = math.atan2(-(b[0] - a[0]), b[1] - a[1])
        flat(p, (.28, L + .06, .26), TRIM, at((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, .04), t @ rot(Z, q), STONE)
    p.bar((w + .7, .24, .42), TRIM, STONE, at(0, -.10, .08), t, .04)
    nx = 4
    for i in range(nx + 1):
        a = -R + w * i / nx
        top = spring + math.sqrt(max(R * R - a * a, 0))
        flat(p, (.055, top, .05), RUST[0], at(a, top / 2, .03), t, IRON)
    ny = int(h / .72)
    for j in range(ny):
        b = h * j / ny
        half = R if b < spring else math.sqrt(max(R * R - (b - spring) ** 2, 0))
        flat(p, (.045, 2 * half, .05), RUST[0], at(0, b, .03), t @ rot(Z, math.pi / 2), IRON)
        for i in range(nx):
            a = -R + w * (i + .5) / nx
            if b + h / ny < spring and r.random() < .42:
                box(p, w / nx - .05, h / ny - .05, .01, ["7a3a2c", "8a6a3a", "5d6a5e", "6d7f7a"][int(r.integers(0, 4))], PAINT, at(a, b + .02, .015), t, .001)


def hall(seed, h, W=15.9, D=11.6):
    """A cracking hall: tall ribs, two tiers of round-headed windows, a door for engines. Front to +z. Its floor is 3 m in the ground."""
    p = Piece(seed)
    r = p.rng
    a, b = W / 2, D / 2
    p.bar((W - .5, h + 5.3, D - .5), WALL[seed % 3], STONE, (0, h / 2 - 2.65, 0), None, .05)
    p.bar((W, 6.1, D), WALL[1], STONE, (0, -2.0, 0), None, .08)		# plinth, a metre of it over the ground
    for y, d, k in ((h - 1.5, .0, .5), (h - .55, .28, .55), (h, .12, .35)):
        p.bar((W + d, k, D + d), TRIM, STONE, (0, y + k / 2 - .3, 0), None, .06)
    sides = [(np.eye(3), b, W, 5), (rot(Y, math.pi), b, W, 5), (rot(Y, math.pi / 2), a, D, 3), (rot(Y, -math.pi / 2), a, D, 3)]
    for k, (t, e, L, n) in enumerate(sides):
        w = L / n
        for i in range(n + 1):
            x = np.clip(-L / 2 + i * w, -L / 2 + .42, L / 2 - .42)
            p.bar((.78, h + .4, .55), WALL[2], STONE, t @ np.array([x, h / 2 + .8, e - .20]), t, .06)
            p.bar((.95, .5, .75), TRIM, STONE, t @ np.array([x, h + .75, e - .2]), t, .08)
            p.bar((.5, .8, .4), TRIM, STONE, t @ np.array([x, h + 1.3, e - .2]), t, .12)
        tall = (h - 3.4) if h < 12 else (h - 4.4) / 2
        for i in range(n):
            x = -L / 2 + (i + .5) * w
            if k == 0 and i == n // 2:		# the engine door, and its cog
                box(p, 2.5, 3.6, .1, DARK, RUBBER, t @ np.array([x, .6, e - .24]), t)
                for s in (-1, 1):
                    q = t @ rot(Y, s * -.5) if s > 0 else t
                    c = t @ np.array([x + s * .63 + (.1 if s > 0 else 0), .62, e - .12 + (.3 if s > 0 else 0)])
                    box(p, 1.24, 3.5, .09, STEEL[1], PAINT, c, q)
                    for y in (.5, 1.7, 2.9):
                        flat(p, (.10, 1.16, .05), RUST[0], c + q @ np.array([0, y, .07]), q @ rot(Z, math.pi / 2), IRON)
                p.bar((3.3, .45, .55), TRIM, STONE, t @ np.array([x, 4.35, e - .1]), t, .05)
                cog(p, t @ np.array([x, 5.6 if h > 11 else 5.35, e - .02]), .95 if h > 11 else .7, t)
                if h > 15:
                    arch_window(p, t, x, 2.3 + tall + 1.1, e - .20, min(w - 1.25, 2.1), tall - .6, r)
                continue
            arch_window(p, t, x, 1.7, e - .20, min(w - 1.25, 2.1), tall, r)
            if h >= 12:
                arch_window(p, t, x, 2.3 + tall + .6, e - .20, min(w - 1.25, 2.1), tall - .5, r)
        for q in range(4):
            x = r.uniform(-.45, .45) * L; L2 = r.uniform(1., h * .4); plain(p, [(t @ np.array([x, h - 1.2 - L2 / 2, e - .235]), tuple(np.abs(t @ np.array([r.uniform(.15, .6), 0, .012])) + [0, L2, 0]), 0)], ["4b3f33", "5d3c28"][q % 2], STONE)
    box(p, W - .6, .06, D - .6, "3b3731", PAINT, (0, h + .05, 0))
    return p


def cog(p, at, R, turn, tone=BRASS):
    """The order's sign: a gear with an eye of glass."""
    q = Piece(3)
    n = 14
    q.lathe([(R * .60, 0), (R * .86, 0), (R * .86, .10), (R * .60, .10), (R * .60, 0)], tone, PAINT, 42, (0, 0, 0), rot(X, math.pi / 2))
    for i in range(n):
        a = i * 2 * math.pi / n; q.bar((R * .17, R * .17, .10), tone, PAINT, (R * .93 * math.cos(a), R * .93 * math.sin(a), .05), rot(Z, a), .012)
    for i in range(6):
        a = i * math.pi / 3; q.bar((R * .46, R * .08, .06), tone, PAINT, (R * .40 * math.cos(a), R * .40 * math.sin(a), .05), rot(Z, a), .008)
    q.lathe([(0, .14), (R * .13, .12), (R * .19, .06), (R * .20, 0)], "7a2f24", PAINT, 20, (0, 0, .02), rot(X, math.pi / 2))
    p.put(q, at, turn)


def works(seed, h, kind):
    p = hall(seed, h)
    if kind == "water":
        y = h + 12.
        R = 5.
        for i in range(7):
            upright(p, [(R, y + .2 + i * 8 / 7), (R, y + .2 + (i + 1) * 8 / 7)], ["796c56", "6f634f", "83765e"][i % 3], PAINT, 40); ring(p, (0, y + .2 + i * 8 / 7, 0), R, .05, RUST[0], IRON, 40)
        p.lathe([(R + .3, y + 8.2), (R + .3, y + 8.35), (2.6, y + 9.5), (.5, y + 10.2), (.5, y + 10.7), (0, y + 10.75)], STEEL[0], PAINT, 40)
        p.lathe([(0, y - .9), (1.4, y - .75), (3.6, y - .3), (R, y + .2)], RUST[0], IRON, 40)
        p.lathe([(R, y + 1.35), (6.45, y + 1.35), (6.45, y + 1.5), (R, y + 1.5)], RUST[1], IRON, 40)
        for i in range(24):
            a = i * math.pi / 12; c, s = math.cos(a) * 6.34, math.sin(a) * 6.34; p.tube([(c, y + 1.5, s), (c, y + 2.6, s)], .04, RED, PAINT, 4)
        for k in (2.05, 2.6):
            p.tube([(6.34 * math.cos(a), y + k, 6.34 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 41)[:-1]], .04, RED, PAINT, 5, closed=True)
        leg = lambda i, f: np.array([math.sin(i * math.pi / 4) * (5.1 - .75 * f), h + (y - h) * f, math.cos(i * math.pi / 4) * (5.1 - .75 * f)])
        for i in range(8):
            p.tube([leg(i, 0), leg(i, 1)], .21, STEEL[0], IRON, 8)
            for f0, f1 in ((0, .5), (.5, 1)):
                p.tube([leg(i, f0), leg(i + 1, f1)], .05, RUST[0], IRON, 4); p.tube([leg(i, f1), leg(i + 1, f0)], .05, RUST[0], IRON, 4)
            for f in (.5, 1):
                p.tube([leg(i, f), leg(i + 1, f)], .13, STEEL[0], IRON, 6)
        p.tube([(0, h, 0), (0, y - .8, 0)], .45, RUST[0], IRON, 14)
        for yaw in (.48, math.pi + .48):
            t = rot(Y, yaw); c = t @ np.array([0, y + 3.66, 6.45])
            box(p, 14.6, 3.05, .16, STEEL[2], PAINT, c - [0, 1.52, 0], t)
            words(p, "POSEIDON", 2.1, .12, RED, PAINT, c + t @ np.array([0, -.05, .12]), t, (5,) if yaw < 1 else ())
            for s in (-1, 1):
                p.tube([c + t @ np.array([s * 6.2, -1.4, -.1]), t @ np.array([s * 3.6, 0, 3.2]) + [0, y + 2., 0]], .09, STEEL[0], IRON, 5)
    elif kind == "spheres":
        for s in (-3.7, 3.7):
            R = 3.33
            for k in range(8):
                a0, a1 = k * math.pi / 4, (k + 1) * math.pi / 4
            p.lathe([(R * math.sin(k), h + 4 - R * math.cos(k)) for k in np.linspace(0, math.pi, 19)], "7a3327", PAINT, 36, (s, 0, 0))
            for k in (math.pi * .33, math.pi * .5, math.pi * .67):
                ring(p, (s, h + 4 - R * math.cos(k), 0), R * math.sin(k) + .01, .04, RUST[0], IRON, 36)
            for i in range(8):
                a = i * math.pi / 4; c, q = math.cos(a) * R * .97, math.sin(a) * R * .97
                p.tube([(s + c, h, q), (s + c, h + 4, q)], .14, STEEL[0], IRON, 7)
                a2 = a + math.pi / 4; p.tube([(s + c, h + .3, q), (s + math.cos(a2) * R * .97, h + 3., math.sin(a2) * R * .97)], .035, RUST[0], IRON, 4)
            p.lathe([(.64, h + 7.2), (.64, h + 7.7), (0, h + 7.75)], STEEL[1], IRON, 16, (s, 0, 0))
        p.tube([(-3.7, h + 7.6, 0), (-3.7, h + 8.3, 0), (-3.2, h + 8.6, 0), (3.2, h + 8.6, 0), (3.7, h + 8.3, 0), (3.7, h + 7.6, 0)], .16, RUST[2], IRON, 8)
    else:
        chimney(p, h, kind, 1.7)
        for s in (-1, 1):
            p.lathe([(0, h), (1.05, h), (1.05, h + 2.2), (.7, h + 2.7), (0, h + 2.8)], STEEL[1], PAINT, 20, (s * 5.1, 0, -1.6)); p.tube([(s * 5.1, h + 2.6, -1.6), (s * 5.1, h + 3.4, -1.6), (s * 3.4, h + 3.9, -1.), (s * 1.4, h + 3.9, 0)], .30, RUST[2], IRON, 10)
    if seed == 1:		# the three great pipes at the east end
        for i in range(3):
            z = -3.5 + i * 3.46
            p.tube([(9.45, -2., z), (9.45, h + 1.5, z)] + [(9.45 - 1.2 + 1.2 * math.cos(k), h + 1.5 + 1.2 * math.sin(k), z) for k in np.linspace(.3, math.pi / 2, 5)] + [(6., h + 2.7, z)], .58, ["4f5f58", "56665f", "48564f"][i], PAINT, 16)
            for y in np.arange(1., h, 3.6):
                ring(p, (9.45, y, z), .66, .07, RUST[0], IRON, 18)
    return p


def flare(seed, h):
    p = Piece(seed)
    chimney(p, -3., h + 2., 2.15, True)
    for a in (0, 2.09, 4.19):
        c, s = math.cos(a), math.sin(a); p.bar((1.4, 1.2, .5), WALL[1], STONE, (c * 2.3, .2, s * 2.3), rot(Y, -a), .08)
    return p


def catwalk(seed, L=73.):
    """The long way between halls: a deck in two trusses on its legs, with three mains over it. Deck at y 1, origin at the slot."""
    p = Piece(seed)
    r = p.rng
    n = int(L / 6)
    for i in range(int(L / .5)):
        if r.random() > .05:
            flat(p, (.46, .05, 3.5), RUST[i % 3], (-L / 2 + .25 + i * .5, 1., 0), np.eye(3), IRON)
    for s in (-1, 1):
        z = s * 1.8
        for y, w in ((.45, .5), (1.02, .16), (4., .28)):
            flat(p, (w, L, .2), STEEL[0] if y < 1 else RUST[0], (0, y, z), rot(Z, math.pi / 2), IRON)
        for i in range(n + 1):
            x = -36 + i * 6
            flat(p, (.24, 3.3, .24), RUST[2], (x, 2.5, z), np.eye(3), IRON)
            if x < 36:
                for a, b in (((x, 1.1), (x + 3, 4.)), ((x + 3, 4.), (x + 6, 1.1))):
                    flat(p, (.14, math.hypot(b[0] - a[0], b[1] - a[1]), .08), RUST[1], ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, z), rot(Z, math.atan2(a[0] - b[0], b[1] - a[1])), IRON)
            if i % 2 == 0:
                flat(p, (.32, 14., .32), STEEL[2], (x, -6.5, z), np.eye(3), IRON); p.bar((.9, 1.2, .9), WALL[1], STONE, (x, -8., z), None, .08)
        p.tube([(-36, 2.1, z * .97), (36, 2.1, z * .97)], .035, RUST[2], IRON, 5)
    for i in range(0, n + 1, 2):		# sway bracing between legs, and bridges for the mains
        x = -36 + i * 6
        for a, b in ((-1.8, 1.8), (1.8, -1.8)):
            p.tube([(x, -6.5, a), (x, .3, b)], .05, RUST[0], IRON, 4)
        flat(p, (.2, 3.8, .2), STEEL[0], (x, 4.15, 0), rot(X, math.pi / 2), IRON)
    for k, z in enumerate((-1., 0., 1.)):
        p.tube([(-36.2, 4.65, z), (36.2, 4.65, z)], .36, ["4f5f58", "6a4632", "56665f"][k], PAINT, 14)
        for x in np.arange(-33, 36, 9.):
            ring(p, (x, 4.65, z), .42, .05, RUST[0], IRON, 14, rot(Z, math.pi / 2))
    return p


def jack(seed):
    """A pumpjack without its beam: skid, post, gearbox, cranks and the head of the well. The beam turns at y 6.2, its horsehead to -x."""
    p = Piece(seed)
    r = p.rng
    for s in (-1, 1):
        for y in (-.02, .42):
            box(p, 8.6, .06, .30, RUST[1], IRON, (.4, y, s * .62))
        box(p, 8.6, .44, .05, RUST[0], IRON, (.4, 0, s * .62))
    for x in np.arange(-3.4, 4.6, 1.3):
        box(p, .16, .38, 1.24, RUST[0], IRON, (x, .03, 0))
    box(p, 9.4, 1.6, 2.5, WALL[1], STONE, (.3, -1.62, 0), None, .06)
    for s in (-1, 1):		# the post: four legs to one bearing
        p.bar((.20, 6.15, .16), RUST[2], PAINT, (-.75, 3.25, s * .52), rot(Z, -.235) @ rot(X, s * .13), .02); p.bar((.20, 6.15, .16), RUST[2], PAINT, (.75, 3.25, s * .52), rot(Z, .235) @ rot(X, s * .13), .02)
        for y, w in ((1.7, 2.1), (3.5, 1.3)):
            box(p, w, .12, .10, RUST[1], IRON, (0, y, s * (.78 - y * .09)))
    ladder(p, .0, .0, .5, 5.6, np.eye(3), .34, False)
    box(p, .8, .28, .9, STEEL[0], PAINT, (0, 6.05, 0), None, .03); p.lathe([(0, -.5), (.16, -.5), (.16, .5), (0, .5)], STEEL[2], IRON, 14, (0, 6.38, 0), rot(X, math.pi / 2))
    # gearbox, cranks, weights, motor
    box(p, 1.3, 1.5, .78, "5a5a44", PAINT, (3.1, .48, 0), None, .08); k = .9 + seed * .7
    for s in (-1, 1):
        t = rot(Z, k); c = np.array([3.2, 1.65, s * .58])
        p.bar((1.9, .28, .14), STEEL[1], PAINT, c + t @ np.array([.55, 0, 0]), t, .03); p.bar((.8, 1.15, .22), "7a5a26", PAINT, c + t @ np.array([-.62, 0, 0]), t, .12)
        pin = c + t @ np.array([1.2, 0, s * .12]); p.tube([pin, (4.45, 6.1, s * .62)], .07, RUST[2], IRON, 6)
    p.lathe([(0, -.45), (.34, -.45), (.36, -.3), (.36, .3), (.34, .45), (0, .45)], "4f5f58", PAINT, 18, (4.5, .86, 0), rot(X, math.pi / 2)); p.lathe([(0, -.05), (.52, -.05), (.52, .05), (0, .05)], STEEL[2], IRON, 24, (4.0, 1.1, .56), rot(X, math.pi / 2))
    # the head of the well, and its rod
    p.lathe([(0, 0), (.24, 0), (.24, .7), (.32, .7), (.32, .8), (.17, .8), (.17, 1.5), (.25, 1.5), (.25, 1.6), (.10, 1.6), (.10, 2.1), (.035, 2.15), (.035, 3.2), (0, 3.2)], RUST[0], IRON, 14, (-4.92, 0, 0)); p.tube([(-4.92, 1.1, 0), (-4.92, 1.1, 1.2), (-4.92, .2, 1.6)], .09, RUST[1], IRON, 7)
    p.tube([(-4.70, 1.1, .28), (-4.70, 1.1, .5)], .03, RUST[0], IRON, 5); p.tube([(-4.70 + .17 * math.cos(a), 1.1 + .17 * math.sin(a), .5) for a in np.linspace(0, 2 * math.pi, 13)[:-1]], .02, RED, PAINT, 5, closed=True)
    return p


def beam(seed, tilt=0.):
    """The walking beam, ten metres, its bearing at the slot's middle. Horsehead to -x, bridle down to the rod."""
    p = Piece(seed)
    q = rot(Z, tilt)
    c = np.array([0, .5, 0])
    for y in (-.3, .3):
        p.bar((8.8, .09, .46), RUST[2], PAINT, c + q @ np.array([.2, y, 0]), q, .01)
    p.bar((8.8, .55, .07), RUST[0], PAINT, c + q @ np.array([.2, 0, 0]), q, .01)
    for x in np.arange(-3.6, 4.4, 1.3):
        for s in (-1, 1):
            p.bar((.05, .52, .19), RUST[1], IRON, c + q @ np.array([x, 0, s * .13]), q, .004)
    # horsehead: a curved face on side plates
    R = 4.9
    arc = np.linspace(-.30, .27, 9)
    out = [(-R * math.cos(a), R * math.sin(a)) for a in arc]
    inn = [(-4.05, 1.0), (-4.05, -1.1)]
    poly = out + inn
    for s in (-1, 1):
        V = [c + q @ np.array([x, y, s * .26]) for x, y in poly]; m = len(poly); V.append(np.mean(V, 0)); F = [[i, (i + 1) % m, m][::-s] for i in range(m)]
        p.add(V, F, poly + [tuple(np.mean(poly, 0))], RED, PAINT)
    for a, b in zip(out[:-1], out[1:]):
        L = math.hypot(b[0] - a[0], b[1] - a[1]); p.bar((.06, L + .02, .60), RUST[1], IRON, c + q @ np.array([(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0]), q @ rot(Z, math.atan2(a[0] - b[0], b[1] - a[1])), .004)
    box(p, .5, .8, 1.5, STEEL[1], PAINT, c + q @ np.array([4.4, -.4, 0]), q, .04)
    for s in (-1, 1):
        p.tube([c + q @ np.array([-4.94, 0, s * .16]), (-4.93, -2.6, s * .16)], .022, "2a2623", WIRE, 5)
    box(p, .12, .10, .5, STEEL[0], IRON, (-4.93, -2.72, 0)); p.tube([(-4.93, -2.7, 0), (-4.93, -3.3, 0)], .035, STEEL[0], IRON, 6)
    return p


def tank(seed):
    """A field tank of bolted plate under a shallow cone, with its stair."""
    p = Piece(seed)
    R = 2.95
    for i in range(3):
        upright(p, [(R, -1. + i * 2.13), (R, -1. + (i + 1) * 2.13)], ["938568", "877a5e", "9c8e70"][i], PAINT, 36, dent=.01); ring(p, (0, -1. + i * 2.13, 0), R, .045, RUST[0], IRON, 36)
    p.lathe([(R + .08, 5.35), (R + .08, 5.45), (1.5, 6.1), (.5, 6.5), (.5, 6.9), (0, 6.95)], RUST[2], PAINT, 36)
    for i in range(12):
        a = i * math.pi / 6; flat(p, (.05, 6.2, .05), RUST[0], (R * math.cos(a), 2.3, R * math.sin(a)), rot(Y, -a), IRON)
    n = 16		# steps round the side
    for i in range(n):
        a = .2 + i * .085; y = .3 + i * .33; p.bar((.72, .05, .28), RUST[1], IRON, ((R + .36) * math.cos(a), y, (R + .36) * math.sin(a)), rot(Y, -a), .004)
        if i % 3 == 0:
            p.tube([((R + .70) * math.cos(a), y, (R + .70) * math.sin(a)), ((R + .70) * math.cos(a), y + 1., (R + .70) * math.sin(a))], .025, RUST[2], IRON, 4)
    p.tube([((R + .70) * math.cos(.2 + i * .085), 1.3 + i * .33, (R + .70) * math.sin(.2 + i * .085)) for i in range(n)], .025, RUST[2], IRON, 5)
    p.tube([(0, .5, R), (0, .5, R + .7), (0, -.4, R + 1.)], .14, RUST[0], IRON, 9); ring(p, (0, .5, R + .3), .2, .05, RUST[0], IRON, 12, rot(X, math.pi / 2))
    return p


def tanker(seed):
    """A road tanker on its side, half sunk. Long side on x, cab to +x."""
    p = Piece(seed)
    r = p.rng
    q = Piece(seed + 1)
    R = 1.22
    c = 1.15
    prof = [(0, -6.2), (.6, -6.15), (1.05, -5.95), (R, -5.6), (R, 2.0), (1.05, 2.35), (.6, 2.55), (0, 2.6)]
    q.lathe(prof, "9a8e78", PAINT, 32, (0, c, 0), rot(Z, -math.pi / 2), dent=.02)
    for x in np.arange(-5.4, 2., 1.2):
        ring(q, (x, c, 0), R + .01, .04, RUST[0], IRON, 30, rot(Z, math.pi / 2))
    words(q, "POSEIDON", .62, .02, RED, PAINT, (-1.8, c + .1, R), np.eye(3), (2, 6)); box(q, 7.2, .10, .6, STEEL[0], IRON, (-1.8, c + R - .02, 0))
    for x in (-3.6, -1.6, .4):
        q.lathe([(.34, 0), (.34, .18), (.28, .22), (0, .22)], STEEL[1], PAINT, 16, (x, c + R + .04, 0))
    for s in (-1, 1):
        box(q, 8.4, .22, .10, STEEL[2], IRON, (-1.7, -.28, s * .48))
    for x in (-5., -3.9):
        q.tube([(x, -.45, -1.15), (x, -.45, 1.15)], .09, STEEL[2], IRON, 8)
        for s in (-1, 1):
            tyre(q, (x, -.45, s * 1.02), rot(X, math.pi / 2), .50, .30)
    # the tractor: nose, cab, tanks
    box(q, 4.4, .24, .9, STEEL[2], IRON, (4.2, -.28, 0)); q.bar((1.7, 1.8, 2.2), RED, PAINT, (3.9, 1.0, 0), None, .22); q.bar((1.5, 1.05, 1.5), RED, PAINT, (5.5, .55, 0), None, .20); q.bar((.12, .95, 1.1), STEEL[1], IRON, (6.28, .55, 0), None, .03)
    for s in (-1, 1):
        box(q, .9, .62, .03, DARK, RUBBER, (3.95, 1.08, s * 1.10)); q.lathe([(0, .05), (.13, .04), (.15, 0)], BONE and "b9ad8c", PAINT, 14, (6.25, .5, s * .68), rot(Z, -math.pi / 2)); q.bar((1.4, .3, .45), RED, PAINT, (5.6, .18, s * .9), None, .12)
        for x in (5.6, 3.0):
            tyre(q, (x, -.45, s * 1.0), rot(X, math.pi / 2), .50, .30)
        q.tube([(2.95, .2, s * .95), (2.95, 2.5, s * .95)], .07, STEEL[1], IRON, 8)
    box(q, .04, .62, 1.7, DARK, RUBBER, (4.76, 1.15, 0))
    q.tube([(5.6, -.45, -1.), (5.6, -.45, 1.)], .07, STEEL[2], IRON, 6)
    p.put(q, (0, .42, .9), rot(X, 1.28) @ rot(Z, .015))
    return p


def odessa(seed):
    """High Priestess Odessa: oil-stained crimson, a welding visor pushed down, a harness of rods and a hoop of cogs behind her head. Faces -Z, 1.8 m."""
    p = Piece(seed)
    squash = np.diag([1., 1., .80])
    fold = lambda t, k: k * (.55 * math.sin(6 * t + 1.6) + .45 * math.sin(10 * t + .8 + k * 9) + .30 * math.sin(15 * t + 2))
    ys = np.linspace(0, 1, 15)
    p.lathe([(.36 - .19 * y ** .7, .015 + 1.03 * y) for y in ys], "6e1c18", CLOTH, 72, (0, 0, 0), squash, wave=lambda t, i: fold(t, .055 * (1 - ys[i]) ** .8))
    p.lathe([(.366 - .012 * k, .012 + .065 * k) for k in range(4)], "241713", CLOTH, 72, (0, 0, 0), squash, wave=lambda t, i: fold(t, .055 * (1 - i * .065) ** .8))		# the hem, black with oil
    p.solid(lambda g: blend(ell(g, (0, 1.24, 0), (.180, .24, .122)), ell(g, (0, 1.38, .0), (.205, .09, .112)), .05), (-.26, .96, -.18), (.26, 1.52, .18), .022, "6e1c18", CLOTH)
    # leather apron
    n, m = 6, 22
    u, v = np.meshgrid(np.linspace(-1, 1, n + 1), np.linspace(0, 1, m + 1))
    y = 1.34 - v * .92
    z = -(np.interp(y, [.4, .6, 1.05, 1.2, 1.4], [.262, .222, .150, .150, .126]) + .012) + .022 * u ** 2
    p.add(np.column_stack([(u * (.10 + .07 * v)).ravel(), y.ravel(), z.ravel()]), [[j * (n + 1) + i + k for k in tri] for j in range(m) for i in range(n) for tri in ((0, 1, n + 2), (0, n + 2, n + 1))], np.column_stack([u.ravel() * .1, y.ravel()]), "3a271a", RUBBER)
    cog(p, (0, 1.17, -.168), .085, rot(Y, math.pi))
    # sleeves and gloves: left arm down, right hand raised to bless
    for s, elbow, hand in ((1, (.295, 1.14, .02), (.30, .88, -.10)), (-1, (-.30, 1.16, -.02), (-.24, 1.30, -.27))):
        sh = (.20 * s, 1.385, 0)
        p.solid(lambda g: blend(limb(g, sh, elbow, .076, .070), limb(g, elbow, hand, .066, .082), .03) + .004 * np.sin(g[..., 1] * 70), (min(s * .08, s * .46), .74, -.40), (max(s * .08, s * .46), 1.50, .12), .019, "6e1c18", CLOTH)
        d = np.array(hand) - elbow; d /= np.linalg.norm(d); e = np.array(hand) + d * .09
        p.solid(lambda g: blend(limb(g, hand, e, .040, .036), limb(g, e, e + d * .07 + [0, .02, 0], .030, .016), .015), e - .16, e + .16, .011, "2b2420", RUBBER)
        # harness: a rod and two collars along each arm
        for a, b in ((np.array(sh) + [s * .09, .0, .03], np.array(elbow) + [s * .085, 0, .03]), (np.array(elbow) + [s * .085, 0, .03], np.array(hand) + [s * .08, 0, .03])):
            p.tube([a, b], .012, BRASS, PAINT, 7); p.lathe([(0, 0), (.026, .0), (.026, .05), (0, .05)], STEEL[1], IRON, 10, a - [0, .02, 0])
        p.bar((.10, .035, .20), STEEL[1], PAINT, (s * .215, 1.462, .0), rot(Z, -s * .28), .012)
    # back frame and its halo
    for s in (-1, 1):
        p.tube([(s * .10, 1.02, .145), (s * .10, 1.48, .15), (s * .06, 1.72, .16)], .016, STEEL[1], IRON, 7)
    box(p, .26, .30, .10, STEEL[0], PAINT, (0, 1.10, .17), None, .02)
    h = Piece(4); cog(h, (0, 0, 0), .30, np.eye(3)); p.put(h, (0, 1.70, .17), rot(Y, math.pi))
    # hood
    face = lambda g: ell(g, (0, 1.64, -.012), (.078, .112, .092))
    p.solid(face, (-.1, 1.5, -.14), (.1, 1.78, .1), .012, "8a5a42", SACK, uvs=.02)
    gap = lambda g: ell(g, (0, 1.63, -.14), (.088, .125, .115))
    p.solid(lambda g: carve(blend(ell(g, (0, 1.665, .012), (.112, .135, .122)), limb(g, (0, 1.56, .02), (0, 1.42, .01), .085, .135), .06) + .003 * np.sin(g[..., 0] * 70), gap(g), .010), (-.2, 1.30, -.15), (.2, 1.83, .17), .0135, "5d1815", CLOTH)
    # the visor: a bent plate with one dark glass
    R = .118
    t = np.linspace(-1.15, 1.15, 9); hs = (1.535, 1.60, 1.70, 1.765)
    V = [(R * math.sin(a) * (1. if k in (1, 2) else .93), y, -R * math.cos(a) * (1. if k in (1, 2) else .95) - .012) for k, y in enumerate(hs) for a in t]
    p.add(V, [[k * 9 + i + j for j in tri] for k in range(3) for i in range(8) for tri in ((0, 10, 1), (0, 9, 10))], [(q[0], q[1]) for q in V], "3b3733", PAINT)
    V = [(.121 * math.sin(a), y, -.121 * math.cos(a) - .013) for y in (1.635, 1.685) for a in np.linspace(-.52, .52, 7)]
    p.add(V, [[i + j for j in tri] for i in range(6) for tri in ((0, 8, 1), (0, 7, 8))], [(q[0], q[1]) for q in V], "b98a3c", PAINT)
    for s in (-1, 1):
        p.lathe([(0, .02), (.022, .018), (.026, 0)], BRASS, PAINT, 12, (s * .112, 1.655, -.02), rot(Z, -s * math.pi / 2))
    for s in (-1, 1):
        p.solid(lambda g, s=s: np.maximum(ell(g, (.10 * s, .035, -.25), (.052, .062, .12)), -g[..., 1]), (.10 * s - .07, -.01, -.39), (.10 * s + .07, .11, -.10), .014, "1d1713", RUBBER)
    return p


def altar(seed):
    """An engine for scripture: twelve cylinders on a plinth, organ pipes of exhaust behind it, a great cog over all. Front to +z, 5 m wide."""
    p = Piece(seed)
    r = p.rng
    for i, (w, d) in enumerate(((5.2, 2.9), (4.4, 2.3), (3.5, 1.7))):
        box(p, w, .22, d, WALL[i], STONE, (0, i * .22 - .02, 0), None, .03)
    y = .66
    box(p, 2.5, .42, .74, STEEL[1], PAINT, (0, y, .1), None, .05)
    for s in (-1, 1):
        t = rot(X, s * .62)
        p.bar((2.4, .62, .40), "5a5a44", PAINT, (0, y + .66, .1 + s * .28), t, .04); p.bar((2.44, .16, .46), STEEL[0], PAINT, (0, y + .96, .1 + s * .50), t, .04)
        for i in range(6):
            x = -1. + i * .4
            p.tube([(x, y + .7, .1 + s * .52), (x, y + .62, .1 + s * .78), (x - .1, y + .5, .1 + s * .84)], .065, RUST[2], IRON, 8); p.lathe([(0, 0), (.05, 0), (.04, .12), (0, .13)], BRASS, PAINT, 9, (x, y + 1.03, .1 + s * .55), t)
        p.tube([(-1.15, y + .5, .1 + s * .86), (1.5, y + .5, .1 + s * .86)], .10, RUST[0], IRON, 10)
    p.lathe([(0, 0), (.36, 0), (.36, .07), (.10, .09), (0, .09)], STEEL[1], IRON, 26, (1.28, y + .5, .1), rot(Z, -math.pi / 2)); box(p, .7, .3, .3, BRASS, PAINT, (0, y + .9, .1), None, .04)
    for i in range(13):		# the organ
        k = i - 6; x = k * .34; h = 5.6 - abs(k) * .52 + .15 * math.cos(k * 2.)
        R = .14 - abs(k) * .006
        p.lathe([(R, .2), (R, h - .5), (R * 1.25, h - .45), (R * 1.25, h - .40), (R * 1.05, h - .38), (R * 1.35, h), (R * .8, h), (R * .8, h - .6), (0, h - .6)], [BRASS, RUST[2], "6f6a5e"][i % 3], PAINT if i % 3 != 1 else IRON, 14, (x, 0, -.95)); box(p, .16, .10, .05, DARK, RUBBER, (x, 1.5 + .1 * (i % 2), -.95 + R))
    for yy in (1.2, 2.6):
        box(p, 4.5, .10, .07, STEEL[0], IRON, (0, yy, -.80))
    cog(p, (0, 3.9, -.72), 1.15, np.eye(3))
    for s in (-1, 1):
        for i in range(10):		# candles in old cans
            x = s * (1.45 + r.random() * .9); z = r.uniform(.3, 1.2); b = .20 if abs(x) > 2.15 or z > 1.1 else .42; hh = r.uniform(.06, .22)
            p.lathe([(0, b), (.045, b), (.045, b + .07), (0, b + .07)], RUST[i % 3], IRON, 9, (x, 0, z)); p.lathe([(.03, b + .05), (.03, b + .05 + hh), (0, b + .06 + hh)], "cfc4ae", BONE, 8, (x, 0, z))
    rag(p, (0, .52, 1.12), 1.5, .62, RED, None, seed, .2)
    return p


def hanging(seed, h=5.2, w=1.5):
    """A length of crimson with the cog on it, from a pipe. Hangs down from the origin."""
    p = Piece(seed)
    p.tube([(-w / 2 - .2, 0, 0), (w / 2 + .2, 0, 0)], .035, STEEL[1], IRON, 7)
    rag(p, (0, 0, 0), w, h, RED, None, seed, .35)
    cog(p, (0, -1.5, .07), .48, np.eye(3))
    return p


def mains(seed, L=12.):
    """Three pipes on sleepers, one burst."""
    p = Piece(seed)
    for k, z in enumerate((-.75, 0., .8)):
        R = (.28, .34, .24)[k]
        if k == 1:
            p.tube([(0, .62, z), (4.4, .62, z)], R, RUST[2], IRON, 14); p.tube([(6.0, .62, z), (L, .62, z)], R, RUST[2], IRON, 14); p.tube([(4.9, .40, z + 1.5), (6.1, .36, z + 1.1)], R, RUST[0], IRON, 14)
            for x in (4.4, 6.):
                ring(p, (x, .62, z), R + .06, .06, RUST[0], IRON, 14, rot(Z, math.pi / 2)); p.lathe([(0, 0), (R * .9, 0)], DARK, RUBBER, 12, (x + (.03 if x < 5 else -.03), .62, z), rot(Z, (-1 if x < 5 else 1) * math.pi / 2))
        else:
            p.tube([(0, .62, z), (L, .62, z)], R, ["4f5f58", "", "796c56"][k], PAINT, 14)
        for x in np.arange(0, L + .1, L / 3):
            if k != 1 or not 4.4 < x < 6.:
                ring(p, (x, .62, z), R + .05, .045, RUST[0], IRON, 14, rot(Z, math.pi / 2))
    for x in np.arange(1., L, 2.5):
        box(p, .3, .36, 2.5, WALL[1], STONE, (x, 0, 0), None, .04)
    c = np.array([9., .62, -.75]); box(p, .34, .5, .34, STEEL[1], PAINT, c + [0, .2, 0], None, .05); p.tube([c + [0, .7, 0], c + [0, 1.1, 0]], .03, STEEL[0], IRON, 6); p.tube([c + [.26 * math.cos(a), 1.1, .26 * math.sin(a)] for a in np.linspace(0, 2 * math.pi, 17)[:-1]], .025, RED, PAINT, 6, closed=True); [p.tube([c + [0, 1.1, 0], c + [.26 * math.cos(a), 1.1, .26 * math.sin(a)]], .018, RED, PAINT, 5) for a in (0, 2.1, 4.2)]
    return p


PLANT = {
    "hall_w": lambda: works(1, 18., "water"), "hall_s": lambda: works(2, 15., "spheres"), "hall_a": lambda: works(3, 19., 28.), "hall_b": lambda: works(4, 13., 30.), "hall_c": lambda: works(5, 10., 32.),
    "flare_a": lambda: flare(6, 51.), "flare_b": lambda: flare(7, 43.), "flare_c": lambda: flare(8, 47.), "catwalk": lambda: catwalk(9),
    "jack_a": lambda: jack(1), "jack_b": lambda: jack(3), "beam_a": lambda: beam(12), "beam_b": lambda: beam(13, .10), "beam_c": lambda: beam(14, -.09), "tank": lambda: tank(15), "tanker": lambda: tanker(16),
    "odessa": lambda: odessa(17), "altar": lambda: altar(18), "hanging": lambda: hanging(19), "mains": lambda: mains(20),
    "fire_drum": lambda: fire_drum(2), "drums": lambda: drums(4), "rubble_b": lambda: rubble(9, 1.0, 18),
}

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in PLANT.items()})
