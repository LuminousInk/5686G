"""Comanche Peak, two reactors and nobody left: reactor.glb. python3 tools/look/reactor.py <reactor.glb>
Towers, domes and the reservoir keep the blocks they stand for. See scrap.py for the tools."""
import math
import sys

import numpy as np

from dome import plain
from plant import chimney, deck, ladder, ring
from scrap import (BONE, IRON, PAINT, RUBBER, STONE, WIRE, WOOD, X, Y, Z, aim, drums, fire_drum, rock, rot, rubble, save, spike, words)
from span import flat, heads
from things import Piece, box

GREY = ["968f7f", "918a7a", "9c9585"]
DAMP = "5d594d"
RUST = ["6a4632", "5b4032", "7a4a30"]
STEEL = ["4b4a46", "56544e", "3d3c39"]
WARN = "a8782e"
DARK = "121412"


def shell(p, prof, seg, tones, bite=None, wave=0., inner=.35):
    """A turned concrete wall with both faces. prof is (radius, height) upward; bite(a) lowers the rim at angle a."""
    n = len(prof)
    a = np.linspace(0, 2 * math.pi, seg + 1)
    top = np.array([bite(k) if bite else prof[-1][1] for k in a])
    for side in (1, -1):
        for i in range(n - 1):
            V, F, T = [], [], []
            for j, k in enumerate(a):
                rib = wave * (1 if j % 2 else -1) if side > 0 else 0
                for q in (i, i + 1):
                    r, y = prof[q]
                    if y > top[j]:
                        r0, y0 = prof[max(q - 1, 0)]; y = max(top[j], y0 if q > i else top[j])
                    r = r + rib - (0 if side > 0 else inner)
                    V.append([r * math.cos(k), y, r * math.sin(k)]); T.append([k * 12., y])
            for j in range(seg):
                b = j * 2; F += [[b, b + 1, b + 3], [b, b + 3, b + 2]] if side > 0 else [[b, b + 3, b + 1], [b, b + 2, b + 3]]
            p.add(V, F, T, tones[i % len(tones)], STONE)
    V, F = [], []
    R = np.interp(top, [y for _, y in prof], [r for r, _ in prof])
    for j, k in enumerate(a):
        V += [[R[j] * math.cos(k), top[j], R[j] * math.sin(k)], [(R[j] - inner) * math.cos(k), top[j], (R[j] - inner) * math.sin(k)]]
    for j in range(seg):
        b = j * 2; F += [[b, b + 1, b + 3], [b, b + 3, b + 2]]
    p.add(V, F, [[v[0], v[2]] for v in V], DAMP, STONE)


