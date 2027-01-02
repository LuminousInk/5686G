"""Waco Bridge, as the Brotherhood holds it: span.glb. python3 tools/look/span.py <span.glb>
See scrap.py for the tools it is cut with. Tents, earth baskets, wire and stores come from fort.glb."""
import math
import sys

import numpy as np

from dome import plain
from scrap import BONE, CLOTH, IRON, PAINT, RUBBER, SACK, STONE, WIRE, X, Y, Z, aim, bag, blend, carve, ell, limb, links, rot, save, spike, tyre, words
from things import Piece, box

OXIDE = ["7c3f28", "6e3a27", "84462c"]		# what is left of red lead on the truss
POURED = ["8b857a", "7d776c", "958e80"]
ARMOUR, ARMOUR2, BLUE, PALE = "5c6468", "4a5256", "2f4257", "b4ad98"
AMBER, DARK, OLIVE = "b0791f", "1b1d1e", "54584a"


def flat(p, size, tone, at, turn, kind=PAINT):
    """A rolled bar: a plain block of twelve triangles, its picture running along Y."""
    h = np.array(size, float) / 2
    V, F, T, N = [], [], [], []
    for axis in range(3):
        u, v = [k for k in range(3) if k != axis]
        for s in (-1, 1):
            k = len(V)
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                c = np.zeros(3); c[axis] = s * h[axis]; c[u] = a * h[u]; c[v] = b * h[v]
                V.append(c); N.append(np.eye(3)[axis] * s); T.append((c[1] + at[2], c[0] + c[2] + at[0]))
            F += [[k, k + 1, k + 2], [k, k + 2, k + 3]]
    p.add(V, F, T, tone, kind, n=np.array(N), at=at, turn=turn)


def member(p, a, b, w, d, tone, turn=None, lace=True, batten=1.3):
    """A built-up riveted member from a to b: four angles, laced on the wide faces, battened on the others."""
    a, b = np.array(a, float), np.array(b, float)
    L = np.linalg.norm(b - a)
    q = aim(b - a, Z) if turn is None else turn
    at = lambda x, y, z: a + q @ np.array([x, y, z])
    t = .022
    for sx in (-1, 1):
        for sz in (-1, 1):
            flat(p, (.10, L, t), tone, at(sx * (w / 2 - .05), L / 2, sz * d / 2), q)
            flat(p, (t, L, .10), tone, at(sx * w / 2, L / 2, sz * (d / 2 - .05)), q)
    rows = []
    n = max(1, int(L / (w * 1.15)))
    step = L / n
    for sz in (-1, 1):
        for i in range(n if lace else 0):
            e = math.atan2((w - .12) * (1 if (i + (sz > 0)) % 2 else -1), step)
            flat(p, (.055, math.hypot(w - .12, step), .012), tone, at(0, (i + .5) * step, sz * (d / 2 + .012)), q @ rot(Z, -e))
    m = max(1, int(L / batten))
    for sx in (-1, 1):
        for i in range(m + 1):
            flat(p, (.012, .30, d * .96), tone, at(sx * (w / 2 + .012), min(max(i * L / m, .15), L - .15), 0), q)
    for sx in (-1, 1):
        for i in range(int(L / .42)):
            y = (i + .5) * .42
            if y < L:
                rows.append((at(sx * (w / 2 + .022), y, 0), q)); rows.append((at(sx * (w / 2 - .05), y, (d / 2 + .016)), q)); rows.append((at(sx * (w / 2 - .05), y, -(d / 2 + .016)), q))
    heads(p, [c for c, _ in rows], .020, tone)


def heads(p, at, r, tone):
    """Rivet heads: six-sided studs, eight triangles each."""
    V, F, T, N = [], [], [], []
    for c in at:
        k = len(V)
        for d in (X, Y, Z, -X, -Y, -Z):
            V.append(c + d * r); N.append(d); T.append((c[1] + d[1] * r, c[2] + c[0]))
        for i in ((0, 1, 2), (1, 3, 2), (3, 4, 2), (4, 0, 2), (1, 0, 5), (3, 1, 5), (4, 3, 5), (0, 4, 5)):
            F.append([k + j for j in i])
    if V:
        p.add(V, F, T, tone, PAINT, n=np.array(N))


def gusset(p, at, h, w, tone, turn=None):
    """A plate over a joint, with its rivets."""
    t = np.eye(3) if turn is None else turn
    for s in (-1, 1):
        p.bar((.03, h, w), tone, PAINT, np.array(at, float) + t @ np.array([s * .285, 0, 0]), t, .008)
        g = []
        for y in np.linspace(-.5, .5, 6) * (h - .14):
            for z in np.linspace(-.5, .5, 7) * (w - .14):
                if abs(y) > h * .30 or abs(z) > w * .33:
                    g.append(np.array(at, float) + t @ np.array([s * .305, y, z]))
        heads(p, g, .026, tone)


def bay(seed, hurt=False, last=False):
    """Twenty metres of through truss on one side of the road, its post in the middle. The road is at y 0."""
    p = Piece(seed)
    top = 6.65
    member(p, (0, -.9, 0), (0, top, 0), .50, .46, OXIDE[0], np.eye(3))
    along = rot(X, math.pi / 2)
    member(p, (0, top, -10), (0, top, 10), .52, .44, OXIDE[1], along)
    p.bar((.60, 20, .03), OXIDE[1], PAINT, (0, top + .25, 0), along, .004)
    for s in (-1, 1):
        end = (0, top - .1, s * 9.8)
        if hurt and s > 0:		# shot through, and hanging from its foot
            member(p, (0, .9, .4), (.35, 3.9, 4.7), .34, .30, OXIDE[2])
            for k in range(5):
                spike(p, (.35 + p.rng.normal() * .1, 3.9, 4.7), (.5 + p.rng.normal() * .3, 4.5 + p.rng.normal() * .2, 5.2 + p.rng.normal() * .3), .03, OXIDE[2])
            member(p, (0, 5.5, 8.), end, .34, .30, OXIDE[2])
        else:
            member(p, (0, .9, s * .4), end, .36, .32, OXIDE[2])
        if s > 0 or last:		# one hanger between two bays
            member(p, (0, 1.0, s * 9.99), (0, top, s * 9.99), .15, .26, OXIDE[0], np.eye(3), False)
        gusset(p, (0, top - .12, s * 9.42), .95, 1.15, OXIDE[1])
    gusset(p, (0, top - .12, 0), 1.0, 1.35, OXIDE[1])
    gusset(p, (0, 1.25, 0), 1.05, 1.5, OXIDE[0])
    return p


