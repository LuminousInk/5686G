"""The San Antone River Walk, drained and nested in, and the Tower of the Americas over it: river.glb. python3 tools/look/river.py <river.glb>
The backs fit the terraces that src/world/cities/paseo.gd builds; each stands on the street, flat against its wall, and faces +Z. See scrap.py for the tools."""
import math
import sys

import numpy as np

from cave import den
from mart import Piece, trolley, words
from scrap import BONE, CLOTH, IRON, NEON, PAINT, RUBBER, SACK, STONE, WIRE, WOOD, X, Y, Z, bag, rag, rock, rot, save
from things import box, carton, chair

POUR = ["8d8472", "81786a", "978d7a"]
LIME = ["a8977a", "9c8b6e", "b3a387"]
BRICK = ["7d4a38", "8a5541", "714231"]
STEEL = ["7a766c", "6a675f", "5b564d"]
FADED = ["8d4a34", "3f6a62", "93702f", "56696b", "78382c", "a8823f"]
LEAF = ["4a5330", "59602f", "3f4a2c", "6b6636"]
GLASS, DARK = "2c3434", "15130f"


def ivy(p, x, y0, h, w, z=.05):
    """A climber: a stem that forks, and leaves of two faces each."""
    r = p.rng
    for k in range(3):
        q = [(x + r.normal() * .05, y0, z)]
        for j in range(7):
            q.append((q[-1][0] + r.normal() * w * .16, y0 + (j + 1) * h / 7 * r.uniform(.85, 1.), z + .02))
        p.tube(q, .022, "4d4030", WOOD, 5, taper=np.linspace(1., .3, 8))
    for k in range(int(w * h * 26)):
        t = r.random() ** .8
        at = np.array([x + r.normal() * w * .30 * (1 - .4 * t), y0 + h * t, z + .03 + abs(r.normal()) * .07])
        s = r.uniform(.07, .14)
        v = np.array([[0, s * 1.3, 0], [-s * .75, 0, .02], [0, -s, .05], [s * .75, 0, .02]]) @ (rot(Z, r.normal() * .9) @ rot(X, r.uniform(-.9, .2)) @ rot(Y, r.normal() * .6)).T
        p.add(v, [[0, 1, 2], [0, 2, 3]], v[:, :2], LEAF[k % 4], CLOTH, at=at)


def opening(p, x, y, w, h, state, r):
    """A window on a back wall: a stone surround that stands out from it, and what is left in it."""
    for s in (-1, 1):
        box(p, .16, h + .1, .13, LIME[0], STONE, (x + s * (w / 2 + .08), y, .05), None, .02)
    box(p, w + .5, .20, .20, LIME[2], STONE, (x, y + h, .07), None, .03)
    box(p, w + .44, .13, .24, LIME[1], STONE, (x, y - .13, .09), None, .03)
    box(p, w, h, .02, DARK, RUBBER, (x, y, .005), None, .002)
    if state == 0:		# shards and a broken sash
        for a in (-.25, .25):
            box(p, .05, h, .04, FADED[3], WOOD, (x + a * w * 2 * .98, y, .03), None, .006)
        p.bar((.05, w * .9, .04), FADED[3], WOOD, (x, y + h * .52, .04), rot(Z, math.pi / 2 + r.normal() * .25), .006)
        for k in range(5):
            a = r.uniform(-.45, .45) * w; b = r.uniform(.08, .2)
            v = np.array([[a - b, 0, 0], [a + b, 0, 0], [a + r.normal() * .1, r.uniform(.15, .6), 0]])
            p.add(v, [[0, 1, 2]], v[:, :2], GLASS, PAINT, n=np.tile([0, 0, 1.], (3, 1)), at=(x, y, .035))
    elif state == 1:		# boards
        for k in range(int(h / .22)):
            if r.random() < .86:
                p.bar((w + r.uniform(0, .3), .17, .03), ["6b5842", "5c4b38", "77634a"][k % 3], WOOD, (x + r.normal() * .03, y + .1 + k * .22, .09), rot(Z, r.normal() * .05), .004)
    elif state == 2:		# roller shutter, or iron plate
        p.sheet(w + .1, h, ["7b3f2c", "6f7470", "59665f"][int(r.integers(3))], PAINT, (x, y, .08), None, torn=.1, bend=.03)
    else:		# shutters hanging
        for s in (-1, 1):
            t = rot(Y, s * r.uniform(.1, .9)) @ rot(Z, r.normal() * .06)
            for k in range(9):
                p.bar((w * .46, .09, .03), FADED[1], PAINT, np.array([x + s * (w * .5 + .02), y + .1 + k * (h - .2) / 8, .12]) + t @ (s * w * .23, 0, 0), t @ rot(X, .5), .004)


