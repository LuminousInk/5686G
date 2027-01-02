"""What two hundred years have left beside the open road: verge.glb. python3 tools/look/verge.py <verge.glb>
Cars, a trailer, poles, crash rail, signs and litter. y = 0 is the ground; cars lie nose to +Z, rails and signs face +X. See scrap.py for the tools."""
import math
import sys

import numpy as np

import things
from mart import Piece, words
from scrap import (BONE, CLOTH, IRON, NEON, PAINT, RUBBER, SACK, STONE, WIRE, WOOD, X, Y, Z, aim, coil, drum, rag, rock, rot, save, tyre)
from things import box, carton

STEEL = ["7a766c", "6a675f", "5b564d"]
TIMBER = ["6b5842", "5c4b38", "77634a", "64523d"]
DARK = "14120f"


def wreck(seed, L, H, W, kind, tone, burnt=False, bare=()):
    """A car as things.py makes them, in a colour of its own, with what people have taken since: wheels, doors, the lid of the boot."""
    p = Piece(seed)
    q = things.car(seed, L, H, W, kind, "z")
    rgb = [int(tone[i:i + 2], 16) for i in (0, 2, 4)]
    shell = max(range(len(q.v)), key=lambda i: len(q.v[i]))
    for i in range(len(q.v)):
        mid = q.v[i].mean(0)
        if "wheels" in bare and i != shell and mid[1] < .45 and abs(mid[0]) > W * .30 and np.ptp(q.v[i][:, 1]) > .15:
            continue
        c = q.c[i].copy()
        if i == shell:
            c[:, :3] = rgb
            if burnt:
                c[:, 3] = round(IRON / 15 * 255)
                c[:, :3] = (74, 58, 48)
        elif burnt:
            c[:, :3] = (c[:, :3] * .35).astype(int)
        v, n = q.v[i].copy(), q.n[i]
        if "wheels" in bare:
            v[:, 1] -= .16
        p.v.append(v); p.n.append(n); p.t.append(q.t[i]); p.c.append(c); p.f.append(q.f[i] - q.f[i].min() + p.count)
        p.count += len(v)
    r = p.rng
    sunk = .16 if "wheels" in bare else 0.
    if "boot" in bare:
        p.bar((W * .72, .03, L * .19), tone, PAINT, (0, H * .86 - sunk, -L * .44), rot(X, 1.15), .012, steps=1)
    if "bonnet" in bare:
        p.bar((W * .74, .03, L * .26), tone, PAINT, (0, H * .88 - sunk, L * .20), rot(X, -.95), .012)
        box(p, W * .56, .24, L * .17, "24201c", IRON, (0, H * .584 - sunk - .22, L * .33), None, .02)
        for k in range(5):
            p.tube([(r.uniform(-.3, .3), H * .57 - sunk, L * .30), (r.uniform(-.4, .4), H * .64 - sunk, L * .33), (r.uniform(-.4, .4), H * .55 - sunk, L * .37)], .018, DARK, RUBBER, 6)
    # glass beads, sand in the lee, and what fell out of the doors
    for _ in range(8):
        a = r.random() * 6.28
        rock(p, (math.cos(a) * W * .62, .01, math.sin(a) * L * .55), r.uniform(.04, .09), int(r.integers(99)), "8a7d66", rot(Y, a))
    return p