def strut(seed):
    """The portal over the road between two posts: a deep lattice beam with a knee brace at each end. Thirteen metres along X."""
    p = Piece(seed)
    q = rot(Z, -math.pi / 2)
    for y in (-.02, .78):
        member(p, (-6.3, y, 0), (6.3, y, 0), .22, .30, OXIDE[1], q, False, 1.9)
    n = 12
    for i in range(n):
        x0, x1 = -6.3 + i * 12.6 / n, -6.3 + (i + 1) * 12.6 / n
        for z in (-.13, .13):
            a, b = ((x0, .08, z), (x1, .70, z)) if i % 2 else ((x0, .70, z), (x1, .08, z))
            d = np.subtract(b, a)
            flat(p, (.09, np.linalg.norm(d), .016), OXIDE[2], np.add(a, b) / 2, aim(d, Z))
    for s in (-1, 1):
        member(p, (s * 6.1, -1.9, 0), (s * 4.6, -.1, 0), .20, .22, OXIDE[2], None, False)
    return p


def rail(seed, L=10.):
    """Ten metres of poured parapet, .52 wide and a metre high, with a pipe along it. Chipped, and in one place broken through to its bars."""
    p = Piece(seed)
    r = p.rng
    n = 50
    z = np.linspace(-L / 2, L / 2, n + 1)
    prof = np.array([[-.26, -.02], [-.26, .16], [-.17, .30], [-.13, .84], [.13, .84], [.17, .30], [.26, .16], [.26, -.02]])
    gap = r.uniform(-3, 3)
    drop = .42 * np.exp(-((z - gap) / .55) ** 4) * (seed % 3 == 0) + np.clip(r.normal(0, 1, n + 1) - 1.3, 0, 1) * .07
    for k in range(7):
        v, uv, f = [], [], []
        for i in range(n + 1):
            for j in (k, k + 1):
                x, y = prof[j]
                y2 = min(y, .84 - drop[i])
                v.append([x, y2, z[i]]); uv.append([z[i], j * .3 + y2])
        for i in range(n):
            a = i * 2
            f += [[a, a + 1, a + 3], [a, a + 3, a + 2]]
        p.add(v, f, uv, POURED[seed % 3], STONE)
    for s in (-1, 1):
        e = np.array([[x, y, s * L / 2] for x, y in prof]); p.add(e, [[0, i, i + 1] for i in range(1, 7)], e[:, :2], POURED[1], STONE)
    if seed % 3 == 0:
        for x in (-.07, .07):
            p.tube([(x, .62, gap - .9), (x + .03, .60, gap), (x, .64, gap + .9)], .011, "5e4536", IRON, 5)
    for k in range(5):
        y = -L / 2 + 1 + k * 2.
        if abs(y - gap) > .7 or seed % 3:
            box(p, .05, .20, .10, OXIDE[1], PAINT, (0, .80, y))
    path = np.column_stack([r.normal(0, .012, 7), 1.0 + r.normal(0, .010, 7), np.linspace(-L / 2, L / 2, 7)])
    p.tube(path, .036, OXIDE[0], PAINT, 8)
    for s in (-1, 1):		# rust run down from the pipe's feet
        plain(p, [(np.array([s * .148, .58, -L / 2 + 1 + k * 2. + r.normal() * .05]), (.004, r.uniform(.2, .5), r.uniform(.05, .14)), 0) for k in range(5)], "5a3a28", STONE)
    return p


def pier(seed, H=11.):
    """Two columns and a cap under the deck, its top at y 0. Dark to the flood line."""
    p = Piece(seed)
    p.bar((15.4, 1.15, 1.9), POURED[0], STONE, (0, -.58, 0), None, .09)
    for s in (-1, 1):
        p.bar((1.7, H, 1.5), POURED[1], STONE, (s * 4.6, -1.1 - H / 2, 0), None, .22)
        p.bar((1.74, 3., 1.54), "5b564c", STONE, (s * 4.6, -H + .6, 0), None, .22)
        p.bar((2.6, 1.0, 2.6), "5b564c", STONE, (s * 4.6, -H - .4, 0), None, .12)
    p.bar((7.6, .8, .8), POURED[2], STONE, (0, -H * .55, 0), None, .07)
    return p


# ---- the Brotherhood's own

def chevrons(p, x0, x1, y, h, z, face=1, step=.42):
    """A hazard band, painted on a flat face at z."""
    n = int((x1 - x0) / step)
    w = (x1 - x0) / n
    for i in range(n):
        a = x0 + i * w
        q = np.array([[a, y, z], [a + w * .5, y, z], [a + w * .5 + h * .45, y + h, z], [a + h * .45, y + h, z]])
        q[:, 0] = np.minimum(q[:, 0], x1)
        p.add(q, [[0, 1, 2], [0, 2, 3]] if face > 0 else [[0, 2, 1], [0, 3, 2]], q[:, :2], AMBER, STONE, n=np.tile([0, 0, face], (4, 1)))