def back(seed, H, sign="", W=13.9):
    """What the blank back of a terrace lacked: a plinth, openings, a door, pipes, a stair, and where the plaster has come away."""
    p = Piece(seed)
    r = p.rng
    whole = W > 10
    box(p, W, .9, .22, POUR[0], STONE, (0, -.5, .10), None, .05)
    for x in (-W / 2 + .3, W / 2 - .3):
        for j in range(int(H / .62)):
            box(p, .62 if j % 2 else .46, .58, .16, LIME[j % 3], STONE, (x, .4 + j * .62, .07), None, .03)
    box(p, W + .2, .28, .34, LIME[1], STONE, (0, H - .5, .14), None, .05)
    box(p, W + .3, .20, .48, FADED[0], STONE, (0, H - .22, .18), None, .05)
    floors = int(H / 3.6)
    holes = [(x, 0., 1.9, 2.8) for x in (-2.5, 2.5)] if whole else []
    for f in range(floors):
        box(p, W - 1.3, .14, .14, LIME[2], STONE, (0, 3.35 + f * 3.6, .06), None, .03) if f < floors - 1 else None
        for i in range(5 if whole else 3):
            x = -5. + i * 2.5 if whole else -2.5 + i * 2.5
            if f == 0 and i in (1, 3) or not whole and (i + f) % 3 == 0 or r.random() < .10:
                continue
            holes.append((x, 1.05 + f * 3.6, 1.75, 2.05))
            opening(p, x, 1.25 + f * 3.6 + (0 if f else .1), 1.15, 1.55 if f else 1.3, int(r.integers(4)) if f else int(r.integers(1, 3)), r)
    # doors: steel, one of them off
    for x, off in ((-2.5, 0), (2.5, seed % 2))[:2 if whole else 0]:
        for s in (-1, 1):
            box(p, .18, 2.45, .2, LIME[0], STONE, (x + s * .78, 0, .08), None, .03)
        box(p, 1.9, .24, .26, LIME[2], STONE, (x, 2.45, .1), None, .04)
        box(p, 1.38, 2.42, .02, DARK, RUBBER, (x, 0, .008), None, .002)
        if off:
            box(p, 1.3, 2.3, .06, FADED[4], PAINT, (x + .5, .05, .42), rot(Y, -.5) @ rot(X, -.14), .012)
        else:
            box(p, 1.34, 2.36, .06, FADED[(seed + 1) % 6], PAINT, (x, .02, .05), None, .012)
            box(p, .9, .5, .02, STEEL[1], PAINT, (x, .25, .09), None, .004)
        p.lathe([(.16, 0), (.05, .1), (.03, .18)], STEEL[0], PAINT, 12, (x, 2.95, .28), rot(X, math.pi))
    # pipes
    for x in (-3.8, 3.75) if whole else (1.3,):
        p.tube([(x, H - .5, .2), (x, H - 1., .14), (x, .5, .14), (x + .05, .2, .32)], .065, STEEL[1], PAINT, 9)
        for j in range(int(H / 2.4)):
            box(p, .22, .05, .16, STEEL[2], IRON, (x, 1.2 + j * 2.4, .08), None, .008)
        box(p, .34, .3, .28, STEEL[1], PAINT, (x, H - .8, .18), None, .03)
    # fire stair, on the tall ones
    if floors > 2 and whole:
        for f in range(1, floors):
            y = 3.5 + (f - 1) * 3.6
            for k in range(9):
                p.bar((3.0, .035, .07), STEEL[2], IRON, (1.3, y, .25 + k * .12), None, .004)
            for a in (-.2, 2.8):
                p.tube([(a, y, .1), (a, y - .8, .1)], .02, STEEL[2], IRON, 5); p.tube([(a, y - .8, .1), (a, y, 1.2)], .02, STEEL[2], IRON, 5)
            for yy in (.5, 1.):
                p.tube([(-.2, y + yy, .15), (-.2, y + yy, 1.24), (2.8, y + yy, 1.24), (2.8, y + yy, .15)], .018, STEEL[2], IRON, 5)
            for k in range(7):
                p.tube([(-.2 + k * .5, y, 1.24), (-.2 + k * .5, y + 1., 1.24)], .012, STEEL[2], IRON, 4)
            if f < floors - 1:
                for s in (-1, 1):
                    p.tube([(2.5, y, .75 + s * .26), (.3, y + 3.6, .75 + s * .26)], .024, STEEL[2], IRON, 5)
                for k in range(13):
                    t = (k + .5) / 13
                    p.bar((.18, .03, .52), STEEL[2], IRON, (2.5 - 2.2 * t, y + 3.6 * t, .75), None, .004)
        for k in range(8):		# the last ladder, stuck half way down
            p.tube([(-.05, 1.6 + k * .3, .95), (.35, 1.6 + k * .3, .95)], .012, STEEL[2], IRON, 4)
        for a in (-.05, .35):
            p.tube([(a, 1.4, .95), (a, 4., .95)], .016, STEEL[2], IRON, 5)
    # where the plaster has come away: courses of brick just proud of the wall, ragged at the edge
    for cx, cy, w, h in ((-5.3, H * .52, 1.5, 1.7), (5.4, 2.6, 1.3, 2.2), (-.1, H - 2.3, 2.0, 1.1)) if whole else ((-1.6, H * .36, 2.1, 1.5), (2.2, H * .72, 1.3, 1.9)):
        for j in range(int(h / .085)):
            y = cy + (j * .085 - h / 2); half = w / 2 * math.sqrt(max(0., 1 - ((y - cy) / h * 2) ** 2)) * r.uniform(.8, 1.1)
            n = int(half * 2 / .24)
            for i in range(n):
                bx, tone = cx - half + (i + .5 * (j % 2) + .25) * .24, BRICK[int(r.integers(3))]
                if not any(abs(bx - a) < w_ / 2 + .1 and b - .08 < y < b + h_ for a, b, w_, h_ in holes):
                    box(p, .225, .072, .05, tone, STONE, (bx, y, .012), None, .004)
    if sign:
        words(p, sign, .86, .02, FADED[[0, 4, 1, 3][seed % 4]], PAINT, (0, 3.68, .03), None, (2,), px=18)
    ivy(p, (-1 if seed % 2 else 1) * (W / 2 - .7), 0., H * r.uniform(.5, .8), 1.5)
    # what stands at the foot of it
    if not whole:
        return p
    box(p, 1.5, 1.05, .9, FADED[1], PAINT, (4.9 if seed % 2 else -4.9, 0, .75), rot(Y, r.normal() * .1), .04)
    box(p, 1.56, .07, .96, STEEL[2], PAINT, (4.9 if seed % 2 else -4.9, 1.04, .72), rot(X, .22), .015)
    return p


