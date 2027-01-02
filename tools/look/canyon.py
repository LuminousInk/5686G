"""The Paluxy chalk canyon: canyon.glb. python3 tools/look/canyon.py <canyon.glb>
Each cliff is as big as the shelf it stands for in world/paluxy.gd, its walkable top at y 0. See scrap.py for the tools."""
import math
import sys

import numpy as np

from dam import bank, driftwood
from plant import ring
from scrap import (BONE, IRON, PAINT, RUBBER, STONE, WIRE, WOOD, X, Y, Z, aim, bones, cow, rock, rot, rubble, save, spike, tyre)
from span import flat
from things import Piece, box

CHALK = ["c9bfa8", "bdb198", "d2c9b4"]
MARL = ["9c8a6c", "8c7a5e"]
SEAM = ["84644a", "75573f"]
STEEL = ["4b4a46", "56544e", "3d3c39"]
RUST = ["6a4632", "5b4032", "7a4a30"]
HEIGHTS = [22., 29., 19.5, 16., 13., 20., 17.]		# paluxy.gd, row by row


def noise(r, n, rough, k=7):
    """A closed wobble round n points: a few slow waves."""
    t = np.linspace(0, 2 * math.pi, n, endpoint=False)
    return sum(r.normal() * math.cos(0) * np.cos(t * f + r.random() * 6.28) / f ** rough for f in range(1, k))


def cliff(seed, W, H, D=22.1):
    """A block of the canyon wall: hard chalk standing out, soft marl eaten back, split by joints from top to bottom."""
    p = Piece(seed)
    r = p.rng
    a, b = W / 2, D / 2
    # walk round the block, closer together at the joints
    per = []
    for (x0, z0), (x1, z1) in zip([(-a, -b), (a, -b), (a, b), (-a, b)], [(a, -b), (a, b), (-a, b), (-a, -b)]):
        L = math.hypot(x1 - x0, z1 - z0); m = int(L / .72)
        nx, nz = (z1 - z0) / L, -(x1 - x0) / L
        for i in range(m):
            f = i / m; per.append((x0 + (x1 - x0) * f, z0 + (z1 - z0) * f, nx, nz))
    n = len(per)
    P = np.array(per)
    joint = np.zeros(n)
    for _ in range(int(n / 6)):
        c = int(r.integers(0, n)); d = r.uniform(.3, 1.1)
        joint[c] -= d; joint[(c + 1) % n] -= d * r.uniform(.3, .9)
    bulge = noise(r, n, .9, 9) * .42
    # the beds, from the top down
    y = 0.
    beds = []
    while y > -H:
        hard = r.random() < .62
        th = r.uniform(.9, 3.8) if hard else r.uniform(.25, .8)
        beds.append((y, max(y - th, -H), hard)); y -= th
    last = None
    for k, (y0, y1, hard) in enumerate(beds):
        own = noise(r, n, .55, 24) * (.13 if hard else .08) + r.normal(0, .07, n)
        out = (.42 if hard else -.30) + r.normal() * .10 + own + bulge + joint * (1. if hard else .6)
        depth = -(y0 + y1) / 2 / H
        out = np.clip(out + .25 * depth, -1.3, 1.05)
        # some of the edge has fallen
        for _ in range(int(r.integers(0, 4)) if hard else 0):
            c = int(r.integers(0, n)); w = int(r.integers(2, 7)); out[(np.arange(c, c + w)) % n] -= r.uniform(.25, .8)
        if k == 0:
            out = np.clip(out, .02, .5)		# you can stand right up to the edge
        tone = (CHALK[int(r.integers(0, 3))] if hard else (SEAM[k % 2] if r.random() < .35 else MARL[k % 2]))
        rings = []
        for yy, inn in ((y0, 0.), (y0 - min(.14, (y0 - y1) * .3), .10) if hard else (y0, 0.), (y1, .0)):
            o = out + (inn if yy != y0 else 0)
            rings.append(np.column_stack([P[:, 0] + P[:, 2] * o, np.full(n, yy) + (r.normal(0, .035, n) if k and yy != y0 else 0), P[:, 1] + P[:, 3] * o]))
        for i, (A, B) in enumerate([(last, rings[0])] * (last is not None) + [(rings[0], rings[1]), (rings[1], rings[2])]):
            V = np.empty((2 * (n + 1), 3)); V[0::2] = np.vstack([A, A[:1]]); V[1::2] = np.vstack([B, B[:1]])
            u = np.arange(n + 1) * .72
            level = abs(A[:, 1].mean() - B[:, 1].mean()) < .05
            T = np.column_stack([np.repeat(u, 2), V[:, 1] if not level else np.tile([0, 1.], n + 1)])
            F = [[j * 2 + q for q in t] for j in range(n) for t in ((0, 2, 3), (0, 3, 1))]
            p.add(V, F, T, tone if not level else MARL[0], STONE)
        last = rings[2]
        if k == 0:
            top = rings[0]
    # the top, and its turf of stones
    V = np.vstack([top, [[0, 0, 0]]]); p.add(V, [[(i + 1) % n, i, n] for i in range(n)], V[:, [0, 2]], "a8987a", STONE)
    for i in range(4):
        x, z = r.uniform(-.44, .44) * W, r.uniform(-.44, .44) * D; s = r.uniform(.15, .45); rock(p, (x, s * .1, z), (s * 1.3, s * .7, s), seed * 7 + i, CHALK[i % 3])
    return p


