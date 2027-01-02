"""The Super-Duper Mart, half fallen in, on top of its own parking deck: mart.glb. python3 tools/look/mart.py <mart.glb>
The building's parts share one frame: x and z from the middle of the sales floor, y from the floor. See scrap.py for the tools."""
import math
import sys

import numpy as np

from cave import den
from scrap import (BONE, CLOTH, IRON, NEON, PAINT, RUBBER, SACK, STONE, WIRE, WOOD, X, Y, Z, aim, rag, rock, rot, save)
import scrap
import things
from things import box, carton, register

W, D, H = 47.84, 31.84, 8.		# the shell in src/interiors/mart_shell.tscn
CREAM = ["c4b795", "b8aa88", "cdc1a1"]
RED = ["93392a", "84331f", "a04534"]
TEAL = ["4e7a73", "446b66"]
BRICK = ["7d4a38", "8a5541", "714231"]
POUR = ["8b857a", "7e786d", "969084"]
STEEL = ["7a766c", "6a675f", "5b564d"]
GLASS = "39443f"
DARK = "14120f"


_FACES = [((1, 0, 0), (0, 1, 0), (0, 0, 1)), ((0, 1, 0), (0, 0, 1), (1, 0, 0)), ((0, 0, 1), (1, 0, 0), (0, 1, 0))]


class Piece(things.Piece):
    """There are thousands of slats, tiles and wires here. What is thin gets twelve plain faces; struck edges are for what is thick."""

    def bar(self, size, tone, kind, at=(0, 0, 0), turn=None, bevel=None, warp=0., steps=1, rough=0.):
        half = np.asarray(size, float) / 2
        if steps > 1 or half.min() > .11:
            return super().bar(size, tone, kind, at, turn, bevel, warp, steps, rough)
        off = self.rng.random(2) * 5
        V, N, T, F = [], [], [], []
        for n, u, w in _FACES:
            n, u, w = (np.array(q, float) for q in (n, u, w))
            a, b = half @ u, half @ w
            for s in (-1, 1):
                k = len(V)
                V += [n * s * half - u * a - w * b, n * s * half + u * a - w * b, n * s * half + u * a + w * b, n * s * half - u * a + w * b]
                N += [n * s] * 4
                q = [(-a, -b), (a, -b), (a, b), (-a, b)]
                T += [(y, x) if u[1] == 0 and w[1] == 1 else (x, y) for x, y in q]
                F += [[k, k + 1, k + 2], [k, k + 2, k + 3]] if s > 0 else [[k, k + 2, k + 1], [k, k + 3, k + 2]]
        self.add(np.array(V), F, np.array(T) + off, tone, kind, n=np.array(N), at=at, turn=turn)


def words(p, text, height, *rest, **more):
    """Small lettering is cut coarser."""
    scrap.words(p, text, height, *rest, **{"px": 18 if height > 1. else 14 if height > .3 else 11, **more})


def pane(p, x, y, w, h, z, r, state):
    """One pane of the shop window: 0 gone, 1 shards left in the frame, 2 whole and filthy, 3 boarded, 4 papered over."""
    if state == 2 or state == 4:
        box(p, w, h, .012, GLASS if state == 2 else ["8d8468", "9a8f70"][int(r.integers(2))], PAINT if state == 2 else CLOTH, (x, y, z), None, .002)
    if state == 1:
        for k in range(int(r.integers(5, 9))):
            a = r.random() * 4; s = int(a); t = a - s
            c = np.array([[x - w / 2 + w * t, y], [x + w / 2, y + h * t], [x - w / 2 + w * t, y + h], [x - w / 2, y + h * t]][s])
            d = np.array([[0, 1], [-1, 0], [0, -1], [1, 0]][s], float); q = np.array([d[1], -d[0]])
            L = r.uniform(.15, .75); b = r.uniform(.12, .38)
            tip = c + d * L + q * r.normal() * .15
            v = np.array([[*(c - q * b), z], [*(c + q * b), z], [*tip, z]])
            v[:, 0] = np.clip(v[:, 0], x - w / 2, x + w / 2); v[:, 1] = np.clip(v[:, 1], y, y + h)
            p.add(v, [[0, 1, 2]], v[:, :2], GLASS, PAINT, n=np.tile([0, 0, 1.], (3, 1)))
    if state == 3:
        n = int(h / .24)
        for k in range(n):
            if r.random() < .84:
                p.bar((w + r.uniform(-.05, .2), .20, .03), ["6b5842", "5c4b38", "77634a"][k % 3], WOOD, (x + r.normal() * .03, y + .12 + k * .24, z + .07), rot(Z, r.normal() * .035), .004)


def grille(p, x0, x1, y0, y1, z, r):
    """The folding gate behind the glass: what keeps people out where the glass has gone."""
    step = .19
    n = int((x1 - x0) / step)
    for i in range(n + 1):
        x = x0 + i * (x1 - x0) / n
        p.bar((.016, y1 - y0, .022), STEEL[2], IRON, (x, (y0 + y1) / 2, z), None, .003)
    rows = 5
    for j in range(rows):
        a, b = y0 + j * (y1 - y0) / rows, y0 + (j + 1) * (y1 - y0) / rows
        for i in range(n):
            u, v = x0 + i * (x1 - x0) / n, x0 + (i + 1) * (x1 - x0) / n
            if r.random() < .04:
                continue
            s = (i + j) % 2
            p.bar((.010, math.hypot(v - u, b - a), .006), STEEL[1], IRON, ((u + v) / 2, (a + b) / 2, z + .012), aim((v - u, (b - a) * (1 if s else -1), 0), Z), .002)


