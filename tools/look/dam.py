"""Belton Dam: dam.glb. python3 tools/look/dam.py <dam.glb>
See scrap.py for the tools it is cut with. Ironhide's plates, pikes and guards come from horde.glb."""
import math
import sys

import numpy as np

from dome import plain
from scrap import BONE, IRON, PAINT, RUBBER, SACK, SHEETS, STONE, WIRE, WOOD, X, Y, Z, aim, links, rag, rock, rot, save, spike, words
from things import Piece, box

GREY = ["8d877a", "817b6f", "968f81"]
DAMP = "5a564b"
RUST = ["6a4632", "5b4032", "7a4a30"]
GREEN = "4e5a4a"


def wall(p, prof, x0, x1, tones, n=14, chip=.06, crest=None):
    """Poured concrete with outline prof (z, y) run from x0 to x1, one lift of the forms after another."""
    r = p.rng
    prof = np.array(prof, float)
    xs = np.linspace(x0, x1, n + 1)
    m = len(prof)
    bite = np.clip(r.normal(0, 1, (n + 1, m)) - 1.3, 0, 1) * chip
    for k in range(m - 1):
        V, F, T = [], [], []
        L = np.linalg.norm(prof[k + 1] - prof[k])
        for i in range(n + 1):
            for j in (k, k + 1):
                z, y = prof[j]
                if crest is not None and y > crest[i]:
                    y = crest[i]
                V.append([xs[i], y - bite[i, j], z * (1 - bite[i, j] * .1)]); T.append([xs[i], (j - k) * L + k * 1.7])
        for i in range(n):
            a = i * 2; F += [[a, a + 3, a + 1], [a, a + 2, a + 3]]
        p.add(V, F, T, tones[k % len(tones)], STONE)
    for s, i in ((-1, 0), (1, n)):
        q = np.array([[xs[i], min(y, crest[i]) if crest is not None else y, z] for z, y in prof]); c = q.mean(0)
        p.add(np.vstack([q, [c]]), [f[::-s] for f in [[j, j + 1, m] for j in range(m - 1)] + [[m - 1, 0, m]]], np.vstack([q, [c]])[:, [2, 1]], tones[0], STONE)