def tower(seed, W=45., H=58.):
    """A cooling tower: a waisted shell on raking legs, in a square basin as wide as its block. One has lost a piece of its rim."""
    p = Piece(seed)
    r = p.rng
    ys = np.linspace(6.2, H, 15)
    R = lambda y: 12.6 * math.sqrt(1 + ((y - H * .74) / 30.) ** 2)
    R0 = R(6.2)
    k0 = 21. / R0 if R0 > 21. else 1.
    prof = [(R(y) * k0 if y < H * .74 else R(y) * (k0 + (1 - k0) * 0), y) for y in ys]
    bite = None
    if seed % 2:
        at = 1.15
        bite = lambda a: H - 15. * math.exp(-(((a - at + math.pi) % (2 * math.pi) - math.pi) / .33) ** 2) * (1 + .18 * math.sin(a * 31)) - 3. * math.exp(-(((a - at - .7 + math.pi) % (2 * math.pi) - math.pi) / .2) ** 2)
    shell(p, prof, 96, GREY, bite, .07)
    p.lathe([(prof[0][0] - .5, 5.7), (prof[0][0] + .35, 5.7), (prof[0][0] + .35, 6.5), (prof[0][0], 6.7)], GREY[1], STONE, 72)
    # raking legs, in pairs
    n = 24
    for i in range(n):
        a = i * 2 * math.pi / n
        foot = np.array([21.6 * math.cos(a), .1, 21.6 * math.sin(a)])
        for s in (-1, 1):
            b = a + s * math.pi / n; head = np.array([prof[0][0] * math.cos(b), 5.9, prof[0][0] * math.sin(b)]); d = head - foot; L = np.linalg.norm(d); p.bar((.62, L, .62), GREY[i % 3], STONE, (foot + head) / 2, aim(d), .08)
        box(p, 1.4, 1.6, 1.4, GREY[1], STONE, foot - [0, 1.2, 0], rot(Y, -a), .1)
    # dark fill behind the legs
    p.lathe([(18.6, .2), (18.6, 5.9)], "2b2a25", WOOD, 48)
    for k in range(6):
        p.lathe([(18.7, .9 + k * .85), (18.95, .9 + k * .85), (18.95, 1.0 + k * .85), (18.7, 1.0 + k * .85)], RUST[k % 3], WOOD, 48)
    # the basin: a square wall, four pump bays, a walk along it
    a = W / 2
    for t, _ in ((np.eye(3), 0), (rot(Y, math.pi / 2), 0), (rot(Y, math.pi), 0), (rot(Y, -math.pi / 2), 0)):
        m = 10
        for i in range(m):
            x = -a + (i + .5) * W / m
            if r.random() < .93:
                p.bar((W / m - .05, 4.4, .6), GREY[i % 3], STONE, t @ np.array([x, -.75, a - .3]), t, .04)
            else:
                p.bar((W / m - .05, 3.4, .6), GREY[i % 3], STONE, t @ np.array([x, -1.25, a - .3]), t, .04)
            p.bar((.5, 4.6, .9), GREY[2], STONE, t @ np.array([-a + i * W / m, -.7, a - .3]), t, .06)
        for h in (2.0, 2.5):
            p.tube([t @ np.array([-a, h, a - .3]), t @ np.array([a, h + r.normal() * .04, a - .3])], .03, WARN, PAINT, 5)
        for i in range(19):
            p.tube([t @ np.array([-a + i * 2.5, 1.4, a - .3]), t @ np.array([-a + i * 2.5, 2.5, a - .3])], .03, WARN, PAINT, 5)
    box(p, W - 1., .2, W - 1., "23312d", RUBBER, (0, -.35, 0), None, .01)
    # way up, and the walk round the rim
    for b in (2.2,):
        for i in range(len(prof) - 1):
            r0, y0 = prof[i]; r1, y1 = prof[i + 1]
            for s in (-1, 1):
                p.tube([((r0 + .5) * math.cos(b + s * .012), y0, (r0 + .5) * math.sin(b + s * .012)), ((r1 + .5) * math.cos(b + s * .012), y1, (r1 + .5) * math.sin(b + s * .012))], .05, RUST[0], IRON, 4)
            for f in (.2, .5, .8):
                rr = r0 + (r1 - r0) * f + .3; y = y0 + (y1 - y0) * f; p.bar((.9, .06, .6), RUST[1], IRON, (rr * math.cos(b), y, rr * math.sin(b)), rot(Y, -b), .01)
    # rain and lime down the shell
    for k in range(60):
        b = r.uniform(0, 2 * math.pi); y1 = bite(b) - .4 if bite else H - .4; L = r.uniform(4, 26); w = r.uniform(.3, 1.3); m = max(2, int(L / 3.5))
        tone = [DAMP, "4d4a40", "c2baa6", "6f695a"][k % 4]
        for q in range(m):
            ya, yb = y1 - q * L / m, y1 - (q + 1) * L / m
            ra, rb = [np.interp(y, [v[1] for v in prof], [v[0] for v in prof]) + .10 for y in (ya, yb)]
            g = w * (1 - .6 * q / m) / 2
            V = [[ra * math.cos(b - g / ra), ya, ra * math.sin(b - g / ra)], [ra * math.cos(b + g / ra), ya, ra * math.sin(b + g / ra)], [rb * math.cos(b - g / rb), yb, rb * math.sin(b - g / rb)], [rb * math.cos(b + g / rb), yb, rb * math.sin(b + g / rb)]]
            p.add(V, [[0, 1, 2], [1, 3, 2]], [[v[0], v[1]] for v in V], tone, STONE)
    return p