def trailer(seed):
    """Half a road train, its tractor long gone: a box on two axles with its legs down, one side peeled open."""
    p = Piece(seed)
    r = p.rng
    L, W, H, f = 11.6, 2.5, 2.75, 1.18
    tone = ["8d8a7c", "7f7d70", "99958a"]
    box(p, W, .16, L, STEEL[2], IRON, (0, f - .16, 0), None, .02)
    for s in (-1, 1):
        box(p, .12, .30, L * .96, STEEL[2], IRON, (s * .48, f - .45, 0), None, .02)
    n = 15
    for s in (-1, 1):
        for i in range(n):
            z = -L / 2 + (i + .5) * L / n
            if s > 0 and i in (5, 6):
                continue
            lean = .26 if s > 0 and i in (4, 7) else 0
            p.sheet(L / n + .01, H, tone[int(r.integers(3))], PAINT, (s * (W / 2 + .01 + lean * .4), f, z), rot(Y, s * math.pi / 2 + lean * (1 if i == 4 else -1)), rib=.012, pitch=.19, bend=.010, torn=.06, fine=5, rise=.5)
        for y in (f, f + H - .1):
            box(p, .06, .12, L, STEEL[0], PAINT, (s * W / 2, y, 0), None, .01)
    for i in range(12):
        z = -L / 2 + (i + .5) * L / 12
        if i not in (5, 8):
            p.bar((W, .03, L / 12 - .01), tone[i % 3], PAINT, (0, f + H - .01, z), rot(X, r.normal() * .01), .006)
        for s in (-1, 1):
            box(p, .05, H - .1, .05, STEEL[1], IRON, (s * (W / 2 - .04), f, z), None, .006)
    for s, a in ((-1, .10), (1, -2.1)):
        t = rot(Y, a)
        p.bar((W / 2 - .02, H - .1, .05), tone[1], PAINT, np.array([s * W / 2, f + H / 2, -L / 2]) + t @ np.array([-s * W / 4, 0, 0]), t, .01)
    p.sheet(W - .06, H, tone[0], PAINT, (0, f, L / 2 - .02), None, rib=.012, pitch=.25, bend=.01, torn=.05, fine=4, rise=.6)
    for z in (-L / 2 + 1.5, -L / 2 + 2.8):
        box(p, W - .3, .14, .14, STEEL[2], IRON, (0, .46, z), None, .03)
        for s in (-1, 1):
            if (s, z) != (1, -L / 2 + 1.5):
                for d in (0, .28):
                    tyre(p, (s * (W / 2 - .16 - d), .50, z), rot(Y, math.pi / 2) @ rot(X, math.pi / 2), .50, .24)
    for s in (-1, 1):
        box(p, .12, f - .2, .12, STEEL[1], IRON, (s * .8, .02, L / 2 - 2.4), None, .012)
        box(p, .30, .03, .30, STEEL[1], IRON, (s * .8, 0, L / 2 - 2.4), None, .006)
    for i in range(7):
        p.put(carton(i + seed, .5, .42, .46), (r.uniform(-.8, .9), f, r.uniform(-4, 1)), rot(Y, r.random() * 6))
    for i in range(3):
        p.put(carton(i + 9, .46, .36, .42), (W / 2 + r.uniform(.5, 1.5), 0, -1 + r.uniform(-.8, .8)), rot(Y, r.random() * 6))
    return p