def shopfront(seed):
    """The front: glass over a brick sill, a canopy on raked pipes, enamel panels above, the name, and a tower over the door. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    z = D / 2 - .05
    for s in (-1, 1):
        a, b = (-W / 2, -3.2) if s < 0 else (3.2, W / 2)
        L = b - a; c = (a + b) / 2
        # sill of brick
        for j in range(8):
            n = 46
            for i in range(n):
                if j == 7 and r.random() < .12:
                    continue
                w = L / n
                box(p, w - .012, .066, .24, BRICK[int(r.integers(3))], STONE, (a + (i + .5 + .5 * (j % 2) * (i < n - 1)) * w, j * .078, z - .06 + r.normal() * .003), None, .006)
        box(p, L, .05, .34, POUR[2], STONE, (c, .625, z - .03), None, .012)
        # frames and panes
        bays = 7
        for i in range(bays + 1):
            x = a + i * L / bays
            box(p, .09, 3.45, .13, STEEL[0], PAINT, (x, .67, z - .02), None, .008)
        for y in (.67, 2.86, 4.05):
            p.bar((L, .07, .12), STEEL[0], PAINT, (c, y + .035, z - .02), None, .008)
        want = [2, 1, 3, 1, 1, 4, 1] if s < 0 else [1, 4, 1, 1, 3, 1, 2]
        for i in range(bays):
            x = a + (i + .5) * L / bays; w = L / bays - .10
            pane(p, x, .74, w, 2.1, z - .02, r, want[i])
            pane(p, x, 2.94, w, 1.08, z - .02, r, [1, 2, 2, 1, 4, 2, 0][(i * 3 + (s > 0)) % 7])
        grille(p, a + .05, b - .05, .68, 4.1, z - .22, r)
        # inside and outside above the glass: block wall, and the enamel panels that hang on it
        p.bar((L, 3.9, .26), POUR[1], STONE, (c, 6.05, z - .10), None, .02)
        n = int(L / .62)
        for i in range(n):
            x = a + (i + .5) * L / n
            for j, (y, h, tone) in enumerate(((4.62, .70, RED), (5.34, 1.86, CREAM), (7.22, .74, RED))):
                if r.random() < .075 or (s > 0 and 11 < i < 15 and j == 1):
                    continue
                sag = r.normal() * .006 + (.10 if r.random() < .03 else 0)
                box(p, L / n - .014, h, .035, tone[int(r.integers(len(tone)))], PAINT, (x, y, z + .075 + abs(r.normal()) * .004), rot(Z, sag), .008)
                p.bar((.035, h - .04, .03), tone[1], PAINT, (x, y + h / 2, z + .105), rot(Z, sag), .012)
        p.bar((L + .1, .16, .42), STEEL[1], PAINT, (c, 8.05, z - .02), None, .02)
        # canopy, one end of it down
        drop = lambda x: -.9 * np.clip((x - 17.) / 6., 0, 1) ** 1.6 if s > 0 else 0.
        for i in range(int(L / .98)):
            x = a + (i + .5) * .98; y = 4.28 + drop(x)
            if r.random() > .05:
                p.sheet(1.0, 2.75, TEAL[i % 2], PAINT, (x, y, z + .12), rot(X, math.pi / 2 - .05 - drop(x) * .18) @ rot(Z, r.normal() * .008), pitch=.20, fine=2, rise=.45, torn=.10)
            box(p, .99, .30, .07, RED[i % 3] if i % 2 else CREAM[i % 3], PAINT, (x, y - .05 + drop(x) * .2, z + 2.86), rot(Z, r.normal() * .01 + .15 * drop(x)), .012)
        for i in range(4):
            x = a + 1.6 + i * (L - 3.2) / 3
            top = (x, 4.26 + drop(x), z + 2.5)
            p.tube([(x, .0, z + .35), top], .055, CREAM[1], PAINT, 9)
            p.tube([(x, 2.5, z + 1.55), (x + .01, 4.25 + drop(x), z + .6)], .035, STEEL[0], PAINT, 7)
        # the name
        words(p, "SUPER" if s < 0 else "DUPER", 1.55, .09, "3b2723", PAINT, (c - (.4 if s > 0 else 0), 5.50, z + .24), None, () if s < 0 else (1,))
        if s > 0:
            # the letter that fell leans on the sill
            words(p, "U", 1.55, .09, "3b2723", PAINT, (c - 3.1, .02, z + 1.0), rot(X, -.42) @ rot(Z, .2))
    # the tower over the door
    for s in (-1, 1):
        box(p, .62, 12.2, 1.1, BRICK[1], STONE, (s * 3.5, -.3, z + .18), None, .03)
        for j in range(20):
            box(p, .66, .03, 1.14, "5d3a2e", STONE, (s * 3.5, .2 + j * .58, z + .18), None, .01)
    for i in range(11):
        x = -3.2 + (i + .5) * 6.4 / 11
        top = 11.2 - .18 * abs(i - 5) ** 1.5
        if i != 8:
            box(p, 6.4 / 11 - .012, top - 4.3, .05, RED[i % 3], PAINT, (x, 4.3, z + .46 + r.normal() * .003), None, .01)
        box(p, 6.4 / 11, top - 4.5, .10, POUR[0], STONE, (x, 4.3, z + .05), None, .01)
    box(p, 6.5, .30, 1.0, CREAM[0], PAINT, (0, 4.05, z + .25), None, .04)
    words(p, "MART", 1.62, .12, "d8cfb2", PAINT, (0, 5.25, z + .72), None, ())
    # a burst over the name: long and short rays round a ball
    c = np.array([0, 9.0, z + .66])
    for k in range(16):
        a = k * math.pi / 8 + .1; L = (1.5 if k % 2 == 0 else .9) * (1 if k not in (3, 10) else .45)
        d = np.array([math.cos(a), math.sin(a), 0]); p.bar((.07, L, .05), "c9a53e" if k % 2 == 0 else CREAM[0], PAINT, c + d * (.28 + L / 2), aim(d, Z), .012)
    p.lathe([(0, -.1), (.22, -.06), (.28, .02), (.22, .10), (0, .15)], RED[2], PAINT, 18, c, rot(X, math.pi / 2))
    # the sliding doors, both off their track
    for s, yaw, x, lean in ((-1, .9, -2.9, -.10), (1, .12, 2.55, .06)):
        t = rot(Y, yaw) @ rot(Z, lean)
        for u in (-.62, .62):
            p.bar((.07, 2.9, .06), STEEL[0], PAINT, np.array([x, 1.45, z - .5]) + t @ np.array([u, 0, 0]), t, .008)
        for y in (.06, 1.1, 2.85):
            p.bar((1.3, .07, .06), STEEL[0], PAINT, np.array([x, 1.45, z - .5]) + t @ np.array([0, y - 1.45, 0]), t, .008)
    return p


def podium(seed):
    """What the store stands on: its own parking deck. Two levels behind wire, columns, a dark back. Down the slope it goes deep."""
    p = Piece(seed)
    r = p.rng
    z = D / 2
    deep = 13.4
    box(p, W - .6, deep, .3, "262320", STONE, (0, -deep, z - 5.4))
    bays = [(-W / 2, -3.3), (3.3, W / 2)]
    for a, b in bays:
        L = b - a; c = (a + b) / 2; n = 4
        for lv, y in enumerate((-.02, -4.1, -8.2)):
            box(p, L, .46, 5.5, POUR[lv % 3], STONE, (c, y - .46, z - 2.72), None, .03)		# the deck's edge
            if lv:
                box(p, L, .95, .18, POUR[(lv + 1) % 3], STONE, (c, y, z - .10), None, .03)		# what stops a car
        for i in range(n + 1):
            x = a + .35 + i * (L - .7) / n
            box(p, .62, deep, .62, POUR[i % 3], STONE, (x, -deep, z - .28), None, .05)
            for lv in (0, 1):
                for s in (-1, 1):
                    p.bar((.10, .75, .5), POUR[2], STONE, (x + s * .42, -.72 - lv * 4.1, z - .28), rot(Z, s * .85), .02)
        for i in range(n):
            x0, x1 = a + .7 + i * (L - .7) / n, a + (i + 1) * (L - .7) / n
            for lv in (0, 1):
                y0, y1 = -4.1 * (lv + 1) + .95, -4.1 * lv - .5
                kind = (i * 2 + lv + (a > 0)) % 4
                if kind == 3:		# sheeted over
                    k = int((x1 - x0) / .9)
                    for q in range(k):
                        p.sheet((x1 - x0) / k + .05, y1 - y0 + .2, ["6a4a38", "7b6a58", "5b6258"][q % 3], IRON if q % 2 else PAINT, (x0 + (q + .5) * (x1 - x0) / k, y0 - .05, z - .16), rot(Z, r.normal() * .02), torn=.3, fine=2, rise=.3)
                else:		# mesh on a frame, slack in the middle
                    for q in range(int((x1 - x0) / .46) + 1):
                        for s in (-1, 1):
                            u = x0 + q * .46; v = u + s * (y1 - y0) * .8
                            lo, hi = 0., 1.
                            if v > x1: hi = (x1 - u) / (v - u)
                            if v < x0: hi = (x0 - u) / (v - u)
                            p.bar((.014, math.hypot((v - u) * hi, (y1 - y0) * hi), .010), STEEL[2], IRON, (u + (v - u) * hi / 2, y0 + (y1 - y0) * hi / 2, z - .20), aim((v - u, y1 - y0, 0), Z), .002)
                    for yy in (y0, y1):
                        p.bar((x1 - x0, .05, .05), STEEL[1], IRON, ((x0 + x1) / 2, yy, z - .2), None, .008)
        # a fan of concrete where a corner gave way
    for k in range(16):
        q = (-W / 2 + 1 + abs(r.normal()) * 2.6, 0, z + .5 + abs(r.normal()) * 1.5)
        rock(p, (q[0], -11.9 + .2 * r.random() + .12 * (q[0] + W / 2), q[2]), r.uniform(.25, .75), seed * 20 + k, POUR[k % 3])
    # sides, plain
    for s in (-1, 1):
        box(p, .3, deep, D, POUR[1], STONE, (s * (W / 2 - .16), -deep, 0), None, .03)
    box(p, W, 4., .3, POUR[1], STONE, (0, -4., -D / 2 + .16), None, .03)
    # parking level boards
    for x, n in ((-13.6, "1"), (13.9, "1")):
        box(p, 1.0, .8, .05, TEAL[0], PAINT, (x, -1.45, z + .06)); words(p, "P" + n, .5, .02, CREAM[0], PAINT, (x, -1.3, z + .12))
    return p


def floor(seed):
    """Lino in two colours, lifted and lost in patches, a path worn grey down the middle."""
    p = Piece(seed)
    r = p.rng
    nx, nz = 52, 34
    a, b = (W - .1) / nx, (D - .1) / nz
    V, F, T, C = [], [], [], []
    pick = [("a59a7c", "566b60"), ("968b6e", "4c5f55"), ("b0a587", "5f7368")]
    for i in range(nx):
        for j in range(nz):
            x, z = -W / 2 + .05 + i * a, -D / 2 + .05 + j * b
            bald = math.sin(i * .41 + 2) * math.sin(j * .33 + 1) + .5 * math.sin(i * .9) * math.sin(j * 1.1) + r.normal() * .25
            tone = "6f685b" if bald > .95 else pick[int(r.integers(3))][(i + j) % 2]
            if abs(x) < 2.6 and r.random() < .5:
                tone = ["8a816c", "6e7467"][(i + j) % 2]
            y = .004 if bald <= .95 else -.008
            k = len(V)
            V += [(x, y, z), (x + a - .006, y, z), (x + a - .006, y, z + b - .006), (x, y, z + b - .006)]
            T += [(x, z), (x + a, z), (x + a, z + b), (x, z + b)]
            F += [[k, k + 2, k + 1], [k, k + 3, k + 2]]; C += [tone] * 4
    p.add(V, F, T, "a59a7c", STONE, n=np.tile([0, 1., 0], (len(V), 1)))
    p.c[-1][:, :3] = [[int(t[q:q + 2], 16) for q in (0, 2, 4)] for t in C]
    box(p, W - .1, .2, D - .1, "5a5448", STONE, (0, -.215, 0))
    return p


def roof(seed):
    """Ribbed deck on bar joists, tar above. The back left corner has come down: the joists hang, and the sky comes in."""
    p = Piece(seed)
    r = p.rng
    x0, x1, z0, z1 = -W / 2 + 1.2, -9.5, -D / 2 + 1.0, -5.2		# the hole
    inside = lambda x, z, m=0.: x0 - m < x < x1 + m and z0 - m < z < z1 + m
    n, m = 40, 22
    for i in range(n):
        for j in range(m):
            x, z = -W / 2 + (i + .5) * W / n, -D / 2 + (j + .5) * D / m
            if inside(x, z, -.5 + .9 * math.sin(i * 1.9 + j * 2.3)):
                continue
            edge = inside(x, z, 1.6)
            t = rot(X, r.normal() * .05 if edge else 0) @ rot(Z, r.normal() * .05 if edge else 0)
            p.bar((W / n + .01, .10, D / m + .01), "5f5a51" if not edge else "55463a", STONE, (x, 8.36, z), t, .01)
    # the ribs of the deck, seen from the floor
    for i in range(120):
        x = -W / 2 + (i + .5) * W / 120
        for a, b in ((-D / 2 + .1, z0 - .4), (z0 - .4, z1 + .5), (z1 + .5, 5.), (5., D / 2 - .1)):
            if x0 - .5 < x < x1 + .5 and a == z0 - .4:
                continue
            p.bar((.18, .06, b - a), ["9a927f", "8f8672", "8a7a62"][int(r.integers(3))], PAINT, (x, 8.27, (a + b) / 2), None)
    # joists along z, every two metres
    for i in range(23):
        x = -W / 2 + 1.0 + i * 2.08
        for a, b in (((-D / 2 + .2), D / 2 - .3),):
            cut = x0 - .2 < x < x1 + .2
            zs = [(z1 + .3, b)] if cut else [(a, b)]
            for q, e in zs:
                for y, th in ((8.14, .06), (7.66, .05)):
                    p.bar((th, e - q, th), "7f6a55", PAINT, (x, y, (q + e) / 2), rot(X, math.pi / 2), .01)
                k = int((e - q) / .62)
                pts = [(x, 7.68 if u % 2 else 8.12, q + (e - q) * u / k) for u in range(k + 1)]
                p.tube(pts, .016, "6f5c4a", IRON, 3)
            if cut and i % 2 == 0:		# its broken end, hanging into the shop
                a_ = r.uniform(.5, 1.15); L = r.uniform(2.4, 4.6)
                e = np.array([x, 7.95, z1 + .3]); d = np.array([r.normal() * .06, -math.sin(a_), -math.cos(a_)])
                for o in (0, .46):
                    p.tube([e + [0, -o + .15, 0], e + [0, -o + .15, 0] + d * L * .5, e + [0, -o + .15, 0] + d * L], .032, "6f5c4a", IRON, 6)
                for u in range(6):
                    c0, c1 = e + d * L * u / 6 + [0, .15 if u % 2 else -.31, 0], e + d * L * (u + 1) / 6 + [0, -.31 if u % 2 else .15, 0]
                    p.tube([c0, c1], .014, "6f5c4a", IRON, 5)
                p.sheet(1.9, L * .8, "857c6a", PAINT, e + [0, .2, 0], aim(d) @ rot(Y, math.pi / 2), pitch=.16, fine=3, torn=.6, bend=.16)
    # reinforcing wire and torn felt round the edge
    for k in range(34):
        side = k % 4
        q = [(r.uniform(x0, x1), 8.3, z1 + .1), (r.uniform(x0, x1), 8.3, z0), (x1, 8.3, r.uniform(z0, z1)), (x0, 8.3, r.uniform(z0, z1))][side]
        d = [(0, 0, -1), (0, 0, 1), (-1, 0, 0), (1, 0, 0)][side]
        q = np.array(q); L = r.uniform(.4, 1.3)
        p.tube([q, q + np.array(d) * L * .5 + [0, -.1, 0], q + np.array(d) * L * .8 + [r.normal() * .1, -L * .7, r.normal() * .1]], .007, "4f3a2c", IRON, 4)
    # plant on top: two coolers, a duct, a stack
    for x, z, s in ((8., -4., 1.), (15.5, 3., .8)):
        box(p, 3.2 * s, 1.5 * s, 2.2 * s, CREAM[1], PAINT, (x, 8.45, z), rot(Y, .03), .05)
        for k in range(8):
            p.bar((3.0 * s, .05, .03), STEEL[2], IRON, (x, 8.65 + k * .15 * s, z + 1.12 * s), None, .006)
        p.lathe([(.25, 0), (.8 * s, .02), (.85 * s, .28), (.78 * s, .30), (.78 * s, .08), (.2, .05)], STEEL[0], PAINT, 22, (x, 8.45 + 1.5 * s, z))
    for s in (-1, 1):		# a low wall round it
        box(p, .30, .55, D, BRICK[1], STONE, (s * (W / 2 - .15), 8.4, 0), None, .02)
    box(p, W, .55, .30, BRICK[0], STONE, (0, 8.4, -D / 2 + .15), None, .02)
    return p


def fall(seed):
    """What came down through the hole: slabs, ducts, a cooler that landed on the dairy case."""
    p = Piece(seed)
    r = p.rng
    for k in range(26):
        c = (r.normal() * 2.6, .1 + .35 * abs(r.normal()), r.normal() * 2.0)
        rock(p, c, r.uniform(.25, .7), seed * 50 + k, POUR[k % 3])
    for k in range(9):
        p.bar((r.uniform(1.1, 2.4), .11, r.uniform(1., 1.8)), "5f5a51" if k % 2 else POUR[1], STONE, (r.normal() * 2.4, .35 + .22 * k / 3, r.normal() * 1.7), rot(Y, r.random() * 6) @ rot(X, r.normal() * .35) @ rot(Z, r.normal() * .3), .03, .01, 4, .01)
    for k in range(5):
        q = np.array([r.normal() * 2.4, .5, r.normal() * 1.8]); d = np.array([r.normal(), .5 * r.random(), r.normal()]); d /= np.linalg.norm(d)
        p.tube([q, q + d * 1.3, q + d * 2.7 + [0, r.normal() * .2, 0]], .035, "6f5c4a", IRON, 6)
    t = rot(Y, .5) @ rot(Z, .22)
    box(p, 2.6, 1.3, 1.9, CREAM[1], PAINT, (.9, .5, -.3), t, .05)
    for k in range(7):
        p.bar((2.4, .05, .03), STEEL[2], IRON, np.array([.9, .5, -.3]) + t @ np.array([0, .2 + k * .15, .97]), t, .006)
    for k in range(6):
        a = k * 1.05
        p.tube([(math.cos(a) * 2.2, .2, math.sin(a) * 1.6), (math.cos(a) * 2.9, .5, math.sin(a) * 2.2), (math.cos(a) * 3.4, .1, math.sin(a) * 2.7)], .008, "4f3a2c", IRON, 4)
    return p


def stock(p, x0, x1, y, z, deep, r, full=.2):
    """What is left on a shelf."""
    x = x0 + .06
    while x < x1 - .1:
        if r.random() < full:
            k = int(r.integers(4)); c = np.array([x, y, z + r.normal() * deep * .18])
            if k == 0:
                h = r.uniform(.18, .30); box(p, r.uniform(.14, .20), h, .07, ["8c3d2c", "b09a58", "4e7a73", "a89c7c"][int(r.integers(4))], CLOTH, c, rot(Y, r.normal() * .3), .003)
            elif k == 1:
                for q in range(int(r.integers(1, 4))):
                    p.lathe([(0, 0), (.036, 0), (.038, .005), (.036, .01), (.036, .10), (.038, .105), (0, .106)], ["8c8478", "7b3a2a", "6e6a52"][int(r.integers(3))], PAINT, 9, c + [q * .08, 0, 0])
            elif k == 2:
                p.lathe([(0, 0), (.035, 0), (.036, .15), (.014, .20), (.014, .25), (0, .25)], "6d8a86", PAINT, 8, c)
            else:
                box(p, .26, .14, .20, "8a7552", CLOTH, c, rot(Y, r.normal() * .2), .004)
        x += r.uniform(.10, .34)


def aisle(seed, w=2., h=2.4, L=21.):
    """A double row of shelves down the shop, along Z. One length has been pulled over onto the next."""
    p = Piece(seed)
    r = p.rng
    n = 16
    step = L / n
    fell = int(r.integers(5, 11))
    for i in range(n):
        q = Piece(seed * 40 + i); q.rng = r
        box(q, step - .01, h * .86, .03, "8a8371", PAINT, (0, .10, 0), None, .004)
        for s in (-1, 1):
            face = np.eye(3) if s > 0 else rot(Y, math.pi)
            g = Piece(1); g.rng = r
            box(g, step - .01, .14, .78, STEEL[1], PAINT, (0, 0, .40), None, .01)
            for j, (y, d) in enumerate(((.15, .78), (.62, .62), (1.05, .56), (1.48, .50), (1.90, .44))):
                if r.random() < .10 and j:
                    continue
                tilt = rot(X, r.normal() * .008) @ rot(Z, r.normal() * .006 + (.13 * r.choice([-1, 1]) if r.random() < .06 else 0))
                p_ = np.array([0, y, d / 2 + .02])
                box(g, step - .03, .025, d, "a39a84", PAINT, p_, tilt, .005)
                box(g, step - .03, .055, .012, [RED[0], CREAM[0], TEAL[0]][(i + j) % 3], PAINT, p_ + [0, -.02, d / 2], tilt, .003)
                for u in (-1, 1):
                    g.bar((.02, .12, d * .9), STEEL[2], IRON, p_ + [u * (step / 2 - .03), -.05, -.02], None, .004)
                stock(g, -step / 2, step / 2, y + .026, d * .55, d, r, .30 if j < 2 else .16)
            q.put(g, (0, 0, 0), face)
        for u in (-1, 1):
            box(q, .05, h, .07, STEEL[0], PAINT, (u * step / 2, 0, 0), None, .006)
        turn = rot(Y, math.pi / 2)
        z = -L / 2 + (i + .5) * step
        if i == fell:
            p.put(q, (.72, .10, z), rot(Z, -.52) @ turn)
        else:
            p.put(q, (0, 0, z), rot(Z, r.normal() * .006) @ turn)
    # ends: a display that once sold something
    for s in (-1, 1):
        t = np.eye(3) if s > 0 else rot(Y, math.pi)
        box(p, 1.5, 1.9, .04, RED[1] if s > 0 else TEAL[1], PAINT, (0, .1, s * (L / 2 + .0)), t, .006)
        for y in (.3, .8, 1.3):
            box(p, 1.44, .025, .34, "a39a84", PAINT, t @ np.array([0, y, .0]) + [0, 0, s * (L / 2 - .17)], t @ rot(Z, r.normal() * .02), .005)
    return p


def till(seed, number):
    """A checkout: a belt, a bagging well, a lit number on a pole. Along Z, the customer walks past on +X."""
    p = Piece(seed)
    r = p.rng
    box(p, .74, .84, 2.3, CREAM[1], PAINT, (0, 0, 0), None, .03); box(p, .78, .16, 2.34, RED[1], PAINT, (0, .62, 0), None, .02)
    box(p, .80, .05, 2.36, STEEL[0], PAINT, (0, .84, 0), None, .015); box(p, .50, .012, 1.3, "1d1b19", RUBBER, (.04, .888, -.42), None, .003)
    box(p, .6, .5, .7, CREAM[2], PAINT, (-.55, 0, .3), None, .02)
    p.put(register(seed, .42, .46, .44), (-.52, .5, .3), rot(Y, math.pi / 2 + r.normal() * .2))
    p.tube([(-.30, .85, 1.0), (-.30, 2.5, 1.0)], .026, STEEL[1], PAINT, 8)
    t = rot(Z, r.normal() * .07)
    box(p, .44, .44, .20, CREAM[0], PAINT, (-.30, 2.45, 1.0), t, .03)
    for s in (-1, 1):
        words(p, str(number), .30, .015, RED[0], PAINT, (-.30, 2.54, 1.0 + s * .115), t if s > 0 else rot(Y, math.pi) @ t)
    for i in range(3):
        box(p, .30, .004, .22, "7a6444", CLOTH, (r.normal() * .1, .893 + i * .004, .72 + r.normal() * .05), rot(Y, r.normal() * .4), .001)
    # the rack of papers and sweets in front
    for y in (.25, .5, .72):
        p.bar((.03, .03, .62), STEEL[2], IRON, (.42, y, .6), None, .005)
    return p


def coolers(seed, n=5):
    """A run of glass-fronted cabinets, dead, doors open or gone. Along X, faces +Z."""
    p = Piece(seed)
    r = p.rng
    w = .92
    for i in range(n):
        x = (i - (n - 1) / 2) * w
        box(p, w - .01, .24, .78, STEEL[2], PAINT, (x, 0, 0), None, .01); box(p, w - .01, .34, .80, RED[0] if i % 2 else CREAM[0], PAINT, (x, 1.90, 0), None, .02)
        box(p, w - .02, 1.66, .03, "b0a891", PAINT, (x, .24, -.37), None, .004)
        for s in (-1, 1):
            box(p, .03, 1.66, .76, "b0a891", PAINT, (x + s * (w / 2 - .02), .24, 0), None, .004)
        for j in range(4):
            y = .42 + j * .37
            if r.random() < .8:
                for k in range(8):
                    p.bar((.008, .008, .62), STEEL[1], IRON, (x - .38 + k * .108, y, -.02), rot(X, r.normal() * .02), .002)
                stock(p, x - w / 2 + .04, x + w / 2 - .04, y + .008, 0, .5, r, .25)
        yaw = [0., -1.9, -.6, 0., -1.3, 0][(i + seed) % 6]
        if r.random() < .85:
            t = rot(Y, yaw); h = np.array([x - w / 2 + .03, .24, .40])
            for u in (.02, w - .08):
                p.bar((.05, 1.64, .035), STEEL[0], PAINT, h + t @ np.array([u, .82, 0]), t, .006)
            for y in (.03, 1.61):
                p.bar((w - .07, .05, .035), STEEL[0], PAINT, h + t @ np.array([w / 2 - .03, y, 0]), t, .006)
            if (i + seed) % 3 == 0:
                box(p, w - .12, 1.54, .008, GLASS, PAINT, h + t @ np.array([w / 2 - .03, .05, 0]), t, .002)
    return p


def trolley(p, at=(0, 0, 0), turn=None, seed=0, tone="8c877b"):
    """A shopping cart of bent wire, a seat flap, a red handle, one wheel short. Nose to +Z."""
    q = Piece(seed)
    r = q.rng
    top = np.array([[-.24, .96, -.42], [.24, .96, -.42], [.20, .86, .44], [-.20, .86, .44]])
    low = np.array([[-.19, .52, -.34], [.19, .52, -.34], [.15, .50, .38], [-.15, .50, .38]])
    for ring_ in (top, low, top * .5 + low * .5):
        q.tube(np.vstack([ring_, ring_[:1]]), .006, tone, IRON, 4)
    for e in range(4):
        a, b, c, d = top[e], top[(e + 1) % 4], low[e], low[(e + 1) % 4]
        n = 9 if e % 2 else 6
        for i in range(n + 1):
            t = i / n
            q.tube([a + (b - a) * t, c + (d - c) * t], .0035, tone, IRON, 3)
    for i in range(7):
        t = i / 6
        q.tube([low[0] + (low[1] - low[0]) * t, low[3] + (low[2] - low[3]) * t], .0035, tone, IRON, 3)
    for s in (-1, 1):
        q.tube([(s * .24, .98, -.50), (s * .24, .92, -.40), (s * .20, .20, -.36), (s * .22, .14, -.30), (s * .17, .14, .40), (s * .16, .50, .36)], .011, tone, IRON, 6)
        for z in (-.32, .38):
            if r.random() < .85:
                q.lathe([(0, -.014), (.05, -.014), (.055, 0), (.05, .014), (0, .014)], "1d1b19", RUBBER, 12, (s * .19, .055, z), rot(Z, math.pi / 2))
    q.tube([(-.25, .99, -.50), (.25, .99, -.50)], .016, RED[0], PAINT, 7)
    p.put(q, at, turn)


def one_cart(seed):
    p = Piece(seed)
    trolley(p, (0, 0, 0), None, seed)
    r = p.rng
    for i in range(4):
        p.put(carton(seed + i, .22, .16, .2), (r.normal() * .05, .53 + .05 * i, -.15 + .13 * i), rot(Y, r.random()))
    return p


def tipped(seed):
    p = Piece(seed)
    trolley(p, (0, .22, 0), rot(Z, 1.45), seed)
    trolley(p, (.9, 0, .5), rot(Y, 1.9), seed + 1)
    trolley(p, (1.15, .0, .36), rot(Y, 1.9), seed + 2)
    return p


def cartwall(seed, L=4.6):
    """The scavengers' barricade: carts two high, chained together and weighed down, pallets wired to the outside. Along X, faces +Z."""
    p = Piece(seed)
    r = p.rng
    n = int(L / .56)
    for i in range(n):
        x = -L / 2 + (i + .5) * L / n
        trolley(p, (x, 0, 0), rot(Y, r.normal() * .08 + (math.pi if i % 2 else 0)), seed * 9 + i)
        if i not in (2,):
            trolley(p, (x + r.normal() * .05, 1.02, r.normal() * .05), rot(Y, math.pi * (i % 2 == 0) + r.normal() * .12) @ rot(Z, math.pi + r.normal() * .05) @ np.eye(3), seed * 9 + 50 + i) if r.random() < .25 else trolley(p, (x, .88, r.normal() * .05), rot(Y, math.pi / 2 + r.normal() * .2) @ rot(X, r.normal() * .08), seed * 9 + 50 + i)
        for k in range(1):
            rock(p, (x + r.normal() * .08, .62 + .1 * k, r.normal() * .12), r.uniform(.14, .22), seed * 30 + i * 3 + k, POUR[k], None, 5)
    for s, x in ((1, -1.3), (1, .2), (1, 1.5)):
        t = rot(Z, r.normal() * .08) @ rot(X, -.06)
        for k in range(7):
            if r.random() < .9:
                p.bar((1.15, .10, .02), ["6b5842", "77634a", "5c4b38"][k % 3], WOOD, np.array([x, .15 + k * .165, .60]) + t @ np.array([0, 0, 0]), t, .004)
        for u in (-.5, 0, .5):
            p.bar((.05, 1.15, .09), "5c4b38", WOOD, (x + u, .62, .55), t, .005)
    words(p, "KEEP OUT", .30, .01, "b3a88c", PAINT, (.2, 1.28, .66), rot(Z, .05) @ rot(X, -.06), ())
    for i in range(6):
        x = -L / 2 + .4 + i * (L - .8) / 5
        p.tube([(x, 1.5, .1), (x + r.normal() * .1, 1.95, .55), (x + r.normal() * .2, 2.15, 1.0)], .012, "5b4a3a", IRON, 5, taper=[1, .9, .3])
    return p