def twall(seed, w=3., h=2.1, d=.65):
    """A tall blast wall on its own foot, as wide as the barrier it stands for."""
    p = Piece(seed)
    r = p.rng
    prof = np.array([[-d / 2, 0], [-d / 2, .22], [-.15, .48], [-.105, h], [.105, h], [.15, .48], [d / 2, .22], [d / 2, 0]])
    for part in range(2):		# two slabs side by side
        x0, x1 = -w / 2 + part * w / 2 + .012, -w / 2 + (part + 1) * w / 2 - .012
        n = 12
        x = np.linspace(x0, x1, n + 1)
        bite = np.clip(r.normal(0, 1, (n + 1, 8)) - 1.25, 0, 1) * .10
        for k in range(7):
            v, uv, f = [], [], []
            for i in range(n + 1):
                for j in (k, k + 1):
                    z, y = prof[j]; v.append([x[i], y - bite[i, j] * (j in (3, 4)), z]); uv.append([x[i], y + z])
            for i in range(n):
                a = i * 2; f += [[a, a + 1, a + 3], [a, a + 3, a + 2]]
            p.add(v, f, uv, POURED[(seed + part) % 3], STONE)
        for s, e in ((-1, x0), (1, x1)):
            q = np.array([[e, y, z] for z, y in prof]); p.add(q, [[0, i, i + 1] for i in range(1, 7)], q[:, [2, 1]], POURED[1], STONE)
        m = (x0 + x1) / 2
        for s in (-.35, .35):
            p.tube([(m + s - .08, h - .04, 0), (m + s - .08, h + .09, 0), (m + s + .08, h + .09, 0), (m + s + .08, h - .04, 0)], .013, "5e4536", IRON, 6)
    for face in (-1, 1):
        t = rot(X, 0)
        z = face * .140
        chevrons(p, -w / 2 + .08, w / 2 - .08, .62, .26, face * .1475, face)
        q = rot(Y, 0 if face > 0 else math.pi)
        words(p, "W%d" % (3 + seed % 7), .30, .004, "d8d0b8", STONE, q @ np.array([-.72, 1.52, .1285]), q @ rot(X, -.028))
        for k in range(int(r.integers(5, 12))):		# where rounds have struck
            c = np.array([r.uniform(-.46, .46) * w, r.uniform(.95, h - .1), z * .90])
            p.lathe([(0, .0), (.022, .004), (.05, .016), (.075, .010)], "6a645a", STONE, 9, c, rot(X, face * math.pi / 2))
    return p


def shutter(p, at, w, h, turn, open_=.28):
    """An embrasure: a dark slot, a steel frame and a plate propped over it."""
    t = turn
    at = np.array(at, float)
    box(p, w, h, .06, "0e0f10", RUBBER, at, t)
    for y in (-.07, h):
        box(p, w + .24, .08, .16, ARMOUR2, PAINT, at + t @ np.array([0, y, .05]), t)
    for s in (-1, 1):
        box(p, .10, h + .10, .16, ARMOUR2, PAINT, at + t @ np.array([s * (w / 2 + .05), -.05, .05]), t)
    box(p, w + .1, h + .08, .035, ARMOUR, PAINT, at + t @ np.array([0, h + .05, .13]), t @ rot(X, -math.pi * .72), .006)


def blockhouse(seed, side=1):
    """A guard house, four metres wide and high and six long. Door and lamp on the road's side, which is +X for side 1."""
    p = Piece(seed)
    r = p.rng
    W, D, H = 4., 6., 3.05
    # poured walls with a batter at the foot, corners plated
    p.bar((W - .12, H, D - .12), POURED[0], STONE, (0, H / 2, 0), None, .14)
    p.bar((W, .55, D), POURED[1], STONE, (0, .27, 0), None, .10)
    p.bar((W, .30, D), POURED[2], STONE, (0, H - .05, 0), None, .06)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.bar((.34, H - .75, .03), ARMOUR, PAINT, (sx * (W / 2 - .22), H / 2 + .1, sz * (D / 2 - .05)), None, .006); p.bar((.03, H - .75, .34), ARMOUR, PAINT, (sx * (W / 2 - .05), H / 2 + .1, sz * (D / 2 - .22)), None, .006)
            heads(p, [np.array([sx * (W / 2 - .22), .75 + k * .36, sz * (D / 2 - .03)]) for k in range(6)], .024, ARMOUR)
    back = rot(Y, math.pi)
    for t, z in ((np.eye(3), D / 2 - .05), (back, D / 2 - .05)):
        shutter(p, t @ np.array([.0, 1.50, z]), 1.9, .30, t)
        chevrons(p, -W / 2 + .3, W / 2 - .3, .66, .24, (D / 2 + .0) * (1 if t is not back else -1) * .9925, 1 if t is not back else -1)
    road = rot(Y, side * math.pi / 2)
    out = rot(Y, -side * math.pi / 2)
    shutter(p, road @ np.array([-1.5, 1.50, W / 2 - .05]), 1.3, .30, road); shutter(p, out @ np.array([.3, 1.5, W / 2 - .05]), 2.6, .30, out)
    # the door: a welded plate with bars, a wheel and a step
    at = road @ np.array([1.15, 0, W / 2 - .05])
    box(p, 1.24, 2.22, .12, ARMOUR2, PAINT, at, road, .02); box(p, .98, 2.02, .08, ARMOUR, PAINT, at + road @ np.array([0, .06, .06]), road, .015)
    for y in (.45, 1.75):
        box(p, .90, .10, .05, ARMOUR2, PAINT, at + road @ np.array([0, y, .11]), road)
    a = np.linspace(0, 2 * math.pi, 17)[:-1]
    c = at + road @ np.array([.0, 1.15, .18])
    p.tube([c + road @ np.array([math.cos(k) * .17, math.sin(k) * .17, 0]) for k in a], .016, OXIDE[0], IRON, 6, closed=True)
    for k in range(3):
        d = np.array([math.cos(k * 2.09 + .5), math.sin(k * 2.09 + .5), 0]) * .17; p.tube([c, c + road @ d], .012, OXIDE[0], IRON, 5)
    box(p, 1.5, .16, .5, POURED[1], STONE, at + road @ np.array([0, 0, .25]), road)
    box(p, 1.5, .07, .55, ARMOUR, PAINT, at + road @ np.array([0, 2.32, .26]), road @ rot(X, .12))
    # cables, a junction box, rain and smoke down the walls
    for s, t in ((-1, road), (1, road), (1, out)):
        x = s * 2.6
        p.tube([t @ np.array([x, .3, W / 2 + .02]), t @ np.array([x, 2.4, W / 2 + .02]), t @ np.array([x - s * .3, 2.75, W / 2 + .03]), t @ np.array([x - s * .3, H + .2, W / 2 - .1])], .024, DARK, RUBBER, 6)
    box(p, .5, .7, .22, OLIVE, PAINT, out @ np.array([-1.9, 1.2, W / 2 + .05]), out, .02)
    for k in range(18):
        t, w, e = [(np.eye(3), W, D), (back, W, D), (road, D, W), (out, D, W)][k % 4]
        L = r.uniform(.5, 1.5); q = t @ np.array([r.uniform(-.44, .44) * w, H - .2 - L / 2, e / 2 - .052])
        size = np.abs(t @ np.array([r.uniform(.05, .25), 0, .012])) + [0, L, 0]
        plain(p, [(q, tuple(size), 0)], ["4d483f", "5a3f2c", "625a4d"][k % 3], STONE)
    # bags round the roof, a rail, and what stands on it
    for lv in range(3):
        for z in (-1, 1):
            n = 7 - lv % 2
            for i in range(n):
                bag(p, ((i - (n - 1) / 2) * .52, H + .17 + lv * .15, z * (D / 2 - .28)), r.normal() * .05, seed * 90 + lv * 11 + i + (z > 0) * 40, .075)
        for x in (-1, 1):
            n = 10 - lv % 2
            for i in range(n):
                bag(p, (x * (W / 2 - .28), H + .17 + lv * .15, (i - (n - 1) / 2) * .52), math.pi / 2 + r.normal() * .05, seed * 90 + lv * 11 + i + (x > 0) * 40 + 400, .075)
    turret(p, (side * .55, H + .1, 1.3), .25 if side > 0 else -.25)
    lamp(p, (side * 1.2, H + .55, -1.9), math.pi + side * .5); lamp(p, (-side * 1.2, H + .55, 2.3), side * -.2)
    # a whip and a loop for listening
    p.tube([(-side * 1.1, H, -1.6), (-side * 1.1, 3.98, -1.6)], .03, ARMOUR2, PAINT, 7)
    c = np.array([-side * 1.1, 3.62, -1.6])
    p.tube([c + np.array([math.cos(k) * .33, math.sin(k) * .33, math.sin(k) * .05]) for k in a], .017, "8a7440", PAINT, 6, closed=True)
    box(p, .8, .5, .6, OLIVE, PAINT, (-side * .8, H + .05, .4), None, .03)
    return p


