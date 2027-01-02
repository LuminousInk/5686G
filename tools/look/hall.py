"""Gruene Hall, the old dance hall on the edge of the crimson vines: hall.glb. python3 tools/look/hall.py <hall.glb>
Carts, tents and crosses come from convent.glb. See scrap.py for the tools."""
import math
import sys

import numpy as np

from dome import plain
from scrap import (BONE, CLOTH, IRON, PAINT, RUBBER, SACK, STONE, WIRE, WOOD, X, Y, Z, aim, blend, carve, cow, ell, limb, rag, rot, save, tyre, words)
from span import flat
from things import Piece, box

BOARD = ["8f8672", "82796a", "9a907b", "766d5e"]	# white paint that has mostly gone
RAW = ["6b5842", "5c4b38", "77634a"]
TIN = ["8a7f70", "7c5f48", "6d4a34", "93897a"]
STEM = ["4a1d1c", "5a2422", "3c1817"]
LEAF = ["7e1626", "951d2b", "691220", "a82a34"]
DARK = "14110e"


def boards(p, w, h, at, turn, r, across=.19, gone=.03, tones=BOARD, top=None):
    """A wall of upright planks, some sprung, some lost. Its foot is at `at`, and it faces the turned +Z."""
    n = int(w / across)
    a = w / n
    for i in range(n):
        x = -w / 2 + (i + .5) * a
        if r.random() < gone:
            continue
        H = h if top is None else top(x)
        cut = r.uniform(.2, 1.4) if r.random() < .07 else 0
        t = turn @ rot(Z, r.normal() * .004 + (r.normal() * .05 if r.random() < .03 else 0))
        p.bar((a - .012, H - cut, .028), tones[int(r.integers(len(tones)))], WOOD, np.asarray(at, float) + turn @ np.array([x, cut + (H - cut) / 2, r.normal() * .004]), t, .004)


def leaves(p, spots, r, size=.16):
    """Leaves as folded cards, all at once."""
    V, F, T, tones = [], [], [], []
    for i, (c, d) in enumerate(spots):
        d = np.asarray(d, float) + r.normal(0, .55, 3); d /= np.linalg.norm(d)
        s = np.cross(d, Y if abs(d[1]) < .9 else X); s /= np.linalg.norm(s)
        u = np.cross(s, d)
        k = size * r.uniform(.6, 1.5)
        k0 = len(V)
        V += [c, c + d * k * .55 + s * k * .42 + u * k * .12, c + d * k * 1.25 - u * k * .10, c + d * k * .55 - s * k * .42 + u * k * .12]
        T += [(0, 0), (k, k), (0, 2 * k), (-k, k)]
        F += [[k0, k0 + 1, k0 + 2], [k0, k0 + 2, k0 + 3]]
        tones += [int(r.integers(4))] * 4
    p.add(V, F, T, LEAF[0], CLOTH)
    rgb = np.array([[int(t[q:q + 2], 16) for q in (0, 2, 4)] for t in LEAF])
    p.c[-1][:, :3] = np.clip(rgb[tones] * r.uniform(.75, 1.15, (len(tones), 1)), 0, 255).astype(int)


