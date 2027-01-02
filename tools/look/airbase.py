"""Connally field, the Brotherhood's air base north of Waco: airbase.glb. python3 tools/look/airbase.py <airbase.glb>
See scrap.py for the tools it is cut with. Guns, lamps, walls and banners come from span.glb."""
import math
import sys

import numpy as np

from dome import plain
from scrap import CLOTH, IRON, PAINT, RUBBER, SACK, STONE, X, Y, Z, aim, bag, blend, ell, limb, basket, hedgehog, rot, save, spike, stores, tent, tyre, words
from span import AMBER, ARMOUR, ARMOUR2, BLUE, DARK, OLIVE, PALE, POURED, carrier, chevrons, flat, heads, lamp
from things import Piece, box

SKIN = ["8a8f88", "7d8480", "96988e"]		# what is left of pale grey on sheet iron
RIB = "59605e"


def ribbed(p, pts, z0, z1, tone, pitch=.38, rise=.05, holes=.0):
    """Sheet iron bent along pts (x, y) and run from z0 to z1, its ribs across the run like a quonset hut's."""
    pts = np.array(pts, float)
    d = np.gradient(pts, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True)
    n = np.column_stack([d[:, 1], -d[:, 0]])
    m = max(2, int((z1 - z0) / pitch)) * 4
    V, F, T = [], [], []
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    k = len(pts)
    for i in range(m + 1):
        z = z0 + (z1 - z0) * i / m; o = rise * (1 if i % 4 in (1, 2) else 0)
        for j in range(k):
            q = pts[j] - n[j] * o; V.append([q[0], q[1], z]); T.append([run[j], z])
    gone = set()
    for _ in range(int(holes)):
        a, b = int(p.rng.integers(1, m - 9)), int(p.rng.integers(0, k - 2))
        gone |= {(i, b) for i in range(a, a + int(p.rng.integers(3, 9)))}
    for i in range(m):
        for j in range(k - 1):
            if (i, j) in gone:
                continue
            a = i * k + j; F += [[a, a + 1, a + k + 1], [a, a + k + 1, a + k]]
    p.add(V, F, T, tone, PAINT)