def lamp(p, at, yaw, tilt=.28):
    """A searchlight on a fork."""
    at = np.array(at, float)
    t = rot(Y, yaw) @ rot(X, tilt)
    p.lathe([(0, -.16), (.12, -.15), (.19, -.06), (.21, .12), (.195, .12), (.16, .03), (0, -.02)], ARMOUR2, PAINT, 18, at + [0, .18, 0], t @ rot(X, math.pi / 2)); p.lathe([(0, .085), (.19, .085)], PALE, BONE, 18, at + [0, .18, 0], t @ rot(X, math.pi / 2))
    for s in (-1, 1):
        p.tube([at + [0, -.2, 0], at + rot(Y, yaw) @ np.array([s * .23, -.05, 0]), at + rot(Y, yaw) @ np.array([s * .22, .18, 0])], .016, ARMOUR2, PAINT, 6)
    p.tube([at + [0, -.5, 0], at + [0, -.18, 0]], .035, ARMOUR2, PAINT, 8)


def turret(p, at, yaw):
    """A twin gun on a pillar, with a shield."""
    at = np.array(at, float)
    t = rot(Y, yaw)
    p.lathe([(.26, 0), (.26, .05), (.12, .09), (.10, .38), (.15, .42), (0, .42)], ARMOUR2, PAINT, 16, at)
    q = at + [0, .55, 0]
    box(p, .30, .22, .52, ARMOUR, PAINT, q + t @ np.array([0, -.10, -.05]), t, .03); box(p, .34, .16, .22, OLIVE, PAINT, q + t @ np.array([.28, -.10, -.10]), t, .02)
    for s in (-.08, .08):
        p.tube([q + t @ np.array([s, .02, .2]), q + t @ np.array([s, .03, 1.15])], .023, DARK, PAINT, 8); p.tube([q + t @ np.array([s, .02, .25]), q + t @ np.array([s, .026, .75])], .036, ARMOUR2, PAINT, 8); p.tube([q + t @ np.array([s, .03, 1.08]), q + t @ np.array([s, .03, 1.2])], .034, DARK, PAINT, 8)
    for s in (-1, 1):
        box(p, .34, .52, .025, ARMOUR, PAINT, q + t @ np.array([s * .30, -.18, .28]), t @ rot(Y, s * .35), .006)


def gate(seed, w=15.):
    """The inspection beam, its underside at y 0 and .55 deep: a box truss, lamps, and the heads that look rigs over."""
    p = Piece(seed)
    q = rot(Z, -math.pi / 2)
    for y in (.05, .50):
        for z in (-.17, .17):
            p.bar((.07, w, .07), ARMOUR, PAINT, (0, y, z), q, .008)
    n = 20
    for i in range(n):
        x0, x1 = -w / 2 + i * w / n, -w / 2 + (i + 1) * w / n
        for z in (-.17, .17):
            a, b = ((x0, .05, z), (x1, .50, z)) if i % 2 else ((x0, .50, z), (x1, .05, z)); p.tube([a, b], .016, ARMOUR2, PAINT, 5)
        for y in (.05, .5):
            p.tube([(x0, y, -.17), (x1, y, .17)], .013, ARMOUR2, PAINT, 5)
    for x in (-5.6, 5.6):
        p.lathe([(0, .20), (.07, .17), (.085, .05), (.10, 0)], AMBER, PAINT, 12, (x, .54, 0))
    for x in (-4.3, -2.1, 2.1, 4.3):
        box(p, .42, .16, .34, ARMOUR2, PAINT, (x, -.16, 0), None, .03); p.lathe([(0, .0), (.09, .01), (.11, .05), (.11, .10)], PALE, BONE, 12, (x, -.20, 0))
    for x in np.linspace(-6.4, 6.4, 5):
        p.tube([(x, .5, -.2), (x + .5, .43, -.23), (x + 1.1, .5, -.2)], .016, DARK, RUBBER, 5)
    return p