def monolith(seed, W=12.8, H=10., D=7.):
    """One block of the dam. The dry side, which people see, is +z: a steep face, a gallery door, drains, and what water has done to it."""
    p = Piece(seed)
    r = p.rng
    a, b = W / 2, D / 2
    top = H - 1.05		# the crest runs level, so a block that stands lower on the hill is taller
    xs = np.linspace(-a, a, 15)
    at = r.uniform(-3, 3)
    crest = np.full(15, 99.) if seed % 2 else top - 1.5 * np.exp(-((xs - at) / 1.5) ** 4) * r.uniform(.8, 1.3)
    face = lambda y: np.interp(y, [0, .9, top - .9, top], [b, b - .12, b - .18 * top - .1, b - .18 * top + .3] if top < 10 else [b, b - .12, b - 1.9, b - 1.5])		# how far out the dry face stands at y
    ys = [-4., 0, .9] + [y for y in np.arange(2.4, top - 1.4, 1.5)] + [top - .9, top]
    prof = [(face(y), y) for y in ys] + [(-b + .15, top), (-b, -4.)]
    wall(p, prof, -a + .03, a - .03, GREY, 14, .07, crest)
    # a line of shadow at every lift, where the forms met
    for y in ys[2:-2]:
        plain(p, [(np.array([0, y, face(y) + .012]), (W - .1, .035, .02), 0)], DAMP, STONE)
    for x in (-a + .55, a - .55):		# pilasters hide the joints between blocks
        for y0, y1 in zip(ys[:-1], ys[1:]):
            z = (face(y0) + face(y1)) / 2; t = math.atan2(face(y1) - face(y0), y1 - y0)
            p.bar((1.05, (y1 - y0) / math.cos(t) + .05, .42), GREY[2], STONE, (x, (y0 + y1) / 2, z - .02), rot(X, t), .05)
    # parapet and crest road rail
    for i in range(14):
        x = (xs[i] + xs[i + 1]) / 2
        if min(crest[i], crest[i + 1]) < top:
            spikes = [(x + r.uniform(-.3, .3), min(crest[i:i + 2]) - .2, r.uniform(-1.5, 1.)) for _ in range(3)]
            for q in spikes:
                spike(p, q, np.array(q) + [r.normal() * .25, r.uniform(.5, 1.1), r.normal() * .4], .024, RUST[1])
            continue
        if r.random() < .88:
            p.bar((xs[1] - xs[0] - .03, .78, .26), GREY[i % 3], STONE, (x, top + .38, face(top) - .16), None, .03)
            p.bar((xs[1] - xs[0], .16, .36), GREY[2], STONE, (x, top + .84, face(top) - .16), None, .03)
    # gallery door or drain mouths
    if seed % 3 == 0:
        z = face(1.1)
        box(p, 1.5, 2.4, .35, GREY[2], STONE, (1.8, .0, z - .06), None, .05); box(p, 1.1, 2.1, .1, "121210", RUBBER, (1.8, 0, z + .09)); box(p, 1.0, 2.0, .06, GREEN, PAINT, (1.35, .02, z + .45), rot(Y, 1.1), .02)
        words(p, "GALLERY 2", .24, .01, "b9ad8c", PAINT, (1.8, 2.52, z + .13))
    for x in np.arange(-a + 1.9, a - 1.5, 2.3):
        y = 2.9 + r.normal() * .1
        z = face(y)
        p.lathe([(.11, -.05), (.17, -.05), (.17, .12), (.11, .12), (.11, -.05)], RUST[0], IRON, 14, (x, y, z), rot(X, math.pi / 2)); p.lathe([(0, .03), (.11, .03)], "0e0e0c", RUBBER, 14, (x, y, z), rot(X, math.pi / 2))
        L = y - .2		# lime and rust below each
        for k in range(3):
            w = r.uniform(.05, .22); h = L * r.uniform(.5, 1.); yy = y - .15 - h / 2; t = math.atan2(face(yy + .2) - face(yy - .2), .4)
            plain(p, [(np.array([x + r.normal() * .08, yy, face(yy) + .014 + k * .003]), (w, h, .012), t)], ["5d3c28", "b3aa97", DAMP][k], STONE)
    for k in range(16):		# what has run down from the top
        x = r.uniform(-.44, .44) * W; h = r.uniform(1.2, 5.2); y = top - .3 - h / 2; t = math.atan2(-.25, 1)
        for q in range(max(1, int(h / 1.3))):
            yy = top - .4 - (q + .5) * 1.3
            if yy > .7 and yy < min(crest) - .6:
                plain(p, [(np.array([x, yy, face(yy) + .016]), (r.uniform(.12, .5), 1.32, .012), math.atan2(face(yy + .2) - face(yy - .2), .4))], [DAMP, "4b473d", "6a6456"][k % 3], STONE)
    x, y = r.uniform(-4, 0), .9		# a crack that has been through the whole block
    path = [(x, y)]
    while y < top - .3:
        x += r.normal() * .35; y += r.uniform(.3, .6); path.append((np.clip(x, -a + 1.3, a - 1.3), min(y, top - .2)))
    for (x0, y0), (x1, y1) in zip(path[:-1], path[1:]):
        m = (y0 + y1) / 2
        p.bar((r.uniform(.04, .11), math.hypot(x1 - x0, y1 - y0) + .05, .03), "1d1b17", RUBBER, ((x0 + x1) / 2, m, face(m) + .012), rot(X, math.atan2(face(m + .2) - face(m - .2), .4)) @ rot(Z, math.atan2(x0 - x1, y1 - y0)), .004)
    return p


def bank(seed, L=15., H=8.2, D=9.):
    """Loose rock tipped against the end of the wall, high at x 0 and running out along +x."""
    p = Piece(seed)
    r = p.rng
    for i in range(int(L * D * .62)):
        x = r.random() ** 1.25 * L; z = r.uniform(-.5, .5) * D
        h = H * (1 - x / L) ** 1.1 * (1 - (abs(z) / (D * .5)) ** 2 * .75)
        R = r.uniform(.8, 1.9) * (1.15 - .4 * x / L)
        rock(p, (x + R * .3, h - R * .55, z), R, seed * 31 + i, ["8d867a", "7c7466", "9a9283", "6f685b"][i % 4])
    return p