def pole(seed, state):
    """A line pole nine metres tall with one crossarm along X. state 0 whole, 1 with a transformer, 2 arm down, 3 snapped."""
    p = Piece(seed)
    r = p.rng
    top = 9.4 if state != 3 else 2.9
    n = 9
    line = np.array([[r.normal() * .012, y, r.normal() * .012] for y in np.linspace(-.4, top, n)])
    p.tube(line, .165, TIMBER[1], WOOD, 12, taper=np.linspace(1., .74 if state != 3 else .93, n))
    for y in np.arange(1.9, min(top, 8.), .42):
        s = 1 if int(y / .42) % 2 else -1
        p.tube([(s * .13, y, 0), (s * .30, y + .01, 0)], .010, STEEL[2], IRON, 5)

    def arm(at, turn):
        p.bar((2.5, .13, .11), TIMBER[0], WOOD, at, turn, .014)
        for x in (-1.1, -.55, .55, 1.1):
            c = np.asarray(at, float) + turn @ (x, .065, 0)
            p.lathe([(.012, 0), (.012, .05), (.045, .06), (.050, .09), (.030, .11), (.045, .13), (.038, .17), (0, .185)], "6d8f86", BONE, 10, c, turn)
        for s in (-1, 1):
            p.tube([np.asarray(at, float) + turn @ (s * .62, -.04, .06), np.asarray(at, float) + turn @ (0, -.62, .09)], .012, STEEL[2], IRON, 5)
    if state in (0, 1):
        arm((0, 8.95, .17), rot(Z, r.normal() * .02))
    if state == 2:
        arm((.10, 8.5, .18), rot(Z, .85))
    if state == 1:
        p.lathe([(0, 0), (.22, .01), (.24, .05), (.24, .74), (.25, .77), (.18, .84), (0, .87)], STEEL[1], IRON, 18, (0, 7.15, .42), None, .004)
        for x in (-.1, .1):
            p.lathe([(.03, 0), (.045, .04), (.03, .08), (.045, .12), (.02, .2), (0, .2)], "8a5a3a", BONE, 9, (x, 7.98, .42))
        box(p, .09, .5, .12, STEEL[2], IRON, (0, 7.3, .18), None, .01)
    if state == 3:
        for k in range(9):
            a = k * .7
            p.tube([(math.cos(a) * .10, top - .05, math.sin(a) * .10), (math.cos(a) * .12, top + r.uniform(.1, .5), math.sin(a) * .12)], .022, TIMBER[2], WOOD, 5, taper=[1., .2])
        q = Piece(seed + 1)
        q.tube([(0, 0, 0), (0, 3.2, .02), (0, 6.3, 0)], .145, TIMBER[1], WOOD, 12, taper=[1., .9, .8])
        q.bar((2.4, .13, .11), TIMBER[0], WOOD, (0, 5.85, .15), rot(Z, .2), .014)
        p.put(q, (.35, .16, .5), rot(Y, .5) @ rot(X, math.pi / 2 - .015))
    return p


def rail(seed, bent=0.):
    """Four metres of crash rail on two posts, along Z, the beam to -X."""
    p = Piece(seed)
    r = p.rng
    prof = [(-.155, .0), (-.125, -.075), (-.06, -.083), (0, -.02), (.06, -.083), (.125, -.075), (.155, .0)]
    nz = 17
    z = np.linspace(-2.06, 2.06, nz)
    push = bent * np.exp(-(z / .9) ** 2)
    dip = -.24 * bent * np.exp(-(z / 1.1) ** 2)
    v, uv, f = [], [], []
    for back in (0, .006):
        base = len(v)
        for j in range(nz):
            for i, (h, d) in enumerate(prof):
                v.append([-.06 + d + back + push[j], .58 + h + dip[j], z[j]]); uv.append([z[j], h + d])
        m = len(prof)
        for j in range(nz - 1):
            for i in range(m - 1):
                a = base + j * m + i
                q = [[a, a + 1, a + m], [a + 1, a + m + 1, a + m]]
                f += q if back == 0 else [x[::-1] for x in q]
    v = np.array(v)
    n = np.zeros_like(v); n[:nz * len(prof), 0] = -1; n[nz * len(prof):, 0] = 1
    half = nz * len(prof)
    for k, s in ((0, -1), (1, 1)):		# the folds catch light up and down
        for j in range(nz):
            for i in range(len(prof)):
                a, b = prof[max(i - 1, 0)], prof[min(i + 1, len(prof) - 1)]
                d = np.array([b[0] - a[0], -(b[1] - a[1])])
                n[k * half + j * len(prof) + i] = s * np.array([d[0], -d[1], 0]) * (1 if d[0] > 0 else -1)
    p.add(v, f, uv, STEEL[0], IRON, n=n)
    for q in (-1.05, 1.05):
        lean = push[np.abs(z - q).argmin()]
        p.bar((.10, 1.05, .14), TIMBER[1] if seed % 2 else STEEL[2], WOOD if seed % 2 else IRON, (.07 + lean * .6, .32, q), rot(Z, -lean * .7), .012)
    return p