def talus(seed, L=9., H=3.2, D=6.):
    """What has come off a wall: blocks heaped at its foot, high at x 0."""
    p = Piece(seed)
    r = p.rng
    for i in range(24):
        x = r.random() ** 1.3 * L; z = r.uniform(-.5, .5) * D; h = H * (1 - x / L) ** 1.2 * (1 - (abs(z) / (D * .5)) ** 2 * .6); R = r.uniform(.5, 1.9) * (1.2 - .7 * x / L)
        rock(p, (x, h - R * .30, z), (R * r.uniform(.8, 1.5), R * r.uniform(.5, .9), R), seed * 53 + i, (CHALK + MARL)[i % 5], rot(Y, r.random() * 6) @ rot(X, r.normal() * .3))
    return p


def snag(seed, H=5.6):
    """A dead cedar, twisted and grey."""
    p = Piece(seed)
    r = p.rng

    def grow(at, d, L, R, deep):
        m = 6
        path = [np.array(at, float)]
        for i in range(m):
            d = d + r.normal(0, .16, 3) + [0, .05, 0]; d /= np.linalg.norm(d); path.append(path[-1] + d * L / m)
        p.tube(path, R, ["8d8272", "7c7061", "9a8f7e"][deep % 3], WOOD, 8 if deep == 0 else (6 if deep == 1 else 4), taper=list(np.linspace(1, .42, m + 1)))
        if deep < 3:
            for i in range([5, 4, 3][deep]):
                k = int(r.integers(2, m + 1)); e = d * .4 + r.normal(0, .8, 3); e[1] = abs(e[1]) * .7 + .1; e /= np.linalg.norm(e); grow(path[k], e, L * r.uniform(.42, .66), R * .46, deep + 1)
    grow((0, -.3, 0), np.array([.12, 1., .05]), H * .62, .24, 0)
    for i in range(5):
        a = i * 1.3; p.tube([(0, .1, 0), (math.cos(a) * .5, .02, math.sin(a) * .5), (math.cos(a) * 1.0, -.18, math.sin(a) * 1.0)], .10, "7c7061", WOOD, 6, taper=[1, .7, .3])
    return p


