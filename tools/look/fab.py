"""The Wattz Taylor Mega-Fab, still running and still clean: fab.glb. python3 tools/look/fab.py <fab.glb>
Each building is as big as its plain block in content/zones/wattz.json and stands on the same floor. See scrap.py for the tools."""
import math
import sys

import numpy as np

from mart import Piece
import mart
from scrap import (BONE, CLOTH, IRON, NEON, PAINT, RUBBER, SACK, STONE, WIRE, WOOD, X, Y, Z, aim, atom, ENDS, rot, save, tyre)
from things import box, carton, chair, desk, radio

GLASS, GLOW = 13, 14		# see scrap.gdshader
WHITE = ["cfd3cb", "c6cbc4", "d6d9d1"]
TEAL = ["2f8f88", "2a827c", "35988f"]
DEEP = "1d4a4b"
GREY = ["8f9490", "858a87", "999e99"]
POUR = ["a09d94", "969389", "aaa79d"]
SUNNY = "d9a42a"
DARK = "15181a"
AMBER, LAB, WARM = "ffb84a", "d8f4ff", "ffd9a0"		# what the rooms are lit by
TUBE, HOT, GO = "38f0dc", "ff5a3c", "52ff7a"
LETTERS = {		# strokes in a box one wide and one high
    "W": [[(0, 1), (.24, 0), (.5, .78), (.76, 0), (1, 1)]], "A": [[(0, 0), (.5, 1), (1, 0)], [(.2, .38), (.8, .38)]],
    "T": [[(0, 1), (1, 1)], [(.5, 1), (.5, 0)]], "Z": [[(0, 1), (1, 1), (0, 0), (1, 0)]]}


def words(*rest, **more):
    """Every letter straight."""
    mart.words(*rest, **{"loose": 0., **more})


def neon(p, text, height, at, turn=None, wide=.86, gap=.24, deep=.16, tone=TEAL[1], tube=TUBE, back=True):
    """Box letters with two rows of tube on the face. Centred on x, standing on y = 0, facing +Z."""
    turn = np.eye(3) if turn is None else turn
    at = np.asarray(at, float)
    w = height * wide; step = w + height * gap
    total = step * len(text) - height * gap
    for i, c in enumerate(text):
        x = -total / 2 + i * step
        for line in LETTERS[c]:
            q = [np.array([x + u * w, v * height, 0]) for u, v in line]
            for a, b in zip(q, q[1:]):
                d = b - a; L = np.linalg.norm(d)
                if back:
                    p.bar((height * .17, L + height * .13, deep), tone, PAINT, at + turn @ ((a + b) / 2), turn @ rot(Z, -math.atan2(d[0], d[1])), .01)
            for off in ((-.035, .035) if back else (0,)):
                s = [v + [off * height * (1 if k % 2 else .7), off * height, deep / 2 + .05] for k, v in enumerate(q)]
                p.tube([at + turn @ v for v in s], height * .011 + .006, tube, GLOW, 6)


def skin(p, w, y0, y1, z, pw=1.9, ph=1.2, tones=WHITE, turn=None, at=(0, 0, 0), lost=.0):
    """Enamel panels with a dark joint between them."""
    turn = np.eye(3) if turn is None else turn
    at = np.asarray(at, float)
    nx, ny = max(1, round(w / pw)), max(1, round((y1 - y0) / ph))
    a, b = w / nx, (y1 - y0) / ny
    for i in range(nx):
        for j in range(ny):
            if p.rng.random() < lost:
                continue
            p.bar((a - .03, b - .03, .05), tones[int(p.rng.integers(len(tones)))], PAINT, at + turn @ (-w / 2 + (i + .5) * a, y0 + (j + .5) * b, z), turn, .01)


def strip(p, w, y0, y1, z, light, step=2., turn=None, at=(0, 0, 0)):
    """A band of windows: washed glass set back in a frame, with a sill."""
    turn = np.eye(3) if turn is None else turn
    at = np.asarray(at, float)
    h = y1 - y0
    n = max(1, round(w / step))
    q = np.array([[-w / 2, y0, z - .16], [w / 2, y0, z - .16], [w / 2, y1, z - .16], [-w / 2, y1, z - .16]])
    p.add(q, [[0, 1, 2], [0, 2, 3]], q[:, :2], light, GLASS, n=np.tile([0, 0, 1.], (4, 1)), at=at, turn=turn)
    for i in range(n + 1):
        p.bar((.10, h, .18), GREY[1], PAINT, at + turn @ (-w / 2 + i * w / n, (y0 + y1) / 2, z - .07), turn, .01)
    for y, t in ((y0, .14), (y1, .10), (y0 + h * .70, .06)):
        p.bar((w + .1, t, .24 if t > .1 else .16), GREY[2], PAINT, at + turn @ (0, y, z - .05), turn, .01)


def rail(p, a, b, n, h=1.05, tone=SUNNY):
    a, b = np.asarray(a, float), np.asarray(b, float)
    for i in range(n + 1):
        c = a + (b - a) * i / n
        p.tube([c, c + [0, h, 0]], .024, tone, PAINT, 6)
    for y in (h * .52, h):
        p.tube([a + [0, y, 0], b + [0, y, 0]], .024, tone, PAINT, 6)


def duct(p, path, w, h, tone=GREY[2]):
    """Square duct with flanges, along x or z, and up."""
    for a, b in zip(path, path[1:]):
        a, b = np.array(a, float), np.array(b, float)
        d = b - a; L = np.linalg.norm(d); d /= L
        size = np.where(np.abs(d) > .5, L + (w if abs(d[1]) < .5 else 0), [w, h if abs(d[1]) < .5 else w, w])
        p.bar(size, tone, PAINT, (a + b) / 2, None, .02)
        for k in range(int(L / 1.5) + 1):
            c = a + d * min(k * 1.5 + .3, L)
            p.bar(np.where(np.abs(d) > .5, .05, size + .10), GREY[0], IRON, c, None, .01)


def fan(p, at, w=4.2, h=2.4, d=3.4):
    """An air handler: louvres on its sides and a guarded fan on top."""
    at = np.asarray(at, float)
    box(p, w, h, d, WHITE[1], PAINT, at, None, .04)
    for s in (-1, 1):
        for k in range(9):
            p.bar((w * .84, .05, .10), GREY[k % 3], PAINT, at + (0, .4 + k * .20, s * (d / 2 + .02)), rot(X, .6 * s), .005)
    for s in (-1, 1):
        c = at + (s * w * .24, h, 0)
        p.lathe([(.86, 0), (.90, .34), (.80, .36), (.78, .06)], TEAL[0], PAINT, 20, c)
        p.lathe([(0, .12), (.20, .12), (.20, .02)], DARK, PAINT, 10, c)
        for k in range(5):
            q = rot(Y, k * 1.257 + s)
            p.bar((.62, .02, .20), GREY[1], PAINT, c + q @ (.46, .14, 0), q @ rot(X, .4), .004)
        for r in (.3, .55, .78):
            t = np.linspace(0, 2 * math.pi, 15)[:-1]
            p.tube(np.column_stack([np.cos(t) * r, np.full(14, .36), np.sin(t) * r]) + c, .010, GREY[0], WIRE, 4, closed=True)