def trefoil(p, at, R, turn, tone="1a1814"):
    for i in range(3):
        a0 = math.pi / 2 + i * 2 * math.pi / 3 - math.pi / 6 + math.pi / 3
        pts = [(R * k * math.cos(a), R * k * math.sin(a)) for k, r in ((.30, 0), (1., 1)) for a in np.linspace(a0 - 0, a0 + math.pi / 3, 7)]
        V = [np.asarray(at) + turn @ np.array([x, y, 0]) for x, y in pts]
        p.add(V, [[j + q for q in tri] for j in range(6) for tri in ((0, 7, 8), (0, 8, 1))], pts, tone, PAINT)
    q = np.linspace(0, 2 * math.pi, 13)[:-1]
    V = [np.asarray(at) + turn @ np.array([R * .2 * math.cos(a), R * .2 * math.sin(a), 0]) for a in q]
    p.add(V, [[0, i, i + 1] for i in range(1, 11)], [(math.cos(a), math.sin(a)) for a in q], tone, PAINT)


def dome(seed, W=32., H=25., D=36., number="1"):
    """A containment: a buttressed drum under a half ball, in the yard of low halls that fills its block. Front to +z."""
    p = Piece(seed)
    r = p.rng
    R = 13.6
    y0 = 11.2
    # the drum and the cap
    prof = [(R, -2.), (R, y0)] + [(R * math.cos(k), y0 + (H - y0) * math.sin(k)) for k in np.linspace(0, math.pi / 2, 12)[1:]]
    for i in range(len(prof) - 1):
        p.lathe([prof[i], prof[i + 1]], GREY[i % 3], STONE, 72)
    for y in (3.7, 7.4):
        p.lathe([(R + .02, y - .05), (R + .05, y - .05), (R + .05, y + .05), (R + .02, y + .05)], DAMP, STONE, 72)
    p.lathe([(R, y0 - .5), (R + .75, y0 - .4), (R + .75, y0 + .5), (R, y0 + .8)], GREY[2], STONE, 72)
    for i in range(6):
        a = i * math.pi / 3 + .3; c, s = math.cos(a), math.sin(a); p.bar((1.5, y0 + 3., 2.4), GREY[i % 3], STONE, ((R + .4) * c, y0 / 2 - .6, (R + .4) * s), rot(Y, -a), .1)
        for y in np.arange(1.5, y0 - .8, 1.5):
            p.bar((.2, .55, .55), STEEL[0], IRON, ((R + 1.2) * c, y, (R + 1.2) * s), rot(Y, -a), .05)
    for i in range(26):
        a = r.uniform(0, 2 * math.pi); m = 7; L = r.uniform(.5, 1.25); w = r.uniform(.15, .55); tone = [DAMP, "4d4a40", "b9b19c"][i % 3]
        ks = np.linspace(1.35, 1.35 - L, m)
        for k0, k1 in zip(ks[:-1], ks[1:]):
            V = []
            for k in (k0, k1):
                rr, y = (R + .05) * math.cos(k), y0 + (H - y0 + .05) * math.sin(k); g = w / max(rr, 1.) / 2; V += [[rr * math.cos(a - g), y, rr * math.sin(a - g)], [rr * math.cos(a + g), y, rr * math.sin(a + g)]]
            p.add(V, [[0, 1, 2], [1, 3, 2]], [[v[0], v[1]] for v in V], tone, STONE)
    # the crack, with what is inside showing (the works hang a light there)
    ang = math.pi / 2 - .30
    k = .05
    path = []
    while k < 1.1:
        ang += r.normal() * .035; path.append((ang, k)); k += r.uniform(.07, .13)
    for (a0, k0), (a1, k1) in zip(path[:-1], path[1:]):
        q0, q1 = [np.array([(R + .06) * math.cos(k) * math.cos(a), y0 + (H - y0 + .06) * math.sin(k), (R + .06) * math.cos(k) * math.sin(a)]) for a, k in ((a0, k0), (a1, k1))]
        d = q1 - q0; t = aim(d); w = .55 * (1 - .8 * k0)
        out = (q0 + q1) / 2 - [0, y0, 0]; out /= np.linalg.norm(out); side = np.cross(d / np.linalg.norm(d), out) * w / 2
        V = [q0 - side, q0 + side, q1 - side * .9, q1 + side * .9]
        p.add(V, [[0, 1, 2], [1, 3, 2]], [[v[0], v[1]] for v in V], "6fe0c8", 11)
        for s in (-1, 1):
            p.bar((.16, np.linalg.norm(d) + .05, .10), DAMP, STONE, (q0 + q1) / 2 + side * s * 1.1, t, .03)
    # low halls in the corners, and one long front
    for sx in (-1, 1):
        for sz in (-1, 1):
            h = [6.4, 4.6, 5.4, 7.2][(sx > 0) * 2 + (sz > 0)]
            c = np.array([sx * (W / 2 - 4.2), 0, sz * (D / 2 - 4.6)])
            p.bar((8.4, h + 3., 9.2), GREY[1], STONE, c + [0, h / 2 - 1.5, 0], None, .06); p.bar((8.7, .5, 9.5), GREY[2], STONE, c + [0, h + .1, 0], None, .05)
            for i in range(4):
                z = c[2] - 3.3 + i * 2.2; box(p, .08, 1.0, 1.5, DARK, RUBBER, (sx * (W / 2 + .01), h - 1.9, z)); [box(p, .1, 1.0, .06, RUST[0], IRON, (sx * (W / 2 + .03), h - 1.9, z + j * .5)) for j in (-1, 0, 1)]; box(p, .16, .12, 1.8, GREY[2], STONE, (sx * (W / 2 + .03), h - 2.05, z))
            box(p, 1.6, 1.3, 2.2, STEEL[1], PAINT, c + [0, h + .3, -1.4], None, .04); p.lathe([(.5, 0), (.5, .5), (.7, .6), (.7, .7), (0, .8)], STEEL[0], PAINT, 16, c + [0, h + .3, 1.6])
    box(p, 15.4, 5.2, 5., GREY[0], STONE, (0, -1., D / 2 - 2.52), None, .06); p.bar((15.8, .45, 5.3), GREY[2], STONE, (0, 4.3, D / 2 - 2.55), None, .05)
    z = D / 2 + .0
    for s in (-1, 1):		# the equipment door: two leaves of plate, one off its rail
        t = rot(Y, .0) if s < 0 else rot(Z, -.07)
        c = np.array([s * 1.55 + (.15 if s > 0 else 0), .05, z + (.04 if s < 0 else .18)])
        box(p, 3.0, 3.5, .12, STEEL[1], PAINT, c, t)
        for y in (.5, 1.7, 2.9):
            flat(p, (.16, 2.9, .08), RUST[0], c + t @ np.array([0, y, .09]), t @ rot(Z, math.pi / 2), IRON)
        heads(p, [c + t @ np.array([x, y, .07]) for x in np.linspace(-1.35, 1.35, 7) for y in (.1, 3.4)], .035, RUST[1])
    flat(p, (.25, 7.2, .25), RUST[2], (0, 3.75, z + .1), rot(Z, math.pi / 2), IRON); box(p, 6.2, 3.6, .1, DARK, RUBBER, (0, 0, z - .06))
    trefoil(p, (-1.55, 2.0, z + .125), .62, np.eye(3))
    words(p, "UNIT " + number, 1.15, .05, "4d4a40", PAINT, (5.4, 2.2, z), np.eye(3), (1,) if number == "2" else ())
    for s in (-1, 1):
        for k in range(8):
            plain(p, [(np.array([s * 3.55, .2 + k * .45, z + .02]), (.3, .40, .02), 0)], [WARN, "1a1814"][k % 2], PAINT)
    # pipes from the drum, a vent stack
    for i in range(3):
        x = -9.6 + i * .9; p.tube([(x, 5.6, 9.), (x, 5.6, 14.), (x, 5.2, 14.6), (x, 1., 14.6)] if False else [(x, 7.8, 8.), (x, 7.8, 12.6), (x, 7.2, 13.2), (x, 5., 13.2)], .30, [RUST[2], STEEL[1], RUST[0]][i], PAINT, 10)
    q = Piece(2); chimney(q, 4., 17., .75); p.put(q, (12.3, 0, 13.6))
    return p