def ribs(seed):
    """Something very big that did not get away: a spine, and ribs taller than a man."""
    p = Piece(seed)
    r = p.rng
    for i in range(13):
        x = -3.2 + i * .52; y = .55 + .25 * math.sin(i * .27); p.lathe([(0, -.17), (.15, -.15), (.11, 0), (.15, .15), (0, .17)], "c9b998", BONE, 9, (x, y, 0), rot(Z, math.pi / 2)); p.bar((.10, .42, .06), "b9a988", BONE, (x, y + .25, 0), rot(Z, r.normal() * .1), .02)
    for i in range(8):
        x = -2.0 + i * .52; h = 1.75 - abs(i - 3.) * .16
        for s in (-1, 1):
            if r.random() < .86:
                cut = r.choice([1., 1., .62]); t = np.linspace(0, 1, 9)[:int(9 * cut)]
                p.tube([(x + .18 * k, .62 + h * math.sin(k * math.pi * .78) * .9, s * (.08 + 1.15 * math.sin(k * math.pi * .55))) for k in t], .065, ["c9b998", "bdac8a"][i % 2], BONE, 7, taper=list(np.linspace(1, .55, len(t))))
    for i in range(7):
        c = np.array([r.uniform(-3.5, 3.5), .05, r.uniform(-1.8, 1.8)]); a = r.random() * 6; L = r.uniform(.3, .9); d = np.array([math.cos(a), .02, math.sin(a)]) * L / 2; p.tube([c - d, c + d], .05, "bdac8a", BONE, 7)
    return p


def wreck(seed):
    """A transport aircraft that came down short: a broken-backed hull, one wing, an engine on its end. Nose to -z. Fits 8 by 4 by 14."""
    p = Piece(seed)
    r = p.rng
    q = Piece(seed + 1)

    def hull(z0, z1, n, w, h, tone, nose=0., hole=()):
        V, F, T = [], [], []
        m = 22
        for i in range(n + 1):
            f = i / n; z = z0 + (z1 - z0) * f
            k = 1. if not nose else min(1., (.18 + .82 * math.sqrt(max(0, 1 - ((1 - f) if nose > 0 else f) ** 2.2))) if (f < 1) else 1.)
            for j in range(m + 1):
                a = 2 * math.pi * j / m; c, s = math.cos(a), math.sin(a); V.append([w * k * np.sign(c) * abs(c) ** .7, h + h * k * np.sign(s) * abs(s) ** .7, z]); T.append([j * .32, z])
        for i in range(n):
            for j in range(m):
                if (i, j) not in hole:
                    b = i * (m + 1) + j; F += [[b, b + 1, b + m + 2], [b, b + m + 2, b + m + 1]] if z1 < z0 else [[b, b + m + 2, b + 1], [b, b + m + 1, b + m + 2]]
        return V, F, T, tone
    eaten = {(i, j) for i in range(2, 6) for j in range(3, 7)} | {(5, 7), (1, 4), (6, 5)}
    for z0, z1, n, t, at, nose, hole in ((-1.6, 3.2, 8, rot(X, .03), (0, -.45, 0), 0, eaten), (-1.8, -6.4, 8, rot(Y, .14) @ rot(X, .10), (.1, -.35, -.1), 0, {(0, 5), (0, 6), (1, 5)})):
        q2 = Piece(3); V, F, T, tone = hull(z0, z1, n, 1.25, 1.3, "6d705f", 0, hole)
        if z1 < -4:
            V = np.array(V); f = np.clip((-V[:, 2] - 4.2) / 2.2, 0, 1); k = np.sqrt(np.maximum(1 - f ** 2, .03)); V[:, 0] *= k; V[:, 1] = (V[:, 1] - 1.0) * k + 1.0
        q2.add(V, F, T, tone, PAINT)
        for z in np.arange(min(z0, z1) + .3, max(z0, z1), .75):
            if z > -4.2:
                q2.tube([(1.22 * np.sign(math.cos(a)) * abs(math.cos(a)) ** .7, 1.3 + 1.27 * np.sign(math.sin(a)) * abs(math.sin(a)) ** .7, z) for a in np.linspace(0, 2 * math.pi, 23)[:-1]], .035, STEEL[0], IRON, 4, closed=True)
        p.put(q2, at, t)
    # cockpit glass, tail boom, fins
    for s in (-1, 1):
        p.bar((.06, .55, 1.1), "1a1e1c", RUBBER, (s * .98 + .75 * 0 + .62, 1.45, -5.0), rot(Y, .14 + s * .25), .01)
    p.tube([(0, .9, 3.0), (.3, 1.0, 5.0), (.7, .8, 6.6)], .62, "62655a", PAINT, 14, taper=[1, .7, .45])
    p.bar((3.4, .10, 1.1), "62655a", PAINT, (.7, 1.1, 6.2), rot(Z, .22), .03); p.bar((.10, 1.8, 1.2), "7e2f26", PAINT, (2.1, 1.9, 6.2), rot(Z, -.3), .03)
    # the wing that is left, its engine, and the other engine in the ground
    p.bar((3.6, .24, 1.9), "6d705f", PAINT, (-2.3, 2.3, .4), rot(Z, .32), .08)
    for c, t in (((-3.3, 1.3, .3), rot(X, .3) @ rot(Z, .25)), ((3.1, 1.0, -2.2), rot(Z, -.35) @ rot(X, -.2))):
        p.lathe([(0, -1.5), (.34, -1.45), (.52, -.9), (.56, .4), (.44, 1.1), (.18, 1.4), (0, 1.45)], STEEL[1], PAINT, 20, c, t)
        for i in range(3):
            a = i * 2.1 + c[0]; L = [1.9, 1.1, 2.1][i]; d = t @ np.array([math.cos(a), 0, math.sin(a)]); hub = np.array(c) + t @ np.array([0, 1.35, 0]); p.bar((.30, L, .05), STEEL[2], PAINT, hub + d * L / 2, aim(d), .012)
    for i in range(16):
        c = (r.uniform(-3.6, 3.6), .06, r.uniform(-6.4, 6.4)); p.bar((r.uniform(.2, .9), .03, r.uniform(.2, .8)), ["6d705f", STEEL[0], RUST[0]][i % 3], PAINT, c, rot(Y, r.random() * 6) @ rot(X, r.normal() * .25), .006)
    return p