def chimney(p, at, h=9., r=.75):
    at = np.asarray(at, float)
    p.lathe([(r * 1.5, 0), (r * 1.5, .5), (r, .8), (r, h), (r * 1.12, h), (r * 1.12, h + .25), (r * .86, h + .25), (r * .84, h - 1.)], WHITE[2], PAINT, 20, at)
    for y in (h * .62, h * .78, h * .94):
        p.lathe([(r * 1.02, y - .28), (r * 1.03, y - .28), (r * 1.03, y + .28), (r * 1.02, y + .28)], TEAL[1], PAINT, 20, at)
    p.lathe([(0, .30), (.10, .26), (.14, .1), (.14, 0)], HOT, GLOW, 8, at + (r * 1.02, h + .25, 0))
    for k in range(3):
        a = k * 2.094 + .5
        p.tube([at + (r * math.cos(a), h * .7, r * math.sin(a)), at + (3.1 * math.cos(a), 0, 3.1 * math.sin(a))], .018, GREY[0], WIRE, 4)


def plant(seed, W=76., H=19., D=32.):
    """The fab. Everything that faces the yard is enamel and glass; the hill has the rest."""
    p = Piece(seed)
    r = p.rng
    f = D / 2
    box(p, W - .5, H - .2, D - .6, GREY[0], PAINT, (0, 0, 0), None, .05)
    # what it stands on, down to the yard
    box(p, W - .1, 7.2, D - .2, POUR[0], STONE, (0, -7., 0), None, .06)
    for i in range(20):
        box(p, .55, 7.2, .5, POUR[i % 3], STONE, (-W / 2 + .5 + i * (W - 1.) / 19, -7., f - .2), None, .04)
    box(p, W + .1, .9, .5, TEAL[1], PAINT, (0, .1, f - .15), None, .03)
    strip(p, W - 1.2, 1.1, 4.3, f, AMBER)
    box(p, W + .1, .75, .6, TEAL[0], PAINT, (0, 4.35, f - .15), None, .04)
    skin(p, W - .2, 5.15, 11.15, f - .02)
    strip(p, W - 1.2, 11.3, 14.5, f, LAB)
    skin(p, W - .2, 14.65, H - .7, f - .02)
    box(p, W + .3, .75, D + .3, TEAL[1], PAINT, (0, H - .7, 0), None, .05)
    for i in range(11):
        x = -W / 2 + .4 + i * (W - .8) / 10
        box(p, .30, H - 4.6, .62, WHITE[2], PAINT, (x, 5.1, f + .10), None, .04)
        box(p, .12, H - 5.4, .05, TUBE, GLOW, (x, 5.6, f + .44), None, .01) if i % 2 == 0 else None
    # the name
    neon(p, "WATTZ", 4.3, (-15.2, 6.1, f + .55), deep=.3)
    for x in (-25.4, -5.):
        atom(p, (x - 1.3 if x < -20 else x + 1.3, 8.2, f + .5), 1.7, np.eye(3), TUBE, GLOW, .035)
    words(p, "CONSUMER  ELECTRONICS", 1.5, .10, TEAL[1], PAINT, (17.4, 8.7, f + .05))
    words(p, "POWERING  TOMORROW  -  OPEN  ALWAYS", .78, .06, GREY[1], PAINT, (17.4, 6.9, f + .04))
    # the two ends
    for s in (-1, 1):
        t = rot(Y, s * math.pi / 2); at = (s * (W / 2 - .02), 0, 0)
        skin(p, D - .2, .1, 11.15, 0, turn=t, at=at)
        strip(p, D - 1.2, 11.3, 14.5, .02, LAB if s > 0 else AMBER, turn=t, at=at)
        skin(p, D - .2, 14.65, H - .7, 0, turn=t, at=at)
        for k, tone in enumerate((TEAL[1], SUNNY, TEAL[0])):
            p.bar((.9, 15.2, .05), tone, PAINT, t @ (6.5 + k * 1.15, 5.5, .05) + at, t @ rot(Z, -.62), .008)
        neon(p, "WATTZ", 2.5, t @ (-3.6, 6.3, .2) + at, t, deep=.2)
        words(p, "TAYLOR  MEGA-FAB", .95, .05, GREY[1], PAINT, t @ (-3.6, 4.7, .05) + at, t)
    skin(p, W - .2, 7., H - .7, 0, pw=3.8, ph=2.4, turn=rot(Y, math.pi), at=(0, 0, -f + .02))
    # the roof: air handlers, chimneys, ducts, tanks, a walkway
    for i in range(6):
        fan(p, (-24. + i * 9.2, H, 7.5))
    for x in (-31., -21.5, 26.):
        chimney(p, (x, H, -6.), 9. if x != 26. else 7.)
    duct(p, [(-31, H + 1., -2.5), (26, H + 1., -2.5)], 1.1, 1.1)
    for i in range(6):
        duct(p, [(-24. + i * 9.2, H + 1., 5.8), (-24. + i * 9.2, H + 1., -2.5)], .8, .8)
    for i in range(3):
        c = (8. + i * 4.2, H, -9.)
        p.lathe([(1.5, 0), (1.6, .5), (1.6, 4.2), (1.3, 4.9), (.5, 5.25), (0, 5.3)], WHITE[i], PAINT, 22, c)
        p.lathe([(1.62, 2.2), (1.63, 2.2), (1.63, 2.9), (1.62, 2.9)], [TEAL[0], SUNNY, TEAL[1]][i], PAINT, 22, c)
        p.tube([(8. + i * 4.2, H + 5.2, -9.), (8. + i * 4.2, H + 5.9, -9.), (8. + i * 4.2, H + 5.9, -6.6), (8. + i * 4.2, H + .4, -6.6)], .11, GREY[1], PAINT, 8)
    rail(p, (-W / 2 + .2, H, f - .1), (W / 2 - .2, H, f - .1), 30, tone=GREY[2])
    for s in (-1, 1):
        rail(p, (s * (W / 2 - .2), H, -f + .2), (s * (W / 2 - .2), H, f - .1), 12, tone=GREY[2])
    # pipes down the west end to the yard
    for k in range(4):
        x = W / 2 - .9 - k * .55
        p.tube([(x, H + .5, 9.), (x, H + .5, f + .3 + k * .02), (x, -6.5, f + .3 + k * .02)], .15 - .02 * k, [WHITE[0], TEAL[0], SUNNY, GREY[0]][k], PAINT, 10)
    return p


