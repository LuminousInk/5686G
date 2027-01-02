"""The RobCo arena, as the Ironhide Horde's foundry: dome.glb. python3 tools/look/dome.py <dome.glb>
See scrap.py for the tools it is cut with. Plates, ladles, slag and the rest of the Horde's yard come from horde.glb."""
import math
import sys

import numpy as np

from scrap import (IRON, PAINT, RUBBER, SHEETS, SLAG, STONE, X, Y, Z, blend, carve, links, mouth, rot, save, slab, spike, tyre, words)
from things import Piece, box

CONCRETE = ["59544a", "4e4940", "645e50"]
SOOT = "3a352e"
TEAL, RED, CREAM = "3f6660", "7a2f24", "b3a88c"
STEEL = ["5d4636", "4f3d31", "664636"]


def plain(p, rows, tone, kind):
    """Many small boxes at once, twelve triangles each: centre, size, turn about X."""
    V, F, T = [], [], []
    n = 0
    for c, s, a in rows:
        q = rot(X, a)
        for axis in range(3):
            for side in (-1, 1):
                u, v = [k for k in range(3) if k != axis]
                face = []
                for a0, b0 in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    w = np.zeros(3); w[axis] = side * s[axis] / 2; w[u] = a0 * s[u] / 2; w[v] = b0 * s[v] / 2
                    face.append(w)
                V += [q @ w + c for w in face]; T += [(w[u] + c[0], w[v] + c[1]) for w in face]
                up = np.cross(face[1] - face[0], face[2] - face[0])[axis] * side > 0
                F += [[n, n + 1, n + 2], [n, n + 2, n + 3]] if up else [[n, n + 2, n + 1], [n, n + 3, n + 2]]
                n += 4
    p.add(V, F, T, tone, kind)


def terrace(p, w, y0, z0, rows, rise, run, seats, tone):
    """Concrete steps climbing toward +z with what is left of their seats."""
    r = p.rng
    for i in range(rows):
        y, z = y0 + i * rise, z0 + i * run
        p.bar((w, rise + .25, run + .12), CONCRETE[i % 3], STONE, (0, y - rise / 2 + .1, z), None, .03)
        gap = r.uniform(-w / 2, w / 2, 3)
        back, base = [], []
        for k in range(int(w / .56)):
            x = -w / 2 + .35 + k * .56
            if r.random() > seats or abs(x) < .6 or min(abs(gap - x)) < 1.1:
                continue
            lean = r.normal() * .06 - (1.1 if r.random() < .12 else 0)
            base.append((np.array([x, y + .55, z]), (.46, .06, .42), lean)); back.append((np.array([x, y + .80, z + .24]), (.46, .46, .05), .18 + lean))
        for group in (base, back):
            if group:
                plain(p, group, tone, PAINT)


def truss(p, path, depth, thick=.10):
    """A bent lattice rib along a path, its second chord hung `depth` below."""
    a = np.asarray(path, float)
    b = a - np.array([0, depth, 0])
    p.tube(a, thick, STEEL[0], PAINT, 7); p.tube(b, thick * .8, STEEL[1], PAINT, 7)
    for i in range(len(a) - 1):
        u, v = (a[i], b[i + 1]) if i % 2 else (b[i], a[i + 1])
        p.tube([u, v], thick * .42, STEEL[2], IRON, 5)