def spillway(seed, W=10., H=3., D=8.):
    """The low weir between the blocks: a rounded crest, a worn apron toward +z, teeth at its foot."""
    p = Piece(seed)
    b = D / 2
    prof = [(b, -3.), (b, .35), (b - 1.2, .45), (1.4, 1.25), (.2, 2.15), (-.8, 2.8), (-1.6, H - .03), (-2.3, 2.85), (-2.9, 2.2), (-b, 2.0), (-b, -3.)]
    wall(p, prof, -W / 2, W / 2, [GREY[1], DAMP, GREY[0]], 16, .09)
    for x in np.arange(-4.2, 4.3, 1.4):
        p.bar((.62, .75, .7), GREY[2], STONE, (x, .70, b - .7), rot(X, -.05), .08)
    r = p.rng
    for k in range(7):
        x = r.uniform(-4.5, 4.5); z = r.uniform(.2, 2.6); y = np.interp(z, [.2, 1.4, 2.8], [2.15, 1.25, .45]); spike(p, (x, y, z), (x + r.normal() * .2, y + r.uniform(.3, .8), z + .2), .02, RUST[1])
    return p


def gates(seed, W=13.2, H=12.3):
    """What stands over the weir: two piers, a footbridge broken in the middle, one curved gate jammed half up and another fallen."""
    p = Piece(seed)
    r = p.rng
    for s in (-1, 1):
        p.bar((1.5, H + 4.9, 6.4), GREY[0], STONE, (s * (W / 2 - .72), (H + .9) / 2 - 2, -.2), None, .16)
        p.bar((1.7, .5, 6.8), GREY[2], STONE, (s * (W / 2 - .72), H + .8, -.2), None, .05)
        for z in (-1.2, .9):
            box(p, .08, H - 1.6, .22, RUST[0], IRON, (s * (W / 2 - 1.5), 1.2, z))
    p.bar((1.1, H - .4, 5.6), GREY[1], STONE, (0, (H - .4) / 2, -.2), None, .14)
    # the walk along the top: whole on one side, hanging on the other
    for x0, x1, tilt in ((-W / 2 + 1.3, -.4, 0), (.5, 3.5, -.34)):
        L = x1 - x0
        q = rot(Z, tilt)
        c = np.array([x0, H + .1, 1.6])
        for z in (-.55, .55):
            p.bar((L, .30, .12), GREEN, PAINT, c + q @ np.array([L / 2, -.15, z]), q, .01)
        for i in range(int(L / .28)):
            if r.random() < .85:
                p.bar((.24, .04, 1.2), RUST[i % 3], IRON, c + q @ np.array([.14 + i * .28, .03, 0]), q, .004)
        for z in (-.58, .58):
            for y in (.5, 1.0):
                p.tube([c + q @ np.array([0, y, z]), c + q @ np.array([L, y + r.normal() * .05, z])], .022, GREEN, PAINT, 6)
            for i in range(int(L / 1.1) + 1):
                p.tube([c + q @ np.array([min(i * 1.1, L), 0, z]), c + q @ np.array([min(i * 1.1, L), 1.0, z])], .022, GREEN, PAINT, 6)
    # gates: a skin plate on two arms
    for s, lift, roll in ((-1, 1.25, .0), (1, -.1, .22)):
        w = 4.6
        o = np.array([s * 3.05, 4.4 + lift, 2.2 if s < 0 else 2.9])
        R = 3.1
        t0 = np.linspace(math.pi - .50, math.pi + .52, 9)
        q = rot(Z, roll)
        V, T = [], []
        for t in t0:
            for x in (-w / 2, w / 2):
                V.append(o + q @ np.array([x, math.sin(t) * -R, math.cos(t) * R])); T.append([x, t * R])
        p.add(V, [f for i in range(8) for f in ([i * 2, i * 2 + 1, i * 2 + 3], [i * 2, i * 2 + 3, i * 2 + 2])], T, GREEN, PAINT)
        for t in t0[1::2]:
            p.tube([o + q @ np.array([x, math.sin(t) * -R * .97, math.cos(t) * R * .97]) for x in (-w / 2, w / 2)], .09, GREEN, PAINT, 6)
        for x in (-w / 2 + .2, w / 2 - .2):
            p.tube([o + q @ np.array([x, math.sin(t) * -R * .98, math.cos(t) * R * .98]) for t in t0], .07, RUST[0], IRON, 6)
            for t in (t0[1], t0[-2]):
                p.tube([o + q @ np.array([x, 0, 0]), o + q @ np.array([x, math.sin(t) * -R * .97, math.cos(t) * R * .97])], .11, RUST[1], IRON, 7)
        if s < 0:
            for x in (-1.6, 1.6):
                links(p, o + np.array([x, 1.2, -R * .9]), (o[0] + x, H + .1, o[2] - R * .9), .10)
    return p