def claim(seed):
    """Wattz has been here: enamelled crates on a skid, stencilled, a notice on a stand, a small screen still at work."""
    p = Piece(seed)
    r = p.rng
    for k in range(7):
        p.bar((1.9, .03, .12), "6b5842", WOOD, (0, .13, -.55 + k * .18), None, .004)
    for x in (-.8, 0, .8):
        box(p, .09, .11, 1.2, "5c4b38", WOOD, (x, 0, 0))
    for x, y, z, w, h, d, yaw in ((-.45, .15, .0, .86, .62, .9, .02), (.46, .15, .02, .86, .62, .9, -.03), (-.25, .78, -.03, .86, .62, .9, .12)):
        t = rot(Y, yaw)
        box(p, w, h, d, TEAL[0], PAINT, (x, y, z), t, .03)
        for s in (-1, 1):
            for yy in (.06, h - .10):
                box(p, w + .02, .05, .03, STEEL[0], PAINT, np.array([x, y + yy, z]) + t @ np.array([0, 0, s * (d / 2 + .005)]), t, .006)
        words(p, "WATTZ", .17, .006, "c9c0a4", PAINT, np.array([x, y + h * .36, z]) + t @ np.array([0, 0, d / 2 + .015]), t)
    # the stand
    box(p, .5, .03, .4, STEEL[2], IRON, (1.55, 0, .25)); p.tube([(1.55, .02, .2), (1.55, 1.5, .2)], .022, STEEL[1], PAINT, 8)
    t = rot(X, -.12)
    box(p, .82, .62, .03, "c2b797", PAINT, (1.55, 1.18, .26), t, .01)
    for k, (s, h) in enumerate((("OWNED BY", .075), ("WATTZ", .15), ("", .045), ("HANDS OFF", .075))):
        words(p, s, h, .004, [DARK, RED[0], DARK, RED[0]][k], PAINT, (1.55, 1.66 - [0, .18, .27, .39][k], .26 + .02 - .055 + .01 * k), t)
    box(p, .42, .34, .30, "39403d", PAINT, (-.3, 1.40, 0), rot(Y, .12), .05); box(p, .30, .22, .01, "4fd0b0", NEON, (-.28, 1.46, .155), rot(Y, .12), .003)
    p.tube([(-.1, 1.74, 0), (.05, 2.2, .02)], .005, STEEL[0], IRON, 4); p.tube([(-.35, 1.74, 0), (-.55, 2.1, .02)], .005, STEEL[0], IRON, 4)
    return p