def rim(seed, W=96., D=41.):
    """The reservoir's edge: a kerb of slabs, a pump house over the water, a jetty fallen in. Water at y .5."""
    p = Piece(seed)
    r = p.rng
    for t, L, e in ((np.eye(3), W, D / 2), (rot(Y, math.pi), W, D / 2), (rot(Y, math.pi / 2), D, W / 2), (rot(Y, -math.pi / 2), D, W / 2)):
        m = int(L / 3.2)
        for i in range(m):
            x = -L / 2 + (i + .5) * L / m; tip = rot(X, r.normal() * .03) @ rot(Z, r.normal() * .02); p.bar((L / m - .06, 2.6, .9), GREY[i % 3], STONE, t @ np.array([x, -.55 + r.normal() * .05, e - .3]), t @ tip, .07); p.bar((L / m - .02, .5, 3.), GREY[(i + 1) % 3], STONE, t @ np.array([x, .1, e + 1.0]), t @ rot(X, .32 + r.normal() * .03), .06)
    c = np.array([-22., 0, D / 2 - 3.4])
    box(p, 9., 5.2, 5., GREY[1], STONE, c - [0, 1.2, 0], None, .05); p.bar((9.5, .4, 5.5), GREY[2], STONE, c + [0, 4.1, 0], None, .05)
    for s in (-1, 0, 1):
        box(p, 1.7, 1.5, .1, DARK, RUBBER, c + [s * 2.7, 1.5, 2.5]); [box(p, .05, 1.5, .08, RUST[0], IRON, c + [s * 2.7 + k * .42, 1.5, 2.54]) for k in range(-2, 3)]
        p.tube([c + [s * 2.7, 1.2, 2.4], c + [s * 2.7, 1.2, 4.2], c + [s * 2.7, -.6, 5.2]], .42, [RUST[2], "4f6a62", RUST[0]][s + 1], PAINT, 14)
    words(p, "INTAKE", .7, .03, "4d4a40", PAINT, c + [0, 3.45, 2.5], np.eye(3), (3,))
    for i in range(22):		# jetty
        x = 18. + r.normal() * .03; z = D / 2 - 1. - i * .62; y = .95 - max(0, i - 11) * .11
        if r.random() < .84:
            p.bar((1.9, .07, .54), "7a6c54", WOOD, (x, y, z), rot(X, -.17 if i > 11 else 0) @ rot(Y, r.normal() * .03), .01)
        if i % 4 == 0:
            [p.tube([(x + s * .85, -1., z), (x + s * .85 + r.normal() * .06, y + .7, z)], .10, "5f5442", WOOD, 7) for s in (-1, 1)]
    return p