def sign(seed, kind):
    """A small road sign on one post, its face to +X: 0 a limit, 1 a bend, 2 a mile."""
    p = Piece(seed)
    r = p.rng
    t = rot(Y, math.pi / 2)
    p.bar((.06, 2.75, .05), STEEL[1], IRON, (0, 1.3, 0), None, .008, steps=5, warp=.012)
    if kind == 0:
        p.bar((.62, .78, .012), "b9b19a", PAINT, (.035, 2.28, 0), t, .004)
        for s, (w, h, x, y) in enumerate(((.56, .014, 0, 2.63), (.56, .014, 0, 1.93), (.014, .70, -.275, 2.28), (.014, .70, .275, 2.28))):
            p.bar((w, h, .006), DARK, PAINT, t @ np.array([x, 0, .043]) + (0, y, 0), t, .001)
        words(p, "SPEED", .085, .008, DARK, PAINT, (.045, 2.50, 0), t)
        words(p, "LIMIT", .085, .008, DARK, PAINT, (.045, 2.38, 0), t)
        words(p, "75", .27, .008, DARK, PAINT, (.045, 2.03, 0), t)
    if kind == 1:
        p.bar((.62, .62, .012), "a8873a", PAINT, (.035, 2.30, 0), t @ rot(Z, math.pi / 4), .004)
        pts = [(-.02, 2.06), (-.02, 2.24), (.10, 2.36), (.10, 2.48)]
        for (a, b), (c, d) in zip(pts, pts[1:]):
            p.bar((.05, math.hypot(c - a, d - b) + .03, .006), DARK, PAINT, t @ np.array([(a + c) / 2, 0, .045]) + (0, (b + d) / 2, 0), t @ aim((c - a, d - b, 0), Z), .002)
        p.add(np.array([t @ np.array([x, 0, .05]) + (0, y, 0) for x, y in ((.02, 2.47), (.18, 2.47), (.10, 2.60))]), [[0, 1, 2]], [(0, 0), (1, 0), (0, 1)], DARK, PAINT, n=np.tile([1., 0, 0], (3, 1)))
    if kind == 2:
        p.bar((.26, .62, .012), "35523f", PAINT, (.035, 2.25, 0), t, .004)
        words(p, "MILE", .065, .006, "b9b19a", PAINT, (.045, 2.43, 0), t)
        words(p, str(200 + seed * 7 % 90)[0], .13, .006, "b9b19a", PAINT, (.045, 2.24, 0), t)
        words(p, str(200 + seed * 7 % 90)[1], .13, .006, "b9b19a", PAINT, (.045, 2.08, 0), t)
    return p


def shred(seed):
    """A tread off a lorry's tyre, curled up where it came to rest."""
    p = Piece(seed)
    r = p.rng
    n, w = 26, .24
    a = np.linspace(-1., 1.7 + .5 * r.random(), n)
    R = .50 + .10 * np.sin(a * 1.3)
    c = np.column_stack([np.where(a < 0, a * .9, R * np.sin(a) * 1.5), np.where(a < 0, .012, np.maximum(.012, (.34 - R * np.cos(a) * .66) * .5)), np.cumsum(r.normal(size=n) * .014)])
    for k in range(n - 1):
        d = c[k + 1] - c[k]
        p.bar((np.linalg.norm(d) + .012, .020, w * r.uniform(.86, 1.)), DARK if k % 2 else "1e1b18", RUBBER, (c[k] + c[k + 1]) / 2, rot(Z, math.atan2(d[1], d[0])), .006)
    return p