def litter(seed, n=46):
    """What fell off the shelves and was not worth bending for."""
    p = Piece(seed)
    r = p.rng
    for i in range(n):
        c = np.array([r.normal() * 1.3, .004, r.normal() * 1.9]); t = rot(Y, r.random() * 6)
        k = i % 5
        if k == 0:
            box(p, .21, .003, .28, ["a89c7c", "9c9070", "b3a888"][i % 3], CLOTH, c + [0, .002 * (i % 4), 0], t)
        elif k == 1:
            box(p, r.uniform(.14, .2), .07, r.uniform(.2, .3), ["8c3d2c", "b09a58", "4e7a73"][i % 3], CLOTH, c, t)
        elif k == 2:
            p.lathe([(0, 0), (.036, 0), (.036, .105), (0, .106)], ["8c8478", "7b3a2a", "6e6a52"][i % 3], PAINT, 9, c + [0, .036, 0], t @ rot(X, math.pi / 2), .004)
        elif k == 3:
            box(p, .42, .012, .34, "8a7552", CLOTH, c, t @ rot(Z, r.normal() * .05))
        else:
            rock(p, c, r.uniform(.04, .10), seed * 60 + i, POUR[i % 3], None, 5)
    return p


def hanging(seed, text, tone):
    """A department board on two chains from the joists; its top hooks are 2.9 m over its foot."""
    p = Piece(seed)
    r = p.rng
    t = rot(Z, r.normal() * .05 + (.22 if seed % 3 == 0 else 0))
    box(p, 3.0, .72, .05, tone, PAINT, (0, 0, 0), t, .01)
    for s in (-1, 1):
        words(p, text, .44, .015, CREAM[0], PAINT, t @ np.array([0, .15, s * .035]), t if s > 0 else rot(Y, math.pi) @ t.T)
        if seed % 3 or s > 0:
            p.tube([t @ np.array([s * 1.35, .72, 0]), (s * 1.35, 2.9, 0)], .006, STEEL[2], IRON, 4)
    return p