def ring(seed, H, w=17., d=9.):
    """One bay of the arena. Seats climb toward +z from a front wall on -z; the outside is ribbed concrete; the top is broken off."""
    p = Piece(seed)
    r = p.rng
    # front wall, boarded and plated
    p.bar((w, 2.7, .5), CONCRETE[0], STONE, (0, 1.35, -d / 2 + .25), None, .05)
    for k in range(5):
        x = -w / 2 + (k + .5) * w / 5
        if r.random() < .6:
            slab(p, w / 5 - .1, r.uniform(1.7, 2.5), .09, (x, 1.35, -d / 2 - .03), rot(Y, math.pi) @ rot(Z, r.normal() * .03), ["5f4a3c", "4b4f4c", "6b4532"][k % 3])
        else:
            box(p, w / 5 - .2, 1.5, .05, [TEAL, RED, CREAM][r.integers(3)], PAINT, (x, .6, -d / 2 - .02), None, .01)
    for k in range(7):
        x = r.uniform(-.47, .47) * w; spike(p, (x, 2.5, -d / 2), (x + r.normal() * .2, 3.3 + r.random() * .6, -d / 2 - .5), .035)
    p.tube([(-w / 2, 3.55, -d / 2 + .3), (0, 3.52 + r.normal() * .1, -d / 2 + .3), (w / 2, 3.55, -d / 2 + .3)], .035, STEEL[0], IRON, 7)
    terrace(p, w, 2.9, -d / 2 + .9, 7, .82, .84, .55, TEAL)
    # concourse: a dark band behind columns
    z = 2.4
    top = H * .97
    for x in np.linspace(-w / 2 + .5, w / 2 - .5, 5):
        p.bar((.8, 5.2, .8), CONCRETE[1], STONE, (x, 10.4, z), None, .07)
    box(p, w, 5., .3, "1c1a18", RUBBER, (0, 8., z + 1.2))
    box(p, w, .7, 3.2, CONCRETE[2], STONE, (0, 7.9, z + .4), None, .06); box(p, w, .9, 3.4, CONCRETE[0], STONE, (0, 12.6, z + .2), None, .06)
    if H > 24:
        terrace(p, w, 14.2, -1.6, 6, .9, .78, .45, RED)
        p.bar((w, 1.1, 6.6), CONCRETE[1], STONE, (0, 13.9, .4), rot(X, -.72), .05)
    # upper wall: wide precast panels between ribs, floor by floor, to a broken edge
    low = 13.3
    floors = max(0, int((H - 1.2 - low) / 3.3))
    tall = np.clip(np.round(floors - 1.6 + 1.7 * np.sin(np.arange(5) * 1.1 + seed * 1.7) + r.uniform(-.5, .5, 5)), 0 if floors < 2 else 1, floors).astype(int)
    tall[int(r.integers(5))] = floors
    tops = []
    for k in range(5):
        x = -w / 2 + (k + .5) * w / 5
        for j in range(tall[k]):
            y = low + j * 3.3
            last = j == tall[k] - 1
            tone = CONCRETE[r.integers(3)]
            for q, u in ((-1, w / 10 - .42), (1, w / 10 - .42)) if j % 2 == 0 else ((0, w / 5 - .5),):
                if last and r.random() < .35:
                    continue
                p.bar((u, 3.3 if j % 2 else 3.2, .55), tone, STONE, (x + q * (w / 20), y + 1.65, z + 1.5), rot(Z, r.normal() * .003), .05)
            if j % 2 == 0:
                box(p, .5, 3.2, .2, "1f2322", RUBBER, (x, y, z + 1.5))
            box(p, w / 5, .45, 1.5, CONCRETE[0], STONE, (x, y + 3.05, z + 1.3), None, .05)
        tops.append(low + tall[k] * 3.3)
    for k in range(26):
        x, y, L = r.uniform(-.48, .48) * w, r.uniform(8., max(9., top - 1.)), r.uniform(1.2, 4.)
        q = -w / 2 + np.round((x + w / 2) / (w / 5)) * w / 5 if r.random() < .5 else x
        if y < tops[min(4, int((x + w / 2) / w * 5))] - .3:
            plain(p, [(np.array([x, y - L / 2, z + 1.79]), (r.uniform(.12, .5), L, .02), 0)], [SOOT, "5c3a26", "4b4438"][k % 3], STONE)
    for k in range(6):
        x = np.clip(-w / 2 + k * w / 5, -w / 2 + .35, w / 2 - .35)
        y = max(tops[max(0, k - 1)], tops[min(4, k)]) + r.uniform(-.4, .9)
        y = min(y, H)
        if y > low + .5:
            p.bar((.7, y - low, 1.3), CONCRETE[1], STONE, (x, (y + low) / 2, z + 1.5), None, .07)
        for j in range(5):
            spike(p, (x + r.uniform(-.25, .25), y - .1, z + 1.5), (x + r.normal() * .4, y + r.uniform(.5, 1.5), z + 1.5 + r.normal() * .5), .028, STEEL[2])
    for k in range(5):
        for j in range(4):
            x = -w / 2 + (k + r.uniform(.1, .9)) * w / 5; spike(p, (x, tops[k], z + 1.4), (x + r.normal() * .3, tops[k] + r.uniform(.3, 1.1), z + 1.4 + r.normal() * .4), .022, STEEL[2])
    # outside: ribs, ground floor, ribbon windows
    for x in (-7.4, -3.7, 0, 3.7, 7.4):
        p.bar((.9, min(H, 13.6), 1.), CONCRETE[1], STONE, (x, min(H, 13.6) / 2, d / 2 - .45), None, .08)
    box(p, w, 7.8, .5, CONCRETE[2], STONE, (0, 0, d / 2 - 1.3))
    for k in range(4):
        x = -5.55 + k * 3.7
        box(p, 2.6, 2.8, .2, "1f2322", RUBBER, (x, .0, d / 2 - 1.02)); box(p, 2.6, 1., .2, "25302f", RUBBER, (x, 4.6, d / 2 - 1.02)); box(p, 2.8, .25, .5, CONCRETE[0], STONE, (x, 2.85, d / 2 - .9))
        if r.random() < .7:
            p.sheet(2.5, r.uniform(2., 2.8), SHEETS[r.integers(7)], PAINT, (x + r.normal() * .1, .02, d / 2 - .8), rot(Z, r.normal() * .05), pitch=.16, fine=4, rise=.25)
    # what is left of the roof leans in over the seats
    for k in np.argsort(tops)[::-1][:3]:
        x = -w / 2 + (k + (.0 if k else .03) + .5 * (k == 4)) * w / 5
        n = int(r.integers(8, 15))
        t = np.linspace(0, 1, 15)[:n]
        y0 = tops[k] + .3
        truss(p, np.column_stack([x + .35 * np.sin(t * 2) * r.normal(), y0 + 5.5 * np.sin(t * 1.5), z + 1.5 - 13. * t]), .9)
        e = np.array([x, y0 + 5.5 * math.sin(t[-1] * 1.5), z + 1.5 - 13. * t[-1]])
        for j in range(3):
            p.tube([e, e + (r.normal() * .4, -r.uniform(.4, 1.), -.3), e + (r.normal() * .7, -r.uniform(1.4, 4.), -.5)], .03, "2b2724", RUBBER, 5)
    for k in range(5):
        x = r.uniform(-.45, .45) * w; links(p, (x, 12.5, z - 1.2), (x + r.normal() * .1, 12.5 - r.uniform(1., 3.), z - 1.2), .09)
    return p