def hangar(seed, W=33., H=12., D=28.):
    """A steel aircraft shed, its doors to +z: one leaf run back a little, the rest shut and plated over. Fits its block."""
    p = Piece(seed)
    r = p.rng
    a, b = W / 2 - .35, D / 2 - .35
    wall = 6.3
    arc = [(a * math.cos(t), wall + (H - .5 - wall) * math.sin(t)) for t in np.linspace(0, math.pi, 25)]
    box(p, 2 * a + .5, 3., 2 * b + .5, POURED[1], STONE, (0, -2.97, 0), None, .05)		# the slab, and what it stands on where the ground falls away
    ribbed(p, arc, -b, b, SKIN[seed % 3], .42, .05, 5)
    for s in (-1, 1):
        ribbed(p, [(s * a, .9), (s * a, 3.6), (s * a, wall)][::s], -b, b, SKIN[(seed + 1) % 3], .42, .05)
        p.bar((.7, 1.1, D - .3), POURED[0], STONE, (s * (a - .05), .55, 0), None, .05)
        box(p, .30, .35, D - .4, RIB, PAINT, (s * a, wall - .2, 0), None, .03)
        for z in np.linspace(-b + .6, b - .6, 8):		# buttress frames
            p.bar((.45, wall, .30), RIB, PAINT, (s * (a + .08), wall / 2, z), None, .03)
            if r.random() < .8:		# high windows, most of them out
                box(p, .05, 1.1, 2.1, "141617", RUBBER, (s * (a + .03), 4.4, z + 1.9 if z < b - 2 else z - 1.9)); box(p, .07, .07, 2.2, RIB, PAINT, (s * (a + .05), 4.92, z + 1.9 if z < b - 2 else z - 1.9))
    for z in np.linspace(-b, b, 8):		# hoops stand a little proud of the roof
        q = np.array([(x * 1.008, wall + (y - wall) * 1.012, z) for x, y in arc]); p.tube(q, .13, RIB, PAINT, 6)
    # gables
    for s in (-1, 1):
        top = [(x, y) for x, y in arc]
        V = [[0, wall, s * (b - .04)]] + [[x, y, s * (b - .04)] for x, y in top]
        p.add(V, [[0, i, i + 1] for i in range(1, len(top))], [[v[0], v[1]] for v in V], SKIN[2], PAINT)
        for x in np.linspace(-a * .8, a * .8, 9):
            h = wall + (H - .5 - wall) * math.sqrt(max(0, 1 - (x / a) ** 2)); box(p, .16, h - wall, .12, RIB, PAINT, (x, wall, s * b), None, .02)
        box(p, 2 * a, .7, .5, RIB, PAINT, (0, wall - .35, s * b), None, .04)
    box(p, 2 * a, wall, .1, SKIN[1], PAINT, (0, 0, -b)); [box(p, .2, wall, .12, RIB, PAINT, (x, 0, -b - .06), None, .02) for x in np.linspace(-a, a, 9)]
    # doors: eight leaves on a rail; the dark between two of them
    n = 8
    w = 2 * (a - .5) / n
    box(p, 2 * a - .6, wall - .5, .1, "0d0e0f", RUBBER, (0, .0, b - .55))
    for i in range(n):
        x = -a + .5 + (i + .5) * w
        z = b - .16 if i % 2 else b + .06
        if i == 4:
            x += w * .52		# run back behind its neighbour
            z = b - .30
        q = np.array([x, .08, z])
        box(p, w - .04, wall - .55, .09, SKIN[i % 3], PAINT, q, None, .01)
        for u in (-.5, -.17, .17, .5):
            box(p, .11, wall - .6, .07, RIB, PAINT, q + [u * (w - .2), 0, .07], None, .01)
        for y in (.05, 1.9, 3.7, wall - .75):
            box(p, w - .1, .13, .08, RIB, PAINT, q + [0, y, .07], None, .01)
        for k in range(int(r.integers(1, 4))):		# plate welded over what was shot out
            s = r.uniform(.6, 1.7, 2); box(p, s[0], s[1], .04, [ARMOUR, ARMOUR2, OLIVE][k % 3], PAINT, q + [r.uniform(-.3, .3) * w, r.uniform(.4, wall - 2.6), .13], rot(Z, r.normal() * .05), .008)
        box(p, .8, .55, .05, "141617", RUBBER, q + [0, wall - 1.5, .06])
    chevrons(p, -a + .6, a - .6, .25, .45, b + .215, 1, .9)
    box(p, 2 * a - .4, .10, 1.1, POURED[1], STONE, (0, -.04, b - .1), None, .02)
    words(p, "CONNALLY", 1.35, .03, BLUE, PAINT, (0, wall + 1.1, b + .05), None, (5,) if seed % 2 else ()); words(p, str(3 + seed % 4), 1.5, .03, BLUE, PAINT, (-a + 2.3, 3.2, b + .24))
    for x in (-a * .55, 0, a * .55):		# roof ventilators
        y = wall + (H - .5 - wall) * math.sqrt(max(0, 1 - (x / a) ** 2)) - .15
        for z in (-b * .5, b * .35):
            p.lathe([(.34, 0), (.34, .20), (.50, .28), (.46, .42), (0, min(.5, H - y - .02))], RIB, PAINT, 16, (x, y, z))
    for s in (-1, 1):
        lamp(p, (s * (a - 1.2), wall + .5, b + .1), 0, .5)
    for k in range(16):
        s = 1 if k % 2 else -1; L = r.uniform(.8, 2.6)
        plain(p, [(np.array([s * (a + .065), wall - .4 - L / 2, r.uniform(-.47, .47) * D]), (.012, L, r.uniform(.1, .5)), 0)], ["5a3a28", "4d483f", "6b4532"][k % 3], PAINT)
    return p