def water(W=95., D=40.):
    p = Piece(1)
    n, m = 24, 10
    V = [[(i / n - .5) * W, .42, (j / m - .5) * D] for j in range(m + 1) for i in range(n + 1)]
    p.add(V, [[j * (n + 1) + i + q for q in tri] for j in range(m) for i in range(n) for tri in ((0, n + 1, n + 2), (0, n + 2, 1))], [[v[0], v[2]] for v in V], "1f8f86", PAINT)
    return p


def pylon(seed, H=27.):
    """A lattice tower for the lines that led away. Arms along x."""
    p = Piece(seed)
    r = p.rng
    w = lambda y: 2.9 * (1 - y / H) ** 1.25 + .42
    ys = [0, 4.2, 8., 11.4, 14.4, 17., 19.4, 21.6, 23.6, 25.4, H]
    for a, b in zip(ys[:-1], ys[1:]):
        for i in range(4):
            c0, c1 = [(-1, -1), (1, -1), (1, 1), (-1, 1)][i], [(1, -1), (1, 1), (-1, 1), (-1, -1)][i]
            P = lambda c, y: np.array([c[0] * w(y), y, c[1] * w(y)])
            flat(p, (.13, np.linalg.norm(P(c0, b) - P(c0, a)), .13), RUST[1], (P(c0, a) + P(c0, b)) / 2, aim(P(c0, b) - P(c0, a)), IRON)
            for u, v in ((P(c0, a), P(c1, b)), (P(c1, a), P(c0, b)), (P(c0, b), P(c1, b))):
                flat(p, (.07, np.linalg.norm(v - u), .07), RUST[i % 3], (u + v) / 2, aim(v - u), IRON)
    for y, L in ((17., 6.2), (21.6, 7.4), (25.4, 5.)):
        for s in (-1, 1):
            tip = np.array([s * L, y + .2, 0])
            for z in (-1, 1):
                for yy in (y - .1, y + 1.5):
                    u = np.array([s * w(y), min(yy, H), z * w(y)]); flat(p, (.09, np.linalg.norm(tip - u), .09), RUST[1], (u + tip) / 2, aim(tip - u), IRON)
            if r.random() < .8:		# strings of glass
                p.lathe([(.03, 0)] + [(rr, -.14 * k - q) for k in range(1, 11) for rr, q in ((.05, 0), (.17, .05), (.05, .09))] + [(0, -1.6)], "5d7a72", PAINT, 9, tip); p.tube([tip - [0, 1.6, 0], tip + [s * .2, -1.9 - r.random() * 2, .4]], .02, "2a2623", WIRE, 4)
    for c in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        box(p, 1.1, 1.4, 1.1, GREY[1], STONE, (c[0] * w(0), -1.1, c[1] * w(0)), None, .06)
    return p