def tower(seed, H=25., R=7.3):
    """The executive office: a round tower in white ribs, with a glass dome on top to look down on everyone from."""
    p = Piece(seed)
    N = 32
    p.lathe([(R + 1.1, -4.), (R + 1.1, .7), (R + .5, .9), (R + .5, 1.2), (R, 1.2)], POUR[0], STONE, 48)
    p.lathe([(R - .25, 1.2), (R - .25, 13.)], DEEP, PAINT, 48)
    w = 2 * R * math.tan(math.pi / N)
    for i in range(N):
        t = rot(Y, 2 * math.pi * i / N)
        for y0, y1 in ((1.3, 4.1), (7.5, 9.), (12.3, 13.)):
            p.bar((w - .05, y1 - y0, .08), WHITE[i % 3], PAINT, t @ (0, (y0 + y1) / 2, R - .05), t, .02)
        for y0, y1, lit in ((4.15, 7.4, WARM), (9.05, 12.25, LAB)):
            q = np.array([[-w / 2, y0, R - .14], [w / 2, y0, R - .14], [w / 2, y1, R - .14], [-w / 2, y1, R - .14]])
            p.add(q, [[0, 1, 2], [0, 2, 3]], q[:, :2], lit, GLASS, n=np.tile([0, 0, 1.], (4, 1)), turn=t)
        e = rot(Y, 2 * math.pi * (i + .5) / N)
        p.bar((.16, 11.8, .34), WHITE[2], PAINT, e @ (0, 7.1, R + .08), e, .03)
    for y, tone in ((7.45, TEAL[1]), (4.1, TEAL[0]), (9.02, TEAL[0]), (12.28, TEAL[1])):
        p.lathe([(R + .02, y - .1), (R + .12, y - .1), (R + .12, y + .1), (R + .02, y + .1)], tone, PAINT, 48)
    # balcony, and the office under glass
    p.lathe([(R - .2, 12.9), (R + .9, 13.1), (R + 1.15, 13.3), (R + 1.15, 13.55), (0, 13.55)], WHITE[1], PAINT, 48)
    p.lathe([(R + 1.17, 13.2), (R + 1.2, 13.2), (R + 1.2, 13.45), (R + 1.17, 13.45)], TUBE, GLOW, 48)
    for i in range(32):
        a, b = 2 * math.pi * i / 32, 2 * math.pi * (i + 1) / 32
        c, d = (np.array([math.sin(q) * (R + 1.), 13.55, math.cos(q) * (R + 1.)]) for q in (a, b))
        p.tube([c, c + [0, 1.05, 0]], .025, GREY[2], PAINT, 6)
        for y in (.55, 1.05):
            p.tube([c + [0, y, 0], d + [0, y, 0]], .025, GREY[2], PAINT, 6)
    K = 20; r0 = R - .4
    def spot(i, j):
        a = 2 * math.pi * (i + .5 * (j % 2)) / K
        if j == 0:
            return np.array([math.sin(a) * r0, 13.55, math.cos(a) * r0])
        e = (j - 1) / 6 * math.pi / 2
        return np.array([math.sin(a) * r0 * math.cos(e), 16.4 + (H - 17.2) * math.sin(e), math.cos(a) * r0 * math.cos(e)])
    for j in range(7):
        for i in range(K):
            s = j % 2
            a, b, c, d = spot(i, j), spot(i + 1, j), spot(i + s, j + 1), spot(i + s - 1, j + 1)
            for tri in ([a, b, c], [a, c, d]):
                v = np.array(tri); n = np.cross(v[1] - v[0], v[2] - v[0])
                if np.linalg.norm(n) < 1e-6:
                    continue
                n = n * np.sign(n @ (v.mean(0) - [0, 14, 0]))
                p.add(v, [[0, 1, 2]], v[:, :2], WARM if p.rng.random() < .75 else LAB, GLASS, n=np.tile(n, (3, 1)))
            for u, v in ((a, b), (a, c), (a, d)):
                if np.linalg.norm(u - v) > .05:
                    p.tube([u, v], .055 if j else .08, TEAL[1], PAINT, 5, cap=False)
    p.lathe([(.7, H - .9), (.5, H - .5), (.12, H - .2), (.07, H + 3.2), (0, H + 3.2)], GREY[2], PAINT, 12)
    p.lathe([(0, .5), (.25, .43), (.43, .25), (.5, 0), (.43, -.25), (.25, -.43), (0, -.5)], TUBE, GLOW, 14, (0, H + 3.5, 0))
    atom(p, (0, H + 3.5, 0), 1.25, np.eye(3), TEAL[0], PAINT, .03)
    # the door, which only opens by appointment
    box(p, 4.6, .35, 2.3, WHITE[2], PAINT, (0, 4.1, R + .3), None, .05)
    words(p, "EXECUTIVE  OFFICE", .42, .05, TEAL[1], PAINT, (0, 4.55, R + 1.3))
    for s in (-1, 1):
        p.tube([(s * 2., 1.2, R + 1.1), (s * 2., 4.1, R + 1.1)], .07, GREY[2], PAINT, 10)
        box(p, 1.3, 2.6, .1, TEAL[1], PAINT, (s * .68, 1.25, R + .14), None, .02)
        box(p, .8, 1.3, .03, AMBER, GLASS, (s * .68, 2.1, R + .19), None, .005)
        p.tube([(s * .14, 2.1, R + .26), (s * .14, 2.9, R + .26)], .025, GREY[2], PAINT, 6)
    words(p, "BY APPOINTMENT ONLY", .17, .03, GREY[0], PAINT, (0, 3.92, R + 1.4))
    return p


def shutter(p, x, y, w, h, z, tone):
    n = int(h / .16)
    for k in range(n):
        p.bar((w, h / n - .012, .05), tone, PAINT, (x, y + (k + .5) * h / n, z), rot(X, .18), .012)
    box(p, w, .14, .09, SUNNY, PAINT, (x, y, z), None, .01)