def smelter(seed, w=9., h=14.):
    """A blast furnace on a plated plinth: belly, hoops, blast main, charging floor, skip track. Its tap is on +z."""
    p = Piece(seed)
    r = p.rng
    box(p, w - .5, 3.0, w - .5, "3b332d", IRON, (0, 0, 0), None, .05)
    for turn in range(4):
        q = rot(Y, turn * math.pi / 2)
        for k in range(3):
            if turn == 0 and k == 1:
                continue
            for j in range(2):
                slab(p, 2.95, 1.5, .10, q @ np.array([-3. + k * 3., .76 + j * 1.48, w / 2 - .14 + r.normal() * .02]), q @ rot(Z, r.normal() * .012), ["4a423a", "5f4a3c", "4b4f4c", "3f3a35"][r.integers(4)])
        p.bar((.45, 3.3, .45), "4f3d31", IRON, q @ np.array([w / 2 - .25, 1.65, w / 2 - .25]))
    p.put(mouth(seed + 2, 2.7, 2.7), (0, .05, w / 2 - .25))
    body = [(3.0, 3.0), (3.15, 3.4), (3.55, 5.2), (3.6, 6.2), (3.25, 8.4), (2.7, 11.), (2.45, 12.4), (2.9, 13.1), (2.95, 13.5), (2.5, 13.5), (2.2, 12.6), (0, 12.5)]
    p.lathe(body, "5a4b40", PAINT, 30, dent=.05)
    for y, R in ((3.7, 3.25), (4.9, 3.52), (6.4, 3.62), (7.7, 3.42), (9.1, 3.13), (10.3, 2.87), (11.6, 2.64)):
        p.lathe([(R - .04, y - .14), (R + .09, y - .13), (R + .09, y + .13), (R - .04, y + .14)], "3b332d", IRON, 30)
        for k in range(15):
            a = k * 2 * math.pi / 15 + y; p.lathe([(.07, 0), (.05, .04), (0, .05)], "5c4a3e", IRON, 7, (math.cos(a) * (R + .08), y, math.sin(a) * (R + .08)), rot(Y, -a) @ rot(Z, -math.pi / 2))
    a = np.linspace(0, 2 * math.pi, 37)[:-1]
    p.tube(np.column_stack([np.cos(a) * 4.05, np.full(36, 4.5), np.sin(a) * 4.05]), .34, "6b4a35", PAINT, 10, closed=True)
    for k in range(8):
        t = k * math.pi / 4 + .39; c, s = math.cos(t), math.sin(t)
        p.tube([(c * 4.05, 4.3, s * 4.05), (c * 3.95, 3.6, s * 3.95), (c * 3.0, 3.35, s * 3.0)], .14, "5c4a3e", IRON, 8)
        if k % 3 == 0:
            p.lathe([(0, .03), (.15, .02), (.17, 0)], "ffc060", SLAG, 12, (c * 3.5, 5.0, s * 3.5), rot(Y, -t) @ rot(Z, -math.pi / 2))
    p.tube([(-4.05, 4.5, 0), (-4.5, 6., -1.), (-4.3, 9., -3.), (-3.9, 12., -3.6), (-3.9, 13.8, -3.6)], .42, "5f4a3c", PAINT, 10)
    # charging floor and its rail
    p.lathe([(2.7, 10.6), (4.2, 10.6), (4.2, 10.75), (2.7, 10.75)], "4f3d31", IRON, 30)
    for k in range(14):
        t = k * 2 * math.pi / 14; c, s = math.cos(t) * 4.1, math.sin(t) * 4.1
        p.tube([(c, 10.7, s), (c * 1.01, 11.8, s * 1.01)], .035, STEEL[0], IRON, 6)
        p.tube([(c, 10.6, s), (c * .78, 9.3, s * .78)], .06, STEEL[1], IRON, 6)
    for y in (11.3, 11.8):
        p.tube(np.column_stack([np.cos(a) * 4.13, np.full(36, y) + .04 * np.sin(a * 5), np.sin(a) * 4.13]), .03, STEEL[0], IRON, 6, closed=True)
    # skip track up the back
    for s in (-.55, .55):
        p.tube([(s, .2, -w / 2 - .0), (s, 6.5, -w / 2 + .1), (s, 13.2, -2.6)], .09, STEEL[1], IRON, 7)
    for k in range(16):
        t = k / 15; y = .5 + 12.4 * t; z = -w / 2 + .05 + max(0, t - .48) * 3.4
        p.tube([(-.55, y, z), (.55, y, z)], .045, STEEL[2], IRON, 5)
    box(p, 1., .9, .8, "6e2f24", PAINT, (0, 7.6, -w / 2 + .35), rot(X, .3), .05)
    for k in range(9):
        t = r.uniform(0, 6.28); c, s = math.cos(t) * 2.9, math.sin(t) * 2.9; spike(p, (c, 13.2, s), (c * 1.25, 14. + r.random() * .5, s * 1.25), .05)
    return p