def transformer(seed):
    """A tank of oil with fins and three tall bushings, on a pad."""
    p = Piece(seed)
    box(p, 5.2, 1.3, 3.8, GREY[1], STONE, (0, -1.05, 0), None, .05); box(p, 3.2, 2.5, 1.7, "5d6a5e", PAINT, (0, .25, 0), None, .07); box(p, 3.4, .14, 1.9, STEEL[1], PAINT, (0, 2.75, 0), None, .02)
    for s in (-1, 1):
        for i in range(9):
            box(p, .07, 1.9, .55, ["5d6a5e", "556155"][i % 2], PAINT, (-1.3 + i * .325, .5, s * 1.18), None, .01)
        p.tube([(-1.4, .6, s * 1.18), (1.4, .6, s * 1.18)], .07, RUST[0], IRON, 7); p.tube([(-1.4, 2.3, s * 1.18), (1.4, 2.3, s * 1.18)], .07, RUST[0], IRON, 7)
    for i in range(3):
        x = -1. + i; t = rot(Z, -.18 * (i - 1)); b = np.array([x, 2.88, 0]); p.lathe([(.16, 0)] + [(rr, .12 * k + q) for k in range(1, 12) for rr, q in ((.09, 0), (.20, .03), (.09, .07))] + [(.04, 1.5), (.04, 1.75), (0, 1.75)], ["6b4a3a", "7a5542", "6b4a3a"][i], PAINT, 12, b, t)
    p.lathe([(0, -1.0), (.34, -1.0), (.36, -.9), (.36, .9), (.34, 1.0), (0, 1.0)], "5d6a5e", PAINT, 18, (0, 3.5, -.95), rot(Z, math.pi / 2)); p.tube([(.9, 3.2, -.95), (.9, 2.8, -.6)], .06, RUST[0], IRON, 6)
    return p