def bay(seed, no, state, w=12., h=7., d=8.):
    """A loading bay with two doors at the height of a truck's bed. state: how far each door is up."""
    p = Piece(seed)
    r = p.rng
    f = d / 2
    box(p, w, 2.9, d, POUR[1], STONE, (0, -1.9, 0), None, .05)
    box(p, w - .1, .3, d - .1, DEEP, PAINT, (0, h - .55, 0), None, .02)
    for s in (-1, 1):
        box(p, .35, h - 1.3, d - .1, WHITE[1], PAINT, (s * (w / 2 - .2), 1., 0), None, .03)
        skin(p, d - .1, 1.05, h - .4, 0, turn=rot(Y, s * math.pi / 2), at=(s * (w / 2 - .03), 0, 0))
    box(p, w - .2, h - 1.3, .3, WHITE[0], PAINT, (0, 1., -f + .2), None, .03)
    for x, ww in ((-w / 2 + .45, .9), (0, 1.4), (w / 2 - .45, .9)):
        box(p, ww, h - 1.4, .45, WHITE[2], PAINT, (x, 1., f - .25), None, .03)
    box(p, w, 1.15, .5, WHITE[0], PAINT, (0, 5.5, f - .25), None, .03)
    box(p, w + .2, .42, d + .15, TEAL[1], PAINT, (0, h - .4, 0), None, .04)
    words(p, "BAY %d" % no, .62, .05, TEAL[1], PAINT, (-4.4, 5.75, f + .02))
    words(p, "GOODS  OUT" if no % 2 else "GOODS  IN", .36, .04, GREY[0], PAINT, (3.6, 5.85, f + .02))
    for s, up in zip((-1, 1), state):
        x = s * 2.9 + (0 if s < 0 else .0)
        wide = 4.4
        box(p, wide, .03, d - .8, GREY[0], IRON, (x, 1.0, 0), None, .005)
        if up < 1.:
            shutter(p, x, 1.05 + up * 4.4, wide, 4.45 * (1 - up), f - .42, TEAL[0] if s < 0 else TEAL[2])
        p.lathe([(.26, -wide / 2), (.26, wide / 2)], GREY[1], PAINT, 12, (x, 5.25, f - .75), rot(Z, math.pi / 2))
        for k in range(11):		# hazard stripes on the lip
            p.bar((.22, .26, .03), SUNNY if k % 2 else DARK, PAINT, (x - 2. + k * .4, .82, f + .03), rot(Z, .5), .004)
        for q in (-1, 1):
            box(p, .26, .62, .20, DARK, RUBBER, (x + q * 1.95, .1, f + .08), None, .04)
            box(p, .18, .36, .1, GREY[1], PAINT, (x + q * 2.42, 2.6, f + .0), None, .02)
            p.lathe([(0, .08), (.055, .05), (.07, 0)], (GO if up else HOT) if q > 0 else DARK, GLOW if q > 0 else PAINT, 8, (x + q * 2.42, 2.86, f + .05), rot(X, math.pi / 2))
        if up:		# the line inside: rollers, and what came down them
            box(p, .1, .1, d - 1.4, TUBE if s < 0 else LAB, GLOW, (x, 5.1, 0), None, .01)
            for q in (-1, 1):
                p.bar((.06, .14, d - 1.2), TEAL[1], PAINT, (x + q * .55, 1.75, 0), None, .01)
                for z in (-2.5, 0., 2.6):
                    box(p, .07, .72, .07, GREY[1], PAINT, (x + q * .55, 1.02, z), None, .01)
            for k in range(24):
                p.tube([(x - .52, 1.78, -3.3 + k * .28), (x + .52, 1.78, -3.3 + k * .28)], .045, GREY[2], IRON, 6)
            for k in range(4):
                p.put(goods(seed * 7 + k), (x + r.normal() * .06, 1.83, 2.5 - k * 1.5), rot(Y, r.normal() * .12))
            p.put(stack(seed + 3, 2, 3), (x + 1.5, 1.03, -2.2), rot(Y, .1))
            p.put(stack(seed + 5, 2, 4), (x - 1.45, 1.03, -2.6), rot(Y, -.05))
    return p


def stencil(p, height, at, turn=None):
    """The name on a box: a stroke is one flat bar."""
    turn = np.eye(3) if turn is None else turn
    for i, c in enumerate("WATTZ"):
        for line in LETTERS[c]:
            q = [np.array([(i - 2.5) * height * 1.05 + u * height * .82, v * height, 0]) for u, v in line]
            for a, b in zip(q, q[1:]):
                d = b - a; L = np.linalg.norm(d)
                e = np.array([d[1], -d[0], 0]) / L * height * .085
                v = np.array([a - e, a + e, b + e, b - e])
                p.add(v, [[0, 1, 2], [0, 2, 3]], v[:, :2], TEAL[1], PAINT, n=np.tile([0, 0, 1.], (4, 1)), at=at, turn=turn)


def goods(seed, s=.62):
    """One carton, printed and taped."""
    p = Piece(seed)
    a, b, c = s * p.rng.uniform(.9, 1.15), s * p.rng.uniform(.7, 1.), s
    white = seed % 3 == 0
    box(p, a, b, c, WHITE[0] if white else "9b8158", SACK, (0, 0, 0), None, .012)
    for z in (-1, 1):
        box(p, .07, b + .004, c + .006, "c9b98e", BONE, (0, 0, 0), None, .002)
        stencil(p, min(.15 * s / .6, a * .15), (0, b * .42, z * (c / 2 + .004)), None if z > 0 else rot(Y, math.pi))
        box(p, a + .004, .045, c + .004, TEAL[0], PAINT, (0, b * .16, 0), None, .002)
    return p


def stack(seed, n=2, high=3):
    """Cartons on a pallet, squared up by something that minds."""
    p = Piece(seed)
    for k in range(3):
        box(p, 1.2, .09, .09, "7d6a4b", WOOD, (0, 0, (k - 1) * .5), None, .006)
    for k in range(7):
        box(p, .14, .022, 1.15, "8a7553", WOOD, (-.52 + k * .173, .09, 0), None, .004)
    for j in range(high):
        for a in range(n):
            for b in range(n):
                if j == high - 1 and p.rng.random() < .3:
                    continue
                p.put(goods(seed * 13 + j * 9 + a * 3 + b, .56), ((a - (n - 1) / 2) * .6, .115 + j * .50, (b - (n - 1) / 2) * .58), rot(Y, p.rng.normal() * .015))
    return p


def billboard(seed, w=16., h=5., d=1.):
    p = Piece(seed)
    for x in (-6.2, -2.1, 2.1, 6.2):
        box(p, .34, h + .2, .34, TEAL[1], PAINT, (x, -1.2, -.1), None, .02)
        p.tube([(x, 3.9, -.25), (x, .1, -.46)], .05, GREY[1], PAINT, 6)
    box(p, 15.7, 3.7, .34, WHITE[0], PAINT, (0, 1.35, .05), None, .05)
    skin(p, 15.5, 1.45, 4.95, .24, pw=1.94, ph=1.17)
    for y in (1.25, 5.):
        box(p, w - .1, .22, .62, TEAL[1], PAINT, (0, y, .08), None, .03)
    neon(p, "WATTZ", 1.9, (-2.3, 2.72, .46), deep=.16)
    atom(p, (5.6, 3.5, .44), 1.25, np.eye(3), HOT, GLOW, .026)
    p.lathe([(0, .24), (.16, .18), (.24, 0), (0, 0)], TUBE, GLOW, 12, (5.6, 3.5, .36), rot(X, math.pi / 2))
    words(p, "EVERYTHING  MUST  GO.  TO  US.", .41, .05, TEAL[1], PAINT, (-2.3, 1.72, .28))
    words(p, "DISTRICT 7", .30, .05, GREY[0], PAINT, (5.6, 1.72, .28))
    for k in range(40):		# running lights round the edge
        x = -7.7 + k * 15.4 / 39
        for y in (1.36, 5.11):
            box(p, .09, .09, .09, WARM, NEON, (x, y - .045, .42), None, .02)
    return p