def tubes(seed):
    """A light fitting that has let go at one end."""
    p = Piece(seed)
    r = p.rng
    t = rot(Z, -.62)
    box(p, 2.4, .09, .26, CREAM[2], PAINT, (.9, -1.0, 0), t, .01)
    for s in (-1, 1):
        p.tube([np.array([.9, -1.0, s * .07]) + t @ np.array([u, -.03, 0]) for u in (-1.1, 1.1 if s > 0 else .2)], .017, "b9c4bb", BONE, 7)
    p.tube([(-.05, 0, 0), (-.05, -.4, 0)], .005, "26221d", RUBBER, 4); p.tube([(1.9, 0, 0), (1.95, -.9, .05), (1.8, -1.55, 0), (1.85, -1.63, 0)], .006, "26221d", RUBBER, 4)
    return p


def pylon(seed, h=17.):
    """The sign by the road: two fins, the name on three boards, a ring of bulbs, a board of this week's prices. Faces +Z and -Z."""
    p = Piece(seed)
    r = p.rng
    box(p, 4.4, 1.6, 1.8, POUR[0], STONE, (0, -.9, 0), None, .08)
    for s in (-1, 1):
        for k in range(8):
            y = .6 + k * (h - .6) / 8
            box(p, .50 - .02 * k, (h - .6) / 8 - .02, .70 - .03 * k, CREAM[k % 3], PAINT, (s * (1.45 - .03 * k), y, 0), rot(Z, r.normal() * .003), .03)
    boards_ = ((11.9, 5.4, 1.9, RED[0], "SUPER", 1.35, (3,)), (9.7, 6.4, 1.9, RED[1], "DUPER", 1.35, ()), (7.2, 4.6, 2.2, TEAL[0], "MART", 1.55, ()))
    for y, w, hh, tone, s_, size, gone in boards_:
        lean = r.normal() * .012
        box(p, w, hh, .96, tone, PAINT, (.0, y, 0), rot(Z, lean), .06)
        for s in (-1, 1):
            t = np.eye(3) if s > 0 else rot(Y, math.pi)
            for yy in (.0, hh - .1):
                box(p, w + .06, .10, .05, CREAM[1], PAINT, (0, y + yy, s * .49), rot(Z, lean), .012)
            words(p, s_, size, .06, "c4b995", PAINT, (0, y + .32, s * .53), t @ rot(Z, lean * s), gone)
    # the burst on top, and bulbs round it
    c = np.array([0, 15.6, 0])
    for k in range(18):
        a = k * math.pi / 9; L = 1.5 if k % 2 == 0 else .95
        if k in (4, 11):
            continue
        d = np.array([math.cos(a), math.sin(a), 0]); p.bar((.11, L, .10), "b8963a" if k % 2 == 0 else CREAM[0], PAINT, c + d * (.55 + L / 2), aim(d, Z), .02)
        p.lathe([(0, 0), (.05, .02), (.06, .07), (0, .12)], "c8b890", BONE, 8, c + d * (.58 + L), aim(d, Z))
    p.lathe([(0, -.32), (.42, -.24), (.56, 0), (.42, .24), (0, .32)], RED[2], PAINT, 24, c, rot(X, math.pi / 2))
    # prices, in letters that slide on rails
    box(p, 4.0, 2.3, .90, "b9ae93", PAINT, (0, 4.2, 0), rot(Z, .02), .03)
    for s in (-1, 1):
        t = (np.eye(3) if s > 0 else rot(Y, math.pi)) @ rot(Z, .02 * s)
        for k, (text, gone) in enumerate((("MEAT 49", (2,)), ("WE ARE OP N", ()), ("PRAY", ()))):
            words(p, text, .42, .01, DARK if k < 2 else RED[1], PAINT, (0, 5.75 - k * .66, s * .47), t, gone)
    # one side sheeted over by whoever watches the road from here
    for k in range(4):
        p.sheet(.95, 2.3, ["6a4a38", "7b6a58", "5b6258"][k % 3], IRON, (-1.45 + k * .96, .7, .52 * (1 if k % 2 else 1.1)), rot(Z, r.normal() * .05), torn=.3)
    return p