def needle(seed, H=67.):
    """The Tower of the Americas: a ribbed concrete shaft, and the top house with most of its glass gone. Stands on y = 0, a degree and a half out of true."""
    p = Piece(seed)
    r = p.rng
    lean = rot(Z, .026)
    N = 12
    hs = np.linspace(0, 53, 15)
    rad = lambda y: 2.9 - .55 * (y / 53) + .9 * math.exp(-y / 3.)
    p.lathe([(rad(y), y) for y in hs], POUR[1], STONE, 36, turn=lean)
    for k in range(N):		# the ribs, each a long tapering block
        a = 2 * math.pi * k / N
        t = lean @ rot(Y, a)
        for y0, y1 in zip(hs, hs[1:]):
            m = (y0 + y1) / 2
            p.bar((.5, y1 - y0 + .04, .55), POUR[k % 3], STONE, t @ (0, m, rad(m) + .17), t, .07)
    for y in (9., 21., 33., 45.):
        p.lathe([(rad(y) + .12, y - .22), (rad(y) + .30, y - .16), (rad(y) + .30, y + .16), (rad(y) + .12, y + .22)], POUR[2], STONE, 36, turn=lean)
    # lifts on rails up one side, one cage stopped for good
    for s in (-1, 1):
        p.tube([lean @ (s * .55, 2., rad(0) * .85 + .6), lean @ (s * .55, 52., rad(52) + .6)], .06, STEEL[1], IRON, 6)
    box(p, 1.5, 2.3, 1.1, FADED[2], PAINT, lean @ (0, 30.4, rad(30) + .9), lean, .08); box(p, 1.2, 1.2, .05, GLASS, PAINT, lean @ (0, 31.1, rad(30) + 1.47), lean, .01)
    # the top house
    p.lathe([(2.6, 49.6), (4.4, 51.6), (8.6, 53.2), (9., 53.5), (9., 54.1), (8.5, 54.2)], POUR[0], STONE, 48, turn=lean)
    p.lathe([(8.3, 54.1), (8.3, 57.), (7.6, 57.), (7.6, 54.1)], DARK, PAINT, 48, turn=lean)
    for k in range(40):
        t = lean @ rot(Y, 2 * math.pi * k / 40); w = 2 * 8.5 * math.tan(math.pi / 40)
        p.bar((.12, 2.9, .22), STEEL[0], PAINT, t @ rot(Y, math.pi / 40) @ (0, 55.55, 8.55), t @ rot(Y, math.pi / 40), .02)
        q = r.random()
        if q < .38:
            box(p, w - .1, 2.8, .03, GLASS, PAINT, t @ (0, 54.15, 8.48), t, .004)
        elif q < .55:
            p.sheet(w - .05, 2.8, ["7b3f2c", "6f7470", "59665f"][k % 3], PAINT, t @ (0, 54.15, 8.56), t, torn=.15, fine=3, rise=.5)
        if q > .85:
            box(p, w - .08, 1.1, .2, "6b5842", WOOD, t @ (0, 54.2, 8.6), t, .03)
    p.lathe([(8.5, 57.), (9.3, 57.2), (9.5, 57.5), (9.5, 57.9), (8.8, 58.2), (6.8, 58.5), (6.6, 58.5)], POUR[2], STONE, 48, turn=lean)
    for k in range(32):		# the open gallery where the Sisters keep watch
        a, b = (2 * math.pi * j / 32 for j in (k, k + 1))
        c, d = (lean @ np.array([math.cos(q) * 9.2, 58.1, math.sin(q) * 9.2]) for q in (a, b))
        if k not in (5, 6):
            p.tube([c, c + lean @ (0, 1.15, 0)], .03, STEEL[2], IRON, 5)
            for y in (.6, 1.15):
                p.tube([c + lean @ (0, y, 0), d + lean @ (0, y, 0)], .025, STEEL[2], IRON, 5)
    p.lathe([(5.8, 58.4), (5.8, 61.), (6.3, 61.2), (6.3, 61.6), (2.4, 62.6), (1.5, 62.7), (1.5, 65.), (.7, 65.4), (.5, 66.)], POUR[1], STONE, 40, turn=lean)
    for k in range(10):
        t = lean @ rot(Y, k * .628)
        box(p, 1.7, 1.5, .06, DARK if k % 3 else GLASS, PAINT, t @ (0, 59.1, 5.8), t, .01)
    p.tube([lean @ (0, 65.5, 0), lean @ (0, 74., 0), lean @ (.5, 79., .2)], .22, STEEL[1], PAINT, 8, taper=[1., .6, .2])
    for y in (67., 69.5, 72.):
        p.lathe([(.1, y), (.55, y + .05), (.55, y + .12), (.1, y + .17)], FADED[4], PAINT, 12, turn=lean)
    # three long cloths of the Order down the shaft
    for a in (.35, 2.45, 4.5):
        t = lean @ rot(Y, a)
        v, f = [], []
        for j in range(13):
            y = -j * .95
            for x in (-1.15, 0, 1.15):
                v.append((x * (1 - .05 * math.sin(j)), 52.6 + y if True else 0, 3.9 - .03 * j + .18 * math.sin(j * .9 + x)))
        for j in range(12):
            for i in range(2):
                q = j * 3 + i
                f += [[q, q + 1, q + 4], [q, q + 4, q + 3]]
        v = np.array(v)
        uv = np.column_stack([v[:, 0], (52.6 - v[:, 1]) * .25])
        p.add(v, f, uv, "6e1c1c", CLOTH, turn=t)
        for w, h, y in ((.26, 5., 47.4), (1.2, .28, 48.9)):		# a plain pale cross
            box(p, w, h, .03, "b9ab8c", CLOTH, t @ (0, y - h / 2 + (1. if h > 1 else 0), 4.02), t, .004)
    return p