def radar(seed, h=17., w=3.):
    """A search radar on a braced tower, three metres square."""
    p = Piece(seed)
    a = w / 2 - .12
    top = h - 3.6
    legs = [(-a, -a), (a, -a), (a, a), (-a, a)]
    k = lambda y: 1 - .42 * y / top
    for x, z in legs:
        box(p, .6, .35, .6, POURED[1], STONE, (x * .93, 0, z * .93))
        p.tube([(x, .2, z), (x * k(top), top, z * k(top))], .075, ARMOUR, PAINT, 6)
    n = 7
    for i in range(n):
        y0, y1 = .3 + i * (top - .3) / n, .3 + (i + 1) * (top - .3) / n
        for j in range(4):
            (x0, z0), (x1, z1) = legs[j], legs[(j + 1) % 4]
            A, B, C, E = [np.array([x * k(y), y, z * k(y)]) for x, z, y in ((x0, z0, y0), (x1, z1, y1), (x1, z1, y0), (x0, z0, y1))]
            for u, v in ((A, B), (C, E), (E, B)):
                d = v - u; flat(p, (.07, np.linalg.norm(d), .012), ARMOUR2, (u + v) / 2, aim(d, Y + .01 * X))
    box(p, 2.5, .10, 2.5, ARMOUR2, PAINT, (0, top, 0))
    for s in (-1, 1):
        for y in (.5, 1.0):
            p.tube([(s * 1.2, top + y, -1.2), (s * 1.2, top + y, 1.2)], .022, ARMOUR2, PAINT, 6); p.tube([(-1.2, top + y, s * 1.2), (1.2, top + y, s * 1.2)], .022, ARMOUR2, PAINT, 6)
        for z in (-1.2, 0, 1.2):
            p.tube([(s * 1.2, top, z), (s * 1.2, top + 1., z)], .022, ARMOUR2, PAINT, 6)
    p.lathe([(.42, 0), (.42, .5), (.30, .62), (.20, 1.2), (.20, 1.5)], OLIVE, PAINT, 18, (0, top + .08, 0))
    # the sail: a slice of a dish in open mesh
    c = np.array([0, top + 2.35, 0])
    R = 1.42
    dish = lambda u, v: c + np.array([u * R, v * .95, .55 * (u * u) + .25 * v * v - .15])
    for v in np.linspace(-1, 1, 11):
        p.tube([dish(u, v) for u in np.linspace(-1, 1, 13)], .013 if abs(v) < .99 else .032, PALE, PAINT, 5)
    for u in np.linspace(-1, 1, 11):
        p.tube([dish(u, v) for v in np.linspace(-1, 1, 7)], .016 if abs(u) < .99 else .032, PALE, PAINT, 5)
    for v in (-.6, .6):
        p.tube([c + [0, -.9, -.1], dish(0, v) - [0, 0, .05], dish(.8, v) - [0, 0, .06]], .035, ARMOUR2, PAINT, 6); p.tube([dish(0, v) - [0, 0, .05], dish(-.8, v) - [0, 0, .06]], .035, ARMOUR2, PAINT, 6)
    p.tube([c + [0, -.95, 0], c + [0, -.9, .8], c + [0, -.1, 1.15]], .03, ARMOUR2, PAINT, 6); box(p, .34, .26, .22, AMBER, PAINT, c + [0, -.2, 1.05], None, .03)
    for i in range(int(top / .36)):		# ladder
        y = .5 + i * .36; x = a * k(y); flat(p, (.03, .36, .03), ARMOUR2, np.array([x + .09, y, 0]), rot(X, math.pi / 2))
    for s in (-.18, .18):
        p.tube([(a + .09, .3, s), (a * k(top) + .09, top + .9, s)], .018, ARMOUR2, PAINT, 5)
    box(p, 1.3, 1.5, .8, OLIVE, PAINT, (0, 0, 0), None, .04)
    return p