def warrig(seed, L=16., W=4., H=4.):
    """A Horde war rig, half built: nose to +z, plough on, one flank still open to its ribs."""
    p = Piece(seed)
    r = p.rng
    for s in (-1, 1):
        p.bar((.32, L - 1.2, .45), "4f3d31", IRON, (s * .7, 1.05, 0), rot(X, math.pi / 2), steps=6, warp=.01)
    for k, z in enumerate((-6.6, -5., -3.4, 2.4, 5.6)):
        p.tube([(-W / 2 + .3, .78, z), (W / 2 - .3, .78, z)], .11, "3b332d", IRON, 8)
        for s in (-1, 1):
            if (k, s) == (1, 1):
                continue
            tyre(p, (s * (W / 2 - .34), .78, z), rot(Z, math.pi / 2), .78, .55); p.lathe([(0, .10), (.14, .09), (.16, .02), (.36, .0), (.40, -.06)], "5c4a3e", IRON, 16, (s * (W / 2 - .12), .78, z), rot(Z, -s * math.pi / 2))
    # engine and bonnet
    box(p, 1.5, 1.1, 3., "4a4039", IRON, (0, 1.3, 5.2), None, .06)
    for s in (-1, 1):
        for k in range(4):
            z = 4.1 + k * .7; p.tube([(s * .7, 1.9, z), (s * 1.15, 2.1, z), (s * 1.3, 2.9 + .1 * k, z - .25), (s * 1.34, 3.75, z - .5)], .09, "6b4a35", IRON, 8)
        slab(p, 2.8, .9, .07, (s * 1.02, 1.75, 5.2), rot(Y, s * math.pi / 2), "a8812e", False)
    for z in (4.6, 5.7):
        box(p, .9, .55, .8, "7b766c", PAINT, (0, 2.4, z), None, .08); p.lathe([(0, .0), (.34, .0), (.38, .12), (.30, .22), (0, .2)], RED, PAINT, 18, (0, 2.95, z))
    # cab
    box(p, 3.0, 1.0, 1.9, "a8812e", PAINT, (0, 1.35, 2.4), None, .07)
    for s in (-1, 1):
        for z in (1.5, 3.3):
            p.bar((.16, 1.15, .16), "4f3d31", IRON, (s * 1.38, 2.9, z), rot(X, -.1 if z > 2 else 0))
        slab(p, 1.8, .95, .07, (s * 1.53, 1.85, 2.4), rot(Y, s * math.pi / 2), "a8812e")
    slab(p, 3.1, 2.1, .09, (0, 3.5, 2.4), rot(X, -math.pi / 2), "4b4f4c"); box(p, 2.8, 1.1, 1.6, "191715", RUBBER, (0, 2.35, 2.4))
    for k in range(7):
        x = -1.2 + k * .4; p.tube([(x, 2.35, 3.42), (x, 3.45, 3.3)], .035, "3b332d", IRON, 6)
    # plough
    for s in (-1, 1):
        slab(p, 2.5, 1.5, .12, (s * 1.0, .95, L / 2 - .55), rot(Y, s * .5) @ rot(X, -.22), "4a423a")
        for k in range(4):
            x = s * (.35 + k * .5); spike(p, (x, .7 + .25 * (k % 2), L / 2 - .25 - abs(x) * .45), (x * 1.08, .55 + .35 * (k % 2), L / 2 + .35 - abs(x) * .4), .075)
    # body: ribs, plated on the left, half plated on the right
    box(p, 3.5, .18, 9.2, "4f3d31", IRON, (0, 1.3, -3.3), None, .03)
    for z in np.linspace(-7.6, 1.0, 7):
        p.tube([(-1.72, 1.4, z), (-1.72, 3.5, z), (-1.5, 3.85, z), (1.5, 3.85, z), (1.72, 3.5, z), (1.72, 1.4, z)], .08, "5d4636", IRON, 8)
    for s in (-1, 1):
        for k in range(4):
            z = -6.5 + k * 2.15
            if s > 0 and k in (1, 2):
                continue
            slab(p, 2.2, 2.3, .10, (s * 1.84, 2.5 + r.normal() * .04, z), rot(Y, s * math.pi / 2) @ rot(Z, r.normal() * .02), ["a8812e", "3f6660", "a8812e", "6f7470"][k])
            spike(p, (s * 1.9, 3.5, z), (s * 2.3, 4., z + r.normal() * .2), .06); spike(p, (s * 1.9, 2.1, z + .7), (s * 2.35, 2.2, z + .7), .05)
    slab(p, 3.5, 2.3, .09, (0, 2.5, -7.85), rot(Y, math.pi), "6b4532")
    # work in hand: a plate on chains, tins, a motor hull inside
    box(p, 1.2, .9, 2., "6b6257", IRON, (.2, 1.5, -3.6), rot(Y, .2), .08)
    for z in (-4.4, -2.8):
        links(p, (.3, 3.8, z), (.3, 2.5, z), .09)
    for s in (-1, 1):
        p.lathe([(0, 0), (.3, 0), (.3, .9), (.24, 1.), (0, 1.)], [RED, "4b4f4c"][s > 0], PAINT, 16, (s * .9, 1.48, -6.8), dent=.02)
    return p