def cask(seed):
    """A tall store of spent fuel: poured concrete, vents at the foot, a bolted lid, a yellow trefoil."""
    p = Piece(seed)
    R = 1.35
    p.lathe([(0, -.4), (R + .1, -.4), (R + .1, .12), (R, .2), (R, 4.5), (R - .1, 4.65), (0, 4.65)], GREY[seed % 3], STONE, 36); p.lathe([(R - .2, 4.65), (R - .2, 4.85), (0, 4.9)], STEEL[1], PAINT, 30)
    for i in range(12):
        a = i * math.pi / 6; p.lathe([(.07, 4.84), (.07, 4.95), (0, 4.96)], RUST[0], IRON, 6, ((R - .36) * math.cos(a), 0, (R - .36) * math.sin(a)))
    for i in range(4):
        a = i * math.pi / 2 + .785; p.bar((.1, .3, .8), DARK, RUBBER, ((R + .02) * math.cos(a), .45, (R + .02) * math.sin(a)), rot(Y, -a), .01); p.bar((.1, .25, .8), DARK, RUBBER, (R * math.cos(a), 4.1, R * math.sin(a)), rot(Y, -a), .01)
    box(p, .8, .8, .04, WARN, PAINT, (0, 2.3, R + .01), None, .004); trefoil(p, (0, 2.7, R + .04), .32, np.eye(3))
    for k in (1.5, 3.4):
        p.lathe([(R + .01, k - .04), (R + .03, k - .04), (R + .03, k + .04), (R + .01, k + .04)], RUST[0], IRON, 36)
    return p


def fence(seed, L=6.):
    """Two bays of palisade, wire along the top, one bay pushed over."""
    p = Piece(seed)
    r = p.rng
    lean = [0, 0] if seed % 2 else [0, .55]
    for b in range(2):
        t = rot(X, lean[b]); o = np.array([-L / 2 + b * L / 2, 0, 0])
        for y in (.5, 2.0):
            flat(p, (.07, L / 2, .05), RUST[1], o + t @ np.array([L / 4, y, 0]), t @ rot(Z, math.pi / 2), IRON)
        for i in range(17):
            if r.random() < .9:
                x = (i + .5) * L / 34; flat(p, (.075, 2.35, .02), STEEL[i % 3] if i % 4 else RUST[0], o + t @ np.array([x, 1.25, .035]), t @ rot(Z, r.normal() * .012), IRON)
    for x in (-L / 2, 0, L / 2):
        flat(p, (.11, 3.3, .11), STEEL[0], (x, 1.15, -.04), np.eye(3), IRON); p.tube([(x, 2.7, -.04), (x, 3.0, .28)], .03, STEEL[0], IRON, 5)
    for k in range(3):
        t = np.linspace(-L / 2, L / 2, 14); p.tube([(x, 2.78 + k * .1 - .05 * math.sin((x + L / 2) * 2 * math.pi / L * 1.) ** 2, .05 + k * .1) for x in t], .008, "4a3a30", WIRE, 3)
    return p


def sign(seed):
    """The plant's board at the gate."""
    p = Piece(seed)
    for s in (-1, 1):
        box(p, .55, 3.4, .55, GREY[1], STONE, (s * 2.9, -.6, 0), None, .05)
    box(p, 5.3, 1.9, .16, GREY[0], STONE, (0, .75, 0), None, .03)
    words(p, "COMANCHE PEAK", .36, .03, "3c3a33", PAINT, (0, 2.1, .09), np.eye(3), (6,)); words(p, "STEAM ELECTRIC", .24, .02, "3c3a33", PAINT, (.35, 1.55, .09), np.eye(3), (3, 10))
    box(p, .74, .74, .03, WARN, PAINT, (-2.0, .86, .09), rot(Z, .05), .004); trefoil(p, (-2.0, 1.23, .125), .30, rot(Z, .05))
    return p


REACTOR = {
    "tower_a": lambda: tower(2), "tower_b": lambda: tower(3), "dome_a": lambda: dome(4, number="1"), "dome_b": lambda: dome(5, number="2"), "rim": lambda: rim(6), "water": lambda: water(),
    "pylon": lambda: pylon(7), "transformer": lambda: transformer(8), "cask_a": lambda: cask(9), "cask_b": lambda: cask(10), "fence_a": lambda: fence(11), "fence_b": lambda: fence(12), "sign": lambda: sign(13),
    "fire_drum": lambda: fire_drum(2), "drums": lambda: drums(4), "rubble_a": lambda: rubble(4), "rubble_b": lambda: rubble(9, 1.0, 18),
}

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in REACTOR.items()})