def fuselage(seed, L=15., R=1.55):
    """An old transport that never left: its body on the ground, one wing stub, the tail fin up, the skin off in places. Nose to +z."""
    p = Piece(seed)
    r = p.rng
    zs = np.linspace(-L / 2, L / 2, 34)
    rad = R * np.interp(np.linspace(0, 1, 34), [0, .18, .38, .86, .95, 1], [.16, .55, 1., 1., .78, .30])
    lift = np.interp(np.linspace(0, 1, 34), [0, .38, 1], [1.05, 0, -.08]) * R
    seg = 26
    V, F, T = [], [], []
    for i, (z, q, y) in enumerate(zip(zs, rad, lift)):
        for j in range(seg + 1):
            t = 2 * math.pi * j / seg - math.pi / 2
            V.append([q * math.cos(t), R * .86 + y + q * math.sin(t), z]); T.append([t * q, z])
    bad = {(int(r.integers(4, 30)) + d, int(r.integers(5, 22)) + e) for _ in range(5) for d in range(int(r.integers(1, 4))) for e in range(3)}
    for i in range(33):
        for j in range(seg):
            if (i, j) in bad or (7 <= i <= 9 and 8 <= j <= 9 and False) or (16 <= i <= 18 and 2 <= j <= 6):
                continue
            a = i * (seg + 1) + j; F += [[a, a + 1, a + seg + 2], [a, a + seg + 2, a + seg + 1]]
    p.add(V, F, T, "9a9c94", PAINT)
    for i in range(1, 33, 2):		# frames
        q, y, z = rad[i] * .975, lift[i], zs[i]; p.tube([(q * math.cos(t), R * .86 + y + q * math.sin(t), z) for t in np.linspace(0, 2 * math.pi, 21)[:-1]], .035, RIB, PAINT, 5, closed=True)
    for i in range(9):
        for s in (-1, 1):
            z = -1.2 + i * .78; x = s * R * .985; p.lathe([(0, .02), (.15, .02), (.19, 0)], "141617", RUBBER, 12, (x, R * 1.05, z), rot(Z, -s * math.pi / 2))
    fin = np.array([[0, 2.6, -L / 2 + .2], [0, 5.3, -L / 2 - .1], [0, 5.4, -L / 2 + 1.3], [0, 2.9, -L / 2 + 3.2]])
    for s in (-1, 1):
        q = fin + [s * .07, 0, 0]; p.add(q, [[0, 1, 2], [0, 2, 3]], q[:, [2, 1]], "9a9c94", PAINT)
    p.tube(list(fin) + [fin[0]], .08, "8a8f88", PAINT, 6)
    for s in (-1, 1):
        q = np.array([[s * .3, 2.75, -L / 2 + .3], [s * 2.6, 2.85, -L / 2 + .5], [s * 2.6, 2.85, -L / 2 + 1.4], [s * .5, 2.75, -L / 2 + 2.2]]); p.add(q, [[0, 1, 2], [0, 2, 3]], q[:, [0, 2]], "8a8f88", PAINT); p.tube(list(q) + [q[0]], .05, "8a8f88", PAINT, 6)
    # a stub of wing, torn across
    w = np.array([[R * .8, .75, 1.9], [5.1, .95, 1.6], [4.7, .92, .6], [5.3, .95, -.2], [R * .8, .7, -1.3]])
    for s in (-.16, .16):
        q = w + [0, s, 0]; p.add(q, [[0, 1, 2], [0, 2, 4], [2, 3, 4]], q[:, [0, 2]], "9a9c94", PAINT)
    p.tube(w[[0, 1]], .17, "9a9c94", PAINT, 8); p.tube(w[[4, 3]], .10, "9a9c94", PAINT, 8)
    for k in range(7):
        q = w[1] + (w[3] - w[1]) * k / 6; spike(p, q - [.2, 0, 0], q + [r.uniform(.1, .6), r.normal() * .2, r.normal() * .1], .03)
    for s in (-1, 1):		# cockpit glass, gone
        box(p, .65, .42, .05, "0d0e0f", RUBBER, (s * .38, R * 1.32, L / 2 - .78), rot(X, -.75) @ rot(Y, s * .3))
    return p