def barge(seed, L=7.6, W=2.5):
    """A tour barge, gone down by the stern: flat hull, two rows of benches, an awning frame with a rag left on it."""
    p = Piece(seed)
    r = p.rng
    tilt = rot(X, .10) @ rot(Z, .07)
    ys = [(-L / 2, .72, .55), (-L / 2 + .9, 1., .05), (L / 2 - .5, 1., .0), (L / 2, .96, .18)]
    v, f = [], []
    for z, k, lo in ys:
        w = W / 2 * k
        v += [(-w, .82, z), (-w * .94, lo, z), (w * .94, lo, z), (w, .82, z)]
    for i in range(3):
        for j in range(3):
            a = i * 4 + j
            f += [[a, a + 4, a + 5], [a, a + 5, a + 1]]
    f += [[0, 1, 2], [0, 2, 3], [12, 14, 13], [12, 15, 14]]
    v = np.array(v, float)
    for a, b, c in f:
        q = v[[a, b, c]]; n = np.cross(q[1] - q[0], q[2] - q[0])
        out = q.mean(0) - (0, .5, 0)
        n = n * np.sign(n @ out + 1e-9)
        p.add(q, [[0, 1, 2]], q[:, [2, 1]], FADED[1], PAINT, n=np.tile(n, (3, 1)), turn=tilt)
    for s in (-1, 1):
        p.bar((.10, .09, L - .8), FADED[5], PAINT, tilt @ (s * W / 2, .84, .1), tilt, .02)
        words(p, "RIO  GRANDE  TOURS", .24, .012, "b9ab8c", PAINT, tilt @ (s * (W / 2 - .005), .46, .2), tilt @ rot(Y, s * math.pi / 2), (3, 12))
        for k in range(8):		# benches along the sides
            if r.random() < .88:
                p.bar((.42, .04, .72), ["6b5842", "77634a"][k % 2], WOOD, tilt @ (s * .86, .58, -2.6 + k * .76), tilt @ rot(Z, r.normal() * .03), .006)
        for z in (-2.4, 0., 2.6):
            if (s, z) != (1, 2.6):
                p.tube([tilt @ (s * 1.16, .8, z), tilt @ (s * 1.12, 2.5, z), tilt @ (s * .5, 2.78, z), tilt @ (0, 2.84, z)], .026, STEEL[0], PAINT, 7)
    p.bar((W - .3, .05, L - 1.2), "4f4434", WOOD, tilt @ (0, .22, .1), tilt, .01)
    for x in (-1.1, 0, 1.1):
        p.tube([tilt @ (x, 2.52 if x else 2.84, -2.5), tilt @ (x, 2.5 if x else 2.84, 2.7 if x < 1 else .1)], .022, STEEL[0], PAINT, 6)
    rag(p, tilt @ (.55, 2.72, -1.2), 1.3, 1.5, FADED[2], tilt @ rot(Y, math.pi / 2) @ rot(X, .25), 4, .6)
    rag(p, tilt @ (-.95, 2.56, .9), 1.7, 1.1, FADED[0], tilt @ rot(Y, -math.pi / 2), 7, .7)
    trolley(p, tilt @ (.2, .3, 1.6), tilt @ rot(Y, .6) @ rot(Z, 1.5), 3)
    for k in range(5):
        p.put(carton(seed + k, .3, .2, .24), tilt @ (r.uniform(-.6, .6), .26, r.uniform(-2.4, .6)), tilt @ rot(Y, r.random() * 3))
    return p