# ---- the yard
def lamp(seed, h=6.4):
    p = Piece(seed)
    p.lathe([(.28, 0), (.28, .16), (.13, .34), (.08, .9), (.06, h)], TEAL[1], PAINT, 12)
    p.tube([(0, h - .1, 0), (.25, h + .25, 0), (.9, h + .38, 0)], .05, TEAL[1], PAINT, 8)
    p.lathe([(.05, .22), (.34, .1), (.44, 0), (.40, -.03)], WHITE[2], PAINT, 16, (1.05, h + .3, 0))
    p.lathe([(.38, .0), (.30, -.10), (0, -.15)], "eafff8", GLOW, 16, (1.05, h + .29, 0))
    words(p, "SMILE", .16, .02, TEAL[1], PAINT, (0, 2.35, .09)); box(p, .8, .36, .03, WHITE[0], PAINT, (0, 2.25, .06), None, .01)
    return p


def fence(seed, w=4., h=2.3):
    """A panel of wire in a painted frame: every wire straight."""
    p = Piece(seed)
    for x in (-w / 2, w / 2):
        p.tube([(x, -.6, 0), (x, h, 0), (x, h + .34, .22)], .045, WHITE[2], PAINT, 8)
    for y in (.1, h * .5, h):
        p.tube([(-w / 2, y, 0), (w / 2, y, 0)], .026, WHITE[1], PAINT, 6)
    n = int(w / .16)
    for i in range(1, n):
        p.tube([(-w / 2 + i * w / n, .1, 0), (-w / 2 + i * w / n, h, 0)], .006, GREY[0], WIRE, 3, cap=False)
    for j in range(1, int(h / .22)):
        p.tube([(-w / 2, .1 + j * .22, 0), (w / 2, .1 + j * .22, 0)], .006, GREY[0], WIRE, 3, cap=False)
    for k in range(2):
        p.tube([(-w / 2, h + .16 + k * .16, .10 + k * .11), (w / 2, h + .16 + k * .16, .10 + k * .11)], .008, GREY[1], WIRE, 4)
    return p


def notice(seed, lines, w=1.9, h=1.15, lit=False):
    p = Piece(seed)
    for s in (-1, 1):
        box(p, .07, 2.2, .07, TEAL[1], PAINT, (s * w * .38, -.3, -.06), None, .01)
    box(p, w, h, .05, WHITE[0], PAINT, (0, .95, 0), None, .015)
    box(p, w, .20, .06, TEAL[1], PAINT, (0, .95 + h - .2, .004), None, .01)
    words(p, "WATTZ CARES", .11, .012, WHITE[2], PAINT, (0, .95 + h - .15, .038))
    n = len(lines)
    for i, line in enumerate(lines):
        size = min((h - .34) / n * .66, w * .90 / (len(line) * .94))
        words(p, line, size, .012, DEEP if i else HOT, PAINT, (0, 1.02 + (n - 1 - i) * (h - .30) / n + .03, .030), px=12)
    return p


def booth(seed):
    """The gatehouse: round ends, a band of window, and nobody in it."""
    p = Piece(seed)
    def loop(r, y):
        return [(r, y)]
    p.lathe([(1.62, -1.), (1.62, .12), (1.5, .16), (1.5, 1.02), (1.56, 1.06), (1.44, 1.10)], WHITE[0], PAINT, 32)
    p.lathe([(1.52, .62), (1.53, .62), (1.53, .82), (1.52, .82)], TEAL[1], PAINT, 32)
    for i in range(16):
        t = rot(Y, 2 * math.pi * i / 16); w = 2 * 1.40 * math.tan(math.pi / 16)
        q = np.array([[-w / 2, 1.1, 1.38], [w / 2, 1.1, 1.38], [w / 2, 2.1, 1.38], [-w / 2, 2.1, 1.38]])
        p.add(q, [[0, 1, 2], [0, 2, 3]], q[:, :2], WARM, GLASS, n=np.tile([0, 0, 1.], (4, 1)), turn=t)
        e = rot(Y, 2 * math.pi * (i + .5) / 16)
        p.bar((.05, 1.05, .07), GREY[2], PAINT, e @ (0, 1.6, 1.44), e, .01)
    p.lathe([(1.44, 2.08), (1.95, 2.14), (2., 2.24), (1.9, 2.36), (.5, 2.62), (0, 2.64)], WHITE[2], PAINT, 32)
    p.lathe([(2.0, 2.19), (2.02, 2.19), (2.02, 2.29), (2.0, 2.29)], TUBE, GLOW, 32)
    words(p, "TAKE A NUMBER", .26, .04, TEAL[1], PAINT, (0, 2.62, 1.05))
    box(p, .34, .5, .2, TEAL[0], PAINT, (0, .55, 1.58), None, .03)
    box(p, .14, .02, .16, WHITE[0], BONE, (0, .86, 1.72), rot(X, .5), .002)
    return p


def arm(seed, L=6.2):
    p = Piece(seed)
    box(p, .5, 1.15, .42, TEAL[1], PAINT, (0, -.1, 0), None, .03)
    q = rot(Z, 1.12)		# up, as nothing that comes here is ever turned away
    n = 10
    for k in range(n):
        p.bar((L / n, .11, .05), HOT if k % 2 else WHITE[2], PAINT, (0, .95, .26) + q @ ((k + .5) * L / n, 0, 0), q, .008)
    box(p, .5, .3, .2, GREY[0], IRON, (-.45, .7, .26), None, .03)
    p.lathe([(0, .2), (.08, .17), (.1, 0)], HOT, GLOW, 10, (0, 1.05, 0))
    return p