def shed(seed, w=15., h=9., L=30.):
    """A rig bay: a steel frame hung with torn sheet, a saw-tooth roof, and doors at both ends with firelight behind the bars."""
    p = Piece(seed)
    r = p.rng
    box(p, w - .5, h - 1.9, L - .5, "15120f", RUBBER, (0, 0, 0))
    eave = h - 1.8
    n = 7
    for z in np.linspace(-L / 2 + .2, L / 2 - .2, n):
        for s in (-1, 1):
            p.bar((.35, eave, .35), STEEL[1], IRON, (s * (w / 2 - .1), eave / 2, z), None, .04)
    for s in (-1, 1):
        q = rot(Y, s * math.pi / 2)
        z = -L / 2 + .1
        while z < L / 2 - .5:
            u = min(r.uniform(1.7, 2.6), L / 2 - .1 - z)
            for y, H in ((0, eave * .55), (eave * .52, eave * .48)):
                if y and r.random() < .16:
                    continue
                p.sheet(u + .12, H * r.uniform(.94, 1.03), SHEETS[r.integers(7)], PAINT, q @ np.array([0, 0, 0]) + (s * (w / 2 - .12 + .05 * r.random()), y, z + u / 2), q @ rot(Z, r.normal() * .015), pitch=.2, fine=4, rise=.45, torn=.35)
            z += u
        for y in (eave * .5, eave):
            p.bar((.2, L, .22), STEEL[0], IRON, (s * (w / 2 + .02), y, 0), rot(X, math.pi / 2))
        for k in range(4):
            slab(p, r.uniform(1.6, 2.8), r.uniform(1.4, 2.2), .08, (s * (w / 2 + .06), r.uniform(.9, 1.4), r.uniform(-.42, .42) * L), q @ rot(Z, r.normal() * .05), ["5f4a3c", "4b4f4c", "6b4532"][k % 3])
    for s in (-1, 1):
        q = rot(Y, 0 if s > 0 else math.pi)
        f = lambda x, y, z: q @ np.array([x, y, z])
        for x in (-w / 2 + .9, w / 2 - .9):
            slab(p, 1.9, 3.5, .10, f(x, 1.8, L / 2 + .0), q, "4b4f4c"); slab(p, 1.9, 3.2, .09, f(x, 5.2, L / 2 - .02), q @ rot(Z, r.normal() * .02), "5f4a3c")
        slab(p, w, 1.5, .12, f(0, eave - .5, L / 2 + .04), q, "4a423a")
        # the fire inside
        V = np.array([f(x, y, L / 2 - .22) for x, y in ((-5.6, 0), (5.6, 0), (5.6, 5.6), (-5.6, 5.6))]); p.add(V, [[0, 1, 2], [0, 2, 3]], np.array([(-2, 0), (2, 0), (2, 2), (-2, 2)]), "7a4018", SLAG)
        for x in np.arange(-5.4, 5.5, .6):
            p.tube([f(x, 0, L / 2 - .08), f(x + r.normal() * .05, 2.8, L / 2 - .06 + r.normal() * .03), f(x, 5.7, L / 2 - .08)], .06, "2c2623", IRON, 7)
        for y in (1.5, 3.6):
            p.bar((.14, 11.4, .10), "2c2623", IRON, f(0, y, L / 2 - .02), q @ rot(Z, math.pi / 2))
        p.sheet(4.6, 5.7, SHEETS[2], PAINT, f(-3.2, .05, L / 2 + .12), q @ rot(Z, .01), pitch=.2, fine=4, rise=.4, torn=.4)
        for k in range(8):
            x = r.uniform(-.48, .48) * w; spike(p, f(x, eave + .1, L / 2 + .05), f(x + r.normal() * .2, eave + 1. + r.random() * .5, L / 2 + .45), .05)
    # saw-tooth roof
    m = 6
    D = (L - .2) / m
    for k in range(m):
        z = -L / 2 + .1 + k * D
        t = math.atan2(1.7, D)
        x = -w / 2
        while x < w / 2 - .3:
            u = min(r.uniform(2., 3.), w / 2 - x)
            if r.random() > .10:
                p.sheet(u + .1, D / math.cos(t) + .15, SHEETS[r.integers(7)], PAINT, (x + u / 2, eave + .05, z), rot(X, math.pi / 2 - t) @ rot(Z, r.normal() * .01), pitch=.22, fine=3, rise=.7, torn=.3)
            x += u
        box(p, w - .2, 1.55, .08, "28302e", RUBBER, (0, eave + .05, z + D - .12))
        for x in np.linspace(-w / 2 + .2, w / 2 - .2, 9):
            p.tube([(x, eave, z + D - .05), (x, eave + 1.7, z + D - .05)], .05, STEEL[0], IRON, 5)
    for x, z in ((-4., -9.), (3.5, 4.)):
        p.lathe([(.5, eave), (.5, h + 1.2), (.62, h + 1.25), (.62, h + 1.5), (.45, h + 1.5), (.45, h + .5), (0, h + .5)], "4b3a30", PAINT, 16, (x, 0, z), dent=.03)
    return p