def creep(p, path, thick, r, leaf=26, out=(0, 0, 1), size=.16):
    """One vine along a path, its leaves, and the small shoots off it."""
    q = np.asarray(path, float)
    t = np.linspace(0, len(q) - 1, max(8, len(q) * 4))
    c = np.column_stack([np.interp(t, np.arange(len(q)), q[:, k]) for k in range(3)])
    wob = np.column_stack([np.sin(t * 2.1 + r.random() * 6), np.sin(t * 1.7 + r.random() * 6), np.sin(t * 2.6 + r.random() * 6)]) * thick * 1.1
    c = c + wob
    p.tube(c, thick, STEM[int(r.integers(3))], WOOD, 7, taper=np.linspace(1., .35, len(c)))
    spots = []
    for _ in range(int(leaf * len(q))):
        i = int(r.integers(1, len(c)))
        spots.append((c[i] + r.normal(0, .09, 3), out))
    for _ in range(max(1, len(q) // 2)):
        i = int(r.integers(1, len(c) - 1)); d = r.normal(0, .35, 3) + np.asarray(out) * .1
        e = [c[i], c[i] + d, c[i] + d * 1.8 + [0, -.15, 0]]
        p.tube(e, thick * .35, STEM[1], WOOD, 5)
        spots += [(e[1] + r.normal(0, .07, 3), out) for _ in range(5)] + [(e[2] + r.normal(0, .07, 3), out) for _ in range(6)]
    leaves(p, spots, r, size)


def hall(seed, w=26., h=8., d=15.):
    """A long low dance hall: a stepped false front, a porch, a tin roof with holes in it, and the vines coming over one end. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    f, b = d / 2 - 2.5, -d / 2		# the wall behind the porch, and the back
    side = 3.9
    ridge = 6.3
    # footing of laid stone, for the slope
    for z, L, yaw in ((f, w - .5, 0), (b + .2, w - .5, 0)):
        for i in range(int(L / .9)):
            for j in range(5):
                p.bar((.86 + r.normal() * .03, .56, .5), ["8a8070", "7a7062", "968b79"][int(r.integers(3))], STONE, (-L / 2 + .45 + i * .9 + .4 * (j % 2), -.28 - j * .58, z - .15), rot(Y, r.normal() * .01), .03)
    for x in (-w / 2 + .3, w / 2 - .3):
        p.bar((.5, 3., d - 2.6), "7f7566", STONE, (x, -1.5, (f + b) / 2), None, .04)
    # the dark inside, and the walls
    box(p, w - .6, side - .1, f - b - .6, DARK, RUBBER, (0, .02, (f + b) / 2))
    step = lambda x: 7.7 if abs(x) < 4.6 else 6.5 if abs(x) < 8.4 else 5.2
    boards(p, w, 8., (0, .0, f), np.eye(3), r, top=step)
    boards(p, w, side, (0, 0, b), rot(Y, math.pi), r, gone=.05)
    for s in (-1, 1):
        zc = (f + b) / 2; L = f - b
        boards(p, L, side, (s * w / 2, 0, zc), rot(Y, s * math.pi / 2), r, gone=.05, top=lambda x: side + (ridge - side) * (1 - abs(x) / (L / 2)))
    # caps on the false front
    for x0, x1, y in ((-4.6, 4.6, 7.7), (-8.4, -4.6, 6.5), (4.6, 8.4, 6.5), (-w / 2, -8.4, 5.2), (8.4, w / 2, 5.2)):
        p.bar((x1 - x0 + .2, .16, .30), BOARD[1], WOOD, ((x0 + x1) / 2, y + .06, f), rot(Z, r.normal() * .003), .02)
    for x in np.linspace(-w / 2 + .1, w / 2 - .1, 9):
        p.bar((.14, step(x) - .2, .12), RAW[1], WOOD, (x, (step(x) - .2) / 2, f - .1), None, .01)
    # roof: tin in strips over purlins, two holes you can see the purlins through
    for s in (-1, 1):
        run = math.hypot((f - b) / 2 + .5, ridge - side); tilt = math.atan2(ridge - side, (f - b) / 2 + .5)
        zc = (f + b) / 2
        for k in range(5):
            q = (k + .5) / 5
            p.bar((.10, w - .2, .14), RAW[k % 3], WOOD, (0, ridge - (ridge - side) * q - .08, zc + s * ((f - b) / 2 + .5) * q), rot(Z, math.pi / 2), .01)
        n = 32
        for i in range(n):
            x = -w / 2 + (i + .5) * w / n
            if (s > 0 and 20 < i < 24) or (s < 0 and 6 < i < 9) or r.random() < .03:
                continue
            p.sheet(w / n + .06, run + r.uniform(-.05, .15), TIN[int(r.integers(4))], PAINT, (x, side - .05, zc + s * ((f - b) / 2 + .52)), rot(Y, 0 if s > 0 else math.pi) @ rot(X, -(math.pi / 2 - tilt)) @ rot(Z, r.normal() * .006), pitch=.27, fine=2, rise=.12, torn=.1)
    p.bar((.16, w, .30), TIN[2], PAINT, (0, ridge + .05, (f + b) / 2), rot(Z, math.pi / 2), .03)
    # porch
    for i in range(7):
        x = -w / 2 + .4 + i * (w - .8) / 6
        lean = r.normal() * .02 + (.10 if i == 5 else 0)
        p.bar((.15, 3.0, .15), BOARD[i % 4], WOOD, (x, 1.5, d / 2 - .2), rot(Z, lean), .015)
        p.bar((.10, 1.0, .08), RAW[1], WOOD, (x + .32, 2.72, d / 2 - .2), rot(Z, .8), .01)
        p.bar((.30, 2.6, .30), "7f7566", STONE, (x, -1.3, d / 2 - .2), None, .03)
    p.bar((.16, w - .4, .18), RAW[0], WOOD, (0, 3.02, d / 2 - .2), rot(Z, math.pi / 2 + .004), .01)
    for i in range(26):
        x = -w / 2 + .5 + i * 1.0
        if i in (17, 18) or r.random() < .05:
            p.tube([(x, 3.45, f), (x, 3.05, d / 2)], .035, RAW[2], WOOD, 4)
            continue
        p.sheet(1.04, 2.75, TIN[int(r.integers(4))], PAINT, (x, 3.02, d / 2 + .12), rot(X, -(math.pi / 2 - .16)) @ rot(Z, r.normal() * .01), pitch=.27, fine=2, rise=.12, torn=.15)
    for i in range(int(w / .16)):
        x = -w / 2 + .08 + i * .16
        if r.random() > .04:
            p.bar((.15, .05, 2.5), RAW[i % 3], WOOD, (x, .0 + r.normal() * .004, f + 1.25), rot(Y, r.normal() * .004), .006)
    # doors, one hanging; windows with their flaps propped or boarded over
    for s in (-1, 1):
        t = rot(Y, -.75 if s > 0 else .03)
        c = np.array([s * 1.05, 0, f + .04]) if s < 0 else np.array([1.95, 0, f + .05]) - t @ np.array([.95, 0, 0])
        box(p, 1.9, 2.55, .07, "5f2b22", WOOD, c, t, .01)
        for y in (.35, 1.3, 2.25):
            p.bar((1.8, .14, .05), "4e241d", WOOD, c + t @ np.array([0, y, .06]), t, .01)
    box(p, 4.1, 2.75, .02, DARK, RUBBER, (0, 0, f + .025))
    p.bar((4.5, .22, .14), BOARD[0], WOOD, (0, 2.82, f + .06), None, .01)
    for k, x in enumerate((-10.6, -7.6, -4.6, 4.8, 7.8, 10.8)):
        box(p, 1.7, 1.25, .02, DARK, RUBBER, (x, 1.1, f + .025))
        for y in (1.06, 2.38):
            p.bar((1.95, .12, .09), BOARD[2], WOOD, (x, y, f + .05), None, .01)
        for s in (-1, 1):
            p.bar((.12, 1.4, .09), BOARD[2], WOOD, (x + s * .9, 1.72, f + .05), None, .01)
        if k in (1, 4):
            box(p, 1.8, 1.25, .04, BOARD[k % 4], WOOD, (x, 2.36, f + .1), rot(X, -2.15), .005)
            p.tube([(x - .7, 1.2, f + .1), (x - .7, 2.0, f + .95)], .018, RAW[1], WOOD, 4)
        else:
            for j in range(4):
                if r.random() < .85:
                    p.bar((2.0 + r.random() * .3, .20, .035), RAW[j % 3], WOOD, (x + r.normal() * .05, 1.24 + j * .31, f + .11), rot(Z, r.normal() * .09), .005)
    # the name, and tonight's bill
    words(p, "GRUENE HALL", 1.02, .035, "3a2f27", PAINT, (0, 5.35, f + .06), None, (3,))
    words(p, "DANCING EVERY SATURDAY", .36, .02, "5f2b22", PAINT, (0, 4.72, f + .05), None, (8, 16))
    p.put(cow(seed), (0, 7.05, f + .16), None, 1.7)
    # beer signs of no brand, a bench, a barrel
    for x, tone, yaw in ((-3.2, "3d5a4a", .1), (3.3, "7a5a28", -.06)):
        p.lathe([(0, 0), (.44, 0), (.46, .02), (.44, .04), (0, .04)], tone, PAINT, 20, (x, 2.05, f + .06), rot(Z, yaw) @ rot(X, math.pi / 2)); p.lathe([(.30, .045), (.36, .05), (.36, .045)], "b9ae93", PAINT, 20, (x, 2.05, f + .06), rot(X, math.pi / 2))
    for x in (-9., 8.):
        p.bar((2.4, .06, .42), RAW[0], WOOD, (x, .48, f + .5), None, .01)
        for s in (-1, 1):
            p.bar((.08, .46, .38), RAW[1], WOOD, (x + s * 1., .23, f + .5), None, .01)
    # bullet holes, in lines
    for k in range(5):
        x, y = r.uniform(-11, 11), r.uniform(1., 4.3)
        for i in range(int(r.integers(4, 10))):
            c = (x + i * .24 + r.normal() * .05, y + i * .035 + r.normal() * .05, f + .032)
            p.lathe([(0, .0), (.035, .0), (.055, .004)], DARK, RUBBER, 7, c, rot(X, math.pi / 2))
    # the vines: up the west end, over the roof, along the porch
    for k in range(11):
        z = r.uniform(b + .6, f + .4); x0 = -w / 2 - r.uniform(.1, .5); n = int(r.integers(4, 9))
        over = [(x0 - .3, -1.6, z), (x0 + .1, .6, z + r.normal() * .4), (x0 + .15, 2.4, z + r.normal() * .5), (x0 + .2, side + .1, z + r.normal() * .5)]
        zz = over[-1][2]
        for i in range(n):
            x = -w / 2 + .4 + i * r.uniform(.8, 1.3); zz = np.clip(zz + r.normal() * .7, b, f)
            over.append((x, side + .22 + (ridge - side) * (1 - abs(zz - (f + b) / 2) / ((f - b) / 2 + .5)), zz))
        creep(p, over, r.uniform(.06, .13), r, 24, (-.2, .8, 0), .22)
    for k in range(6):
        y = 2.9 + .12 * k; n = int(r.integers(4, 10)); x = -w / 2 - .3
        creep(p, [(x, -.6, d / 2 - .1), (x + .3, 1.6, d / 2 - .1)] + [(x + .6 + i * 1.25, 3.05 + .16 * math.sin(i * 1.7 + k), d / 2 + .05 - .3 * (k % 3)) for i in range(n)], r.uniform(.045, .09), r, 22, (0, .2, .8), .20)
    for k in range(7):
        x = -w / 2 + .5 + k * 1.1
        creep(p, [(x, -.9, f + .2), (x + r.normal() * .3, 1.2, f + .14), (x + r.normal() * .5, 3.0, f + .12), (x + r.normal() * .7, 3.9 + r.random() * 1.1, f + .12)], r.uniform(.04, .09), r, 20, (0, .1, 1), .20)
    return p


def deck(seed, w=25., h=.23, d=15.):
    """The floor they dance on: boards over joists, some through, a skirt of stone where the hill drops away. Its top is at h."""
    p = Piece(seed)
    r = p.rng
    n = int(w / .21)
    for i in range(n):
        x = -w / 2 + (i + .5) * w / n
        cuts = sorted(r.uniform(-d / 2, d / 2, int(r.integers(1, 3))))
        ends = [-d / 2] + cuts + [d / 2]
        for z0, z1 in zip(ends, ends[1:]):
            if z1 - z0 < .5 or r.random() < .025:
                continue
            tone = ["7b6950", "6c5b45", "877359", "5d4d3b"][int(r.integers(4))]
            p.bar((w / n - .012, .05, z1 - z0 - .01), tone, WOOD, (x, h - .025 + r.normal() * .002, (z0 + z1) / 2), rot(X, r.normal() * .0012), .005)
    for z in np.linspace(-d / 2 + .2, d / 2 - .2, 9):
        p.bar((.14, w - .1, .20), RAW[1], WOOD, (0, h - .16, z), rot(Z, math.pi / 2), .01)
    for i in range(9):
        x = -w / 2 + .3 + i * (w - .6) / 8
        for z in (d / 2 - .3, d / 2 - 4., .5):
            p.bar((.34, 3., .34), "7f7566", STONE, (x, h - 1.75, z), rot(Y, r.normal() * .03), .03)
    for s in (-1, 1):
        for j in range(3):
            p.bar((.05, .26, d * .55), RAW[j], WOOD, (s * (w / 2 - .02), h - .45 - j * .34, d * .22), rot(X, r.normal() * .004), .005)
    for j in range(4):
        for k in range(5):
            if r.random() < .82:
                p.bar((w / 5 - .03, .30, .04), RAW[(j + k) % 3], WOOD, (-w / 2 + (k + .5) * w / 5, h - .40 - j * .36, d / 2), rot(Z, r.normal() * .008), .006)
    # a worn star in the middle, where the couples turn
    q = []
    for k in range(5):
        for s in (-1, 1):
            a = k * 2 * math.pi / 5; c = a + s * math.pi / 5
            q.append([(0, h + .004, 0), (1.6 * math.cos(a), h + .004, 1.6 * math.sin(a)), (.62 * math.cos(c), h + .004, .62 * math.sin(c))])
    for k, t in enumerate(q):
        t = np.array(t); up = np.cross(t[1] - t[0], t[2] - t[0])[1]
        p.add(t, [[0, 1, 2]] if up > 0 else [[0, 2, 1]], t[:, [0, 2]], "9a8a6a" if k % 2 else "5f2b22", WOOD, n=np.tile([0, 1., 0], (3, 1)))
    return p


def vines(seed, w=1.4, h=4., d=2.):
    """A stand of crimson vine that has wound itself into a trunk."""
    p = Piece(seed)
    r = p.rng
    for k in range(7):
        a0 = k * 2 * math.pi / 7; n = 7; turn = r.uniform(1.6, 3.) * (1 if k % 3 else -1)
        path = []
        for i in range(n):
            t = i / (n - 1); a = a0 + turn * t; q = (.55 - .33 * math.sin(t * math.pi * .8)) * (1 if i < n - 1 else 2.)
            path.append((math.cos(a) * q * w * .9, -1.2 + t * (h + 1.1) + r.normal() * .08, math.sin(a) * q * d * .75))
        creep(p, path, r.uniform(.07, .15), r, 22, (0, .5, 0), .22)
    for k in range(9):
        a = r.random() * 6.28; L = r.uniform(1.2, 3.)
        creep(p, [(0, .1, 0), (math.cos(a) * .7, .25, math.sin(a) * .7), (math.cos(a) * L * .7, .10, math.sin(a) * L * .7), (math.cos(a + .2) * L, -.1, math.sin(a + .2) * L)], r.uniform(.035, .07), r, 18, (0, .9, 0), .18)
    spots = [(np.array([r.normal() * .55, h - .2 + r.normal() * .35, r.normal() * .65]), (0, .6, 0)) for _ in range(260)]
    leaves(p, spots, r, .24)
    return p


def mat(seed, L=7.):
    """Vines running flat over the ground toward +X."""
    p = Piece(seed)
    r = p.rng
    for k in range(11):
        z = r.normal() * .9; path = [(0, -.05, z * .4)]
        for i in range(1, int(r.integers(5, 9))):
            path.append((i * L / 8, .07 + .05 * r.random(), path[-1][2] + r.normal() * .45 + z * .12))
        path[-1] = (path[-1][0], -.06, path[-1][2])
        creep(p, path, r.uniform(.03, .08), r, 20, (.1, .9, 0), .19)
    return p


def lights(seed, L=12.):
    """A string of bulbs between two crooked poles, along X."""
    p = Piece(seed)
    r = p.rng
    for s in (-1, 1):
        p.bar((.13, 5.2, .13), RAW[s % 3], WOOD, (s * L / 2, 1.1, 0), rot(Z, r.normal() * .03), .012, .01, 5)
    t = np.linspace(-1, 1, 25)
    y = 3.55 - .75 * (1 - t ** 2)
    p.tube(np.column_stack([t * L / 2, y, .03 * np.sin(t * 9)]), .010, "26221d", RUBBER, 4)
    for i in range(1, 24, 1):
        if r.random() < .2:
            continue
        c = np.array([t[i] * L / 2, y[i], 0])
        p.lathe([(0, 0), (.022, 0), (.022, -.05), (0, -.05)], "26221d", RUBBER, 6, c)
        p.lathe([(.018, -.05), (.045, -.10), (.040, -.14), (0, -.165)], ["c8a860", "b9ae93", "9a4a30"][i % 3], BONE, 8, c)
    return p


def wagon(seed):
    """A pilgrims' wagon: a truck bed on its own axle, a canvas on hoops, pulled over on one side with a wheel off. Along Z."""
    p = Piece(seed)
    r = p.rng
    t = rot(Z, .17)
    at = lambda x, y, z: t @ np.array([x, y, z]) + np.array([.1, -.12, 0])
    for i in range(8):
        p.bar((.24, .05, 4.2), RAW[i % 3], WOOD, at(-.86 + i * .247, .95, 0), t @ rot(X, r.normal() * .003), .006)
    for s in (-1, 1):
        for j in range(3):
            p.bar((.05, .22, 4.2), ["6b5a48", "7a3022", "65503a"][j], WOOD, at(s * 1.0, 1.10 + j * .24, 0), t @ rot(X, r.normal() * .006), .006)
        for z in (-1.5, 1.5):
            p.bar((.08, .9, .08), "4f4a42", IRON, at(s * 1.05, 1.32, z), t, .01)
    for z in (-1.4, 1.2):
        p.tube([at(-1.15, .62, z), at(1.15, .62, z)], .05, "3f3a34", IRON, 7)
        for s in (-1, 1):
            if s < 0 and z > 0:
                tyre(p, (-2.1, .14, 1.9), rot(X, .05), .46, .2)
                continue
            tyre(p, at(s * 1.2, .5, z), t @ rot(Z, math.pi / 2), .46, .2)
    ny = 16
    for z in (-1.9, -.65, .65, 1.9):
        p.tube([at(1.0 * math.cos(a), 1.6 + 1.25 * math.sin(a), z) for a in np.linspace(0, math.pi, 13)], .022, "5d4636", IRON, 6)
    V, T, F = [], [], []
    for i in range(25):
        z = -2.05 + i * 4.1 / 24
        sag = .10 * abs(math.sin((z + .0) * 2.45))
        for j in range(ny + 1):
            a = math.pi * j / ny
            V.append(at((1.04 - sag * .6) * math.cos(a), 1.58 + (1.30 - sag) * math.sin(a), z + .02 * math.sin(j))); T.append((i * .17, 1.1 - abs(j / ny - .5) * 1.6))
    for i in range(24):
        for j in range(ny):
            if (8 < i < 13 and 3 < j < 8) or r.random() < .03:
                continue
            k = i * (ny + 1) + j; F += [[k, k + 1, k + ny + 2], [k, k + ny + 2, k + ny + 1]]
    p.add(V, F, T, "b5aa8e", CLOTH)
    p.tube([at(0, .7, 2.1), at(.1, .5, 3.4), at(.15, .1, 4.3)], .05, RAW[0], WOOD, 7)
    for i in range(6):
        box(p, r.uniform(.3, .6), r.uniform(.25, .45), r.uniform(.3, .5), ["6b5640", "8f8672", "5a4230"][i % 3], WOOD if i % 3 else SACK, (-1.7 + r.normal() * .5, 0, -1.6 + i * .6), rot(Y, r.random() * 3) @ rot(Z, r.normal() * .1), .03)
    return p


def piano(seed):
    """The hall's piano, dragged out as a barricade, its front off."""
    p = Piece(seed)
    r = p.rng
    W = "4a3022"
    t = rot(Z, -.05)
    box(p, 1.5, 1.25, .34, W, WOOD, (0, 0, -.18), t, .02); box(p, 1.56, .05, .42, "553828", WOOD, (0, 1.25, -.16), t, .01)
    box(p, 1.5, .12, .42, W, WOOD, (0, .62, .18), t, .01)
    for s in (-1, 1):
        box(p, .07, .66, .36, W, WOOD, (s * .70, 0, .18), t, .01)
    keys = [(np.array([-.66 + i * .0258, .755 + .66 * .05 * -(-.66 + i * .0258), .24]), (.024, .02, .26), 0) for i in range(52) if r.random() < .8]
    plain(p, keys, "c2b799", BONE)
    plain(p, [(np.array([-.65 + i * .0258, .772 - .033 * (-.66 + i * .0258), .17]), (.012, .016, .15), 0) for i in range(51) if i % 7 not in (2, 6)], "1a1714", PAINT)
    for i in range(40):
        x = -.66 + i * .034
        p.tube([(x, .86, .0), (x + .03, 1.2, .0)], .003, "8a7440", WIRE, 3, cap=False)
    return p


HALL = {
    "hall": lambda: hall(4), "deck": lambda: deck(5), "vines_a": lambda: vines(3), "vines_b": lambda: vines(8), "mat_a": lambda: mat(4), "mat_b": lambda: mat(9),
    "lights": lambda: lights(4), "wagon_a": lambda: wagon(3), "wagon_b": lambda: wagon(7), "piano": lambda: piano(2),
}

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in HALL.items()})