def planter(seed):
    """A tin palm in a concrete tub. It gets dusted."""
    p = Piece(seed)
    p.lathe([(.55, 0), (.72, .62), (.78, .64), (.78, .72), (.64, .72), (.6, .58), (0, .56)], POUR[2], STONE, 24)
    path = [(0, .5, 0), (.05, 1.2, .02), (.12, 2., .03), (.10, 2.75, 0)]
    p.tube(path, .085, "8b7a5c", PAINT, 10, taper=[1.2, 1., .9, .7])
    for k in range(9):
        p.lathe([(.10, 0), (.125, .07), (.09, .09)], "75664c", PAINT, 9, (.03 + k * .008, .7 + k * .22, .02))
    for k in range(10):
        q = rot(Y, k * .628 + p.rng.normal() * .06)
        t = np.linspace(0, 1, 7)
        mid = np.column_stack([t * 1.25, .42 * np.sin(t * 2.6) - t * t * .42, 0 * t])
        v, f = [], []
        for i, m in enumerate(mid):
            b = .16 * math.sin(math.pi * min(t[i] + .08, 1.)) + .004
            v += [m + [0, -.05 * (b > .05), -b], m, m + [0, -.05 * (b > .05), b]]
        for i in range(6):
            a = i * 3
            f += [[a, a + 1, a + 3], [a + 1, a + 4, a + 3], [a + 1, a + 2, a + 4], [a + 2, a + 5, a + 4]]
        v = np.array(v) @ q.T + (.10, 2.75, 0)
        p.add(v, f, v[:, [0, 2]], ["3f7a4c", "4a8755", "387047"][k % 3], PAINT)
    return p


def charger(seed):
    """Where the staff plug themselves in."""
    p = Piece(seed)
    box(p, 1.1, .12, 1., GREY[1], PAINT, (0, -.05, 0), None, .02)
    box(p, .95, 2.1, .3, WHITE[1], PAINT, (0, .05, -.36), None, .05)
    box(p, .70, .5, .03, DARK, PAINT, (0, 1.35, -.20), None, .02)
    for k in range(5):
        box(p, .09, .07 + .06 * k, .02, GO if k < 4 else SUNNY, GLOW, (-.24 + k * .12, 1.42, -.18), None, .004)
    words(p, "EMPLOYEE OF THE MONTH", .040, .01, TEAL[1], PAINT, (0, 1.96, -.20), px=11)
    for s in (-1, 1):
        q = [np.array([s * .3, .95, -.2]), np.array([s * .42, .55, .05]), np.array([s * .30, .25, .2]), np.array([s * .2, .5, .34])]
        p.tube(q, .025, DARK, RUBBER, 7)
    p.lathe([(0, .18), (.09, .14), (.11, 0)], TUBE, GLOW, 10, (0, 2.15, -.36))
    return p


def heap(seed, R=2.7):
    """Unlicensed goods, pending valuation. Every one has its tag."""
    p = Piece(seed)
    r = p.rng
    drab = ["6d4a36", "5a5d55", "6f6650", "7b5a33", "4c5a5e", "7a3a2c", "8a7f66"]
    # a mound of the small stuff under a sheet, and the rest laid on it
    top = lambda q: 1.35 * math.cos(min(q / (R * .96), 1.) * math.pi / 2) ** .8
    p.lathe([(R * .96 * k / 9, top(R * .96 * k / 9) - .06) for k in range(9, -1, -1)], "5d5140", CLOTH, 26, wave=lambda t, i: .09 * math.sin(5 * t + i) * (0 < i < 9))
    for k in range(50):
        a, q = r.random() * 6.28, R * math.sqrt(r.random())
        y = top(q) - .02 if q < R * .9 else 0.
        at = (math.cos(a) * q, y, math.sin(a) * q)
        t = rot(Y, r.random() * 6.28) @ rot(X, r.normal() * .5) @ rot(Z, r.normal() * .5)
        k5 = k % 7
        tone = drab[int(r.integers(7))]
        if k5 == 0:
            p.put(radio(k, .44, .28, .2, tone), at, t)
        elif k5 == 1:
            p.put(chair(k, .44, .86, .44), at, t)
        elif k5 == 2:
            p.sheet(r.uniform(.5, .9), r.uniform(.6, 1.1), tone, PAINT, at, t, torn=.1)
        elif k5 == 3:
            tyre(p, np.array(at) + (0, .15, 0), t, .31, .17)
        elif k5 == 4:
            p.lathe([(0, 0), (.15, 0), (.17, .22), (.13, .24), (.02, .30), (0, .34)], tone, PAINT, 12, at, t)
        elif k5 == 5:
            box(p, r.uniform(.3, .7), r.uniform(.2, .5), r.uniform(.3, .5), tone, PAINT if k % 2 else WOOD, at, t, .02)
        else:
            p.tube([at, np.array(at) + t @ (0, r.uniform(.5, 1.2), 0)], .025, tone, IRON, 7)
        if r.random() < .7:
            box(p, .11, .17, .004, SUNNY, BONE, np.array(at) + (r.normal() * .1, .32, .12), rot(Y, r.normal()) @ rot(X, -.3), .001)
    return p


def horn(seed, h=5.2):
    """It tells you about savings."""
    p = Piece(seed)
    p.lathe([(.18, 0), (.18, .12), (.07, .3), (.05, h)], WHITE[2], PAINT, 10)
    for k in range(4):
        q = rot(Y, k * math.pi / 2 + .4) @ rot(X, math.pi / 2 + .12)
        p.lathe([(.05, 0), (.07, .2), (.14, .36), (.30, .5), (.31, .52), (.13, .38), (.05, .22)], [TEAL[0], WHITE[1]][k % 2], PAINT, 16, (0, h - .1, 0), q)
    p.lathe([(0, .16), (.07, .13), (.09, 0)], HOT, GLOW, 8, (0, h, 0))
    return p


# ---- the staff: my own machines, each inside the plain block it stands in for
def crawler(p, w, d, h=.34, tone=DARK, wide=.17):
    """Two little tracks."""
    for s in (-1, 1):
        x = s * (w / 2 - wide / 2 - .005)
        t = np.linspace(0, 2 * math.pi, 25)[:-1]
        loop = np.column_stack([np.full(24, x), h / 2 + np.sin(t) * (h / 2 - .02), np.clip(np.cos(t) * d * .62, -d / 2 + .08, d / 2 - .08)])
        for a, b in zip(loop, np.roll(loop, -1, 0)):
            e = b - a
            if np.linalg.norm(e) > .01:
                p.bar((.035, np.linalg.norm(e) * .86, wide), tone, RUBBER, (a + b) / 2, aim(e, X), .006)
        for z in (-d * .30, 0, d * .30):
            p.lathe([(0, -wide * .42), (.10, -wide * .42), (.10, wide * .42), (0, wide * .42)], GREY[1], PAINT, 12, (x, h / 2, z), rot(Z, math.pi / 2))