def jam(seed, n=8, w=1.5):
    """Shopping carts, where the last of the water left them."""
    p = Piece(seed)
    r = p.rng
    for k in range(n):
        up = k >= n * .6
        a = r.random() * 6.28
        d = w * (.25 if up else .62) * math.sqrt(r.random()) + .1
        t = rot(Y, r.random() * 6.28) @ rot(Z, [1.5, 3.05, .35, -1.45][int(r.integers(4))] + r.normal() * .12)
        y = (.55 if up else .1) + (.24 if abs(math.sin(math.atan2(t[1, 0], t[0, 0]))) > .6 else .0) + (.95 if t[1, 1] < -.6 else 0)
        trolley(p, (math.cos(a) * d, y, math.sin(a) * d), t, seed * 11 + k, ["7d5a40", "8c877b", "6b4a35"][k % 3])
    for k in range(6):
        a = r.random() * 6.28
        rag(p, (math.cos(a) * w * .4, .9, math.sin(a) * w * .4), r.uniform(.3, .6), r.uniform(.4, .8), ["6a5f50", "4d4a3c", FADED[3]][k % 3], rot(Y, a), seed + k, .6)
    for k in range(5):
        a = r.random() * 6.28
        rock(p, (math.cos(a) * w * .6, .02, math.sin(a) * w * .6), r.uniform(.16, .3), seed * 5 + k, "6a5b46", None, 6)
    return p