def sign(seed, w=17., h=4.):
    """The arena's own letters on a frame, half of them dropped, with the Horde's plate bolted over the end."""
    p = Piece(seed)
    r = p.rng
    for y in (.15, h - .3):
        p.bar((.2, w, .2), STEEL[0], IRON, (0, y, -.2), rot(Z, math.pi / 2))
    for k in range(9):
        x = -w / 2 + .1 + k * (w - .2) / 8; p.bar((.14, h - .2, .14), STEEL[1], IRON, (x, h / 2, -.2))
        if k < 8:
            p.tube([(x, .2, -.2), (x + (w - .2) / 8, h - .4, -.2)], .045, STEEL[2], IRON, 6)
    words(p, "ROBCO ARENA", 1.5, .10, CREAM, PAINT, (-.3, 1.05, .05), None, (3, 9))
    for x, y, t in ((7.2, 1.7, .08), (-7.5, 2.9, -.1)):
        slab(p, 2.6, 2.4, .09, (x, y, .22), rot(Z, t), "5f4a3c")
    for k in range(10):
        x = r.uniform(-.48, .48) * w; spike(p, (x, h - .3, -.2), (x + r.normal() * .2, h + .6 * r.random() + .3, .1), .04)
    for x in (-5., -1., 4.):
        links(p, (x, .1, 0), (x + .1, -r.uniform(1., 2.2), 0), .10)
    return p


def giant(seed):
    """The arena's show robot, on its side and sunk to the ribs: drum body, domed head, one arm still up."""
    p = Piece(seed)
    r = p.rng
    lie = rot(Z, 1.32) @ rot(Y, .5)
    at = np.array([1.2, .55, 0])
    f = lambda v: lie @ np.asarray(v, float) + at
    def part(prof, tone, c, turn=np.eye(3), seg=34, dent=.03, kind=PAINT):
        p.lathe(prof, tone, kind, seg, f(c), lie @ turn, dent=dent)
    part([(0, 0), (1.5, 0), (1.62, .12), (1.72, 1.4), (1.66, 2.7), (1.45, 3.05), (.8, 3.2), (0, 3.2)], CREAM, (0, 0, 0), dent=.07)
    for y in (.5, 1.5, 2.5):
        part([(1.66, y - .07), (1.78, y - .05), (1.78, y + .05), (1.66, y + .07)], RED, (0, 0, 0))
    part([(0, 3.2), (.62, 3.2), (.62, 3.35), (.50, 3.36), (.50, 3.5), (.62, 3.51), (.62, 3.66), (0, 3.66)], "4f4a44", (0, 0, 0), kind=IRON)
    part([(0, 3.66), (1.02, 3.66), (1.08, 3.8), (1.06, 4.4), (.86, 4.95), (.45, 5.25), (0, 5.33)], TEAL, (0, 0, 0), dent=.03)
    face = rot(Y, -1.1)
    for s in (-1, 1):
        c = face @ np.array([s * .42, 0, .98]) + (0, 4.35, 0)
        part([(.30, -.15), (.30, .10), (.24, .12), (.22, .02), (0, .0)], "4f4a44", c, face @ rot(X, math.pi / 2), 18, 0, IRON)
        part([(0, .05), (.15, .03), (.21, -.02)], "d8c488" if s > 0 else "1c1a18", c, face @ rot(X, math.pi / 2), 16, 0, 5 if s > 0 else RUBBER)
    for k in range(7):
        q = face @ rot(Y, (k - 3) * .14)
        part([(.035, 0), (.035, .42), (0, .42)], "2c2623", q @ np.array([0, 0, 1.06]) + (0, 3.82, 0), np.eye(3), 6, 0, IRON)
    p.tube([f((0, 5.3, 0)), f((.1, 5.9, .1)), f((.3, 6.3, .5))], .05, "4f4a44", IRON, 7); p.lathe([(0, -.14), (.12, -.07), (.14, 0), (.12, .07), (0, .14)], RED, PAINT, 12, f((.3, 6.35, .5)))
    # the arm that is still up, and its claw
    shoulder = f((0, 2.5, 1.7))
    path = np.array([shoulder, shoulder + (.3, 1.3, .9), shoulder + (.2, 2.7, 1.1), shoulder + (-.5, 3.9, .5), shoulder + (-1.2, 4.7, -.2)])
    t = np.linspace(0, 4, 29)
    path = np.column_stack([np.interp(t, range(5), path[:, k]) for k in range(3)])
    p.tube(path, .26, "59544c", RUBBER, 12)
    for i in range(1, 28, 2):
        d = path[i + 1] - path[i - 1]; d = d / np.linalg.norm(d)
        a = np.linspace(0, 6.283, 15)[:-1]; u = np.cross(d, Y); u /= np.linalg.norm(u); v = np.cross(d, u)
        p.tube(path[i] + np.outer(np.cos(a), u) * .28 + np.outer(np.sin(a), v) * .28, .05, "7b766c", IRON, 5, closed=True)
    end = path[-1]; d = path[-1] - path[-3]; d /= np.linalg.norm(d)
    for k in range(3):
        a = k * 2.094; u = np.cross(d, Y); u /= np.linalg.norm(u); v = np.cross(d, u); o = u * math.cos(a) + v * math.sin(a)
        p.tube([end, end + d * .35 + o * .42, end + d * .95 + o * .40, end + d * 1.25 + o * .08], .11, RED, PAINT, 9, taper=[1.2, 1.1, .8, .35])
    # the chest hatch hangs open on its works
    q = face
    c = q @ np.array([0, 0, 1.68]) + (0, 1.55, 0)
    p.bar((1.15, 1.3, .12), "1c1a18", RUBBER, f(c), lie @ q); p.bar((1.15, 1.3, .06), CREAM, PAINT, f(q @ np.array([.95, 0, 2.15]) + (0, 1.5, 0)), lie @ q @ rot(Y, -1.2), .02)
    for k in range(6):
        a = f(c + q @ np.array([r.uniform(-.4, .4), r.uniform(-.5, .5), .05])); p.tube([a, a + (r.normal() * .4, -.3, .5), a + (r.normal() * .6, -1., .7)], .035, [RED, "2a2622", "a08a3c"][k % 3], RUBBER, 6)
    # the earth it lies in
    def bank(g):
        x, y, z = g[..., 0], g[..., 1], g[..., 2]
        h = .75 * np.exp(-((x + 1.4) / 2.6) ** 2 - (z / 1.9) ** 2) + .10 * np.sin(x * 2.1) * np.sin(z * 2.7 + 1) * np.exp(-((x + 1.4) / 2.9) ** 2 - (z / 2.2) ** 2)
        return y - h + .06
    p.solid(bank, (-4.6, -.05, -2.9), (2.4, 1.2, 2.9), .18, "5b4a38", STONE)
    return p