def leg(seed, h=5.55):
    """What holds the beam up: a lattice post on a poured foot, its ladder on the outside (+X)."""
    p = Piece(seed)
    box(p, .8, .5, .9, POURED[1], STONE, (0, 0, 0), None, .05)
    for x in (-.17, .17):
        for z in (-.2, .2):
            p.bar((.075, h - .4, .075), ARMOUR, PAINT, (x, h / 2 + .2, z), None, .008)
    n = 9
    for i in range(n):
        y0, y1 = .5 + i * (h - .5) / n, .5 + (i + 1) * (h - .5) / n
        s = 1 if i % 2 else -1
        for z in (-.2, .2):
            p.tube([(-.17 * s, y0, z), (.17 * s, y1, z)], .015, ARMOUR2, PAINT, 5)
        for x in (-.17, .17):
            p.tube([(x, y0, -.2 * s), (x, y1, .2 * s)], .015, ARMOUR2, PAINT, 5)
    for i in range(14):
        p.tube([(.34, .5 + i * .34, -.17), (.34, .5 + i * .34, .17)], .012, OXIDE[0], IRON, 5)
    for z in (-.17, .17):
        p.tube([(.34, .3, z), (.34, h - .2, z)], .016, OXIDE[0], IRON, 6)
    for i in range(6):
        p.bar((.45, .18, .012), AMBER if i % 2 else DARK, PAINT, (0, .75 + i * .18, .245), None, .002); p.bar((.45, .18, .012), AMBER if i % 2 else DARK, PAINT, (0, .75 + i * .18, -.245), None, .002)
    return p