def pole(seed, h=7.5):
    """A flag pole without its flag: span.glb has those."""
    p = Piece(seed)
    p.tube([(0, 0, 0), (0, h, 0)], .05, PALE, PAINT, 10, taper=[1.2, .8]); p.bar((.5, .35, .5), POURED[1], STONE, (0, .1, 0)); p.tube([(0, h - .1, 0), (.9, h - .1, 0)], .025, PALE, PAINT, 7)
    return p


def bowser(seed):
    """Fuel for the carriers: a tank on a two-axle trailer, nose to +z."""
    p = Piece(seed)
    for s in (-1, 1):
        for z in (-1.1, .1):
            tyre(p, (s * .95, .46, z), rot(Z, math.pi / 2), .46, .28)
        box(p, .12, .18, 4.2, ARMOUR2, PAINT, (s * .45, .78, -.1), None, .02); box(p, .30, .05, 2.3, OLIVE, PAINT, (s * .98, .98, -.5), None, .01)
        p.tube([(s * .45, .85, 1.9), (0, .8, 3.1)], .05, ARMOUR2, PAINT, 7)
    q = rot(X, math.pi / 2)
    p.lathe([(0, 0), (.45, .03), (.68, .14), (.74, .30), (.74, 3.5), (.68, 3.66), (.45, 3.77), (0, 3.8)], OLIVE, PAINT, 30, (0, 1.62, -2.0), q @ np.diag([1.15, 1, .95]), dent=.02)
    for z in (-1.1, .0, 1.0):
        p.lathe([(.755, -.03), (.77, 0), (.755, .03)], ARMOUR2, PAINT, 30, (0, 1.62, z), q @ np.diag([1.15, 1, .95]))
    p.lathe([(.26, 0), (.26, .12), (.30, .12), (.30, .17), (0, .19)], ARMOUR2, PAINT, 18, (0, 2.28, -.2)); box(p, .8, .5, .35, ARMOUR2, PAINT, (0, 1.0, -2.1), None, .03)
    t = np.linspace(0, 7 * math.pi, 60); p.tube(np.column_stack([.9 + .0 * t, 1.35 + .24 * np.cos(t), -.6 + .24 * np.sin(t) + t * .0]) + np.column_stack([.01 * t, 0 * t, 0 * t]), .03, DARK, RUBBER, 6)
    for k in range(2):
        words(p, "FUEL", .32, .01, PALE, PAINT, (.855 * (1 if k else -1), 1.55, -.1), rot(Y, math.pi / 2 * (1 if k else -1)))
    return p


def transport(seed):
    """The big carrier: span.glb's, grown to its block."""
    p = Piece(seed)
    p.put(carrier(seed), (0, 0, 0), None, 1.245)
    return p