def clerk(seed, no):
    """A filing cabinet on tracks, with one lamp to see by and a stamp to hit things with. .7 x 1.8 x .65"""
    p = Piece(seed)
    crawler(p, .66, .62)
    box(p, .50, .08, .46, GREY[0], PAINT, (0, .30, 0), None, .02)
    box(p, .54, .94, .48, WHITE[0], PAINT, (0, .37, 0), None, .05)
    for k in range(3):
        box(p, .45, .27, .03, WHITE[2], PAINT, (0, .42 + k * .295, .235), None, .012)
        p.tube([(-.07, .58 + k * .295, .26), (-.07, .58 + k * .295, .285), (.07, .58 + k * .295, .285), (.07, .58 + k * .295, .26)], .010, GREY[0], PAINT, 6)
        box(p, .12, .05, .006, TEAL[1], PAINT, (0, .625 + k * .295, .252), None, .002)
    p.lathe([(.24, 0), (.24, .06), (.20, .10), (.09, .13), (.07, .22)], TEAL[1], PAINT, 20, (0, 1.30, 0))
    # the head: a drum on its side, with a lamp for a face and a green eyeshade
    p.lathe([(0, -.17), (.15, -.16), (.165, -.10), (.165, .12), (.14, .15), (.12, .10), (.11, .08)], WHITE[1], PAINT, 20, (0, 1.63, 0), rot(X, math.pi / 2))
    p.lathe([(0, .06), (.07, .04), (.11, 0)], WARM, GLOW, 16, (0, 1.63, .09), rot(X, math.pi / 2))
    a = np.linspace(-1.35, 1.35, 15)
    v = np.vstack([np.column_stack([np.sin(a) * k, 1.63 + np.cos(a) * k * .98 - (k > .2) * .035, np.full(15, .15 + (k > .2) * .115)]) for k in (.160, .205)])
    p.add(v, [[i, i + 1, i + 16] for i in range(14)] + [[i, i + 16, i + 15] for i in range(14)], v[:, :2], "2f7a4c", PAINT)
    # arms of round links
    for s, hand in ((-1, 0), (1, 1)):
        q = np.array([[s * .27, 1.12, 0], [s * .33, .98, .05], [s * .32, .84, .13], [s * .25, .80, .24]])
        p.tube(q, .034, GREY[0], RUBBER, 9)
        for c in q[:3]:
            p.lathe([(.046, -.02), (.05, 0), (.046, .02)], GREY[2], PAINT, 10, c)
        if hand:
            p.lathe([(.06, 0), (.06, .05), (.02, .07), (.025, .20), (.05, .24), (0, .26)], HOT, PAINT, 12, q[3] + (0, -.10, .02))
        else:
            box(p, .20, .27, .015, "6b5136", WOOD, q[3] + (.02, -.08, .04), rot(X, -.5), .004); box(p, .17, .22, .006, "d8d2bd", BONE, q[3] + (.02, -.05, .055), rot(X, -.5), .002)
    words(p, "%d" % no, .15, .012, TEAL[1], PAINT, (.17, 1.11, .255), px=14)
    return p


def meter(seed, no):
    """A parking meter that learned to walk. .7 x 1.8 x .5"""
    p = Piece(seed)
    for k in range(3):
        q = rot(Y, k * 2.094 + math.pi / 3 * 1.5)
        p.tube([q @ (.04, .62, 0), q @ (.17, .42, 0), q @ (.215, .05, 0)], .030, GREY[2], PAINT, 8)
        p.lathe([(.045, -.03), (.05, 0), (.045, .03)], TEAL[1], PAINT, 10, q @ (.17, .42, 0), q @ rot(X, math.pi / 2))
        p.lathe([(.075, 0), (.075, .03), (.03, .07)], DARK, RUBBER, 12, q @ (.215, .0, 0))
    p.lathe([(.10, .56), (.15, .60), (.16, .72), (.07, .80), (.06, 1.16), (.12, 1.20)], TEAL[1], PAINT, 18)
    p.lathe([(.13, 1.18), (.20, 1.24), (.22, 1.40), (.215, 1.58), (.16, 1.71), (.06, 1.78), (0, 1.79)], WHITE[1], PAINT, 24)
    q = rot(X, math.pi / 2)
    p.lathe([(0, .19), (.13, .205), (.155, .20), (.165, .15)], GREY[2], PAINT, 24, (0, 1.53, .02), q)
    p.lathe([(0, .212), (.125, .208)], WARM, GLOW, 24, (0, 1.53, .02), q)
    p.bar((.014, .13, .008), DARK, PAINT, (.035, 1.56, .24), rot(Z, -.55), .002)
    box(p, .26, .06, .01, HOT, PAINT, (0, 1.30, .216), None, .003); words(p, "EXPIRED", .036, .006, WHITE[2], PAINT, (0, 1.312, .223), px=12)
    for s in (-1, 1):
        q3 = [(s * .10, 1.02, 0), (s * .24, 1.0, .02), (s * .31, .84, .06), (s * .28, .74, .16)]
        p.tube(q3, .022, GREY[0], PAINT, 8)
        p.lathe([(0, -.03), (.035, -.02), (.035, .02), (0, .03)], TEAL[0], PAINT, 10, q3[2])
        for k in (-1, 1):
            p.tube([q3[3], np.array(q3[3]) + (k * .035, .0, .05), np.array(q3[3]) + (k * .012, .0, .10)], .010, GREY[2], IRON, 6)
    box(p, .09, .006, .22, "d8d2bd", BONE, (.28, .735, .27), rot(X, .25), .001)
    return p


def shopper(seed):
    """A window dummy with an apron, a badge and no face. .8 x 1.75 x .7"""
    p = Piece(seed)
    p.lathe([(.30, 0), (.31, .05), (.10, .10), (.04, .16), (.035, .52)], GREY[2], PAINT, 24)
    p.lathe([(.30, .012), (.305, .012), (.305, .03), (.30, .03)], TUBE, GLOW, 24)
    p.lathe([(.05, .48), (.17, .56), (.185, .72), (.135, .94), (.15, 1.10), (.185, 1.24), (.155, 1.34), (.055, 1.40), (.05, 1.48)], WHITE[2], PAINT, 28)
    p.lathe([(.05, 1.44), (.085, 1.49), (.105, 1.58), (.098, 1.67), (.055, 1.735), (0, 1.75)], WHITE[2], PAINT, 24)
    p.lathe([(.101, 1.585), (.106, 1.585), (.106, 1.615), (.101, 1.615)], HOT, GLOW, 24)
    for s in (-1, 1):
        q = [(s * .18, 1.27, 0), (s * .26, 1.24, 0), (s * .31, 1.0, .03), (s * .25, .92, .24)]
        p.tube(q, .036, WHITE[1], PAINT, 10, taper=[1.1, 1.1, .8, .7])
        for c in (q[1], q[2]):
            p.lathe([(0, -.05), (.04, -.03), (.05, 0), (.04, .03), (0, .05)], TEAL[1], PAINT, 12, c)
        p.bar((.05, .012, .12), WHITE[2], PAINT, np.array(q[3]) + (0, 0, .05), None, .005)
    # the apron: a curved sheet down the front
    a = np.linspace(-1.1, 1.1, 13); ys = np.linspace(.50, 1.18, 8)
    v = np.array([[math.sin(t) * (.20 - .03 * (y > .9)), y, math.cos(t) * (.20 - .03 * (y > .9))] for y in ys for t in a * 1.])
    f = [[j * 13 + i, j * 13 + i + 1, (j + 1) * 13 + i + 1] for j in range(7) for i in range(12)] + [[j * 13 + i, (j + 1) * 13 + i + 1, (j + 1) * 13 + i] for j in range(7) for i in range(12)]
    p.add(v, f, v[:, :2], TEAL[0], CLOTH)
    words(p, "HI!", .07, .008, WHITE[2], PAINT, (.05, 1.05, .185), px=12)
    box(p, .30, .02, .22, GREY[2], PAINT, (0, .905, .36), None, .006)
    p.put(goods(5, .17), (0, .925, .36))
    return p