def flags(seed, L=10.3):
    """Paper flags on a string from lamp to lamp, cut in patterns. Along X."""
    p = Piece(seed)
    r = p.rng
    sag = lambda x: -.62 * (1 - (2 * x / L) ** 2)
    xs = np.linspace(-L / 2, L / 2, 15)
    p.tube([(x, sag(x), 0) for x in xs], .008, "3a3029", WIRE, 4)
    n = 17
    for i in range(n):
        if r.random() < .18:
            continue
        x = (i + .5) / n * L - L / 2; y = sag(x)
        w, h = .46, .36
        nx, ny = 9, 7
        kind = int(r.integers(3))
        tone = FADED[int(r.integers(6))] if r.random() < .5 else ["a53f2c", "2f7d72", "c08a2c", "b06a7c", "4f7f4a"][int(r.integers(5))]
        V = np.array([[(a / nx - .5) * w, -b / ny * h - (.05 * abs(math.sin(a * 1.05)) if b == ny else 0), .03 * math.sin(a * .7 + i)] for b in range(ny + 1) for a in range(nx + 1)])
        F = []
        for b in range(ny):
            for a in range(nx):
                u, v = abs(a - (nx - 1) / 2), b
                cut = [(u == 1 and v in (2, 3)) or (u <= 2 and v == 5 and a % 2), (u + abs(v - 3)) in (2,), (a % 2 and v % 2)][kind]
                if cut and 0 < b < ny - 1 and 0 < a < nx - 1:
                    continue
                q = b * (nx + 1) + a
                F += [[q, q + 1, q + nx + 2], [q, q + nx + 2, q + nx + 1]]
        uv = np.column_stack([V[:, 0], -V[:, 1]])
        p.add(V, F, uv, tone, CLOTH, at=(x, y, 0), turn=rot(Z, r.normal() * .05) @ rot(Y, r.normal() * .2))
    return p