def post(seed, h=7.5):
    """A light over the car park, bent by a car."""
    p = Piece(seed)
    r = p.rng
    box(p, .6, .8, .6, POUR[0], STONE, (0, -.25, 0), None, .05)
    k = r.uniform(.15, .55)
    path = [(0, .5, 0), (.02, 1.4, 0), (k, h * .6, .05), (k * 2.1, h, .1)]
    p.tube(path, .075, STEEL[0], PAINT, 9, taper=[1.2, 1.1, .9, .8])
    for s in (-1, 1):
        e = np.array(path[-1]); p.tube([e, e + [s * .5, .22, 0], e + [s * 1.1, .2, 0]], .035, STEEL[0], PAINT, 7)
        if s > 0 or seed % 2:
            box(p, .75, .16, .30, CREAM[1], PAINT, e + [s * 1.3, .1, 0], rot(Z, s * -.08), .03)
    return p


def corral(seed):
    """Where carts were left: two rails, a board, and the nest of carts nobody came back for. Along Z."""
    p = Piece(seed)
    r = p.rng
    for s in (-1, 1):
        for y in (.45, .95):
            p.tube([(s * .62, y, -2.), (s * .62, y + r.normal() * .03, 0), (s * .62 + r.normal() * .05, y, 2.)], .028, RED[0], PAINT, 7)
        for z in (-2., 0, 2.):
            p.tube([(s * .62, -.3, z), (s * .62, .98, z)], .032, RED[1], PAINT, 7)
    for i in range(7):
        trolley(p, (r.normal() * .02, 0, -1.5 + i * .24), rot(Y, r.normal() * .03), seed * 7 + i)
    p.tube([(.62, .9, -2.), (.62, 2.5, -2.)], .03, STEEL[1], PAINT, 7); box(p, 1.0, .6, .03, TEAL[0], PAINT, (.62, 2.0, -2.), rot(Z, .12), .008); words(p, "CARTS", .22, .01, CREAM[0], PAINT, (.62, 2.18, -1.96), rot(Z, .12)); 
    return p