def boss(seed=3):
    """D.A.V.E.: an executive's desk on tracks, with a bell jar of what is left of him, and his tie on straight. 1.1 x 1.65 x 1.25"""
    p = Piece(seed)
    crawler(p, 1.06, 1.16, .36, wide=.30)
    box(p, .52, .26, .96, GREY[0], PAINT, (0, .14, 0), None, .03)
    box(p, .98, .10, 1.0, TEAL[1], PAINT, (0, .33, 0), None, .03)
    WAL = "5a3a24"
    box(p, 1.06, .44, .84, WAL, WOOD, (0, .40, .02), None, .02)
    box(p, 1.10, .05, 1.0, "6a452b", WOOD, (0, .84, .04), None, .018)
    for k in range(3):
        box(p, .31, .36, .02, "4e3220", WOOD, (-.34 + k * .34, .44, .445), None, .01)
    box(p, .62, .12, .02, "b08d45", PAINT, (0, .67, .455), None, .006)
    words(p, "D.A.V.E.", .085, .012, DARK, PAINT, (0, .688, .472), px=16)
    # blotter, telephone, a cup of pens
    box(p, .36, .008, .26, "2d5b46", CLOTH, (.05, .89, .36), None, .002)
    box(p, .18, .004, .24, "d8d2bd", BONE, (.08, .898, .37), rot(Y, .1), .001)
    p.lathe([(.055, 0), (.05, .03), (.03, .06), (0, .065)], DARK, RUBBER, 14, (-.38, .89, .34)); p.tube([(-.46, .97, .34), (-.38, .985, .34), (-.30, .97, .34)], .018, DARK, RUBBER, 8)
    p.lathe([(.03, 0), (.034, .09), (.028, .09), (.026, .02)], "b08d45", PAINT, 12, (.42, .89, .38))
    for k in range(3):
        p.tube([(.42, .92, .38), (.40 + k * .02, 1.05, .37 + k * .01)], .004, [HOT, DARK, TEAL[0]][k], PAINT, 5)
    # the jar: a collar, a white shirt front, the tie, the glass and what's in it
    p.lathe([(.27, 0), (.27, .05), (.23, .08), (.23, .15), (.25, .17), (.25, .21)], "b08d45", PAINT, 28, (0, .89, -.10))
    p.lathe([(.245, .0), (.252, .05), (.245, .10)], WHITE[2], CLOTH, 28, (0, 1.09, -.10))
    wob = lambda t, i: .012 * math.sin(7 * t + i * 1.7) + .008 * math.sin(11 * t - i)
    p.lathe([(.10, 0), (.16, .05), (.175, .14), (.155, .23), (.09, .29), (0, .31)], "2fbf9d", GLOW, 40, (0, 1.20, -.10), wave=wob)
    for k in range(5):		# rings of the cage over the glass
        a = k * math.pi / 5
        t = np.linspace(0, math.pi, 17)
        p.tube(np.column_stack([np.cos(t) * .235 * math.cos(a), .0 + np.sin(t) * .385, np.cos(t) * .235 * math.sin(a)]) + (0, 1.21, -.10), .006, "b08d45", PAINT, 5)
    p.lathe([(0, .05), (.03, .035), (.035, 0)], "b08d45", PAINT, 12, (0, 1.59, -.10))
    tie = [(0, 1.15, .155, .035), (.004, 1.08, .165, .030), (.012, .98, .185, .050), (.02, .90, .22, .062), (.022, .895, .34, .05)]
    v = []
    for x, y, z, b in tie:
        v += [(x - b, y, z), (x, y + .006, z + .012), (x + b, y, z)]
    f = []
    for i in range(len(tie) - 1):
        a = i * 3
        f += [[a, a + 4, a + 1], [a, a + 3, a + 4], [a + 1, a + 5, a + 2], [a + 1, a + 4, a + 5]]
    p.add(np.array(v), f, np.array(v)[:, :2], HOT, CLOTH)
    p.lathe([(0, .03), (.035, .01), (.03, -.03), (0, -.04)], HOT, CLOTH, 10, (0, 1.17, .16))
    # hands that sign things
    for s in (-1, 1):
        q = [np.array([s * .46, .80, -.16]), np.array([s * .50, 1.06, -.10]), np.array([s * .44, 1.16, .10]), np.array([s * .28, 1.0, .30])]
        p.tube(q, .026, GREY[2], PAINT, 9)
        for c in q[1:3]:
            p.lathe([(0, -.045), (.04, -.03), (.045, 0), (.04, .03), (0, .045)], TEAL[1], PAINT, 12, c, rot(Z, math.pi / 2))
        for k in (-1, 0, 1):
            p.tube([q[3], q[3] + (k * .03, -.03, .05), q[3] + (k * .015, -.07, .07)], .008, GREY[1], IRON, 6)
    return p


FAB = {
    "plant": lambda: plant(3), "tower": lambda: tower(4), "bay_a": lambda: bay(3, 1, (0., .75)), "bay_b": lambda: bay(4, 2, (1., .0)), "bay_c": lambda: bay(5, 3, (0., 0.)), "bay_d": lambda: bay(6, 4, (.45, 1.)),
    "billboard": lambda: billboard(3), "lamp_post": lambda: lamp(3), "wirepanel": lambda: fence(3), "booth": lambda: booth(3), "arm": lambda: arm(3), "planter": lambda: planter(3), "charger": lambda: charger(3),
    "cartons_a": lambda: stack(3), "cartons_b": lambda: stack(9, 2, 2), "heap_a": lambda: heap(3), "heap_b": lambda: heap(8, 2.1), "horn": lambda: horn(3),
    "notice_a": lambda: notice(3, ["TRESPASSERS", "WILL BE INVOICED"]), "notice_b": lambda: notice(4, ["YOUR THINGS", "ARE OUR THINGS", "ASK ABOUT PRICES"]), "notice_c": lambda: notice(5, ["NO SICK DAYS", "SINCE THE WAR"]),
    "clerk_a": lambda: clerk(3, 8), "clerk_b": lambda: clerk(5, 10), "meter": lambda: meter(3, 9), "shopper": lambda: shopper(3), "boss": lambda: boss(3),
}

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in FAB.items()})