def paladin(seed=5):
    """A guard of the bridge: a riveted suit over a walking frame, a closed helm with one slot, a plain blue surcoat. Faces -Z like the kit's people. 2.12 m."""
    p = Piece(seed)
    mir = lambda g: np.stack([np.abs(g[..., 0]), g[..., 1], g[..., 2]], -1)
    S = .025
    def solid(field, lo, hi, tone, kind, step=S):
        p.solid(field, lo, hi, step, tone, kind)
    # under-suit: dark quilted legs, arms, neck
    grip = {-1: np.array([-.30, 1.06, -.40]), 1: np.array([.16, 1.16, -.50])}
    elbow = {-1: np.array([-.56, 1.20, .02]), 1: np.array([.54, 1.16, -.10])}
    for s in (-1, 1):
        sh = np.array([s * .40, 1.58, .02])
        solid(lambda g, s=s: blend(limb(g, (s * .15, 1.0, 0), (s * .19, .52, -.03), .125, .10), limb(g, (s * .19, .52, -.03), (s * .20, .12, .02), .095, .08), .03) + .006 * np.sin(g[..., 1] * 62), (min(s * .0, s * .34), .05, -.2), (max(s * .0, s * .34), 1.12, .2), "26282a", RUBBER)
        solid(lambda g, s=s, sh=sh: blend(limb(g, sh, elbow[s], .095, .08), limb(g, elbow[s], grip[s], .08, .06), .03) + .006 * np.sin(g[..., 1] * 60), np.minimum(np.minimum(sh, elbow[s]), grip[s]) - .14, np.maximum(np.maximum(sh, elbow[s]), grip[s]) + .14, "26282a", RUBBER)
        # forearm, upper arm, glove
        u = grip[s] - elbow[s]
        a, b = elbow[s] + u * .12, elbow[s] + u * .74
        solid(lambda g, a=a, b=b: np.maximum(limb(g, a, b, .118, .092), -limb(g, a, b, .05, .05)), np.minimum(a, b) - .16, np.maximum(a, b) + .16, ARMOUR, PAINT)
        solid(lambda g, s=s: blend(ell(g, grip[s], (.065, .06, .075)), ell(g, grip[s] + np.array([-s * .03, .0, -.04]), (.05, .045, .05)), .02), grip[s] - .14, grip[s] + .14, "2b2420", RUBBER, .016)
        solid(lambda g, s=s: ell(g, elbow[s] + np.array([s * .02, 0, .02]), (.095, .095, .095)), elbow[s] - .13, elbow[s] + .14, ARMOUR2, PAINT)
        # shoulder: three lames and a rim
        for j in range(3):
            c = np.array([s * (.43 + .045 * j), 1.66 - .10 * j, .02]); R = (.215 - .018 * j, .19, .215 - .012 * j)
            solid(lambda g, c=c, R=R: np.maximum(np.maximum(ell(g, c, R), (c[1] - .035) - g[..., 1]), -s * (g[..., 0] - s * .20)), c - .26, c + .26, [ARMOUR, ARMOUR2, ARMOUR][j], PAINT, .024)
        # thigh, knee, greave, boot
        solid(lambda g, s=s: np.maximum(np.maximum(limb(g, (s * .175, .98, -.01), (s * .195, .66, -.03), .165, .135), g[..., 1] - .97), .64 - g[..., 1]), (s * .19 - .2, .6, -.22), (s * .19 + .2, 1.02, .19), ARMOUR, PAINT)
        solid(lambda g, s=s: ell(g, (s * .195, .565, -.075), (.105, .105, .095)), (s * .195 - .13, .44, -.2), (s * .195 + .13, .69, .05), ARMOUR2, PAINT)
        solid(lambda g, s=s: np.maximum(np.maximum(blend(limb(g, (s * .195, .48, -.02), (s * .20, .14, .01), .145, .118), ell(g, (s * .20, .34, -.10), (.07, .19, .07)), .03), g[..., 1] - .50), .10 - g[..., 1]), (s * .20 - .19, .06, -.22), (s * .20 + .19, .54, .18), ARMOUR, PAINT)
        solid(lambda g, s=s: np.maximum(blend(ell(g, (s * .205, .05, -.10), (.115, .125, .20)), ell(g, (s * .205, .05, .07), (.105, .13, .12)), .04), .004 - g[..., 1]), (s * .205 - .15, -.02, -.34), (s * .205 + .15, .2, .22), ARMOUR2, PAINT)
        # the frame outside the leg and its ram
        k = np.array([s * .345, .56, .01])
        p.tube([(s * .30, 1.04, .06), k, (s * .33, .13, .04)], .024, "3b3f41", PAINT, 8)
        p.lathe([(0, -.03), (.055, -.03), (.055, .03), (0, .03)], "8a7440", PAINT, 14, k, rot(Z, math.pi / 2)); p.lathe([(0, -.03), (.06, -.03), (.06, .03), (0, .03)], "8a7440", PAINT, 14, (s * .30, 1.04, .06), rot(Z, math.pi / 2))
        p.tube([(s * .345, .93, .12), (s * .36, .70, .11)], .027, ARMOUR2, PAINT, 8); p.tube([(s * .36, .70, .11), (s * .365, .42, .09)], .014, "b9b5a3", WIRE, 7)
    # cuirass: a keeled chest, a lame at the waist, a back with its engine
    def chest(g):
        m = mir(g)
        d = blend(ell(m, (0, 1.50, .0), (.335, .27, .225)), ell(m, (.13, 1.54, -.10), (.19, .17, .14)), .06)
        d = blend(d, ell(m, (0, 1.30, .0), (.25, .20, .19)), .06)
        d = blend(d, limb(m, (0, 1.68, -.19), (0, 1.25, -.19), .03, .02), .07)
        return np.maximum(np.maximum(d, 1.20 - m[..., 1]), m[..., 1] - 1.71)
    solid(chest, (-.42, 1.16, -.34), (.42, 1.76, .30), ARMOUR, PAINT)
    for j in range(3):
        y = 1.22 - .062 * j
        p.lathe([(.235 + .012 * j, y - .065), (.25 + .012 * j, y - .06), (.245 + .012 * j, y + .02), (.20, y + .025)], [ARMOUR2, ARMOUR, ARMOUR2][j], PAINT, 36, (0, 0, 0), np.diag([1., 1., .84]))
    p.lathe([(.245, 1.0), (.27, 1.0), (.27, 1.075), (.245, 1.075)], "3a271a", RUBBER, 36, (0, 0, 0), np.diag([1., 1., .86])); box(p, .11, .09, .03, "8a7440", PAINT, (0, .993, -.235))
    box(p, .44, .46, .19, ARMOUR2, PAINT, (0, 1.24, .28), None, .04)
    for s in (-1, 1):
        p.lathe([(0, 0), (.065, 0), (.07, .03), (.07, .34), (.05, .38), (.03, .46), (0, .46)], OLIVE, PAINT, 14, (s * .12, 1.24, .42)); p.tube([(s * .2, 1.66, .30), (s * .27, 1.80, .22), (s * .16, 1.86, .05), (s * .10, 1.80, -.10)], .022, DARK, RUBBER, 8)
    # gorget and helm: a tall drum with a flat crown, a band down the face, one slot, breaths below it
    p.lathe([(.15, 1.66), (.235, 1.66), (.225, 1.76), (.175, 1.79), (.15, 1.79)], ARMOUR2, PAINT, 32, (0, 0, .0), np.diag([1., 1., .92]))
    helm = np.diag([.92, 1., 1.08])
    p.lathe([(.120, 1.765), (.150, 1.765), (.158, 1.80), (.155, 1.93), (.150, 1.93)], ARMOUR, PAINT, 36, (0, 0, -.015), helm)
    p.lathe([(.146, 1.925), (.146, 1.962)], "0c0d0e", RUBBER, 36, (0, 0, -.015), helm)
    p.lathe([(.150, 1.957), (.156, 1.957), (.153, 2.06), (.135, 2.105), (.07, 2.118), (0, 2.120)], ARMOUR, PAINT, 36, (0, 0, -.015), helm)
    for a in np.linspace(.75, math.tau - .75, 6):		# the crown rests on posts; in front the slot runs clear
        c = np.array([math.sin(a) * .155 * .92, 1.945, -.015 - math.cos(a) * .155 * 1.08]); p.bar((.05, .06, .012), ARMOUR, PAINT, c, rot(Y, -a), .002)
    box(p, .034, .14, .016, "8a7440", PAINT, (0, 1.785, -.186)); box(p, .034, .12, .016, "8a7440", PAINT, (0, 1.968, -.180), rot(X, -.06)); box(p, .25, .018, .02, "8a7440", PAINT, (0, 1.912, -.170)); box(p, .25, .018, .02, "8a7440", PAINT, (0, 1.958, -.168))
    for s in (-1, 1):
        for i in range(3):
            for j in range(3):
                p.lathe([(0, .004), (.0075, .002), (.0085, -.002)], "0c0d0e", RUBBER, 7, (s * (.040 + .020 * i), 1.800 + .026 * j, -.1775 + .0062 * i * (i + 1) / 2), rot(X, -math.pi / 2))
    heads(p, [np.array([math.sin(a) * .158 * .92, 1.815, -.015 - math.cos(a) * .158 * 1.08]) for a in np.linspace(.9, math.tau - .9, 13)], .010, ARMOUR)
    # surcoat: front and back panels, belted, split for walking
    for side in (-1, 1):
        n, m = 10, 34
        u, v = np.meshgrid(np.linspace(-1, 1, n + 1), np.linspace(0, 1, m + 1))
        y = 1.52 - v * 1.12 - .05 * np.abs(np.sin(u * 9 + side)) * (v > .99)
        body = np.interp(y, [.4, .7, .98, 1.05, 1.25, 1.40, 1.55], [.285, .262, .245, .250, .262, .285, .262])
        z = side * (body + .010 + .016 * np.sin(u * 6 + v * 6) * np.clip(v * 1.6 - .5, 0, 1)) - side * .055 * u ** 2
        z = np.where((side > 0) & (y > 1.16), z + .0, z)
        if side > 0:
            keep = 1.16; y = np.minimum(y, keep + (y - keep) * .1)
        w = .165 + .05 * v
        f = [[j * (n + 1) + i + q for q in tri] for j in range(m) for i in range(n) for tri in ((0, 1, n + 2), (0, n + 2, n + 1))]
        p.add(np.column_stack([(u * w).ravel(), y.ravel(), z.ravel()]), f, np.column_stack([u.ravel() * .15, v.ravel()]), BLUE, CLOTH)
        for b in (-.80, .80):		# a pale edge, the only mark on it
            q = np.column_stack([np.full(m + 1, b), np.linspace(0, 1, m + 1)])
            zz = z[:, int(round((b + 1) / 2 * n))] + side * .004
            e = np.vstack([np.column_stack([(b - .07) * w[:, 0], y[:, 0], zz]), np.column_stack([(b + .07) * w[:, 0], y[:, 0], zz])])
            p.add(e, [[i, i + 1, i + m + 2] for i in range(m)] + [[i, i + m + 2, i + m + 1] for i in range(m)], np.column_stack([e[:, 0], e[:, 1]]), PALE, CLOTH)
    # the gun, across the body: a heavy square body, a shrouded barrel, a drum below
    o, e = grip[-1] + np.array([-.02, .035, .0]), grip[1] + np.array([.02, .045, 0])
    d = (e - o) / np.linalg.norm(e - o)
    t = aim(d, Y)
    p.bar((.085, .46, .13), DARK, PAINT, o + d * .02, t, .015); p.bar((.06, .30, .11), "3a271a", RUBBER, o - d * .33 - [0, .02, 0], t, .02)
    p.tube([o + d * .22, o + d * .72], .038, ARMOUR2, PAINT, 12); p.tube([o + d * .7, o + d * .98], .020, DARK, PAINT, 10); p.tube([o + d * .95, o + d * 1.05], .032, DARK, PAINT, 10)
    p.lathe([(0, -.045), (.09, -.045), (.09, .045), (0, .045)], OLIVE, PAINT, 18, o + d * .12 + [0, -.13, 0], t @ rot(Z, math.pi / 2)); p.tube([o - d * .1 + [0, .09, 0], o + d * .2 + [0, .10, 0]], .016, ARMOUR2, PAINT, 8)
    return p