def flank(seed, h=9., L=34., w=2., dock=False):
    """The wall beside the store, along Z. Painted years ago with what was on sale; on the dock side, roller doors."""
    p = Piece(seed)
    r = p.rng
    s = 1 if dock else -1		# its open face
    box(p, w - .3, h + 5., L - .2, POUR[1], STONE, (-s * .1, -5., 0), None, .04)
    n = 8
    for i in range(n + 1):
        z = -L / 2 + .3 + i * (L - .6) / n
        box(p, .42, h + 5., .6, POUR[2], STONE, (s * (w / 2 - .2), -5., z), None, .04)
    box(p, w + .1, .22, L, POUR[0], STONE, (0, h - .12, 0), None, .04)
    t = rot(Y, s * math.pi / 2)
    if dock:
        for i in (1, 3, 5):
            z = -L / 2 + .3 + (i + .5) * (L - .6) / n
            for k in range(20):
                p.bar((3.2, .17, .05), STEEL[k % 2], PAINT, (w / 2 - .12, h * .30 + .1 + k * .17, z), t @ rot(Z, r.normal() * .004 + (.02 if i == 3 else 0)), .02)
            box(p, 3.6, .25, .9, RED[1], PAINT, (w / 2 + .1, h * .30 + 3.6, z), t, .03)
    else:
        # boards in a flat painted panel, flaking
        for i in range(int((L - 5) / .9)):
            for j in range(4):
                if r.random() < .90:
                    box(p, .89, 1.16, .02, CREAM[int(r.integers(3))] if j else RED[1], PAINT, (-w / 2 + .03, h - 5.6 + j * 1.17, -L / 2 + 2.9 + i * .9), t, .004)
        words(p, "FRESH  MEATS  DAILY", 1.6, .03, RED[0], PAINT, (-w / 2 - .01, h - 3.1, 0), t, (4, 9))
        words(p, "PARK UNDER  -  SHOP OVER", .8, .03, TEAL[1], PAINT, (-w / 2 - .01, h - 4.3, 0), t, (7,))
    return p