def scout(seed, L=5., W=2., H=2.):
    """An open four-wheeled field car, square as a crate. Its own design. Nose to +z."""
    p = Piece(seed)
    a = W / 2
    def body(g):
        x, y, z = np.abs(g[..., 0]), g[..., 1], g[..., 2]
        deck = np.interp(z / L, [-.5, -.16, -.14, .12, .14, .5], [1.06, 1.06, 1.02, 1.02, 1.14, 1.00])
        d = np.maximum(np.maximum(x - (a - .10), np.abs(z) - L / 2 + .12), np.maximum(y - deck, .48 - y))
        for w in (-1.45, 1.45):
            d = np.maximum(d, -np.maximum(np.hypot(y - .42, z - w) - .54, a - .42 - x))
        d = np.maximum(d, -np.maximum(np.maximum(x - (a - .20), np.abs(z + .28) - 1.02), .62 - y))
        return d
    p.solid(body, (-a, .3, -L / 2), (a, 1.3, L / 2), .065, OLIVE, PAINT)
    for s in (-1, 1):
        for z in (-1.45, 1.45):
            tyre(p, (s * (a - .17), .43, z), rot(Z, math.pi / 2), .43, .30); p.lathe([(0, .04), (.10, .04), (.13, 0), (.22, .03), (.24, .0)], OLIVE, PAINT, 16, (s * (a - .01), .43, z), rot(Z, -s * math.pi / 2))
            box(p, .36, .05, 1.2, OLIVE, PAINT, (s * (a - .18), .96, z), None, .015)
        lamp_at = (s * .66, .80, L / 2 - .12)
        p.lathe([(0, .02), (.10, .015), (.12, 0), (.12, -.04)], PALE, IRON, 16, lamp_at, rot(X, math.pi / 2))
        p.tube([(s * .82, 1.05, .78), (s * .80, 1.62, .62)], .025, ARMOUR2, PAINT, 6)
        p.tube([(s * .84, 1.0, -1.30), (s * .84, 1.92, -1.22)], .035, ARMOUR2, PAINT, 7)
        for z in (.15, -.85):
            box(p, .52, .13, .50, "3a3022", SACK, (s * .42, .70, z), None, .05); box(p, .52, .52, .11, "3a3022", SACK, (s * .42, .80, z - .28), rot(X, -.14), .05)
        box(p, .16, .42, .30, OLIVE, PAINT, (s * .62, .62, -L / 2 + .06), None, .02)
    p.tube([(-.84, 1.92, -1.22), (.84, 1.92, -1.22)], .035, ARMOUR2, PAINT, 7); p.tube([(-.80, 1.62, .62), (.80, 1.62, .62)], .025, ARMOUR2, PAINT, 6); p.tube([(-.82, 1.06, .78), (.82, 1.06, .78)], .03, ARMOUR2, PAINT, 6)
    for k in range(8):
        box(p, .035, .30, .03, DARK, PAINT, (-.35 + k * .10, .62, L / 2 - .12))
    box(p, 1.8, .14, .12, ARMOUR2, PAINT, (0, .48, L / 2 - .08), None, .02)
    t = np.linspace(0, 2 * math.pi, 19)[:-1]; q = rot(X, -.55); c = np.array([-.42, 1.14, .48])
    p.tube([c + q @ np.array([math.cos(k) * .19, math.sin(k) * .19, 0]) for k in t], .015, DARK, RUBBER, 6, closed=True); p.tube([c, c + [0, -.22, .30]], .018, DARK, PAINT, 6); p.tube([c + q @ np.array([-.19, 0, 0]), c + q @ np.array([.19, 0, 0])], .012, DARK, PAINT, 5)
    tyre(p, (0, 1.1, -L / 2 + .25), rot(X, math.pi / 2 + .1), .41, .26)
    p.tube([(.7, 1.0, -1.7), (.72, 1.97, -2.1)], .008, DARK, RUBBER, 4)
    for k in range(3):
        bag(p, (-.45 + k * .45, 1.10, -1.72), .1 * k, 900 + k, .07)
    return p