def nest(seed):
    """Brush and bones trodden into a ring four metres across."""
    p = Piece(seed)
    r = p.rng
    for i in range(70):
        a = r.random() * 6.28; R = r.uniform(1.5, 2.3); c = np.array([R * math.cos(a), r.uniform(.05, .55), R * math.sin(a)]); d = np.array([-math.sin(a), r.normal() * .25, math.cos(a)]) + r.normal(0, .25, 3); d /= np.linalg.norm(d); L = r.uniform(.7, 1.9)
        p.tube([c - d * L / 2, c + [0, .05, 0], c + d * L / 2], r.uniform(.02, .06), ["7c7061", "8d8272", "66594a"][i % 3], WOOD, 5, taper=[1, 1, .5])
    return p


CANYON = {}
for _i, _h in enumerate(HEIGHTS):
    for _s in (0, 1):
        CANYON["cliff_%d%s" % (_i, "we"[_s])] = (lambda i=_i, h=_h, s=_s: cliff(20 + i * 2 + s, 19. if i == 2 else 24., h + 4.))
CANYON.update({"talus_a": lambda: talus(50), "talus_b": lambda: talus(51, 7., 2.4, 5.), "snag_a": lambda: snag(52), "snag_b": lambda: snag(57, 4.4), "ribs": lambda: ribs(54), "wreck": lambda: wreck(55), "nest": lambda: nest(56), "bones": lambda: bones(5, 3), "driftwood": lambda: driftwood(13, 7), "rubble_b": lambda: rubble(9, 1.0, 18)})

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in CANYON.items()})