def rear(seed, w=52., h=10., d=2.):
    """The back: brick piers, a duct, a stair of rungs."""
    p = Piece(seed)
    r = p.rng
    box(p, w - .2, h + 3., d - .4, BRICK[0], STONE, (0, -3., .1), None, .05)
    for i in range(11):
        box(p, .8, h + 3., .5, BRICK[i % 3], STONE, (-w / 2 + .6 + i * (w - 1.2) / 10, -3., -d / 2 + .2), None, .03)
    box(p, w, .30, d, POUR[0], STONE, (0, h - .16, 0), None, .05)
    for x in (-9., 14.):
        p.tube([(x, 1., -d / 2 - .1), (x, h + 1.4, -d / 2 - .1), (x, h + 1.8, -d / 2 + .5)], .30, STEEL[0], PAINT, 12)
    return p


def rampside(seed, L=21.8, tilt=.5):
    """Posts and a rail for the ramp, and the piers it stands on. Its top end is at the door, and it runs down toward +Z."""
    p = Piece(seed)
    r = p.rng
    down = np.array([0, -math.sin(tilt), math.cos(tilt)])
    for s in (-1, 1):
        x = s * 3.25
        q = [np.array([x, .0, .2]) + down * (i * L / 10) for i in range(11)]
        for i, c in enumerate(q):
            if (i, s) in ((4, 1), (5, 1)):
                continue
            p.tube([c + [0, -.2, 0], c + [s * .01, 1.05, 0]], .028, CREAM[1], PAINT, 7)
        for y in (.55, 1.05):
            for a, b in ((0, 4), (6, 10)) if s > 0 else ((0, 10),):
                p.tube([c + [0, y + r.normal() * .01, 0] for c in q[a:b + 1]], .026, CREAM[1] if y > 1 else RED[1], PAINT, 7)
        for i in (2, 5, 8):
            c = q[i]
            box(p, .5, 12., .7, POUR[i % 3], STONE, (x - s * .5, c[1] - 12.5, c[2]), None, .05)
    for i in (2, 5, 8):
        c = np.array([0, 0, .2]) + down * (i * L / 10)
        box(p, 5.6, .5, .6, POUR[1], STONE, (0, c[1] - .98, c[2]), None, .04)
    # cleats, for feet and carts
    for i in range(1, 27):
        c = np.array([0, .01, .2]) + down * (i * .8)
        if r.random() < .9:
            p.bar((6.2, .05, .10), POUR[2] if i % 2 else "6f685b", STONE, c, rot(X, tilt) @ rot(Y, r.normal() * .004), .015)
    return p


MART = {
    "shopfront": lambda: shopfront(3), "podium": lambda: podium(4), "floor": lambda: floor(5), "roof": lambda: roof(6), "fall": lambda: fall(7),
    "aisle_a": lambda: aisle(3), "aisle_b": lambda: aisle(8), "till_a": lambda: till(3, 1), "till_b": lambda: till(4, 2), "till_c": lambda: till(5, 4),
    "coolers_a": lambda: coolers(3), "coolers_b": lambda: coolers(4), "one_cart": lambda: one_cart(3), "tipped": lambda: tipped(4), "cartwall": lambda: cartwall(5), "claim": lambda: claim(6),
    "meats": lambda: hanging(3, "MEATS", RED[0]), "dairy": lambda: hanging(4, "DAIRY", TEAL[0]), "cans": lambda: hanging(5, "CANNED", RED[1]), "tubes": lambda: tubes(3),
    "pylon": lambda: pylon(4), "post_a": lambda: post(3), "post_b": lambda: post(6), "corral": lambda: corral(5),
    "flank_l": lambda: flank(3), "flank_r": lambda: flank(4, dock=True), "rear": lambda: rear(5), "rampside": lambda: rampside(6, 21.805733, float(sys.argv[2]) if len(sys.argv) > 2 else .512889), "den": lambda: den(6), "litter_a": lambda: litter(3), "litter_b": lambda: litter(9),
}

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in MART.items()})