def powerhouse(seed, W=12., H=6., D=24.):
    """The pump room, long side on z, its doors on the east (+x). Steel sash, pilasters, a tin roof lantern. Fits its block."""
    p = Piece(seed)
    r = p.rng
    a, b = W / 2, D / 2
    box(p, W - .5, H - .7, D - .5, "9b8f78", STONE, (0, 0, 0), None, .05)
    box(p, W - .1, 4.2, D - .1, GREY[1], STONE, (0, -3.5, 0), None, .05)
    box(p, W, .35, D, GREY[2], STONE, (0, H - .95, 0), None, .05); box(p, W - .2, .55, .35, GREY[0], STONE, (0, H - .6, b - .22), None, .04); box(p, W - .2, .55, .35, GREY[0], STONE, (0, H - .6, -b + .22), None, .04)
    for s in (-1, 1):
        box(p, .35, .55, D - .2, GREY[0], STONE, (s * (a - .22), H - .6, 0), None, .04)
    sides = [(rot(Y, math.pi / 2), a, D, 6, True), (rot(Y, -math.pi / 2), a, D, 6, False), (np.eye(3), b, W, 3, False), (rot(Y, math.pi), b, W, 3, False)]
    for t, e, L, n, doors in sides:
        w = L / n
        for i in range(n + 1):
            x = np.clip(-L / 2 + i * w, -L / 2 + .35, L / 2 - .35); box(p, .62, H - 1.3, .28, GREY[0], STONE, t @ np.array([x, .6, e - .2]), t, .04)
        for i in range(n):
            x = -L / 2 + (i + .5) * w
            if doors and i in (1, 4):		# a big roll door, one half up, and the way in
                box(p, 2.9, 3.5, .1, "11110f", RUBBER, t @ np.array([x, .0, e - .23]), t); h = 1.5 if i == 1 else 3.3
                for k in range(int(h / .16)):
                    box(p, 2.84, .15, .05, GREEN, PAINT, t @ np.array([x, 3.42 - k * .16, e - .15 + .015 * (k % 2)]), t, .01)
                for q in (-1, 1):
                    box(p, .16, 3.6, .22, RUST[0], IRON, t @ np.array([x + q * 1.5, 0, e - .14]), t)
                box(p, 3.2, .26, .2, RUST[1], IRON, t @ np.array([x, 3.55, e - .12]), t)
                continue
            # a tall window of small panes, most of them gone
            ww, hh, y0 = min(w - 1.2, 2.5), 2.9, 1.25
            box(p, ww, hh, .08, "141614", RUBBER, t @ np.array([x, y0, e - .24]), t); box(p, ww + .3, .18, .3, GREY[2], STONE, t @ np.array([x, y0 - .18, e - .18]), t, .03)
            nx, ny = 5, 7
            for k in range(nx + 1):
                box(p, .045, hh, .05, RUST[0], IRON, t @ np.array([x - ww / 2 + k * ww / nx, y0, e - .18]), t)
            for k in range(ny + 1):
                box(p, ww, .04, .05, RUST[0], IRON, t @ np.array([x, y0 + k * hh / ny, e - .18]), t)
            for k in range(nx * ny):
                if r.random() < .30:
                    c = np.array([x - ww / 2 + (k % nx + .5) * ww / nx, y0 + (k // nx) * hh / ny + .02, e - .185]); box(p, ww / nx - .05, hh / ny - .05, .01, ["6d7f7a", "8a938c", "54625e"][k % 3], PAINT, t @ c, t)
            if r.random() < .35:
                for k in range(4):
                    box(p, ww + .5, .2, .04, "6b563a", WOOD, t @ np.array([x, y0 + .3 + k * .65, e - .12]), t @ rot(Z, r.normal() * .07), .006)
        for k in range(9):
            h = r.uniform(.8, 2.6); x = r.uniform(-.46, .46) * L; plain(p, [(t @ np.array([x, H - 1. - h / 2, e - .243]), tuple(np.abs(t @ np.array([r.uniform(.1, .5), 0, .012])) + [0, h, 0]), 0)], [DAMP, "6b5a44", "5d3c28"][k % 3], STONE)
    words(p, "BELTON PUMP No. 2", .62, .03, "3c3a33", PAINT, (a + .02, H - .86, 0), rot(Y, math.pi / 2), (4, 13))
    # roof: felt, a long lantern, stacks
    box(p, W - .8, .05, D - .8, "4a463e", PAINT, (0, H - .6, 0))
    for k in range(5):
        z = -b + 3 + k * 4.4; box(p, 2.4, .42, 3., GREY[0], PAINT, (0, H - .56, z), None, .03); box(p, 2.2, .05, 2.8, "20241f", RUBBER, (0, H - .13, z))
    return p


def penstock(seed, L=17.):
    """A riveted main a metre and a half across, on saddles, with a valve. Runs along +x from the origin."""
    p = Piece(seed)
    R = .78
    c = 1.25
    t = np.linspace(0, 2 * math.pi, 29)
    V, F, T = [], [], []
    n = 20
    for i in range(n + 1):
        x = L * i / n
        for k in t:
            V.append([x, c + R * math.sin(k), R * math.cos(k)]); T.append([x, k * R])
    hole = {(12, j) for j in range(3, 9)} | {(13, j) for j in range(4, 8)}
    for i in range(n):
        for j in range(28):
            if (i, j) not in hole:
                a = i * 29 + j; F += [[a, a + 30, a + 1], [a, a + 29, a + 30]]
    p.add(V, F, T, GREEN, PAINT)
    for x in np.arange(0, L + .1, L / 5):
        p.tube([(x, c + R * 1.05 * math.sin(k), R * 1.05 * math.cos(k)) for k in t[:-1]], .07, RUST[0], IRON, 6, closed=True)
        for k in t[:-1:2]:
            p.lathe([(0, .05), (.03, .04), (.035, 0)], RUST[1], IRON, 6, (x + .06, c + R * 1.05 * math.sin(k), R * 1.05 * math.cos(k)), rot(Z, -math.pi / 2))
    for x in np.arange(L / 10, L, L / 5):
        p.bar((.7, .62, 1.9), GREY[1], STONE, (x, .31, 0), None, .06)
    x = L * .30
    box(p, .8, 1.1, .8, RUST[0], IRON, (x, c + R - .1, 0), None, .08); p.tube([(x, c + R + .9, 0), (x, c + R + 1.5, 0)], .06, RUST[1], IRON, 8)
    k = np.linspace(0, 2 * math.pi, 23)[:-1]
    p.tube([(x + .5 * math.cos(q), c + R + 1.45, .5 * math.sin(q)) for q in k], .04, "7a2f24", PAINT, 7, closed=True)
    for q in range(4):
        p.tube([(x, c + R + 1.45, 0), (x + .5 * math.cos(q * math.pi / 2), c + R + 1.45, .5 * math.sin(q * math.pi / 2))], .03, "7a2f24", PAINT, 6)
    return p


def charges(seed):
    """Ironhide's way with concrete: six drums of it lashed round a post of scrap, wired."""
    p = Piece(seed)
    r = p.rng
    for i in range(5):
        a = i * 1.257
        c = np.array([math.cos(a) * .36, 0, math.sin(a) * .36])
        p.lathe([(0, 0), (.18, 0), (.18, .02), (.172, .05), (.172, .62), (.18, .65), (.18, .67), (0, .67)], ["7a2f24", "6a4632", "59543f"][i % 3], PAINT, 16, c, dent=.006); p.lathe([(.174, .25), (.176, .25), (.176, .42), (.174, .42)], "b98a3c", PAINT, 16, c)
    for y in (.2, .5):
        p.tube([(math.cos(k) * .56, y + r.normal() * .01, math.sin(k) * .56) for k in np.linspace(0, 2 * math.pi, 15)[:-1]], .018, "8a7a55", SACK, 5, closed=True)
    box(p, .30, .20, .22, "6b563a", WOOD, (0, .67, 0), rot(Y, .4)); p.lathe([(0, .03), (.05, .025), (.055, 0)], "b9ad8c", BONE, 14, (0, .80, .115), rot(X, math.pi / 2))
    t = np.linspace(0, 1, 16)
    for k in range(3):
        d = np.array([math.cos(k * 2.1), 0, math.sin(k * 2.1)])
        p.tube([(d * .35 * q + [0, .86 - .6 * q * q + .12 * math.sin(q * 9), 0]) for q in t], .007, ["7a2f24", "1a1816", "b98a3c"][k], WIRE, 4)
    return p


def plunger(seed):
    """The box it all runs to, on a crate, with its reel."""
    p = Piece(seed)
    for i in range(4):
        box(p, .9, .14, .03, "7a6444", WOOD, (0, .02 + i * .15, .30)); box(p, .9, .14, .03, "7a6444", WOOD, (0, .02 + i * .15, -.30)); box(p, .03, .14, .6, "6b563a", WOOD, (.44, .02 + i * .15, 0)); box(p, .03, .14, .6, "6b563a", WOOD, (-.44, .02 + i * .15, 0))
    box(p, .94, .03, .66, "7a6444", WOOD, (0, .61, 0)); box(p, .26, .32, .22, "7a2f24", PAINT, (.1, .64, 0), None, .02); p.tube([(.1, .96, 0), (.1, 1.18, 0)], .012, "77736a", IRON, 6); p.tube([(-.05, 1.18, 0), (.25, 1.18, 0)], .018, "3b3733", WOOD, 7)
    p.lathe([(0, 0), (.26, 0), (.26, .03), (.09, .04), (.09, .26), (.26, .27), (.26, .30), (0, .30)], "6b563a", WOOD, 20, (-.75, .26, .2), rot(X, math.pi / 2)); p.lathe([(.18, .045), (.19, .15), (.18, .255)], "1a1816", RUBBER, 20, (-.75, .26, .2), rot(X, math.pi / 2))
    t = np.linspace(0, 1, 26); p.tube(np.column_stack([-.75 + 1.5 * t, .03 + 0 * t, .5 + .3 * np.sin(t * 7)]), .008, "1a1816", RUBBER, 4)
    return p


def skiff(seed, L=4.4):
    """A fishing boat the lake left behind, on its side. Bow to +z."""
    p = Piece(seed)
    n, m = 16, 12
    V, F, T = [], [], []
    for i in range(n + 1):
        u = i / n
        w = .72 * (1 - max(0, (u - .45) / .55) ** 2.2); h = .55 + .28 * u ** 2; keel = .30 * max(0, (u - .6) / .4) ** 2
        for j in range(m + 1):
            a = math.pi * (j / m - .5); q = np.sign(math.sin(a)) * abs(math.sin(a)) ** .7
            V.append([w * q, keel + (h - keel) * (1 - math.cos(a) ** .8), (u - .5) * L]); T.append([a * .6, u * L])
    for i in range(n):
        for j in range(m):
            a = i * (m + 1) + j; F += [[a, a + 1, a + m + 2], [a, a + m + 2, a + m + 1]]
    q = Piece(seed); q.add(V, F, T, "6d7f7a", PAINT)
    for s in (0, m):
        q.tube([V[i * (m + 1) + s] for i in range(n + 1)], .028, "a39c86", PAINT, 6)
    q.add([V[j] for j in range(m + 1)], [[0, j, j + 1] for j in range(1, m)], [[V[j][0], V[j][1]] for j in range(m + 1)], "6d7f7a", PAINT)
    for z in (-1.5, -.3, .8):
        box(q, 1.2, .04, .26, "6b563a", WOOD, (0, .36, z))
    box(q, .3, .42, .22, "3b3733", PAINT, (0, .45, -L / 2 - .12), None, .05); q.tube([(0, .45, -L / 2 - .12), (0, -.15, -L / 2 - .16)], .05, "3b3733", PAINT, 7)
    p.put(q, (0, .12, 0), rot(Z, .62))
    return p


def driftwood(seed, n=9):
    """Bleached trunks stacked where the last flood dropped them."""
    p = Piece(seed)
    r = p.rng
    for i in range(n):
        L = r.uniform(1.6, 4.2); R = r.uniform(.06, .19)
        a = r.uniform(0, math.pi); c = np.array([r.normal() * .9, R + .22 * (i // 3) + r.random() * .06, r.normal() * .6]); d = np.array([math.cos(a), r.normal() * .09, math.sin(a)])
        t = np.linspace(-.5, .5, 7)
        path = np.array([c + d * L * k + np.array([0, .06 * math.sin(k * 7 + i), .08 * math.sin(k * 5 + i * 2)]) for k in t])
        p.tube(path, R, ["a5977e", "94866e", "b3a68c"][i % 3], WOOD, 8, taper=[1, 1.05, 1, .92, .85, .72, .5])
        for k in range(int(r.integers(1, 4))):
            q = path[int(r.integers(2, 6))]; e = np.array([r.normal(), r.uniform(.2, 1.), r.normal()]); p.tube([q, q + e / np.linalg.norm(e) * r.uniform(.2, .8)], R * .35, "a5977e", WOOD, 5, taper=[1, .3])
    return p


def bedding(seed):
    """Where the ghouls lie up: mattresses gone black, rags, cans."""
    p = Piece(seed)
    r = p.rng
    for i in range(3):
        c = np.array([r.uniform(-1.1, 1.1), .09, r.uniform(-.8, .8)]); q = rot(Y, r.random() * 3)
        box(p, .9, .16, 1.9, ["5b5240", "4a4335", "6a5f4b"][i], SACK, c - [0, .08, 0], q @ rot(Z, r.normal() * .05), .06)
    for i in range(6):
        c = np.array([r.uniform(-1.5, 1.5), .14, r.uniform(-1.3, 1.3)]); rag(p, c, r.uniform(.5, 1.), r.uniform(.5, 1.), ["4d4636", "5a3b30", "3d4240"][i % 3], rot(Y, r.random() * 6) @ rot(X, 1.45), seed + i, .8)
    for i in range(14):
        c = np.array([r.uniform(-1.8, 1.8), .05, r.uniform(-1.5, 1.5)]); p.lathe([(0, 0), (.035, 0), (.035, .11), (0, .11)], ["77736a", "7a3a2c", "6a4632"][i % 3], IRON, 9, c, rot(Z, 1.57) @ rot(X, r.random() * 6))
    return p


DAM = {
    "mono_w": lambda: monolith(6, H=18.2), "mono_a": lambda: monolith(3, H=14.4), "mono_b": lambda: monolith(4, H=10.5), "mono_e": lambda: monolith(5, H=9.), "bank": lambda: bank(16), "slip": lambda: bank(17, 7., 3.2, 5.), "spillway": lambda: spillway(6), "gates": lambda: gates(7), "powerhouse": lambda: powerhouse(8), "penstock": lambda: penstock(9),
    "charges": lambda: charges(10), "plunger": lambda: plunger(11), "skiff": lambda: skiff(12), "driftwood_a": lambda: driftwood(13), "driftwood_b": lambda: driftwood(15, 6), "bedding": lambda: bedding(14),
}

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in DAM.items()})
