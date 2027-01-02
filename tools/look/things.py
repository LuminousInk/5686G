"""Small things that stand about everywhere: props.glb. python3 tools/look/things.py <props.glb>
Each piece is named for the size of the plain block it takes the place of. See scrap.py for the tools it is cut with."""
import math
import sys

import numpy as np

from skimage import measure

import scrap
from scrap import BONE, IRON, PAINT, RUBBER, SACK, STONE, WOOD, X, Y, Z, _sign, bike, blend, carve, ell, motor, rot, save, spike, tyre, words


class Piece(scrap.Piece):
    def solid(self, field, lo, hi, step, tone, kind, at=(0, 0, 0), turn=None, scale=1., uvs=1.):
        """As in scrap.py, but each face takes its picture square on, so a flat side of a car is not smeared."""
        ax = [np.arange(a, b + step, step) for a, b in zip(lo, hi)]
        g = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
        v, f, n, _ = measure.marching_cubes(field(g), 0., spacing=(step,) * 3)
        v = (v + lo) * scale
        n = -n if _sign(v, f[:, ::-1], n) else n
        f = f[:, ::-1]
        side = np.abs(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])).argmax(1)
        ids, f = np.unique((f * 3 + side[:, None]).ravel(), return_inverse=True)
        v, n, side = v[ids // 3], n[ids // 3], ids % 3
        uv = np.where((side == 0)[:, None], v[:, [2, 1]], np.where((side == 1)[:, None], v[:, [0, 2]], v[:, [0, 1]])) * uvs
        self.add(v, f.reshape(-1, 3), uv, tone, kind, n=n, at=at, turn=turn)


# ---- small things that stand about everywhere: each is as big as the plain block it takes the place of, base on the floor

STEEL, GREY, DRAB, TAN, ENAMEL, DARK = "77736a", "6d706c", "565a42", "8f7f60", "b3ab98", "1a1816"


def box(p, w, h, d, tone, kind, at=(0, 0, 0), turn=None, bevel=.012):
    """A block by its width, height and depth, with its base at `at`."""
    t = np.eye(3) if turn is None else turn
    p.bar((w, h, d), tone, kind, np.asarray(at, float) + t @ (0, h / 2, 0), turn, min(bevel, w * .3, h * .3, d * .3))


def papers(seed, w, h, d):
    p = Piece(seed)
    for i in range(5):
        box(p, .21, .0016, .28, ["c8bea2", "bdb293", "d0c8b2"][i % 3], BONE, (p.rng.uniform(-.1, .1), .0005 + i * .0012, p.rng.uniform(-.03, .03)), rot(Y, p.rng.normal() * .5), .0004)
    return p


def crate(seed, w, h, d, tone="7a6444"):
    """Boards on battens, one of them sprung."""
    p = Piece(seed)
    r = p.rng
    n = max(3, int(h / .15))
    for z, L, turn in ((d / 2, w, 0), (-d / 2, w, math.pi), (w / 2, d, math.pi / 2), (-w / 2, d, -math.pi / 2)):
        q = rot(Y, turn)
        for i in range(n):
            p.bar((h / n - .008, L - .01, .018), tone, WOOD, q @ (0, (i + .5) * h / n, abs(z) - .02), q @ rot(Z, math.pi / 2 + (r.normal() * .03 if r.random() < .2 else 0)), .004)
        for s in (-1, 1):
            p.bar((.06, h, .018), "6b563a", WOOD, q @ (s * (L / 2 - .035), h / 2, abs(z) - .005), q, .004)
            for y in (.12, .5, .88):
                p.lathe([(0, .004), (.006, .002), (.007, 0)], "3a3029", IRON, 6, q @ (s * (L / 2 - .035), h * y, abs(z) + .004), q @ rot(X, math.pi / 2))
    for i in range(4):
        p.bar((w / 4 - .008, d - .03, .018), tone, WOOD, (-w / 2 + (i + .5) * w / 4, h - .01, 0), rot(X, math.pi / 2) @ rot(Y, r.normal() * .02), .004)
    return p


def case(seed, w, h, d, tone=DRAB):
    """A pressed steel chest: lid, ribs, catches, handles, stencil."""
    p = Piece(seed)
    lid = h * .24
    box(p, w - .03, h - lid - .006, d - .03, tone, PAINT, (0, 0, 0), None, .02)
    box(p, w - .01, lid, d - .01, tone, PAINT, (0, h - lid, 0), rot(Y, p.rng.normal() * .006), .025)
    for z in (-1, 1):
        for x in np.linspace(-.36, .36, 3) * w:
            box(p, .03, h - lid - .05, .012, tone, PAINT, (x, .02, z * (d / 2 - .012)), None, .004)
        for x in (-.2, .2):
            box(p, .045, .075, .014, STEEL, IRON, (x * w, h - lid - .05, z * (d / 2 - .002)), None, .004)
        box(p, w * .30, h * .09, .003, "b9ad8c", PAINT, (0, h * .36, z * (d / 2 - .012)), None, .001)
    for s in (-1, 1):
        x = s * (w / 2 - .012)
        p.tube([(x, h * .52, -.08), (x + s * .03, h * .46, -.07), (x + s * .03, h * .46, .07), (x, h * .52, .08)], .007, STEEL, IRON, 6)
    return p


def jerry(seed, w, h, d, tone="7a2f24"):
    """A pressed can with its cross, three handles and spout, lying along z."""
    p = Piece(seed)
    top = h * .84
    p.solid(lambda g: np.linalg.norm(np.maximum(np.stack([np.abs(g[..., 0]) - (w / 2 - .05), np.abs(g[..., 1] - top / 2) - (top / 2 - .05), np.abs(g[..., 2]) - (d / 2 - .05)], -1), 0), axis=-1) - .046 + .012 * np.exp(-(np.minimum(np.abs(g[..., 2] * top - (g[..., 1] - top / 2) * d), np.abs(g[..., 2] * top + (g[..., 1] - top / 2) * d)) / (top * .05)) ** 2), (-w / 2 - .01, -.01, -d / 2 - .01), (w / 2 + .01, top + .01, d / 2 + .01), max(w, h, d) / 30, tone, PAINT)
    for x in (-w * .26, 0, w * .26):
        p.tube([(x, top - .01, -d * .26), (x, h * .95, -d * .20), (x, h * .95, d * .10), (x, top - .01, d * .16)], .010, tone, PAINT, 6)
    p.tube([(0, top - .02, d * .30), (0, h * .97, d * .40)], .030, STEEL, PAINT, 10); p.tube([(0, h * .955, d * .395), (0, h, d * .42)], .036, "3b3733", IRON, 10)
    return p


def bottle(seed, w, h, tone="6d8a86", kind=PAINT, neck=.36):
    p = Piece(seed)
    R = w / 2
    p.lathe([(0, 0), (R * .94, 0), (R, h * .03), (R, h * .56), (R * .9, h * .66), (R * neck, h * .80), (R * neck, h * .93), (R * neck * 1.2, h * .94), (R * neck * 1.2, h), (0, h)], tone, kind, 18, dent=.002)
    p.lathe([(R * 1.008, h * .16), (R * 1.008, h * .46)], "b7a98a", BONE, 18)
    return p


def tin(seed, w, h, d, tone="8a7f6a"):
    """A few tins stood together, or one if that is all there is room for."""
    p = Piece(seed)
    R = min(w, d) / 2
    n = max(1, int(w / (2 * R + .004)))
    for i in range(n):
        H = h * (1 if i % 2 == 0 else .82)
        x = -w / 2 + R + i * (w - 2 * R) / max(1, n - 1) if n > 1 else 0
        prof = [(0, 0), (R * .98, 0), (R * .98, H * .03)] + [(R * (.95 if k % 2 else .93), H * (.06 + .88 * k / 12)) for k in range(13)] + [(R * .98, H * .97), (R * .98, H), (R * .9, H * .985), (0, H * .985)]
        p.lathe(prof, [tone, "7a3a2c", "6d706c"][i % 3], PAINT, 18, (x, 0, 0), dent=.002)
    return p


def cone(seed, w, h):
    p = Piece(seed)
    box(p, w, h * .06, w, "a0482a", PAINT, (0, 0, 0), rot(Y, .1), .01)
    for i, (a, b) in enumerate(((.05, .34), (.34, .52), (.52, .66), (.66, .82), (.82, 1.))):
        ra, rb = [w * .40 * (1 - t) + .03 * t for t in (a, b)]
        p.lathe([(ra, h * a), (rb, h * b)] + ([(rb * .7, h), (0, h * .97)] if b == 1 else []), "a0482a" if i % 2 == 0 else "b9b09a", PAINT, 20, dent=.006)
    return p


def basket(seed, w, h, d, tone="8a6f46"):
    p = Piece(seed)
    n = 30
    a = np.linspace(0, 2 * math.pi, n + 1)[:-1]
    for k in range(7):
        t = k / 6
        q = np.column_stack([np.cos(a) * w / 2 * (.84 + .14 * t), np.full(n, h * .88 * t + .01) + .004 * np.sin(a * 15 + k * math.pi), np.sin(a) * d / 2 * (.84 + .14 * t)])
        p.tube(q + np.column_stack([np.cos(a), a * 0, np.sin(a)]) * (.005 * np.sin(a * 15 + k * math.pi))[:, None], .017, tone, WOOD, 5, closed=True)
    for t in a[::2]:
        p.tube([(math.cos(t) * w * .42, .0, math.sin(t) * d * .42), (math.cos(t) * w * .49, h * .9, math.sin(t) * d * .49)], .007, "6b563a", WOOD, 4)
    for s in (-1, 1):
        p.tube([(s * w * .47, h * .86, -.07), (s * w * .485, h, -.03), (s * w * .485, h, .03), (s * w * .47, h * .86, .07)], .010, tone, WOOD, 6)
    p.lathe([(0, .012), (1, .012)], tone, WOOD, 20, (0, 0, 0), np.diag([w * .42, 1, d * .42]))
    p.solid(lambda g: ell(g, (0, h * .42, 0), (w * .36, h * .34, d * .36)) + .012 * np.sin(g[..., 0] * 21) * np.sin(g[..., 2] * 26), (-w / 2, 0, -d / 2), (w / 2, h, d / 2), .035, "7f7460", SACK)
    return p


def desk(seed, w, h, d, tone="5b4630", kind=WOOD, drawers=True):
    """A top, two pedestals with drawers and a panel between, or a trestle with a rail if there are no drawers."""
    p = Piece(seed)
    r = p.rng
    box(p, w, .04, d, tone, kind, (0, h - .04, 0), None, .008)
    if drawers:
        u = min(.42, w * .28)
        for s in (-1, 1):
            x = s * (w / 2 - u / 2 - .04)
            box(p, u, h - .09, d - .10, tone, kind, (x, .05, 0), None, .008)
            for k in range(3):
                y = .09 + k * (h - .16) / 3
                out = .10 if r.random() < .25 else .0
                box(p, u - .05, (h - .16) / 3 - .025, .022 + out, tone, kind, (x, y, d / 2 - .045 + out / 2), None, .005)
                p.tube([(x - .05, y + .08, d / 2 - .03 + out), (x - .04, y + .08, d / 2 - .005 + out), (x + .04, y + .08, d / 2 - .005 + out), (x + .05, y + .08, d / 2 - .03 + out)], .005, STEEL, IRON, 5)
        box(p, w - 2 * u - .06, h * .55, .02, tone, kind, (0, h * .36, -d / 2 + .09), None, .004)
    else:
        for x in (-w / 2 + .07, w / 2 - .07):
            for z in (-d / 2 + .09, d / 2 - .09):
                p.bar((.05, h - .03, .05), tone, kind, (x, (h - .03) / 2, z), None, .006)
            p.bar((.035, d - .18, .05), tone, kind, (x, h * .28, 0), rot(X, math.pi / 2), .005)
        p.bar((.05, w - .14, .035), tone, kind, (0, h * .28, 0), rot(Z, math.pi / 2), .005)
    return p


def cabinet(seed, w, h, d, tone=GREY, rows=4, empty=False):
    """Steel drawers. Some hang open; empty ones have gone to somebody's stove."""
    p = Piece(seed)
    r = p.rng
    deep = min(d, .74) if d > .8 else d
    z = -d / 2 + deep / 2
    for s in (-1, 1):
        box(p, .02, h, deep, tone, PAINT, (s * (w / 2 - .01), 0, z), None, .004)
    box(p, w - .03, h - .02, .02, tone, PAINT, (0, .01, z - deep / 2 + .012)); box(p, w, .025, deep, tone, PAINT, (0, h - .025, z), None, .006); box(p, w - .03, .05, deep - .03, DARK, RUBBER, (0, 0, z))
    H = (h - .09) / rows
    for k in range(rows):
        y = .055 + k * H
        box(p, w - .04, .012, deep - .03, tone, PAINT, (0, y - .008, z))
        if empty and r.random() < .6:
            continue
        out = r.choice([0, 0, .05, d - deep]) if d > deep + .05 else r.choice([0, 0, .03])
        f = z + deep / 2 + out
        box(p, w - .05, H - .025, .020, tone, PAINT, (0, y, f - .01), rot(Z, r.normal() * .01), .006)
        for s in (-1, 1):
            box(p, .010, H * .6, deep - .06, tone, PAINT, (s * (w / 2 - .035), y, f - deep / 2 + .01))
        p.tube([(-.05, y + H * .55, f), (-.045, y + H * .55, f + .025), (.045, y + H * .55, f + .025), (.05, y + H * .55, f)], .006, STEEL, IRON, 5); box(p, .10, .05, .006, "b9ad8c", BONE, (0, y + H * .66, f + .0))
        if out > .1 and not empty:
            for j in range(7):
                box(p, w - .10, H * r.uniform(.5, .85), .008, "a8966c", BONE, (0, y + .01, f - .06 - j * .05), rot(X, r.normal() * .12), .002)
    return p


def carton(seed, w, h, d):
    """A card box with a lid and hand holes, sagging."""
    p = Piece(seed)
    box(p, w - .03, h * .9, d - .03, "8b7350", SACK, (0, 0, 0), rot(Y, .02), .006); box(p, w, h * .24, d, "957c57", SACK, (0, h * .76, 0), rot(Y, p.rng.normal() * .03) @ rot(Z, p.rng.normal() * .015), .006)
    for z in (-1, 1):
        box(p, .10, .03, .004, DARK, RUBBER, (0, h * .52, z * (d / 2 - .014))); box(p, w * .4, h * .18, .003, "b9ad8c", BONE, (0, h * .22, z * (d / 2 - .014)))
    return p


def chair(seed, w, h, d, tone="6b563a", kind=WOOD):
    p = Piece(seed)
    seat = h * .46 if h > .7 else h
    for x in (-1, 1):
        p.tube([(x * w * .44, 0, d * .44), (x * w * .38, seat, d * .36)], .018, tone, kind, 7)
        p.tube([(x * w * .44, 0, -d * .40), (x * w * .38, seat, -d * .34), (x * w * .40, h - .02, -d * .47)], .018, tone, kind, 7)
        p.tube([(x * w * .42, seat * .45, d * .41), (x * w * .42, seat * .45, -d * .38)], .012, tone, kind, 6)
    p.tube([(-w * .42, seat * .6, d * .40), (w * .42, seat * .6, d * .40)], .012, tone, kind, 6)
    p.solid(lambda g: np.linalg.norm(np.maximum(np.abs(g - np.array([0, seat, .01])) - np.array([w * .43 - .03, .008, d * .42 - .03]), 0), axis=-1) - .026, (-w / 2, seat - .06, -d / 2), (w / 2, seat + .06, d / 2), .035, "4b3626", RUBBER)
    if h > .7:
        for k in range(3):
            box(p, w * .80, h * .09, .018, tone, kind, (0, seat + (h - seat) * (.34 + .24 * k), -d * (.385 + .03 * k)), rot(X, -.12), .005)
    return p


def swivel(seed, w, h, d):
    p = Piece(seed)
    for k in range(5):
        a = k * 1.2566; p.tube([(0, .09, 0), (math.cos(a) * w * .46, .05, math.sin(a) * d * .40)], .016, GREY, PAINT, 6); p.lathe([(0, .0), (.022, .006), (.022, .038), (0, .044)], DARK, RUBBER, 9, (math.cos(a) * w * .46, 0, math.sin(a) * d * .40))
    p.tube([(0, .06, 0), (0, h * .40, 0)], .024, STEEL, IRON, 9)
    pad = lambda c, e: (lambda g: np.linalg.norm(np.maximum(np.abs(g - np.array(c)) - np.array(e), 0), axis=-1) - .035)
    p.solid(pad((0, h * .44, .02), (w * .40, .012, d * .34)), (-w / 2, h * .36, -d / 2), (w / 2, h * .52, d / 2), .035, "4b3626", RUBBER); p.solid(pad((0, h * .80, -d * .40), (w * .36, h * .14, .008)), (-w / 2, h * .58, -d / 2 - .05), (w / 2, h * 1.02, -d * .28), .035, "4b3626", RUBBER)
    p.tube([(0, h * .42, -.05), (0, h * .46, -d * .46), (0, h * .74, -d * .46)], .014, STEEL, IRON, 7)
    return p


def barrier(seed, w, h, d):
    """A striped board on an A-frame with a dead lamp."""
    p = Piece(seed)
    for x in (-1, 1):
        for z in (-1, 1):
            p.bar((.045, h * .96, .03), STEEL, IRON, (x * w * .42, h * .46, z * d * .24), rot(X, -z * .11), .006)
    for y, H in ((h * .60, .24), (h * .28, .16)):
        box(p, w, H, .022, "b0a78e", PAINT, (0, y, d * .20), rot(Z, p.rng.normal() * .02), .004)
        for k in range(6):
            x = -w / 2 + (k + .5) * w / 6
            V = np.array([(x - .07, y + .005, 0), (x + .01, y + .005, 0), (x + .07, y + H - .005, 0), (x - .01, y + H - .005, 0)]) + (0, 0, d * .20 + .0125)
            p.add(V, [[0, 1, 2], [0, 2, 3]], V[:, :2], "a0482a", PAINT)
    p.lathe([(0, 0), (.05, 0), (.05, .05), (.085, .06), (.085, .10), (.05, .15), (0, .155)], "a06a2a", PAINT, 16, (w * .3, h * .60 + .24, d * .18))
    return p


def jersey_end(seed, w, h, d):
    """A length of road barrier, snapped off: rebar stands out of the break at +x."""
    p = Piece(seed)
    r = p.rng
    a = r.random(6) * 6
    def field(g):
        x, y, z = g[..., 0], g[..., 1], np.abs(g[..., 2])
        half = np.interp(y, [0, .08, .30, h], [d / 2, d / 2, d * .26, d * .15])
        cut = w / 2 - .10 - .10 * np.sin(y * 9 + a[0]) * np.sin(g[..., 2] * 11 + a[1]) - .05 * np.sin(y * 23 + a[2])
        return np.maximum(np.maximum(z - half, np.maximum(y - h, -y)), np.maximum(x - cut, -w / 2 - x)) + .008 * np.sin(x * 17 + a[3]) * np.sin(y * 19) * np.sin(z * 21)
    p.solid(field, (-w / 2 - .02, -.02, -d / 2 - .02), (w / 2 + .02, h + .02, d / 2 + .02), max(.045, w / 26), "8e887c", STONE)
    for k in range(5):
        y, z = r.uniform(.12, h * .9), r.uniform(-.1, .1); spike(p, (w / 2 - .24, y, z), (w / 2 + r.uniform(-.05, .0), y + r.normal() * .09, z + r.normal() * .08), .009)
    return p


def rebar(seed, w, h, d):
    p = Piece(seed)
    r = p.rng
    for k in range(22):
        y, z = r.uniform(.02, h * .55) , 0
        z = r.uniform(-1, 1) * d * .42 * math.sqrt(max(.05, 1 - (y / h) ** 2))
        t = np.linspace(-1, 1, 7); L = w / 2 * r.uniform(.82, 1.)
        p.tube(np.column_stack([t * L, y + .03 * np.sin(t * 2 + k) + (r.random() < .15) * .2 * np.maximum(t, 0) ** 2, z + .03 * np.sin(t * 3 + k * 2)]), .011, "6b4a35", IRON, 5)
    for x in (-.3, .28):
        a = np.linspace(0, 6.283, 17)[:-1]
        p.tube(np.column_stack([np.full(16, x * w), h * .30 + np.sin(a) * h * .33, np.cos(a) * d * .47]), .006, "4b3a30", IRON, 4, closed=True)
    return p


def camera(seed, w, h, d):
    """A newsman's film camera on a stub of tripod."""
    p = Piece(seed)
    for k in range(3):
        a = k * 2.094 + .5; p.tube([(0, h * .42, 0), (math.cos(a) * w * .45, 0, math.sin(a) * d * .45)], .012, "3b3733", PAINT, 6)
    p.lathe([(0, h * .40), (.05, h * .40), (.05, h * .47), (0, h * .47)], "3b3733", PAINT, 14)
    box(p, .13, h * .30, d * .62, "4a4c48", PAINT, (0, h * .47, -.01), None, .012)
    for z in (-.07, .09):
        p.lathe([(0, -.03), (.088, -.03), (.088, .03), (0, .03)], "3a3b38", PAINT, 22, (0, h * .86, z * .9), rot(Z, math.pi / 2))
    p.lathe([(0, 0), (.032, 0), (.032, .07), (.045, .075), (.045, .11), (.036, .11), (.030, .09), (0, .09)], DARK, RUBBER, 16, (0, h * .62, d * .28), rot(X, math.pi / 2)); p.tube([(.085, h * .68, -.10), (.11, h * .68, -.10)], .03, DARK, RUBBER, 10)
    return p


def radio(seed, w, h, d, tone="5b4630"):
    """A set with a grille, a dial and knobs."""
    p = Piece(seed)
    box(p, w, h * .96, d * .9, tone, PAINT, (0, .01, -.02), None, .025)
    box(p, w * .9, h * .78, .012, DARK, RUBBER, (0, h * .12, d * .43 - .02))
    for k in range(9):
        box(p, .008, h * .46, .014, STEEL, PAINT, (-w * .38 + k * w * .055, h * .36, d * .44 - .02))
    p.lathe([(0, .012), (h * .17, .010), (h * .19, 0)], "c8b98a", BONE, 22, (w * .22, h * .60, d * .44 - .02), rot(X, math.pi / 2)); box(p, .006, h * .15, .01, "7a2f24", PAINT, (w * .22, h * .60, d * .46 - .02), rot(Z, -.6))
    for x in (-.3, -.1, .1, .3):
        p.lathe([(0, .03), (.014, .028), (.017, 0)], "2a2622", RUBBER, 12, (x * w, h * .22, d * .44 - .02), rot(X, math.pi / 2))
    p.tube([(-w * .2, h * .97, 0), (-w * .12, h * 1.0, 0), (w * .12, h * 1.0, 0), (w * .2, h * .97, 0)], .007, STEEL, IRON, 6)
    return p


def typewriter(seed, w, h, d):
    p = Piece(seed)
    p.solid(lambda g: np.maximum(np.linalg.norm(np.maximum(np.abs(g - np.array([0, h * .32, 0])) - np.array([w * .36, h * .22, d * .38]), 0), axis=-1) - .03, (g[..., 1] - h * .28) * .85 + (g[..., 2] - .02) * .5 - .03), (-w / 2, 0, -d / 2), (w / 2, h, d / 2), .024, "2f3532", PAINT)
    p.tube([(-w * .49, h * .78, -d * .22), (w * .49, h * .78, -d * .22)], .028, DARK, RUBBER, 12); box(p, .22, .12, .002, "c8bea2", BONE, (0, h * .80, -d * .24), rot(X, -.3), .0005)
    for r0 in range(4):
        for k in range(10):
            p.lathe([(0, .008), (.009, .007), (.010, 0)], "b9ad8c", BONE, 7, (-.135 + k * .030 + r0 * .006, h * .22 + .030 * (3 - r0) * .7, d * .44 - .030 * (3 - r0)))
    return p


def phone(seed, w, h, d):
    p = Piece(seed)
    k = min(1., w / .22)
    p.solid(lambda g: np.maximum(np.maximum(np.abs(g[..., 0]) - .10 * k + (g[..., 1]) * .3, np.abs(g[..., 2]) - .10 * k + g[..., 1] * .25), np.maximum(g[..., 1] - .11 * k - .25 * (-g[..., 2]), -g[..., 1])), (-.12 * k, -.01, -.12 * k), (.12 * k, .16 * k, .12 * k), .014 * k, DARK, RUBBER)
    p.lathe([(0, .012), (.042 * k, .010), (.045 * k, 0)], "b9ad8c", BONE, 18, (0, .088 * k, .050 * k), rot(X, .42)); p.tube([(-.10 * k, .135 * k, -.03 * k), (-.06 * k, .165 * k, -.03 * k), (.06 * k, .165 * k, -.03 * k), (.10 * k, .135 * k, -.03 * k)], .015 * k, DARK, RUBBER, 8)
    if w > .3:
        box(p, w * .9, .03, d * .9, "5b4630", WOOD, (0, -.0, 0)); box(p, w * .8, h * .8, .05, "5b4630", WOOD, (0, .03, -d * .38), None, .01)
        for i in range(5):
            for j in range(3):
                p.lathe([(0, .012), (.011, .010), (.011, 0)], STEEL, IRON, 8, (-w * .3 + i * w * .15, .09 + j * h * .2, -d * .38 + .025), rot(X, math.pi / 2))
    return p


def lamp(seed, w, h, d):
    p = Piece(seed)
    p.lathe([(0, 0), (.075, 0), (.075, .012), (.02, .025), (.012, .03)], "3f5148", PAINT, 20); top = np.array([w * .18, h * .80, 0])
    p.tube([(0, .02, 0), (-w * .1, h * .45, 0), (w * .05, h * .84, 0), top], .008, "8a7440", PAINT, 7)
    p.lathe([(.020, .075), (.035, .06), (.085, -.02), (.080, -.02), (.03, .05)], "3f5148", PAINT, 20, top, rot(Z, -.35)); p.lathe([(0, .03), (.022, .01), (.022, -.01), (0, -.03)], "c8bea2", BONE, 10, top + (0, -.005, 0))
    return p


def generator(seed, w, h, d):
    p = Piece(seed)
    for z in (-1, 1):
        q = [(-w / 2 + .03, .04, z * (d / 2 - .03)), (-w / 2 + .03, h - .05, z * (d / 2 - .03)), (-w / 2 + .08, h - .015, z * (d / 2 - .03)), (w / 2 - .08, h - .015, z * (d / 2 - .03)), (w / 2 - .03, h - .05, z * (d / 2 - .03)), (w / 2 - .03, .04, z * (d / 2 - .03))]
        p.tube(q, .014, "7a2f24", PAINT, 8, closed=True)
    for x in (-w / 2 + .08, w / 2 - .08):
        p.tube([(x, h - .015, -d / 2 + .03), (x, h - .015, d / 2 - .03)], .014, "7a2f24", PAINT, 8); p.tube([(x, .04, -d / 2 + .03), (x, .04, d / 2 - .03)], .014, "7a2f24", PAINT, 8)
    box(p, w * .62, h * .30, d * .62, "b08a3c", PAINT, (-.02, h * .62, 0), None, .04); p.lathe([(0, .02), (.03, .018), (.032, 0)], DARK, RUBBER, 12, (0, h * .92, 0))
    p.lathe([(0, -.13), (.11, -.12), (.12, 0), (.11, .12), (0, .13)], GREY, IRON, 20, (-w * .18, h * .32, 0), rot(Z, math.pi / 2)); box(p, .20, .26, .22, "4b4742", IRON, (w * .20, .08, 0), None, .02)
    for k in range(6):
        box(p, .23, .008, .25, "6b665c", IRON, (w * .20, .12 + k * .032, 0), None, .002)
    box(p, .24, .17, .02, "3b3733", PAINT, (-w * .15, h * .30, d * .36)); 
    for x in (-.07, .0, .07):
        p.lathe([(0, .012), (.022, .010), (.024, 0)], "b9ad8c", BONE, 12, (-w * .15 + x, h * .48, d * .375), rot(X, math.pi / 2))
    p.tube([(w * .30, h * .30, -d * .2), (w * .42, h * .34, -d * .28), (w * .44, h * .55, -d * .28)], .020, "6b4a35", IRON, 8)
    return p


def burner(seed, w, h, d):
    p = Piece(seed)
    box(p, w * .9, h * .45, d * .9, "4d6a66", PAINT, (0, .03, 0), None, .02)
    for x in (-.38, .38):
        for z in (-.38, .38):
            p.tube([(x * w, 0, z * d), (x * w, .04, z * d)], .012, DARK, RUBBER, 6)
    for a in range(4):
        t = a * math.pi / 2 + .785; p.tube([(math.cos(t) * .05, h * .60, math.sin(t) * .05), (math.cos(t) * w * .42, h * .60, math.sin(t) * d * .42)], .007, "2f2b27", IRON, 5)
    p.lathe([(.02, 0), (.06, .0), (.065, .025), (.02, .03)], "3b3733", IRON, 18, (0, h * .50, 0)); p.lathe([(0, .0), (.11, .0), (.12, h * .32), (.115, h * .32), (.105, .01), (0, .01)], STEEL, PAINT, 22, (0, h * .62, 0), dent=.003)
    p.lathe([(0, .025), (.02, .022), (.022, 0)], DARK, RUBBER, 12, (0, h * .30, d * .45), rot(X, math.pi / 2))
    return p


def cart(seed, w, h, d, tone="7a2f24"):
    """Two trays on castors with a handle, things on the top one."""
    p = Piece(seed)
    r = p.rng
    for x in (-w / 2 + .06, w / 2 - .06):
        for z in (-d / 2 + .05, d / 2 - .05):
            p.tube([(x, .08, z), (x, h * .86, z)], .014, STEEL, IRON, 7); p.lathe([(0, -.018), (.045, -.016), (.045, .016), (0, .018)], DARK, RUBBER, 14, (x, .045, z), rot(X, math.pi / 2))
    for y in (h * .24, h * .78):
        box(p, w - .08, .018, d - .06, tone, PAINT, (0, y, 0), None, .004)
        for z in (-1, 1):
            box(p, w - .08, .07, .012, tone, PAINT, (0, y, z * (d / 2 - .035)), None, .004)
        for x in (-1, 1):
            box(p, .012, .07, d - .06, tone, PAINT, (x * (w / 2 - .045), y, 0), None, .004)
    p.tube([(w / 2 - .06, h * .84, -d / 2 + .05), (w / 2 - .01, h, -d / 2 + .09), (w / 2 - .01, h, d / 2 - .09), (w / 2 - .06, h * .84, d / 2 - .05)], .013, STEEL, IRON, 7)
    for k in range(6):
        x, z = r.uniform(-.32, .26) * w, r.uniform(-.28, .28) * d
        if k % 2:
            p.tube([(x, h * .81, z), (x + r.uniform(.08, .2), h * .81, z + r.uniform(-.08, .08))], .010, STEEL, IRON, 6)
        else:
            p.lathe([(0, 0), (.035, 0), (.035, .09), (.02, .11), (0, .11)], ["8a7f6a", "4d6a66", "7a3a2c"][k // 2], PAINT, 12, (x, h * .80, z))
    return p


def couch(seed, w, h, d):
    p = Piece(seed)
    pad = lambda c, e, k=.05: (lambda g: np.linalg.norm(np.maximum(np.abs(g - np.array(c)) - np.array(e) + k, 0), axis=-1) - k + .006 * np.sin(g[..., 0] * 13) * np.sin(g[..., 2] * 15 + g[..., 1] * 11))
    box(p, w - .1, .16, d - .15, "4b3626", WOOD, (0, .10, 0), None, .01)
    for i in range(3):
        x = (i - 1) * (w - .30) / 3
        p.solid(pad((x, h * .36, .06), ((w - .32) / 6, .10, d * .38)), (x - w / 6, h * .2, -d / 2), (x + w / 6, h * .52, d / 2), .05, "5e4a36", SACK); p.solid(pad((x, h * .68, -d * .34), ((w - .32) / 6, h * .27, .12)), (x - w / 6, h * .36, -d / 2), (x + w / 6, h, -d * .12), .05, "5e4a36", SACK)
    for s in (-1, 1):
        p.solid(pad((s * (w / 2 - .09), h * .34, 0), (.09, h * .28, d * .46), .07), (s * (w / 2 - .09) - .1, .02, -d / 2), (s * (w / 2 - .09) + .1, h * .66, d / 2), .05, "54422f", SACK)
        for z in (-1, 1):
            box(p, .06, .11, .06, "3a2a1c", WOOD, (s * (w / 2 - .12), 0, z * (d / 2 - .12)))
    return p


def ward(seed, w, h, d):
    """An iron hospital bed with a mattress, a pillow and a turned-back blanket. Head at -z."""
    p = Piece(seed)
    for z, H in ((-d / 2 + .04, h), (d / 2 - .04, h * .66)):
        p.tube([(-w / 2 + .04, 0, z), (-w / 2 + .04, H - .08, z), (-w / 2 + .11, H - .02, z), (w / 2 - .11, H - .02, z), (w / 2 - .04, H - .08, z), (w / 2 - .04, 0, z)], .020, ENAMEL, PAINT, 8)
        for x in np.linspace(-w / 2 + .18, w / 2 - .18, 6):
            p.tube([(x, h * .30, z), (x, H - .03, z)], .008, ENAMEL, PAINT, 5)
    for x in (-1, 1):
        box(p, .04, .06, d - .1, ENAMEL, PAINT, (x * (w / 2 - .05), h * .28, 0))
    soft = lambda c, e, k: (lambda g: np.linalg.norm(np.maximum(np.abs(g - np.array(c)) - np.array(e) + k, 0), axis=-1) - k + .008 * np.sin(g[..., 0] * 9 + g[..., 2] * 5) * np.sin(g[..., 2] * 8))
    p.solid(soft((0, h * .39, 0), (w / 2 - .07, .08, d / 2 - .08), .06), (-w / 2, h * .30, -d / 2), (w / 2, h * .50, d / 2), .06, "a89d84", SACK); p.solid(soft((0, h * .49, -d * .36), (w * .30, .055, .17), .05), (-w / 2, h * .40, -d / 2), (w / 2, h * .58, -d * .2), .04, "bdb296", SACK)
    p.solid(soft((0, h * .435, d * .16), (w / 2 - .03, .065, d * .31), .05), (-w / 2, h * .34, -d * .2), (w / 2, h * .54, d / 2), .06, "5d5a48", SACK)
    return p


def bowl(seed, w, h):
    p = Piece(seed); R = w / 2
    p.lathe([(0, .004), (R * .5, 0), (R * .55, .01), (R * .95, h * .9), (R, h), (R * .93, h), (R * .5, .02), (0, .018)], ENAMEL, PAINT, 24, dent=.002)
    return p


def cup(seed, w, h, d):
    p = Piece(seed); R = min(w, d) * .44
    p.lathe([(0, 0), (R * .8, 0), (R, h * .1), (R, h), (R * .9, h), (R * .88, h * .2), (0, h * .18)], ENAMEL, PAINT, 18); p.tube([(0, h * .8, R), (0, h * .75, R * 1.5), (0, h * .35, R * 1.5), (0, h * .25, R)], .006, ENAMEL, PAINT, 6)
    return p


def board(seed, w, h, d):
    """A circuit panel: coils, valves, wire."""
    p = Piece(seed)
    r = p.rng
    box(p, w, .012, d, "4a3a26", PAINT, (0, 0, 0), None, .003)
    for k in range(5):
        x, z = r.uniform(-.38, .38) * w, r.uniform(-.38, .38) * d
        p.lathe([(0, 0), (.022, 0), (.020, h * .6), (.012, h * .9), (0, h * .95)], "9a9284", BONE, 10, (x, .010, z))
    for k in range(6):
        box(p, r.uniform(.03, .08), .02, .03, ["7a3a2c", "8a7440", "2a2622"][k % 3], PAINT, (r.uniform(-.38, .38) * w, .01, r.uniform(-.38, .38) * d), rot(Y, r.choice([0, 1.57])), .003)
    for k in range(5):
        a, b = r.uniform(-.42, .42, 2) * w, r.uniform(-.42, .42, 2) * w; p.tube([(a[0], .012, a[1]), ((a[0] + b[0]) / 2, h * .6, (a[1] + b[1]) / 2), (b[0], .012, b[1])], .004, ["7a2f24", "2a2622", "51603c"][k % 3], RUBBER, 4)
    return p


def mat(seed, w, d):
    p = Piece(seed)
    u, v = np.meshgrid(np.linspace(-1, 1, 13), np.linspace(-1, 1, 13))
    V = np.column_stack([(u * w / 2).ravel(), (.010 + .006 * np.sin(u * 5 + v * 3) + .03 * np.maximum(0, u + v - 1.7)).ravel(), (v * d / 2).ravel()])
    p.add(V, [[j * 13 + i + t for t in tri] for j in range(12) for i in range(12) for tri in ((0, 14, 1), (0, 13, 14))], V[:, [0, 2]], "5e4634", SACK)
    return p


def casings(seed, w, h, d):
    p = Piece(seed)
    r = p.rng
    for x, z, n in ((-.42, -.8, 4), (.42, -.75, 4), (-.4, .05, 3), (.42, .1, 4), (.0, .85, 2)):
        for i in range(n):
            tyre(p, (x + r.normal() * .03, .12 + i * .235, z + r.normal() * .03), rot(X, r.normal() * .04) @ rot(Y, r.random() * 6), .40, .22)
    return p


def bin_(seed, w, h, d, tone="4d5a4a"):
    """An open steel skip of parts."""
    p = Piece(seed)
    r = p.rng
    for z in (-1, 1):
        box(p, w - .1, h * .72, .03, tone, PAINT, (0, .14, z * (d / 2 - .03)), rot(X, z * .05), .006)
        for x in np.linspace(-.42, .42, 5) * w:
            box(p, .07, h * .74, .05, tone, PAINT, (x, .13, z * (d / 2 - .0)), rot(X, z * .05), .008)
    for x in (-1, 1):
        box(p, .03, h * .72, d - .08, tone, PAINT, (x * (w / 2 - .05), .14, 0), rot(Z, -x * .05), .006)
        box(p, .16, .14, d * .9, "3b3733", IRON, (x * w * .3, 0, 0))
    box(p, w - .15, .03, d - .1, tone, PAINT, (0, .14, 0))
    for k in range(26):
        x, z = r.uniform(-.40, .40) * w, r.uniform(-.36, .36) * d; y = h * r.uniform(.45, .78)
        q = rot(X, r.random() * 3) @ rot(Z, r.random() * 3)
        if k % 4 == 0:
            p.tube([np.array([x, y, z]) - q @ (0, .5, 0), np.array([x, y, z]) + q @ (0, .5, 0)], r.uniform(.02, .05), "6b4a35", IRON, 7)
        elif k % 4 == 1:
            p.lathe([(.05, -.03), (.2, -.03), (.2, .03), (.05, .03)], "4b4742", IRON, 16, (x, y, z), q)
        else:
            p.bar((r.uniform(.15, .5), r.uniform(.1, .3), .04), ["6b4a35", "7d4a2c", "59665f"][k % 3], PAINT, (x, y, z), q, .01)
    return p


def relay(seed, w, h, d):
    p = case(seed, w, h, d, "5a5f5c")
    for k in range(6):
        p.lathe([(0, .02), (.016, .018), (.018, 0)], ["a08a3c", "7a2f24", "4d6a66"][k % 3], PAINT, 10, (-w * .3 + (k % 3) * w * .16, h * (.50 if k < 3 else .62), d / 2 - .012), rot(X, math.pi / 2))
    return p


def car(seed, L, H, W, kind="coupe", along="x"):
    """A dead car, nose to +x: paint gone to primer, glass out, sat on its rims. kind: coupe, wagon or truck."""
    p = Piece(seed)
    q = Piece(seed)
    tone = ["7d8a80", "8a5a3a", "6b6f70", "93876a"][seed % 4]
    a, b = L / 2, W / 2 * .92
    top = H
    belt = H * .62
    roof = {"coupe": (-.20, .14), "wagon": (-.46, .14), "truck": (.02, .24)}[kind]
    def shell(g):
        x, y, z = g[..., 0], g[..., 1], np.abs(g[..., 2])
        wide = b - .06 * np.clip(np.abs(x) / a, 0, 1) ** 3 * 2 - .30 * np.clip((y - belt) / (top - belt), 0, 1) * .6
        deck = np.interp(x / a, [-1, -.94, -.5, .3, .92, 1], [belt * .80, belt * .98, belt * 1.02, belt, belt * .90, belt * .70])
        low = np.interp(x / a, [-1, -.8, .8, 1], [.36, .22, .22, .34])
        e = np.stack([z - wide + .07, np.maximum(y - deck, low - y) + .07, np.abs(x) - a + .07], -1)
        d = np.linalg.norm(np.maximum(e, 0), axis=-1) + np.minimum(e.max(-1), 0) - .07
        t = np.clip((y - belt) / (top - belt), 0, 1)
        r0, r1 = roof[0] * L, roof[1] * L
        c = np.stack([z - (b - .10 - .16 * t), y - top, x - (r1 + .30 * (1 - t)), (r0 - (.34 if kind == "coupe" else .10) * (1 - t)) - x, belt - .1 - y], -1).max(-1)
        d = blend(d, c, .05)
        for w in (.31, -.31):
            d = carve(d, np.maximum(np.hypot(y - .33, x - w * L) - .44, (b - .34) - z), .02)
        win = np.maximum(np.abs(y - (belt + top) / 2) - (top - belt) * .30, np.maximum(x - (r1 + .12 - .25 * t), (r0 + .12) - x))
        d = carve(d, np.maximum(win, (b - .36) - z), .015)
        d = carve(d, np.maximum(np.maximum(z - (b - .30), np.abs(y - (belt + top) / 2) - (top - belt) * .30), r1 - .15 - x), .015)
        if kind != "truck":
            d = carve(d, np.maximum(np.maximum(z - (b - .30), np.abs(y - (belt + top) / 2) - (top - belt) * .30), x - r0 - .15), .015)
        d = carve(d, np.maximum(np.maximum(z - (b - .22), np.abs(x - (r0 + r1) / 2) - (r1 - r0) / 2 + .10), np.abs(y - belt * .95) - belt * .50), .01)
        if kind == "truck":
            d = carve(d, np.maximum(np.maximum(z - b + .10, np.abs(x + .27 * L) - .21 * L), .55 - y), .01)
        return d + .006 * np.sin(x * 3.7 + seed) * np.sin(y * 7 + z * 5)
    q.solid(shell, (-a - .05, .1, -W / 2 - .05), (a + .05, H + .05, W / 2 + .05), .062, tone, PAINT)
    for s in (-1, 1):
        for w in (.31, -.31):
            tyre(q, (w * L, .33, s * (b - .12)), rot(X, s * math.pi / 2), .33, .20); q.lathe([(0, .0), (.10, .03), (.17, .01), (.19, .04)], "4b3a30", IRON, 18, (w * L, .33, s * (b - .05)), rot(X, s * math.pi / 2))
        q.lathe([(0, .02), (.07, .015), (.085, 0), (.085, -.03)], "b9b5a3", BONE, 16, (a - .05, belt * .72, s * b * .72), rot(Z, -math.pi / 2))
        q.tube([(a - .02, .40, s * b * .2), (a - .03, .40, s * b * .9), (a - .25, .42, s * (b + .01))], .055, STEEL, PAINT, 8); q.tube([(-a + .02, .42, s * b * .2), (-a + .03, .42, s * b * .9), (-a + .25, .44, s * (b + .01))], .055, STEEL, PAINT, 8)
    for k in range(7):
        box(q, .03, .012, b * 1.1, STEEL, PAINT, (a - .06, belt * .50 + k * .035, 0))
    for z in (-.35, .35):
        x = (roof[0] + roof[1]) / 2 * L + .15
        box(q, .5, .16, .55, "4b3626", SACK, (x, .42, z), None, .05); box(q, .14, .60, .55, "4b3626", SACK, (x - .28, .48, z), rot(Z, .15), .05)
    p.put(q, (0, 0, 0), None if along == "x" else rot(Y, -math.pi / 2))
    return p


def forklift(seed, w, h, d):
    """Forks to +z."""
    p = Piece(seed)
    Yel = "a8812e"
    p.solid(lambda g: np.linalg.norm(np.maximum(np.abs(g - np.array([0, .62, -d * .18])) - np.array([w * .40 - .08, .34 - .08, d * .27 - .08]), 0), axis=-1) - .08, (-w / 2, .15, -d / 2), (w / 2, 1.05, d * .15), .06, Yel, PAINT); box(p, w * .8, .62, .42, "3b3733", PAINT, (0, .25, -d * .44), None, .10)
    for s in (-1, 1):
        tyre(p, (s * w * .42, .32, d * .10), rot(Z, math.pi / 2), .32, .22); tyre(p, (s * w * .40, .25, -d * .34), rot(Z, math.pi / 2), .25, .18)
        p.tube([(s * w * .38, .9, -d * .36), (s * w * .36, h - .06, -d * .26), (s * w * .36, h - .06, d * .06), (s * w * .38, .8, d * .12)], .030, Yel, PAINT, 7)
        box(p, .09, h * .94, .08, "3b3733", PAINT, (s * w * .26, .06, d * .17), None, .01); box(p, .11, .05, d * .33, "4b4742", IRON, (s * w * .18, .10, d * .335), None, .012); box(p, .11, .55, .05, "4b4742", IRON, (s * w * .18, .10, d * .19), None, .012)
    for z in np.linspace(-.25, .05, 6) * d:
        p.tube([(-w * .36, h - .06, z), (w * .36, h - .06, z)], .016, Yel, PAINT, 6)
    for y in (.5, 1.2, h - .1):
        box(p, w * .6, .08, .05, "3b3733", PAINT, (0, y, d * .18))
    box(p, .5, .12, .45, "2a2622", RUBBER, (0, .98, -d * .16), None, .04); box(p, .5, .5, .10, "2a2622", RUBBER, (0, 1.02, -d * .23), None, .04)
    return p


def rings(seed, w, h, d):
    p = Piece(seed); tyre(p, (0, w / 2, 0), rot(X, math.pi / 2), w / 2, d); p.lathe([(0, .0), (.05, .02), (w * .28, -.02)], "4b3a30", IRON, 16, (0, w / 2, 0), rot(X, math.pi / 2)); return p


def engine(seed, w, h, d):
    """The block on a pallet, in its own oil."""
    p = Piece(seed)
    for z in (-.3, 0, .3):
        box(p, w, .03, .12, "6b563a", WOOD, (0, .10, z * d), None, .004)
    for x in (-.4, 0, .4):
        box(p, .09, .09, d * .9, "6b563a", WOOD, (x * w, 0, 0), None, .006)
    q = Piece(seed); motor(q, (0, 0, 0)); p.put(q, (0, .36, 0), rot(Y, .2) @ rot(Z, .05), min(1., (h - .2) / .85))
    return p


def parts_sign(seed, w, h, d):
    """Brass's board: a sheet on an angle frame, hung from two brackets, a cog and a spanner at the end."""
    p = Piece(seed)
    box(p, w - .08, h - .25, .03, "3f5148", PAINT, (0, .05, 0), None, .006)
    for y in (.0, h - .24):
        box(p, w, .07, .07, "4b3a30", IRON, (0, y, 0), None, .008)
    for x in (-1, 1):
        box(p, .07, h - .17, .07, "4b3a30", IRON, (x * (w / 2 - .035), 0, 0), None, .008)
        p.tube([(x * w * .36, h - .2, 0), (x * w * .36, h - .02, 0), (x * w * .36, h - .02, -d * .45)], .022, "4b3a30", IRON, 7)
    for q in (np.eye(3),):
        words(p, "BRASS", h * .27, .018, "b98a3c", PAINT, q @ np.array([-w * .13, h * .46, .018]), q)
        words(p, "PARTS & SCRAP", h * .11, .014, "b9ad8c", PAINT, q @ np.array([-w * .13, h * .20, .018]), q)
        at = q @ np.array([w * .36, h * .46, .03])
        p.lathe([(.14, .0), (.14, .03), (.34, .03), (.34, 0)], "b98a3c", PAINT, 24, at, q @ rot(X, math.pi / 2))
        for k in range(8):
            a = k * math.pi / 4
            p.bar((.12, .10, .03), "b98a3c", PAINT, at + q @ np.array([math.cos(a) * .37, math.sin(a) * .37, .015]), q @ rot(Z, a - math.pi / 2), .004)
    return p


# ---- the exchange and the roadside at Waco

def container(seed, w, h, d, tone="6f3f2c"):
    """A freight box lying along z: corrugated sides, corner posts, doors with their bars at +z."""
    p = Piece(seed)
    r = p.rng
    a, b = w / 2, d / 2
    n = int(d / .28)
    for s in (-1, 1):
        V, F, T = [], [], []
        for i in range(n * 4 + 1):
            z = -b + .1 + (d - .2) * i / (n * 4); x = s * (a - .03 - (.045 if i % 4 in (1, 2) else 0))
            for y in (.14, h - .12):
                V.append([x, y, z]); T.append([y, z])
        for i in range(n * 4):
            k = i * 2; F += [[k, k + 1, k + 3], [k, k + 3, k + 2]]
        p.add(V, F, T, tone, PAINT)
        for y in (.0, h - .13):
            box(p, .09, .13, d, tone, PAINT, (s * (a - .045), y, 0), None, .01)
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(p, .14, h, .14, tone, PAINT, (sx * (a - .07), 0, sz * (b - .07)), None, .012)
            for y in (0, h - .12):
                box(p, .17, .12, .17, "4b3a30", IRON, (sx * (a - .085), y, sz * (b - .085)), None, .01)
    box(p, w - .1, .05, d - .1, tone, PAINT, (0, h - .07, 0)); box(p, w - .1, .08, d - .1, "3b3027", WOOD, (0, .06, 0))
    for z in (-b + .05, b - .06):
        box(p, w - .24, h - .24, .04, tone, PAINT, (0, .12, z))
    for y in (0, h - .12):
        box(p, w, .12, .10, tone, PAINT, (0, y, b - .05), None, .01)
    for x in (-.32, -.13, .13, .32):
        x *= w
        p.tube([(x, .10, b - .018), (x, h - .10, b - .018)], .016, STEEL, IRON, 7)
        for y in (.25, .5, .78):
            box(p, .09, .05, .03, STEEL, IRON, (x, y * h, b - .03), None, .004)
        box(p, .05, .05, .02, STEEL, IRON, (x + .05, h * .38, b - .012)); p.tube([(x, h * .40, b - .012), (x + .22 * (1 if x < 0 else -1), h * .40, b - .010)], .011, STEEL, IRON, 5)
    box(p, .012, h - .26, .012, "1a1816", RUBBER, (0, .13, b - .036))
    return p


def railcar(seed, w, h, d):
    """A passenger coach off its wheels' last mile, along z: fluted sides, a clerestory, glass out, one end torn."""
    p = Piece(seed)
    r = p.rng
    a, b = w / 2 - .12, d / 2 - .25
    floor, sill, head, eave = 1.15, 2.05, 3.0, 3.35
    G, C = "49594d", "a39c86"
    nw = 11
    step = (2 * b - 2.4) / nw
    for s in (-1, 1):
        x = s * a
        box(p, .07, sill - floor, 2 * b, G, PAINT, (x, floor, 0), None, .01); box(p, .07, eave - head, 2 * b, G, PAINT, (x, head, 0), None, .01)
        for k in range(7):
            p.tube([(x + s * .035, floor + .10 + k * .11, -b + .1), (x + s * .035, floor + .10 + k * .11, b - .1)], .018, G, PAINT, 5)
        box(p, .05, .10, 2 * b, C, PAINT, (x + s * .025, sill - .05, 0), None, .01)
        for i in range(nw + 1):
            z = -b + 1.2 + i * step
            box(p, .08, head - sill, .34 if i % 3 else .6, G, PAINT, (x, sill, z), None, .01)
            if i < nw:
                m = z + step / 2
                if r.random() < .30:
                    box(p, .03, .62 + r.random() * .3, step - .3, "6b563a", WOOD, (x + s * .05, sill + .02, m), rot(X, r.normal() * .05))
                elif r.random() < .5:
                    q = np.array([[x, sill, m - .3], [x, sill, m + .5], [x, sill + .45, m + .4], [x, sill + .1, m - .1]]); p.add(q, [[0, 1, 2], [0, 2, 3]], q[:, [2, 1]], "6a7a76", PAINT)
        box(p, .09, head - sill, 1.2, G, PAINT, (x, sill, s * (b - .6)), None, .01)
    box(p, 2 * a, .16, 2 * b, "3b3027", WOOD, (0, floor - .1, 0)); box(p, 2 * a - .1, sill, .03, "15130f", RUBBER, (0, floor + .05, 0)); box(p, .5, .42, 2 * b - .4, "3b3430", IRON, (0, floor - .5, 0), None, .03)
    # roof: rolled sides and a raised middle
    prof = [(-a - .05, eave - .02), (-a + .02, eave + .18), (-a + .30, eave + .46), (-.72, eave + .66), (-.70, eave + .98), (-.45, eave + 1.10), (.45, eave + 1.10), (.70, eave + .98), (.72, eave + .66), (a - .30, eave + .46), (a - .02, eave + .18), (a + .05, eave - .02)]
    for (x0, y0), (x1, y1) in zip(prof[:-1], prof[1:]):
        m = 24
        V, F, T = [], [], []
        for i in range(m + 1):
            z = -b - .1 + (2 * b + .2) * i / m
            e = .0 if i not in (0, m) else r.normal() * .03
            V += [[x0, min(y0 + e, h), z], [x1, min(y1 + e, h), z]]; T += [[z, 0], [z, math.hypot(x1 - x0, y1 - y0)]]
        for i in range(m):
            if r.random() < .05:
                continue
            k = i * 2; F += [[k, k + 1, k + 3], [k, k + 3, k + 2]]
        p.add(V, F, T, "5a5148", PAINT)
    for i in range(9):
        box(p, .36, .10, .36, "4b4742", IRON, (0, min(eave + 1.06, h - .12), -b + 1.4 + i * 2.2), None, .03)
    # ends: bulkhead, door, buffers, a folded gangway
    for s in (-1, 1):
        z = s * b
        for x0 in (-1, 1):
            box(p, a - .5, eave - floor, .07, G, PAINT, (x0 * (a + .5) / 2, floor, z), None, .01)
        box(p, 1.0, .45, .07, G, PAINT, (0, eave - .45, z)); box(p, 2 * a - .25, .24, .05, G, PAINT, (0, eave, z - s * .02)); box(p, 2 * a - .95, .46, .05, G, PAINT, (0, eave + .2, z - s * .02)); box(p, 1.3, 1.02, .05, G, PAINT, (0, eave, z - s * .02))
        for x0 in (-.56, .56):
            box(p, .14, eave - floor - .2, .16, "1f1c19", RUBBER, (x0, floor, z + s * .06), None, .03)
        box(p, .4, .3, .25, "3b3430", IRON, (0, floor - .42, z + s * .10), None, .03)
        for x0 in (-1, 1):
            for k in range(3):
                box(p, .6, .05, .26, "4b3a30", IRON, (x0 * (a - .35), .35 + k * .30, s * (b - .25 - k * .05)))
            for x1 in (-.3, .3):
                box(p, .03, .85, .05, "4b3a30", IRON, (x0 * (a - .35) + x1, .33, s * (b - .30)))
    # trucks
    for z0 in (-b * .68, b * .68):
        for sx in (-1, 1):
            box(p, .12, .34, 2.7, "3b3430", IRON, (sx * .86, .36, z0), None, .04)
            for z in (-.95, .95):
                p.lathe([(0, -.07), (.40, -.07), (.43, -.02), (.50, .02), (.50, .05), (.38, .05), (.34, .02), (0, .03)], "4b3a30", IRON, 24, (sx * .74, .50, z0 + z), rot(Z, sx * math.pi / 2))
                box(p, .14, .26, .26, "4b4742", IRON, (sx * .93, .38, z0 + z), None, .04)
            for z in (-.25, .25):
                for k in range(5):
                    p.lathe([(.07, 0), (.10, .025), (.07, .05)], "4b4742", IRON, 10, (sx * .88, .40 + k * .07, z0 + z))
        for z in (-.95, .95):
            p.tube([(-.74, .50, z0 + z), (.74, .50, z0 + z)], .06, "4b3a30", IRON, 8)
    for z0, L in ((-1.6, 1.6), (1.4, 2.2)):
        box(p, 1.5, .5, L, "3b3430", PAINT, (0, .45, z0), None, .05)
    return p


def cooler(seed, w, h, d, tone="7a2f24"):
    """An upright drinks cooler with its shelves behind a frame, the same on both wide sides."""
    p = Piece(seed)
    box(p, w, .16, d - .04, "3b3733", PAINT, (0, 0, 0)); box(p, w, .34, d, tone, PAINT, (0, h - .34, 0), None, .03)
    for s in (-1, 1):
        box(p, .07, h - .5, d - .02, tone, PAINT, (s * (w / 2 - .035), .16, 0), None, .01)
        for x in (-1, 1):
            box(p, .05, h - .52, .03, STEEL, PAINT, (x * (w / 2 - .09), .17, s * (d / 2 - .02)))
        box(p, w - .2, .05, .03, STEEL, PAINT, (0, .17, s * (d / 2 - .02))); box(p, w - .2, .05, .03, STEEL, PAINT, (0, h - .39, s * (d / 2 - .02)))
        words(p, "COLD", .17, .008, ENAMEL, PAINT, (0, h - .17, s * d / 2), rot(Y, 0 if s > 0 else math.pi))
    for k in range(5):
        y = .18 + k * .30; box(p, w - .15, .018, d - .12, STEEL, IRON, (0, y, 0))
        for i in range(7):
            if p.rng.random() < .55:
                p.put(bottle(k * 9 + i, .08, .24, ["6d8a86", "7a3a2c", "8a8f86"][i % 3], PAINT, .34), (-w * .36 + i * w * .12, y + .018, p.rng.uniform(-.1, .1)))
    return p


def rack(seed, w, h, d):
    """A turning wire stand, half its stock gone."""
    p = Piece(seed)
    for k in range(3):
        a = k * 2.094
        p.tube([(0, .10, 0), (math.cos(a) * w * .47, .02, math.sin(a) * w * .47)], .013, STEEL, IRON, 6)
    p.tube([(0, .06, 0), (0, h, 0)], .016, STEEL, IRON, 8)
    for k in range(4):
        y = .30 + k * .32
        for q in range(4):
            a = q * math.pi / 2; t = rot(Y, -a); o = np.array([0, y, 0])
            for z in (w * .18, w * .46):
                p.tube([o + t @ np.array([-.13, 0, z]), o + t @ np.array([.13, 0, z])], .004, STEEL, IRON, 4)
            for x in (-.13, 0, .13):
                p.tube([o + t @ np.array([x, .15, w * .17]), o + t @ np.array([x, 0, w * .18]), o + t @ np.array([x, 0, w * .46]), o + t @ np.array([x, .07, w * .48])], .004, STEEL, IRON, 4)
            if p.rng.random() < .6:
                box(p, .20, .19, .035, ["8a7f6a", "6f3f2c", "59665f"][(k + q) % 3], BONE, o + t @ np.array([0, .006, w * .30]), t @ rot(X, -.12))
    return p


def register(seed, w, h, d):
    """A brass till: curved front, rows of keys, a glass box of numbers, its drawer a little open. Faces +z."""
    p = Piece(seed)
    B = "6e5a30"
    box(p, w, .15, d * .92, B, PAINT, (0, 0, -.02), None, .015); box(p, w * .9, .10, .05, "8a7440", PAINT, (0, .025, d / 2 - .04)); p.lathe([(0, .02), (.02, .01), (.022, 0)], STEEL, IRON, 10, (0, .075, d / 2 - .02), rot(X, math.pi / 2))
    p.solid(lambda g: np.maximum(np.maximum(np.abs(g[..., 0]) - w * .44, np.hypot(g[..., 1] - .15, g[..., 2] + d * .30) - d * .58), np.maximum(.15 - g[..., 1], -d * .40 - g[..., 2])), (-w / 2, .12, -d / 2), (w / 2, h, d / 2), .022, B, PAINT)
    box(p, w * .8, .14, .16, B, PAINT, (0, h - .16, -d * .26), None, .02); box(p, w * .7, .09, .01, "1a1816", RUBBER, (0, h - .135, -d * .26 + .08)); box(p, .07, .07, .012, ENAMEL, BONE, (-.06, h - .125, -d * .26 + .085)); box(p, .07, .07, .012, ENAMEL, BONE, (.04, h - .125, -d * .26 + .085))
    for i in range(6):
        for j in range(5):
            a = .55 + j * .17; c = np.array([(i - 2.5) * w * .12, .15 + math.sin(a) * d * .58, -d * .30 + math.cos(a) * d * .58]); u = np.array([0, math.sin(a), math.cos(a)])
            p.tube([c, c + u * .03], .005, STEEL, IRON, 5); p.lathe([(0, .008), (.014, .006), (.014, 0), (0, 0)], ENAMEL, BONE, 10, c + u * .03, rot(X, math.pi / 2 - a))
    p.tube([(w * .46, .25, .0), (w * .49, .25, .0), (w * .49, .42, .08)], .010, STEEL, IRON, 6)
    return p


def hand_truck(seed, w, h, d):
    """Leaning back a little, plate to +z."""
    p = Piece(seed)
    t = lambda x, y, z: (x, y, z - .04 - y * .16)
    for s in (-1, 1):
        p.tube([t(s * w * .30, .06, d * .22), t(s * w * .30, h * .80, d * .22), t(s * w * .28, h - .04, d * .10), t(s * w * .14, h, d * .02)], .017, "7a2f24", PAINT, 7); tyre(p, (s * w * .40, .13, -d * .22), rot(Z, math.pi / 2), .13, .07)
    p.tube([t(-w * .14, h, d * .02), t(w * .14, h, d * .02)], .017, "7a2f24", PAINT, 7)
    for y in (.12, .38, .62, .80):
        p.tube([t(-w * .30, h * y, d * .22), t(0, h * y, d * .18), t(w * .30, h * y, d * .22)], .012, "7a2f24", PAINT, 6)
    box(p, w * .76, .012, d * .36, "4b4742", IRON, (0, .02, d * .30)); p.tube([(-w * .40, .13, -d * .22), (w * .40, .13, -d * .22)], .012, STEEL, IRON, 6)
    for s in (-1, 1):
        p.tube([(s * w * .30, .13, -d * .22), t(s * w * .30, h * .3, d * .22)], .012, "7a2f24", PAINT, 6)
    return p


def skid_loader(seed, w, h, d):
    """A small bucket loader, arms along its sides, bucket to +z."""
    p = Piece(seed)
    Yel = "a8812e"
    box(p, w * .56, .62, d * .58, Yel, PAINT, (0, .28, -d * .16), None, .06); box(p, w * .56, .55, d * .22, "3b3733", PAINT, (0, .80, -d * .33), None, .05)
    for s in (-1, 1):
        for z in (-d * .30, d * .02):
            tyre(p, (s * w * .39, .37, z), rot(Z, math.pi / 2), .37, .25); p.lathe([(0, .02), (.10, .02), (.16, .0), (.18, .03)], Yel, PAINT, 14, (s * (w * .39 + .05), .37, z), rot(Z, -s * math.pi / 2))
        p.tube([(s * w * .33, 1.25, -d * .44), (s * w * .33, 1.22, d * .02), (s * w * .33, .80, d * .22), (s * w * .33, .30, d * .30)], .065, Yel, PAINT, 8); p.tube([(s * w * .30, .75, -d * .30), (s * w * .32, 1.15, -d * .08)], .035, STEEL, IRON, 8)
        box(p, .10, .60, .30, Yel, PAINT, (s * w * .32, .75, -d * .44), None, .03)
        for z0, z1 in ((-d * .20, -d * .18), (d * .10, d * .06)):
            p.tube([(s * w * .25, .9, z0), (s * w * .25, h - .05, z1)], .030, "3b3733", PAINT, 7)
        for k in range(5):
            p.tube([(s * w * .25, 1.15, -d * .15 + k * .15), (s * w * .25, h - .1, -d * .15 + k * .15)], .008, "3b3733", IRON, 4)
    box(p, w * .56, .05, d * .30, "3b3733", PAINT, (0, h - .05, -d * .06), None, .015); box(p, .48, .12, .45, "2a2622", RUBBER, (0, .95, -d * .10), None, .04); box(p, .48, .5, .1, "2a2622", RUBBER, (0, 1.0, -d * .18), None, .04)
    n = 9
    q = [(.60, .26), (.45, .24), (.12, .27), (.03, .33), (.03, .49)]
    for (y0, z0), (y1, z1) in zip(q[:-1], q[1:]):
        v = np.array([[-w / 2, y0, z0 * d], [w / 2, y0, z0 * d], [w / 2, y1, z1 * d], [-w / 2, y1, z1 * d]]); p.add(v, [[0, 1, 2], [0, 2, 3]], v[:, [0, 1]] + v[:, [2, 2]], "4b4742", IRON)
    for s in (-1, 1):
        v = np.array([[s * w / 2, y, z * d] for y, z in q]); p.add(v, [[0, i, i + 1] for i in range(1, 4)], v[:, [2, 1]], "4b4742", IRON)
    for k in range(n):
        box(p, .07, .03, .14, "4b4742", IRON, (-w * .45 + k * w * .9 / (n - 1), .02, d * .455), None, .008)
    return p


def bumper(seed, w, h, d):
    """A car's front bar, off the car and propped on a block, along z."""
    p = Piece(seed)
    p.tube([(w * .10, h * .30, -d * .48), (-w * .22, h * .32, -d * .40), (-w * .30, h * .36, 0), (-w * .22, h * .32, d * .40), (w * .10, h * .30, d * .48)], .11, STEEL, PAINT, 10)
    for s in (-1, 1):
        box(p, .10, h * .55, .08, STEEL, IRON, (-w * .05, .10, s * d * .22))
    box(p, .05, h * .42, d * .55, "3b3733", PAINT, (-w * .14, h * .48, 0), rot(X, .05))
    for k in range(6):
        box(p, .03, .02, d * .52, STEEL, PAINT, (-w * .18, h * .50 + k * .05, 0), rot(X, .05))
    crate_ = crate(seed + 1, .42, h * .26, .42); p.put(crate_, (w * .05, 0, -d * .18)); p.put(crate_, (w * .05, 0, d * .22))
    return p


def car_seat(seed, w, h, d):
    """A front seat out of something, its springs showing."""
    p = Piece(seed)
    L = "4b3626"
    box(p, w * .78, .05, d * .66, "4b4742", IRON, (0, .0, .04)); box(p, w * .76, .20, d * .68, L, SACK, (0, .05, .05), None, .07)
    box(p, w * .74, h - .24, .16, L, SACK, (0, .18, -d * .22), rot(X, -.22), .06)
    for i in range(5):
        x = (i - 2) * w * .13; a = np.linspace(0, 12, 26); p.tube(np.column_stack([x + .025 * np.cos(a), .20 + a * .008, .10 + .025 * np.sin(a)]), .004, STEEL, IRON, 4)
    return p


def sized(w, h, d):
    return "%dx%dx%d" % tuple(round(v * 100) for v in (w, h, d))


THINGS = [
    (papers, (.43, .0, .30)), (crate, (.60, .60, .60)), (jerry, (.26, .86, .57)), (jerry, (.35, .46, .17), dict(tone=DRAB)), (cabinet, (.62, .87, .90), dict(rows=2)), (case, (.85, .70, .65)), (case, (.40, .35, .29), dict(tone="7a2f24")), (case, (.53, .10, .35), dict(tone=ENAMEL)),
    (case, (.55, .40, .30), dict(tone=ENAMEL)), (case, (.76, .34, .48)), (crate, (1.09, .82, 1.56)), (crate, (.64, .36, .42)), (relay, (.65, .70, .55)), (radio, (.57, .43, .41)), (radio, (.45, .30, .28), dict(tone=DRAB)), (radio, (.22, .28, .20), dict(tone="3b3733")),
    (desk, (2.07, .88, 1.06)), (desk, (1.40, .76, .70)), (desk, (2.0, .79, .95), dict(tone=GREY, kind=PAINT)), (desk, (.99, .86, 1.46), dict(drawers=False)), (desk, (.99, .86, 1.95), dict(drawers=False)), (desk, (1.0, 1.0, 2.0), dict(drawers=False, tone="7a6444")), (desk, (.99, 1.50, .69), dict(drawers=False, tone=ENAMEL, kind=PAINT)),
    (engine, (.73, 1.08, .98)), (board, (.40, .08, .40)), (generator, (.82, .58, .56)), (burner, (.40, .23, .41)), (carton, (.42, .36, .49)), (carton, (.62, .40, .68)), (carton, (.41, .54, .10)), (chair, (.67, .93, .53)), (chair, (.50, .78, .48), dict(tone=ENAMEL, kind=PAINT)), (swivel, (.54, 1.07, .62)),
    (cabinet, (.61, 1.65, 1.01)), (cabinet, (.61, 1.65, 1.19)), (cabinet, (.64, 1.65, .98), dict(empty=True)), (barrier, (1.09, 1.36, .27)), (tin, (.52, .24, .11)), (tin, (.16, .15, .16)), (tin, (.20, .27, .20)), (cart, (1.27, .96, .75)), (cart, (1.02, .84, .74), dict(tone=ENAMEL)), (rings, (.60, .60, .17)),
    (camera, (.47, .59, .40)), (jersey_end, (1.47, .80, .62)), (jersey_end, (.60, .80, .62)), (typewriter, (.52, .21, .45)), (phone, (.50, .31, .59)), (lamp, (.44, .31, .27)), (lamp, (.22, .41, .26)), (couch, (2.10, 1.09, 1.12)), (rebar, (1.58, .47, .50)), (ward, (1.16, 1.44, 2.40)), (cup, (.14, .16, .21)), (casings, (1.75, 1.01, 2.60)),
    (bin_, (3.07, 1.95, 1.89)), (basket, (.71, .29, .46)), (forklift, (1.54, 2.25, 3.93)),
    (container, (2.47476, 2.36716, 6.06921)), (bumper, (.98, .78, 2.68)), (car_seat, (.84, .81, .77)), (skid_loader, (1.82, 2.03, 2.94)), (cooler, (1.03, 2.17, .65)), (rack, (.45, 1.46, .45)), (register, (.60, .62, .62)), (hand_truck, (.59, 1.40, .69)), (railcar, (3.47, 4.56, 21.05)),
]


def props():
    out = {}
    for i, (make, size, *more) in enumerate(THINGS):
        out[sized(*size)] = lambda make=make, size=size, more=more, i=i: make(i + 3, *size, **(more[0] if more else {}))
    out.update({
        sized(.39, .58, .39): lambda: cone(1, .39, .58), sized(.12, .39, .12): lambda: bottle(5, .11, .385, '6a3226', PAINT, .30), sized(.17, .27, .13): lambda: bottle(1, .13, .27), sized(.18, .28, .18): lambda: bottle(2, .18, .28, "8a8f86", PAINT, .6), sized(.18, .28, .13): lambda: bottle(3, .13, .28), sized(.20, .53, .20): lambda: bottle(4, .20, .53, "a9a38f", BONE, .42),
        sized(.30, .15, .30): lambda: bowl(1, .30, .15), sized(4.08223, 2.13043, .694): lambda: parts_sign(2, 4.08, 2.13, .69), sized(1.77, .02, 1.77): lambda: mat(1, 1.77, 1.77), sized(3.53, 1.42, 1.03): lambda: bike(4),
        sized(6.71, 1.46, 2.79): lambda: car(3, 6.2, 1.46, 2.3), sized(5.82, 1.36, 2.51): lambda: car(4, 5.7, 1.46, 2.2, "wagon"), sized(5.79, 1.97, 2.61): lambda: car(5, 5.7, 1.95, 2.3, "truck"), sized(2.0, 1.90, 5.20): lambda: car(6, 5.1, 1.55, 1.95, "wagon", "z"),
    })
    return out


if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in props().items()})