def board(seed, w=9., h=3.6):
    """The scoreboard, fallen on one corner, its lamps out."""
    p = Piece(seed)
    r = p.rng
    lie = rot(Z, .16) @ rot(X, -.24)
    at = np.array([0, 1.15, 0])
    f = lambda v: lie @ np.asarray(v, float) + at
    p.bar((w, h, 1.3), "3a3f3d", PAINT, f((0, h / 2 - .6, 0)), lie, .06)
    for s in (-1, 1):
        q = lie @ rot(Y, 0 if s > 0 else math.pi)
        p.bar((w - .5, h - .5, .05), "161514", RUBBER, f((0, h / 2 - .6, s * .67)), q, .01)
        lamps, lit = [], []
        for cx in (-3., -1.7, 1.7, 3.):
            for i in range(4):
                for j in range(7):
                    if r.random() < .55:
                        lamps.append((np.array([(cx - .33 + i * .22) * s, h / 2 - 1.35 + j * .22, s * .71]), (.13, .13, .05), 0))
        rows = [(lie @ c + at, z, a) for c, z, a in lamps]
        plain(p, rows, "8a8474", 5)
        p.put(_letters("HOME", "AWAY", s), at, lie)
    for x in np.linspace(-w / 2, w / 2, 7):
        p.tube([f((x, h - .6, .5)), f((x + r.normal() * .1, h + .2, 0)), f((x, h - .6, -.5))], .05, STEEL[0], IRON, 6)
    for k in range(4):
        x = -3.5 + k * 2.3; a = f((x, h + .1, 0)); p.tube([a, a + (.3, .5, .4), a + (.9, -.2, 1.), a + (1.4, -2.2, 1.4)], .035, "2b2724", RUBBER, 6)
    return p


def _letters(a, b, s, h=3.6):
    q = Piece(3)
    t = rot(Y, 0 if s > 0 else math.pi)
    words(q, a, .38, .02, CREAM, PAINT, (-2.35 * s, h - 1.25, s * .7), t); words(q, b, .38, .02, CREAM, PAINT, (2.35 * s, h - 1.25, s * .7), t)
    return q


def runner(seed, L=7.):
    """A sand channel carrying iron from a tap to the moulds, along z."""
    p = Piece(seed)
    r = p.rng
    z = np.linspace(-L / 2, L / 2, 30)
    x = .25 * np.sin(z * .8 + seed)
    for s in (-1, 1):
        p.tube(np.column_stack([x + s * .48, .12 + .03 * np.sin(z * 5), z]), .20, "5b4f42", STONE, 8)
    V = np.vstack([np.column_stack([x - .36, np.full(30, .15), z]), np.column_stack([x + .36, np.full(30, .15), z])])
    p.add(V, [q for i in range(29) for q in ([i, i + 1, i + 31], [i, i + 31, i + 30])], V[:, [0, 2]], "ffb050", SLAG)
    for k in range(6):
        i = r.integers(2, 28); p.lathe([(0, .10), (.16, .06), (.22, 0)], "4a3a30", SLAG, 9, (x[i] + r.choice([-1, 1]) * r.uniform(.6, .9), .02, z[i]))
    return p