def litter(seed):
    """A yard of roadside: a cap, a hose, tins, a board, glass."""
    p = Piece(seed)
    r = p.rng
    p.lathe([(0, .035), (.07, .04), (.10, .02), (.16, .03), (.185, .005), (.19, 0)], STEEL[0], WIRE, 20, (r.normal() * .4, .01, r.normal() * .4), rot(X, .12))
    for _ in range(4):
        p.lathe([(0, .002), (.034, .002), (.036, .01), (.036, .10), (.034, .112), (0, .11)], [("93392a"), ("4e7a73"), ("8a7f6a")][int(r.integers(3))], PAINT, 9, (r.normal() * .8, .036, r.normal() * .8), rot(Y, r.random() * 6) @ rot(Z, math.pi / 2))
    p.bar((.14, .028, r.uniform(.8, 1.5)), TIMBER[seed % 4], WOOD, (r.normal() * .5, .016, r.normal() * .5), rot(Y, r.random() * 3), .006)
    for _ in range(12):
        rock(p, (r.normal() * .9, .004, r.normal() * .9), r.uniform(.015, .05), int(r.integers(99)), "7e786d", rot(Y, r.random() * 6))
    p.put(things.papers(seed, .3, .01, .3), (r.normal() * .5, .002, r.normal() * .5))
    a = np.linspace(0, 4.2, 18)
    p.tube(np.column_stack([.25 * np.cos(a) + .1 * a, np.full(18, .018), .25 * np.sin(a)]), .016, DARK, RUBBER, 6)
    return p


def camp(seed):
    """Where somebody waited by the road: cases, a seat pulled from a car, a ring of stones."""
    p = Piece(seed)
    r = p.rng
    p.put(things.car_seat(seed, .55, .95, .6), (-.9, 0, .2), rot(Y, 1.2))
    p.put(things.case(seed, .62, .42, .22, "5b4630"), (-.2, 0, -.9), rot(Y, .5))
    p.put(things.case(seed + 1, .50, .34, .20, "6b4a3a"), (.15, 0, -1.05), rot(Y, 1.9))
    p.put(things.crate(seed, .5, .4, .4), (.9, 0, -.5), rot(Y, .3))
    for k in range(8):
        a = k * math.pi / 4
        rock(p, (.45 * math.cos(a) + .3, .04, .45 * math.sin(a) + .6), .13, 30 + k, "8b857a", rot(Y, a))
    for k in range(4):
        p.tube([(.3 + .3 * math.cos(k * 1.6), .03, .6 + .3 * math.sin(k * 1.6)), (.3, .16, .6)], .03, DARK, WOOD, 6)
    drum(p, (1.5, 0, .5), rot(Y, 1), "6b2d20", True, .02)
    return p


VERGE = {
    "sedan_a": lambda: wreck(3, 5.1, 1.42, 1.9, "coupe", "7f8f8a", bare=("boot",)), "sedan_b": lambda: wreck(4, 5.3, 1.46, 1.95, "coupe", "8a4436", bare=("wheels", "bonnet")),
    "sedan_c": lambda: wreck(5, 5.1, 1.42, 1.9, "coupe", "4a3a30", True, ("wheels",)),
    "wagon": lambda: wreck(6, 5.5, 1.55, 1.95, "wagon", "a39a7c", bare=("bonnet",)), "pickup": lambda: wreck(7, 5.4, 1.75, 2.0, "truck", "5f7468"),
    "trailer": lambda: trailer(3), "pole_a": lambda: pole(3, 0), "pole_b": lambda: pole(4, 1), "pole_c": lambda: pole(5, 2), "pole_d": lambda: pole(6, 3),
    "rail_a": lambda: rail(3), "rail_b": lambda: rail(4, .55), "sign_a": lambda: sign(3, 0), "sign_b": lambda: sign(4, 1), "sign_c": lambda: sign(5, 2),
    "shred": lambda: shred(3), "litter_a": lambda: litter(3), "litter_b": lambda: litter(5), "camp": lambda: camp(4),
}

if __name__ == "__main__":
    only = sys.argv[2].split(",") if len(sys.argv) > 2 else VERGE
    save(sys.argv[1], {k: VERGE[k]() for k in only})