def rack(seed, w=.56, h=1.68, d=.98):
    """A suit off its wearer: breast, back, shoulders and greaves on an iron stand, helm on the top bar. Faces +x."""
    p = Piece(seed)
    for s in (-1, 1):
        for x in (-.2, .2):
            p.bar((.04, h - .30, .04), ARMOUR2, PAINT, (x, (h - .30) / 2, s * (d / 2 - .03)), None, .004)
        p.bar((.46, .04, .04), ARMOUR2, PAINT, (0, .08, s * (d / 2 - .03)), None, .004)
        p.tube([(-.2, h - .3, s * (d / 2 - .03)), (.2, h - .3, s * (d / 2 - .03))], .018, ARMOUR2, PAINT, 6)
    for y in (.10, .52, h - .32):
        for x in (-.2, .2) if y < 1 else (0,):
            p.tube([(x, y, -d / 2 + .03), (x, y, d / 2 - .03)], .018, ARMOUR2, PAINT, 6)
    box(p, .42, .02, d - .08, ARMOUR2, PAINT, (0, .52, 0))
    chest = lambda g: np.maximum(np.maximum(blend(ell(g, (0, 1.02, 0), (.215, .25, .30)), limb(g, (.17, 1.18, 0), (.17, .82, 0), .03, .02), .06), .76 - g[..., 1]), g[..., 1] - 1.22)
    p.solid(chest, (-.28, .70, -.36), (.28, 1.28, .36), .024, ARMOUR, PAINT)
    for s in (-1, 1):
        for j in range(2):
            p.solid(lambda g, s=s, j=j: np.maximum(ell(g, (0, 1.16 - .09 * j, s * (.34 + .03 * j)), (.18, .15, .125)), (1.13 - .09 * j) - g[..., 1]), (-.22, .98, s * .36 - .17), (.22, 1.36, s * .36 + .17), .024, [ARMOUR, ARMOUR2][j], PAINT)
        p.solid(lambda g, s=s: np.maximum(np.maximum(limb(g, (0, .46, s * .20), (0, .14, s * .20), .12, .10), g[..., 1] - .47), .13 - g[..., 1]), (-.16, .08, s * .20 - .16), (.16, .5, s * .20 + .16), .024, ARMOUR, PAINT)
        p.solid(lambda g, s=s: np.maximum(blend(ell(g, (.04, .11, s * .20), (.19, .10, .095)), ell(g, (-.06, .12, s * .20), (.10, .11, .09)), .03), .105 - g[..., 1]), (-.2, .09, s * .20 - .13), (.26, .25, s * .20 + .13), .022, ARMOUR2, PAINT)
        p.lathe([(0, 0), (.055, 0), (.06, .03), (.06, .26), (.03, .32), (0, .32)], OLIVE, PAINT, 12, (-.20, .54, s * .12))
    q = np.diag([1.05, 1, .92])
    at = (0, h - .32, 0)
    p.lathe([(.12, .0), (.15, .0), (.155, .05), (.152, .165), (.147, .165)], ARMOUR, PAINT, 30, at, q); p.lathe([(.143, .16), (.143, .197)], "0c0d0e", RUBBER, 30, at, q); p.lathe([(.147, .193), (.153, .193), (.150, .28), (.12, .308), (0, .318)], ARMOUR, PAINT, 30, at, q)
    box(p, .016, .14, .034, "8a7440", PAINT, (.163, h - .30, 0)); box(p, .016, .09, .034, "8a7440", PAINT, (.158, h - .125, 0))
    for z in (-.03, .10):		# a blue coat folded over the bar
        V = np.array([[x, h - .29 - .30 * abs(x) / .2 * 1., z0] for x in (-.21, 0, .21) for z0 in (.28, .44)]); p.add(V, [[0, 1, 3], [0, 3, 2], [2, 3, 5], [2, 5, 4]], V[:, [0, 2]], BLUE, CLOTH); break
    return p


AIRBASE = {
    "transport": lambda: transport(8), "scout": lambda: scout(12), "rack": lambda: rack(13),
    "hangar_a": lambda: hangar(3), "hangar_b": lambda: hangar(4), "radar": lambda: radar(6), "fuselage": lambda: fuselage(7), "pole": lambda: pole(1), "bowser": lambda: bowser(9),
    "tent": lambda: tent(11), "stores": lambda: stores(15), "basket": lambda: basket(6), "hedgehog": lambda: hedgehog(5),
}

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in AIRBASE.items()})