def cafe(seed):
    """A table and its chairs, as they were left."""
    p = Piece(seed)
    r = p.rng
    def table(at, t):
        q = Piece(seed + 1)
        q.lathe([(0, .74), (.42, .74), (.44, .72), (.42, .69), (0, .69)], FADED[1], PAINT, 20)
        q.tube([(0, .7, 0), (0, .1, 0)], .03, STEEL[2], IRON, 8)
        q.lathe([(.24, 0), (.24, .03), (.05, .10)], STEEL[2], IRON, 16)
        p.put(q, at, t)
    if seed % 2:
        table((0, .40, 0), rot(Z, 1.35))
    else:
        table((0, 0, 0), None)
    for k in range(3):
        a = k * 2.1 + .4
        down = (k + seed) % 2
        p.put(chair(seed + k, .42, .86, .42, FADED[(seed + k) % 6], PAINT), (math.cos(a) * .85, .2 if down else 0, math.sin(a) * .85), rot(Y, -a + 1.57 + r.normal() * .3) @ (rot(X, 1.5) if down else np.eye(3)))
    return p


def block(seed, L=3.3):
    """A barricade under an arch: doors, tables, bags, wire. Along X, faces +Z."""
    p = Piece(seed)
    r = p.rng
    for j in range(3):
        for i in range(6 - j % 2):
            bag(p, (-L / 2 + .28 + i * .56 + .28 * (j % 2), .10 + j * .17, .1 + r.normal() * .03), r.normal() * .08, seed * 40 + j * 9 + i)
    for k, (x, h) in enumerate(((-1.15, 2.05), (-.3, 1.7), (.55, 2.1), (1.25, 1.55))):
        t = rot(Z, r.normal() * .06) @ rot(X, -.16 + r.normal() * .04)
        box(p, .84, h, .05, FADED[(k + seed) % 6], WOOD if k % 2 else PAINT, (x, .0, -.18 - .05 * (k % 2)), t, .01)
        for q in (.25, .62):
            box(p, .56, h * .28, .02, STEEL[2], WOOD, np.array([x, 0, -.18 - .05 * (k % 2)]) + t @ (0, h * q, .03), t, .006)
    for k in range(7):
        x = -L / 2 + .2 + k * (L - .4) / 6
        p.tube([(x, .9, -.1), (x + r.normal() * .1, 1.5, .5), (x + r.normal() * .15, 1.75, .95)], .016, "5b4a3a", IRON, 5, taper=[1, .9, .2])
    t = np.linspace(0, 1, 60)
    p.tube(np.column_stack([-L / 2 + t * L, 2.02 + .17 * np.sin(t * 75), -.2 + .17 * np.cos(t * 75)]), .006, "6d6860", WIRE, 4)
    return p


RIVER = {
    "back_8": lambda: back(4, 8., "LA CANTINA"), "back_11": lambda: back(5, 11.6, "HOTEL DEL RIO"), "back_15": lambda: back(6, 15.2, "MERCADO"), "back_18": lambda: back(7, 18.8, "CASA VERDE"),
    "back_8b": lambda: back(9, 8.), "back_11b": lambda: back(10, 11.6), "back_15b": lambda: back(13, 15.2), "back_18b": lambda: back(12, 18.8),
    "end_8": lambda: back(14, 8., W=7.9), "end_11": lambda: back(15, 11.6, W=7.9), "end_15": lambda: back(17, 15.2, W=7.9), "end_18": lambda: back(18, 18.8, W=7.9),
    "needle": lambda: needle(3), "barge": lambda: barge(3), "jam_a": lambda: jam(3), "jam_b": lambda: jam(8, 5, 1.1), "flags_a": lambda: flags(3), "flags_b": lambda: flags(8),
    "cafe_a": lambda: cafe(4), "cafe_b": lambda: cafe(5), "block_a": lambda: block(3), "block_b": lambda: block(6), "den_a": lambda: den(3), "den_b": lambda: den(8),
}

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in RIVER.items()})