def fallen(seed, L=13.):
    """A length of the roof, down in the arena with its cables."""
    p = Piece(seed)
    r = p.rng
    t = np.linspace(0, 1, 15)
    for z, k in ((0, 1.), (1.5, .8)):
        truss(p, np.column_stack([(t * k - .5) * L, 1.05 + 1.5 * np.sin(t * 2.6) * k + .2 * z, z + .8 * t]), .9)
    for k in range(5):
        x = (-.45 + k * .2) * L; p.tube([(x, 1.3, 0), (x + .1, 1.5, 1.7)], .05, STEEL[2], IRON, 5)
    for k in range(4):
        x = r.uniform(-.45, .3) * L; p.sheet(r.uniform(1.2, 2.2), r.uniform(1.5, 2.4), SHEETS[r.integers(7)], PAINT, (x, .5, r.uniform(-.4, 1.)), rot(X, -1.2 + r.normal() * .2) @ rot(Y, r.normal() * .4), pitch=.2, fine=4, rise=.3, torn=.5)
    for k in range(5):
        x = r.uniform(-.5, .5) * L; p.tube([(x, 1.2, .4), (x + .6, .25, 1.6), (x + 1.6, .05, 2.6 + r.normal() * .5), (x + 2.6, .05, 2.2)], .035, "2b2724", RUBBER, 6)
    return p


def chunk(seed):
    """Precast panels off the upper wall, broken across each other, with their steel showing."""
    p = Piece(seed)
    r = p.rng
    for k, (w, L, at, turn) in enumerate(((3.0, 3.6, (0, .55, 0), rot(Y, .2) @ rot(X, .20) @ rot(Z, -.12)), (2.6, 2.4, (1.7, .75, 1.1), rot(Y, 1.1) @ rot(X, -.35)), (1.5, 1.9, (-1.8, .45, 1.0), rot(Y, -.5) @ rot(X, .55)))):
        n = 9
        edge = L / 2 + .22 * np.sin(np.arange(n) * 1.9 + seed + k) + r.normal(0, .07, n)
        x = np.linspace(-w / 2, w / 2, n)
        V, F = [], []
        for y in (-.2, .2):
            V += [(x[i], y, -L / 2) for i in range(n)] + [(x[i], y, edge[i] + y * .4) for i in range(n)]
        for i in range(n - 1):
            a = lambda layer, far, j: layer * 2 * n + far * n + j
            F += [[a(1, 0, i), a(1, 1, i), a(1, 1, i + 1)], [a(1, 0, i), a(1, 1, i + 1), a(1, 0, i + 1)], [a(0, 0, i), a(0, 1, i + 1), a(0, 1, i)], [a(0, 0, i), a(0, 0, i + 1), a(0, 1, i + 1)]]
        V = np.array(V); p.add(V, F, V[:, [0, 2]], CONCRETE[k % 3], STONE, at=at, turn=turn)
        for far, sgn in ((1, 1), (0, -1)):
            q = [[far * n + i, 2 * n + far * n + i] for i in range(n)]
            W = np.array([V[j] for pair in q for j in pair]); f = [t for i in range(n - 1) for t in ([2 * i, 2 * i + 2, 2 * i + 3], [2 * i, 2 * i + 3, 2 * i + 1])]
            p.add(W, f if sgn > 0 else [t[::-1] for t in f], W[:, :2], CONCRETE[1], STONE, at=at, turn=turn)
        for s0 in (0, n - 1):
            W = V[[s0, n + s0, 2 * n + s0, 3 * n + s0]]; f = [[0, 1, 3], [0, 3, 2]]
            p.add(W, f if s0 == 0 else [t[::-1] for t in f], W[:, [2, 1]], CONCRETE[2], STONE, at=at, turn=turn)
        for j in range(7):
            i = r.integers(0, n); a = turn @ np.array([x[i], r.uniform(-.1, .1), edge[i] - .1]) + at; b = turn @ np.array([x[i] + r.normal() * .2, r.uniform(-.1, .5), edge[i] + r.uniform(.3, 1.)]) + at; p.tube([a, (a + b) / 2 + r.normal(size=3) * .05, b], .018, STEEL[2], IRON, 5)
    return p


KIT = {"ring_%d" % H: (lambda H=H, i=i: ring(i + 2, H)) for i, H in enumerate((16, 21, 26, 31, 36))}
KIT.update({"smelter": lambda: smelter(4), "warrig_a": lambda: warrig(3), "shed": lambda: shed(5), "sign": lambda: sign(6), "giant": lambda: giant(7), "board": lambda: board(8), "runner": lambda: runner(2), "fallen": lambda: fallen(9), "chunk_a": lambda: chunk(4), "chunk_b": lambda: chunk(11)})

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in KIT.items()})