def carrier(seed):
    """A six-wheeled armoured carrier, nose to +Z, hatch open. Its own design: a wedge nose, a low hull, a ring turret."""
    p = Piece(seed)
    L, W = 6.2, 2.5
    low, mid, top = .62, 1.18, 1.92
    def hull(g):
        x, y, z = np.abs(g[..., 0]), g[..., 1], g[..., 2]
        side = np.maximum(x - np.interp(y, [low, mid, top], [W * .36, W * .5, W * .385]), np.maximum(low - y, y - top))
        nose = np.maximum(z - np.interp(y, [low, 1.02, top], [L * .42, L * .5, L * .20]), -L / 2 + .12 * (y - low) - z)
        return np.maximum(side, nose) - .01
    p.solid(hull, (-W / 2 - .1, low - .1, -L / 2 - .1), (W / 2 + .1, top + .1, L / 2 + .1), .075, ARMOUR, PAINT)
    for s in (-1, 1):
        for z in (-1.95, -.05, 1.85):
            tyre(p, (s * (W / 2 - .17), .50, z), rot(Z, math.pi / 2), .50, .32); p.lathe([(0, .05), (.12, .05), (.14, 0), (.25, .03), (.27, .0)], ARMOUR2, PAINT, 16, (s * (W / 2 - .0), .50, z), rot(Z, -s * math.pi / 2))
            box(p, .08, .05, 1.25, ARMOUR2, PAINT, (s * (W / 2 - .02), 1.06, z), None, .01)
        for z in (-2.2, -1.1, .0):
            box(p, .16, .34, .9, OLIVE, PAINT, (s * (W * .47), 1.28, z), rot(Z, s * .36), .03)
        lamp(p, (s * .82, 1.28, 2.45), 0, .0)
        p.tube([(s * 1.02, 1.95, -2.5), (s * 1.02, 2.10, -2.5), (s * 1.02, 2.10, .4), (s * 1.02, 1.95, .4)], .018, ARMOUR2, PAINT, 6)
    p.lathe([(.66, 0), (.66, .12), (.60, .16), (.52, .44), (.40, .50), (0, .50)], ARMOUR, PAINT, 10, (0, top, -.3))
    p.tube([(0, top + .28, .2), (0, top + .30, 1.75)], .045, DARK, PAINT, 10); p.tube([(0, top + .28, .2), (0, top + .29, .9)], .08, ARMOUR2, PAINT, 10)
    p.lathe([(0, .0), (.30, .0), (.31, .04), (.28, .06), (0, .07)], ARMOUR2, PAINT, 18, (-.1, top + .72, -.72), rot(X, -1.1)); p.lathe([(0, 0), (.27, 0)], "0c0d0e", RUBBER, 18, (-.1, top + .51, -.35))
    for s in (-.48, .48):		# driver's slots in the nose
        box(p, .46, .12, .05, "0c0d0e", RUBBER, (s, 1.62, 2.02), rot(X, -.86))
        box(p, .56, .05, .12, ARMOUR2, PAINT, (s, 1.74, 1.97), rot(X, -.86))
    chevrons(p, -.95, .95, .80, .20, L / 2 - .16)
    for k in range(9):
        bag(p, ((k % 3 - 1) * .5, top + .09 + (k // 3) * .14, -2.15 + (k // 3) * .05), p.rng.normal() * .1, 700 + k, .08)
    links(p, (-.9, .95, 3.12), (.9, .95, 3.12), .07)
    return p


def banner(seed, w=1.3, h=3.6):
    """A plain blue hanging with two pale bars, from a rod. Its top is at y 0."""
    p = Piece(seed)
    r = p.rng
    p.tube([(-w / 2 - .15, 0, 0), (w / 2 + .15, 0, 0)], .028, ARMOUR2, PAINT, 8)
    nx, ny = 18, 40
    a = r.random(4) * 6
    for x0, x1, y0, y1, tone, lift in ((-.5, .5, 0, 1, BLUE, 0), (-.36, -.27, 0, .93, PALE, .006), (.27, .36, 0, .93, PALE, .006), (-.5, .5, .90, .93, PALE, .006)):
        u, v = np.meshgrid(np.linspace(x0, x1, nx + 1 if x1 - x0 > .5 else 3), np.linspace(y0, y1, ny + 1 if y1 - y0 > .5 else 3))
        k = u.shape[1]
        tail = np.where(v > .995, .22 * np.abs(np.sin(u * 7 + a[0])) + .08 * np.abs(np.sin(u * 33)), 0)
        for s in ((1, -1) if lift else (1,)):
            z = .05 * np.sin(u * 9 + a[1] + v * 1.5) * v + .03 * np.sin(v * 9 + u * 4 + a[2]) * v + lift * s
            f = [[j * k + i + q for q in tri] for j in range(u.shape[0] - 1) for i in range(k - 1) for tri in ((0, 1, k + 1), (0, k + 1, k))]
            p.add(np.column_stack([(u * w).ravel(), (-v * h + tail * h * .3).ravel(), z.ravel()]), f, np.column_stack([u.ravel() * w, v.ravel() * h * .6]), tone, CLOTH)
    return p


def finder(seed, h=8.6):
    """The mast that listens for Ironhide's relays: a guyed lattice, two crossed loops, a dish, and its set in a case."""
    p = Piece(seed)
    R = .26
    feet = [np.array([math.cos(a) * R, 0, math.sin(a) * R]) for a in (.5, .5 + 2.094, .5 + 4.189)]
    for f in feet:
        p.tube([f + [0, .1, 0], f * .6 + [0, h, 0]], .026, ARMOUR, PAINT, 7)
    n = 15
    for i in range(n):
        for k in range(3):
            a, b = feet[k], feet[(k + 1) % 3]
            s0, s1 = 1 - .4 * i / n, 1 - .4 * (i + 1) / n
            p.tube([a * s0 + [0, .1 + i * (h - .1) / n, 0], b * s1 + [0, .1 + (i + 1) * (h - .1) / n, 0]], .011, ARMOUR2, PAINT, 5)
    box(p, 1., .22, 1., POURED[1], STONE, (0, 0, 0))
    a = np.linspace(0, 2 * math.pi, 33)[:-1]
    for t in (np.eye(3), rot(Y, math.pi / 2)):
        p.tube([np.array([0, h + .9, 0]) + t @ np.array([math.cos(k) * .85, math.sin(k) * .85, 0]) for k in a], .030, "8a7440", PAINT, 8, closed=True)
    p.tube([(0, h, 0), (0, h + 2.3, 0)], .032, ARMOUR2, PAINT, 8)
    prof = [(.06 + .62 * k / 8, .20 * (k / 8) ** 2) for k in range(9)]
    p.lathe(prof + [(r0, y - .02) for r0, y in prof[::-1]], PALE, PAINT, 28, (.25, h * .72, .35), rot(Y, .6) @ rot(X, math.pi / 2 - .12)); p.tube([np.array([.25, h * .72, .35]), np.array([.25, h * .72, .35]) + rot(Y, .6) @ np.array([0, .06, .5])], .014, ARMOUR2, PAINT, 6)
    for k in range(3):
        b = .5 + k * 2.094 + 1.05
        p.tube([(0, h * .93, 0), (math.cos(b) * 3.6, 0, math.sin(b) * 3.6)], .007, "6b6a62", WIRE, 4); spike(p, (math.cos(b) * 3.55, .25, math.sin(b) * 3.55), (math.cos(b) * 3.7, -.1, math.sin(b) * 3.7), .03)
    box(p, 1.1, .75, .55, OLIVE, PAINT, (.95, 0, .2), None, .03); box(p, .9, .45, .02, DARK, PAINT, (.95, .2, .48)); p.tube([(.5, .5, .2), (.25, .3, .1), (.1, .8, .1), (.1, h * .7, .1)], .016, DARK, RUBBER, 6)
    for k in range(6):
        p.lathe([(0, .02), (.03, .018), (.033, 0)], [AMBER, PALE][k % 2], PAINT, 10, (.62 + k * .13, .45, .49), rot(X, math.pi / 2))
    return p


def nest(seed):
    """A half ring of sandbags with a gun in it, open to -Z."""
    p = Piece(seed)
    for lv in range(6):
        n = 12 - lv % 2
        for i in range(n):
            a = math.pi * ((i + .5) / n)
            bag(p, (math.cos(a) * (1.5 - lv * .02), .07 + lv * .145, math.sin(a) * (1.3 - lv * .02)), math.pi / 2 - a + p.rng.normal() * .05, seed * 70 + lv * 13 + i, .08)
    turret(p, (0, .28, .35), 0)
    p.lathe([(.26, 0), (.22, .3)], ARMOUR2, PAINT, 14, (0, 0, .35))
    box(p, .5, .3, .35, OLIVE, PAINT, (-.7, 0, .2), rot(Y, .4), .02); box(p, .5, .3, .35, OLIVE, PAINT, (.75, 0, .1), rot(Y, -.2), .02)
    return p


def flood(seed, h=5.2):
    """Four lamps on a telescoping mast, over a generator on a two-wheeled trailer."""
    p = Piece(seed)
    box(p, 1.3, .12, 2.2, ARMOUR2, PAINT, (0, .48, 0)); box(p, 1.1, .8, 1.5, OLIVE, PAINT, (0, .6, -.2), None, .05)
    for k in range(7):
        box(p, .02, .45, .07, DARK, RUBBER, (.555, .78, -.75 + k * .14))
    for s in (-1, 1):
        tyre(p, (s * .78, .34, -.1), rot(Z, math.pi / 2), .34, .2); p.tube([(s * .4, .5, 1.05), (0, .48, 2.0)], .035, ARMOUR2, PAINT, 7); p.tube([(s * .6, .5, .9), (s * 1.0, .03, 1.2)], .028, ARMOUR2, PAINT, 6)
    p.tube([(0, .5, .85), (0, h * .55, .85)], .06, ARMOUR, PAINT, 10); p.tube([(0, h * .5, .85), (0, h, .85)], .042, ARMOUR2, PAINT, 10); p.tube([(-.8, h, .85), (.8, h, .85)], .03, ARMOUR2, PAINT, 8)
    for s in (-.65, -.22, .22, .65):
        t = rot(Y, s * .35) @ rot(X, .32); c = np.array([s, h + .18, .9])
        box(p, .36, .28, .16, ARMOUR, PAINT, c - t @ np.array([0, .14, 0]), t, .03); box(p, .31, .23, .012, PALE, BONE, c + t @ np.array([0, -.115, .084]), t)
    return p


SPAN = {
    "bay_a": lambda: bay(3), "bay_b": lambda: bay(4, True), "bay_c": lambda: bay(5, last=True), "strut": lambda: strut(5), "rail_a": lambda: rail(6), "rail_b": lambda: rail(7), "rail_c": lambda: rail(8), "pier": lambda: pier(9),
    "house_w": lambda: blockhouse(3, 1), "house_e": lambda: blockhouse(4, -1), "twall_a": lambda: twall(3), "twall_b": lambda: twall(8), "gate": lambda: gate(6), "leg": lambda: leg(7), "paladin": lambda: paladin(5),
    "carrier": lambda: carrier(8), "banner": lambda: banner(9), "finder": lambda: finder(10), "nest": lambda: nest(11), "flood": lambda: flood(12),
}

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in SPAN.items()})
