"""The stops along the open road: stops.glb. python3 tools/look/stops.py <stops.glb>
Each stands exactly where src/world/roadside_kit.gd has its plain blocks: y = 0 is the lot, +Z the driveway. See scrap.py for the tools."""
import math
import sys

import numpy as np

import things
from mart import Piece, grille, pane
from scrap import (BONE, CLOTH, IRON, NEON, PAINT, RUBBER, SACK, STONE, WIRE, WOOD, X, Y, Z, aim, rag, rock, rot, save)
from things import box, carton

RED = ["93392a", "84331f", "a04534"]
CREAM = ["c4b795", "b8aa88", "cdc1a1"]
TEAL = ["4e7a73", "446b66", "5a857c"]
POUR = ["8b857a", "7e786d", "969084"]
LIME = ["a39a84", "968c75", "ada48e", "8b826d"]
FIELD = ["7a7058", "6c634e", "857a60", "62594a"]
TIMBER = ["6b5842", "5c4b38", "77634a", "64523d"]
STEEL = ["7a766c", "6a675f", "5b564d"]
SHEETS = ["8a5a3a", "6f7470", "7b3f2c", "776d59", "846545", "5d4636"]
DARK, GLASS = "14120f", "39443f"


def slab(p, w, d, top, at, tones=POUR, cells=(4, 3), deep=.55):
    """The concrete a stop stands on: bays with open joints, a chipped edge, and a skirt down into the dirt."""
    r = p.rng
    x0, z0 = at[0] - w / 2, at[1] - d / 2
    a, b = w / cells[0], d / cells[1]
    for i in range(cells[0]):
        for j in range(cells[1]):
            tilt = rot(X, r.normal() * .0016) @ rot(Z, r.normal() * .0016)
            p.bar((a - .022, .10, b - .022), tones[int(r.integers(len(tones)))], STONE, (x0 + (i + .5) * a, top - .05 - abs(r.normal()) * .004, z0 + (j + .5) * b), tilt, .014)
    p.bar((w - .08, deep, d - .08), tones[1], STONE, (at[0], top - .09 - deep / 2, at[1]), None, .03)
    for _ in range(9):
        s = r.choice([-1, 1])
        rock(p, (at[0] + r.uniform(-.48, .48) * w, .03, at[1] + s * (d / 2 + r.uniform(.05, .35))), r.uniform(.05, .13), int(r.integers(99)), tones[0], rot(Y, r.random() * 6))


def panels(p, a, b, y0, y1, z, face, r, tones, gone=.07, wide=.78, out=.02):
    """Enamelled steel panels along a wall from a to b, each lipped, some sprung, some lost. `face` turns +Z to where the wall looks."""
    n = max(1, int(round(abs(b - a) / wide)))
    L = (b - a) / n
    for i in range(n):
        if r.random() < gone:
            continue
        off = r.normal() * .010 if r.random() < .15 else 0
        box(p, abs(L) - .012, y1 - y0 - .012, .026, tones[int(r.integers(len(tones)))], PAINT, face @ np.array([a + (i + .5) * L, 0, z + out + abs(off)]) + (0, y0, 0), face @ rot(Z, off), .007)


def can(p, at, tone, turn=None, R=.042, h=.12):
    """There are hundreds of tins: each is a dozen sides and a lip."""
    p.lathe([(0, .004), (R - .002, .003), (R, .010), (R, h - .010), (R - .002, h - .002), (R - .006, h - .006), (0, h - .006)], tone, PAINT, 10, at, turn, .002)


def fuel_can(p, at, tone, turn):
    """A flat fuel can: pressed sides, a handle, a spout."""
    for w, h, d, y in ((.17, .40, .32, 0), (.185, .30, .22, .05)):
        box(p, w, h, d, tone, PAINT, np.asarray(at) + turn @ (0, y, 0), turn, .025)
    p.bar((.03, .03, .16), tone, PAINT, np.asarray(at) + turn @ (0, .435, -.03), turn, .008)
    for z in (-.10, .04):
        p.bar((.03, .05, .02), tone, PAINT, np.asarray(at) + turn @ (0, .41, z), turn, .004)
    p.lathe([(.03, 0), (.03, .04), (0, .045)], STEEL[1], IRON, 9, np.asarray(at) + turn @ (0, .39, .12), turn)


def ground_litter(p, r, spots, n=8):
    for _ in range(n):
        x, z, sx, sz = spots[int(r.integers(len(spots)))]
        at = (x + r.normal() * sx, .125, z + r.normal() * sz)
        q = r.random()
        if q < .4:
            can(p, (at[0], .165, at[2]), [RED[0], TEAL[0], "8a7f6a"][int(r.integers(3))], rot(Y, r.random() * 6) @ rot(Z, math.pi / 2))
        elif q < .7:
            p.put(things.papers(int(r.integers(99)), .3, .01, .3), at, rot(Y, r.random() * 6))
        else:
            rock(p, at, r.uniform(.03, .08), int(r.integers(99)), POUR[0], rot(Y, r.random() * 6))


def station(seed):
    """A filling station: an enamelled shop with a roll door and broken windows, under a wide canopy on two raked pylons."""
    p = Piece(seed)
    r = p.rng
    slab(p, 16.7, 11.3, .12, (0, 0), cells=(6, 4))
    # ---- the shop: blockwork, then the enamel that hangs on it
    W, D, H, zc = 13., 3.9, 3.9, -3.31
    f = zc + D / 2
    box(p, W - .1, H - .1, D - .5, DARK, RUBBER, (0, .11, zc - .2), None, .02)		# well back from the glass and the door
    flat = np.eye(3)
    for face, a, b, z in ((rot(Y, math.pi), -W / 2, W / 2, -(zc - D / 2)), (rot(Y, math.pi / 2), -f, -(zc - D / 2), W / 2), (rot(Y, -math.pi / 2), zc - D / 2, f, W / 2)):
        # back and ends: bare block low down, enamel above
        n = int(round(abs(b - a) / .41))
        L = (b - a) / n
        for j in range(6):
            for i in range(n):
                box(p, abs(L) - .012, .195, .05, POUR[int(r.integers(3))], STONE, face @ np.array([a + (i + .5) * L, 0, z - .03 + r.normal() * .002]) + (0, .12 + j * .205, 0), face, .008)
        panels(p, a, b, 1.36, 2.62, z, face, r, CREAM, .10)
        panels(p, a, b, 2.63, 3.80, z, face, r, CREAM, .06)
        for y in (1.35, 2.625):
            p.bar((abs(b - a), .05, .07), RED[0], PAINT, face @ np.array([(a + b) / 2, 0, z + .03]) + (0, y, 0), face, .012)
    # the front: pilasters, a red band, the roll door and three windows
    for x in (-6.42, -.66, 6.42):
        box(p, .20, 3.72, .16, CREAM[1], PAINT, (x, .12, f - .02), None, .012)
    for a, b, y0, y1 in ((-6.5, -5.85, .12, 3.6), (-.75, .10, .12, 3.6), (5.66, 6.5, .12, 3.6), (.10, 5.66, 3.06, 3.6), (-5.85, -.75, 3.2, 3.6)):
        box(p, b - a, y1 - y0, .12, POUR[1], STONE, ((a + b) / 2, y0, f - .10), None, .01)
        panels(p, a, b, max(y0, .5), y1, f, flat, r, CREAM, 0, .9, -.02)
    panels(p, -6.5, 6.5, 3.56, 3.88, f, flat, r, RED, .04, 1.1, .05)
    # roll door, its foot stove in and one corner pulled out of the track
    for s in (-5.84, -.76):
        box(p, .11, 3.4, .20, STEEL[1], IRON, (s, .12, f + .04), None, .012)
    box(p, 5.3, .34, .30, STEEL[0], PAINT, (-3.3, 3.20, f + .05), None, .03)
    n = 30
    for i in range(n):
        y = .34 + i * (2.86 / n)
        dent = .16 * math.exp(-((y - 1.0) / .5) ** 2)
        tone = RED[1] if i < 7 else TEAL[1 if i % 5 else 2]
        for s, x in ((-1, -4.52), (1, -2.08)):
            sag = -.05 * max(0, (8 - i) / 8) if s > 0 else 0
            p.bar((2.46, 2.86 / n - .004, .022), tone, PAINT, (x, y + sag, f + .07 - dent * (.5 if s < 0 else 1)), rot(Y, s * dent * .36) @ rot(Z, sag * .4), .006)
    for i, x in enumerate((1., 2.88, 4.76)):
        w = 1.74
        box(p, w, .86, .10, CREAM[0], PAINT, (x, .12, f + .0), None, .012)
        box(p, w + .05, .05, .2, STEEL[0], PAINT, (x, 1.0, f + .03), None, .01)
        for s in (-1, 1):
            box(p, .06, 2.0, .10, STEEL[0], PAINT, (x + s * w / 2, 1.04, f + .03), None, .01)
        box(p, w, .06, .10, STEEL[0], PAINT, (x, 2.3, f + .03), None, .01)
        box(p, w, .06, .10, STEEL[0], PAINT, (x, 3.02, f + .03), None, .01)
        pane(p, x, 1.06, w - .08, 1.23, f + .03, r, [1, 2, 4][i])
        pane(p, x, 2.37, w - .08, .64, f + .03, r, [2, 1, 2][i])
    grille(p, .2, 5.6, 1.05, 2.3, f - .01, r)
    # caption board under the canopy
    box(p, 5.9, .66, .05, CREAM[2], PAINT, (2.94, 3.10, f + .10), None, .012)
    # roof: coping, gravel, a vent cowl and a tank
    for s in (-1, 1):
        box(p, W + .42, .28, .16, TEAL[0], PAINT, (0, 3.86, zc + s * (D / 2 + .04)), None, .02)
        box(p, .16, .28, D + .2, TEAL[0], PAINT, (s * (W / 2 + .12), 3.86, zc), None, .02)
    box(p, W, .14, D, "6f685b", STONE, (0, 3.84, zc), None, .01)
    p.lathe([(.16, 0), (.16, .55), (.27, .58), (.27, .66), (.05, .84), (0, .84)], STEEL[1], IRON, 14, (4.4, 3.98, -4.3), None, .01)
    p.put(things.generator(seed, 1.2, .8, .8), (1.6, 3.98, -4.2), rot(Y, .1))
    for x in (-6.58, 6.58):
        p.tube([(x, .2, zc - 1.2), (x, 3.9, zc - 1.2)], .05, STEEL[2], IRON, 8)
    # ---- the canopy
    cx, cz, cw, cd, y0, y1 = 0, 1.26, 16., 7.4, 4.275, 4.845
    box(p, cw - .3, .05, cd - .3, "6f685b", STONE, (cx, y1 - .09, cz), None, .01)
    for i in range(26):
        if i in (7, 19):
            continue
        x = -cw / 2 + .32 + i * (cw - .64) / 25
        p.bar((.60, .022, cd - .36), CREAM[i % 3], PAINT, (x, y0 + .05 + abs(r.normal()) * .006, cz), rot(Z, r.normal() * .006 + (.07 if i == 8 else 0)), .006)
    for z in (-1.9, .2, 2.4, 4.5):
        box(p, cw - .4, .26, .14, STEEL[2], IRON, (cx, y0 + .1, z), None, .012)
    for x in (-4.9, 4.9):
        box(p, .30, .30, cd - .4, STEEL[2], IRON, (x, y0 + .06, cz), None, .015)
    for face, a, b, z in ((flat, -cw / 2, cw / 2, cz + cd / 2), (rot(Y, math.pi), -cw / 2, cw / 2, -(cz - cd / 2)), (rot(Y, math.pi / 2), -(cz + cd / 2), -(cz - cd / 2), cw / 2), (rot(Y, -math.pi / 2), cz - cd / 2, cz + cd / 2, cw / 2)):
        panels(p, a, b, y0, y1, z - .05, face, r, RED, .05, 1.0, .03)
        for y in (y0 + .02, (y0 + y1) / 2, y1 - .02):
            p.bar((b - a, .05, .05), CREAM[0] if y != y0 + .02 else STEEL[0], PAINT, face @ np.array([(a + b) / 2, 0, z + .0]) + (0, y, 0), face, .012)
    # the name board on the front edge, in a frame of dead tubes
    box(p, 8.3, 1.40, .18, "262f32", PAINT, (0, 4.74, 4.48), None, .03)
    for y in (4.80, 6.08):
        p.tube([(-4.08, y, 4.60), (4.08 if y > 5 else 1.2, y, 4.60)], .018, "ff6a3c", NEON, 6)
    for s in (-1, 1):
        p.tube([(s * 4.08, 4.80, 4.60), (s * 4.08, 6.08, 4.60)], .018, "c9a58d", BONE, 6)
        p.tube([(s * 3.2, 5.9, 4.36), (s * 3.2, 4.82, 3.2)], .035, STEEL[2], IRON, 6)
    for s in (-1, 1):
        x = s * 4.9
        # island: kerb, pylon with two raked arms, lamp trough, bollards
        for j in range(5):
            box(p, 1.58, .18, 1.0, [CREAM[1], RED[0]][0] if j % 2 else POUR[2], STONE, (x, .12, 1.78 - 2.04 + j * 1.02), rot(Y, r.normal() * .004), .035)
        box(p, .33, 4.0, .47, RED[0], PAINT, (x, .30, 1.78), None, .05)
        box(p, .37, .5, .51, CREAM[0], PAINT, (x, .30, 1.78), None, .03)
        for q in (-.17, .17):
            p.bar((.02, 3.3, .09), CREAM[1], PAINT, (x + q, 2.3, 1.78), None, .008)
        for a in (-1, 1):
            p.bar((.16, 2.05, .30), RED[2], PAINT, (x + .52 * a, 3.42, 1.78), rot(Z, -a * .558), .03)
        box(p, .17, .06, 5.4, STEEL[0], PAINT, (x, 4.19, 1.78), None, .012)
        for j, z in enumerate((-.1, 1.8, 3.65)):
            if (s, j) != (1, 2):
                p.tube([(x, 4.165, z - .75), (x, 4.165, z + .75)], .022, "ffd9a0" if (s, j) in ((-1, 1), (1, 0)) else "d8d2bd", NEON if (s, j) in ((-1, 1), (1, 0)) else BONE, 7)
        for z in (-.48, 4.07):
            p.lathe([(.11, 0), (.095, .03), (.085, .06), (.085, .86), (.07, .90), (0, .92)], "a8873a", PAINT, 14, (x, .28, z), rot(Z, r.normal() * .03) @ rot(X, r.normal() * .03), .006)
            p.lathe([(.088, 0), (.088, .12)], DARK, RUBBER, 14, (x, .74, z))
        p.put(things.tin(seed + s + 1, .24, .34, .24, RED[1]), (x + .5, .30, 1.72), rot(Y, r.random()))
    # the old toy on the roof, canted as it always was: a riveted cigar of sheet iron with three fins
    q = Piece(seed + 1)
    q.lathe([(.30, -.12), (.40, 0), (.50, .35), (.56, 1.0), (.57, 1.9), (.52, 2.9), (.40, 3.8), (.24, 4.45), (.08, 4.85), (0, 4.9)], RED[0], PAINT, 26, dent=.012)
    for y, R in ((.66, .548), (2.62, .552)):
        q.lathe([(R, y - .11), (R + .016, y - .09), (R + .014, y + .09), (R - .004, y + .11)], CREAM[0], PAINT, 26)
    for y in (1.2, 2.1, 3.2):
        R = np.interp(y, [1., 1.9, 2.9, 3.8], [.56, .57, .52, .40])
        for k in range(22):
            a = k * 2 * math.pi / 22
            q.lathe([(0, .012), (.008, .009), (.011, 0)], STEEL[1], IRON, 5, (R * math.cos(a), y, R * math.sin(a)), rot(Y, -a) @ rot(Z, -math.pi / 2))
    for k in range(3):
        a = k * 2 * math.pi / 3 + .5
        fin = np.array([[.40, .9], [.98, -.05], [1.06, -.42], [.44, .12]])
        for side in (-.02, .02):
            v = np.column_stack([fin[:, 0], fin[:, 1], np.full(4, side)])
            q.add(v, [[0, 1, 2], [0, 2, 3]], fin, CREAM[1], PAINT, n=np.tile([0, 0, np.sign(side)], (4, 1)), turn=rot(Y, a))
        q.tube([rot(Y, a) @ np.array([*c, 0]) for c in fin[:3]], .024, CREAM[0], PAINT, 6)
    p.put(q, (-4.9, 4.9, 3.8), rot(Z, math.radians(24)))
    for dx, dz in ((-.5, 0), (.2, .35), (.2, -.35)):
        p.tube([(-4.9 + dx, 4.85, 3.8 + dz), (-5.35 + dx * .5, 6.0, 3.8 + dz * .5)], .03, STEEL[2], IRON, 6)
    ground_litter(p, r, [(0, -.6, 2.4, .25), (-4.9, 1.8, .9, 1.4), (4.9, 1.8, .9, 1.4), (-3.3, -.8, 1.5, .2)], 16)
    for x, z in ((6.05, -.98), (-6.2, -.95)):
        p.put(barrel(3 if x > 0 else 5, TEAL[1] if x > 0 else "7d4a2c", True), (x, .12, z), rot(Y, r.random()))
    return p


def pump(seed):
    """A fuel pump: rounded enamel case, glazed dial, hose and nozzle, a globe on top with a hole in it. It stands on the island."""
    p = Piece(seed)
    r = p.rng
    box(p, .67, .10, .55, STEEL[2], IRON, (0, 0, 0), None, .02)
    box(p, .62, 1.02, .50, RED[0], PAINT, (0, .08, 0), None, .05)
    box(p, .69, .58, .55, CREAM[0], PAINT, (0, 1.08, 0), None, .07)
    box(p, .58, .07, .44, RED[1], PAINT, (0, 1.64, 0), None, .03)
    for s in (-1, 1):
        t = rot(Y, 0 if s > 0 else math.pi)
        p.bar((.54, .30, .02), STEEL[0], PAINT, t @ np.array([0, 1.36, .275]), t, .008)
        p.bar((.48, .24, .012), DARK, RUBBER, t @ np.array([0, 1.36, .285]), t, .004)
        for i in range(3):
            for j in range(4 - i % 2):
                p.bar((.045, .052, .006), "c9c0a4", BONE, t @ np.array([-.13 + j * .075, 1.43 - i * .072, .292]), t, .002)
        p.bar((.40, .46, .012), RED[2], PAINT, t @ np.array([0, .62, .254]), t @ rot(Z, r.normal() * .01), .01)
        for c in ((-.17, .42), (.17, .42), (-.17, .82), (.17, .82)):
            p.lathe([(0, .008), (.008, .006), (.012, 0)], STEEL[1], IRON, 6, t @ np.array([c[0], c[1], .26]), t @ rot(X, math.pi / 2))
        side = s * .345
        p.bar((.05, .22, .10), STEEL[2], IRON, (side, 1.16, 0), None, .012)
        drop = .22 if s > 0 else .05
        hose = [(side, 1.30, .05), (side * 1.25, 1.22, .10), (side * 1.38, .85, .13), (side * 1.36, .40 - drop, .12), (side * 1.30, .30 - drop, .03), (side * 1.25, .55, -.03), (side * 1.12, .98, -.01)]
        k = np.linspace(0, len(hose) - 1, 22)
        h = np.array(hose)
        p.tube(np.column_stack([np.interp(k, range(len(hose)), h[:, c]) for c in range(3)]), .017, DARK, RUBBER, 7)
        p.tube([(side * 1.10, .96, 0), (side * 1.12, 1.13, .01), (side * 1.14, 1.22, .07), (side * 1.14, 1.20, .16)], .017, STEEL[0], WIRE, 7)
    p.lathe([(.09, 1.70), (.13, 1.72), (.10, 1.76)], STEEL[1], IRON, 14)
    R = .17
    a = np.linspace(-1.25, 1.1 if seed % 2 else 1.5, 9)
    p.lathe([(R * math.cos(t), 1.91 + R * math.sin(t)) for t in a], "c9bfa2", PAINT, 18, turn=None)
    return p


def market(seed, goods):
    """A trading post knocked together out of what the road left: iron and boards at the back, a striped tarpaulin on poles, shelves of finds."""
    p = Piece(seed)
    r = p.rng
    slab(p, 14., 7.8, .12, (0, -.8), cells=(5, 3))
    # lock-up at the back: a frame of timber, skinned in odd sheets
    x0, x1, zf, zb = -5.1, 5.1, -2.69, -4.31
    box(p, 10.0, 2.95, 1.42, DARK, RUBBER, (0, .12, -3.5), None, .02)
    for face, a, b, z in ((np.eye(3), x0, x1, zf), (rot(Y, math.pi), x0, x1, -zb), (rot(Y, math.pi / 2), -zf, -zb, x1), (rot(Y, -math.pi / 2), zb, zf, x1)):
        x = min(a, b)
        end = max(a, b)
        while x < end - .05:
            w = min(r.uniform(.72, 1.15), end - x)
            tone = SHEETS[int(r.integers(len(SHEETS)))]
            p.sheet(w + .05, 3.0 + r.uniform(-.16, .12), tone, IRON if r.random() < .6 else PAINT, face @ np.array([x + w / 2, 0, z - .03 + r.uniform(0, .03)]) + (0, .12, 0), face @ rot(Z, r.normal() * .008), bend=.014, torn=.10, fine=4, rise=.5)
            x += w
        for y in (.5, 2.9):
            p.bar((abs(b - a), .11, .05), TIMBER[1], WOOD, face @ np.array([(a + b) / 2, 0, z + .03]) + (0, y, 0), face @ rot(Z, r.normal() * .002), .006)
    # its door, off to one side, with a bar across
    for i in range(5):
        p.bar((.172, 2.0, .035), TIMBER[i % 4], WOOD, (-.36 + i * .178, 1.14, zf + .055), rot(Z, r.normal() * .004), .005, steps=2, warp=.004)
    for y in (.55, 1.75):
        p.bar((.90, .10, .04), TIMBER[2], WOOD, (0, y, zf + .09), None, .006)
    p.bar((1.25, .07, .05), STEEL[2], IRON, (0, 1.2, zf + .13), None, .01)
    # poles and rafters
    for x in (-4.9, 0., 4.9):
        p.bar((.15, 3.28, .17), TIMBER[1], WOOD, (x, 1.74, 1.2), None, .012, steps=6, warp=.018)
        p.bar((.09, .75, .09), TIMBER[0], WOOD, (x, 2.95, .92), rot(X, -.75), .01)
        rock(p, (x + .06, .14, 1.28), .13, int(r.integers(99)), LIME[0], rot(Y, r.random() * 6))
    for z, y in ((1.2, 3.20), (-.9, 3.22), (-2.6, 3.24)):
        p.bar((.11, 11., .13), TIMBER[3], WOOD, (0, y, z), rot(Z, math.pi / 2), .01, steps=8, warp=.02)
    # the tarpaulin: one cloth in stripes, sagging between the rafters, holed, with a torn skirt
    nx, nz = 96, 40
    u, t = np.meshgrid(np.linspace(-5.52, 5.52, nx + 1), np.linspace(-4.3, 2.06, nz + 1))
    bay = np.abs(np.sin((t + .9) / 2.1 * math.pi))
    pole = np.abs(np.sin(u / 4.9 * math.pi))
    h = 3.335 - .09 * bay * (.5 + .5 * pole) + .012 * np.sin(u * 2.1 + t) + .008 * np.sin(u * 5.3 - t * 3)
    holes = [(-3.4, .4, .42), (2.1, -1.6, .30), (4.4, 1.1, .25)]
    for k in range(24):
        cols = slice(k * 4, k * 4 + 5)
        U, T, H = u[:, cols], t[:, cols], h[:, cols]
        m = U.shape[1]
        F = []
        for j in range(nz):
            for i in range(m - 1):
                c = (U[j, i] + .06, T[j, i] + .08)
                if any(math.hypot(c[0] - a, (c[1] - b) * 1.3) < R * (1 + .35 * math.sin(5 * math.atan2(c[1] - b, c[0] - a))) for a, b, R in holes):
                    continue
                q = j * m + i
                F += [[q, q + m, q + 1], [q + 1, q + m, q + m + 1]]
        for s in (0, -.012):
            p.add(np.column_stack([U.ravel(), H.ravel() + s, T.ravel()]), F if s == 0 else [x[::-1] for x in F], np.column_stack([U.ravel(), T.ravel()]), CREAM[1] if k % 2 else TEAL[0], SACK, n=np.tile([0, 1. if s == 0 else -1., .05], (U.size, 1)))
        w = .46
        if r.random() > .08:
            rag(p, (-5.52 + (k + .5) * w, 3.33, 2.07), w + .01, r.uniform(.30, .52), CREAM[1] if k % 2 else TEAL[0], None, int(r.integers(999)), .35)
    for x in (-5.5, -2.4, 2.4, 5.5):
        p.tube([(x, 3.30, 2.05), (x * 1.11, .05, 3.0 if abs(x) < 3 else 2.9)], .008, "8a7a5c", SACK, 5) if abs(x) > 3 else None
    # sign board of old car bonnets and planks: the name goes on it
    for i in range(4):
        p.bar((8.05, .27, .05), RED[i % 3], PAINT, (r.normal() * .03, 3.42 + i * .28, 1.15 + .06), rot(Z, r.normal() * .003), .01)
    for x in (-3.3, 0, 3.3):
        p.bar((.09, 1.5, .08), TIMBER[1], WOOD, (x, 3.75, 1.10), None, .01)
    for i in range(9):
        p.lathe([(0, .045), (.02, .035), (.028, 0)], "d9b268", BONE, 8, (-3.9 + i * .975, 4.44, 1.16), None)
    # shelves against the lock-up
    for x in (-2.6, 2.6):
        for s in (-1.96, 1.96):
            for z in (-2.66, -1.90):
                p.bar((.05, 2.85, .05), STEEL[2], IRON, (x + s, 1.54, z), None, .006)
        for y in (.89, 1.72, 2.56):
            for j in range(4):
                p.bar((4.0, .03, .205), TIMBER[j % 4], WOOD, (x, y, -2.62 + j * .215), rot(X, r.normal() * .01), .005)
        if goods:
            for y in (.905, 1.735, 2.575):
                at = -1.85
                while at < 1.7:
                    q = int(r.integers(9))
                    z = -2.30 + r.normal() * .04
                    yaw = rot(Y, r.normal() * .25)
                    if q == 0:
                        w = .42; p.put(carton(int(r.integers(99)), .40, .30, .34), (x + at + w / 2, y, z), yaw)
                    elif q == 1:
                        w = .36; p.put(things.radio(int(r.integers(99)), .34, .24, .20), (x + at + w / 2, y, z), yaw)
                    elif q == 2:
                        w = .42; p.put(things.crate(int(r.integers(99)), .40, .26, .34), (x + at + w / 2, y, z), yaw)
                    elif q == 3:
                        w = .30; fuel_can(p, (x + at + w / 2, y, z), [RED[1], "565a42"][int(r.integers(2))], yaw)
                    elif q in (4, 5):
                        w = .48
                        for k in range(7):
                            can(p, (x + at + .06 + (k % 4) * .105 - (-.05 if k > 3 else 0), y + (.121 if k > 3 else 0), z + .1 + r.normal() * .01), ["8a7f6a", RED[0], TEAL[0], "a8873a"][int(r.integers(4))], yaw)
                    elif q == 6:
                        w = .36
                        for k in range(4):
                            p.put(things.bottle(int(r.integers(99)), .075, .25, ["6d8a86", "7a5a34", "5f7a58"][k % 3]), (x + at + .05 + k * .09, y, z + .1 + r.normal() * .03), yaw)
                    elif q == 7:
                        w = .34; p.put(things.lamp(int(r.integers(99)), .2, .34, .2), (x + at + w / 2, y, z), yaw)
                    else:
                        w = r.uniform(.15, .5)
                    at += w + .03
    # bits and pieces hung from the front rafter, and stores at the foot of the wall
    for i, x in enumerate((-4.3, -3.7, -1.6, 1.3, 3.2, 4.2)):
        y = 3.12
        L = r.uniform(.25, .5)
        p.tube([(x, y, 1.02), (x, y - L, 1.02)], .006, "6b5b43", SACK, 5)
        if i % 3 == 0:
            p.lathe([(.02, 0), (.13, -.03), (.16, -.12), (.155, -.12), (.125, -.02), (.0, .0)], STEEL[i % 3], WIRE, 14, (x, y - L, 1.02))
        elif i % 3 == 1:
            p.put(things.bottle(i, .09, .26, "5f7a58"), (x, y - L - .25, 1.02))
        else:
            for k in range(3):
                p.tube([(x + (k - 1) * .05, y - L, 1.02), (x + (k - 1) * .07, y - L - .28, 1.02 + .02 * k)], .02, ["7a3a28", "6b4a30", "8a4a2c"][k], BONE, 6, taper=[.5, 1.])
    ground_litter(p, r, [(-3., -1.5, 1.2, .2), (3., -1.5, 1.2, .2), (0, 2.4, 3., .3)], 12)
    return p


def rest(seed):
    """A roadside park shelter, the kind the state built in the thirties: fieldstone piers, a timber roof with some of its iron gone."""
    p = Piece(seed)
    r = p.rng
    slab(p, 11., 6.8, .12, (0, 0), LIME, (4, 3))
    for x in (-4.4, 4.4):
        for z in (-2., 2.):
            # coursed stone, wider at the foot; the plain post it covers is .32 square
            y = .10
            while y < 3.02:
                h = r.uniform(.11, .19)
                w = .60 - .05 * y
                cut = r.uniform(-.07, .07)
                for s, L in ((-1, w / 2 + cut), (1, w / 2 - cut)):
                    box(p, L - .010, h - .012, w + r.normal() * .03, FIELD[int(r.integers(4))], STONE, (x + s * (w / 2 - L / 2) + r.normal() * .006, y, z + r.normal() * .006), rot(Y, r.normal() * .02), .028)
                y += h
        p.bar((.20, 6.2, .22), TIMBER[1], WOOD, (x, 3.05, 0), rot(X, math.pi / 2), .015, steps=6, warp=.010)
    # roof: rafters, battens, then sheets with one gone and one lifted
    for i in range(12):
        x = -4.95 + i * .90
        p.bar((.07, 6.1, .13), TIMBER[i % 4], WOOD, (x, 3.20, 0), rot(X, math.pi / 2), .01, steps=3, warp=.008)
    for j in range(7):
        p.bar((10.2, .03, .08), TIMBER[(j + 1) % 4], WOOD, (0, 3.285, -2.85 + j * .95), None, .005)
    for s in (-1, 1):
        for i in range(12):
            if (s, i) in ((1, 3), (-1, 8), (1, 9)):
                continue
            up = .10 if (s, i) == (1, 4) else 0
            p.sheet(.90, 3.14, [TEAL[1], SHEETS[1], SHEETS[0], TEAL[0]][int(r.integers(4))], PAINT if r.random() < .55 else IRON, (-4.73 + i * .86, 3.325 + .004 * (i % 2), -.02 if s > 0 else -3.10), rot(X, math.pi / 2 - up) @ np.eye(3), bend=.012, torn=.12, fine=4, rise=.45)
    for s in (-1, 1):
        p.bar((10.35, .17, .04), TIMBER[2], WOOD, (0, 3.24, s * 3.06), rot(Z, r.normal() * .002), .008)
    # the sign hangs on two chains from the eave
    for i in range(3):
        p.bar((8.02, .29, .06), "2f332f", PAINT, (r.normal() * .02, 2.62 + .17 + i * .30 - .15 + .02, 3.13), rot(Z, r.normal() * .002), .012)
    # the windbreak: split boards between the back piers, some missing
    for i in range(8):
        y = .78 + i * .27
        if i == 5:
            p.bar((.19, 4.2, .035), TIMBER[i % 4], WOOD, (-2.1, y - .03, -2.1), rot(Z, math.pi / 2 + .03), .008, steps=5, warp=.012)
            continue
        p.bar((.20, 8.5, .035), TIMBER[i % 4], WOOD, (0, y, -2.1 + r.normal() * .006), rot(Z, math.pi / 2 + r.normal() * .003), .008, steps=8, warp=.012)
    for x in (-1.5, 1.5):
        p.bar((.10, 2.95, .10), TIMBER[0], WOOD, (x, 1.6, -2.18), None, .01)
    # benches, cast on two feet each
    for x in (-2.35, 2.35):
        for z in (-.78, .78):
            for k in range(2):
                p.bar((.175, 1.84, .05), TIMBER[(k + 1) % 4], WOOD, (x, .565, z - .095 + k * .19), rot(Z, math.pi / 2), .010, steps=3, warp=.005)
            for s in (-.67, .67):
                box(p, .14, .42, .30, LIME[1], STONE, (x + s, .12, z), None, .02)
    # a fire pit in the corner, long used
    for k in range(9):
        a = k * 2 * math.pi / 9
        rock(p, (3.35 + .36 * math.cos(a), .15, -1.45 + .30 * math.sin(a)), .12, 20 + k, LIME[k % 4], rot(Y, a))
    for k in range(4):
        p.tube([(3.35 + .24 * math.cos(k * 1.7), .15, -1.45 + .2 * math.sin(k * 1.7)), (3.35, .28, -1.45)], .025, DARK, WOOD, 6)
    p.put(barrel(seed, "6b6f5c", True), (-3.75, .12, -1.5), rot(Y, .4))
    p.put(things.mat(seed, .8, 1.9), (-.1, .125, -1.5), rot(Y, math.pi / 2 + .05))
    ground_litter(p, r, [(0, 0, 3.4, 1.2), (3.3, -1.3, .5, .4)], 12)
    return p


def table(seed, laid=True):
    """A heavy park table; a trading counter when it stands in front of shelves."""
    p = Piece(seed)
    r = p.rng
    for k in range(4):
        p.bar((.20, 1.80, .05), TIMBER[k], WOOD, (0, .735, -.308 + k * .205), rot(Z, math.pi / 2 + r.normal() * .003), .010, steps=3, warp=.004)
    for x in (-.72, .72):
        for s in (-1, 1):
            p.bar((.09, .80, .09), TIMBER[1], WOOD, (x, .35, s * .20), rot(X, s * .38), .010)
        p.bar((.08, .72, .09), TIMBER[2], WOOD, (x, .665, 0), rot(X, math.pi / 2), .008)
    p.bar((.07, 1.44, .09), TIMBER[0], WOOD, (0, .33, 0), rot(Z, math.pi / 2), .008)
    if not laid:
        return p
    can(p, (.3, .762, .1), "8a7f6a")
    p.put(things.bottle(seed, .075, .25), (-.45, .76, -.12))
    p.put(things.cup(seed, .09, .09, .09), (.05, .76, -.1))
    return p


def stall(seed):
    """The same table with a trader's wares on it."""
    p = table(seed, False)
    r = p.rng
    rag(p, (0, .775, .415), 1.5, .34, RED[0], None, seed, .35)
    p.bar((1.5, .008, .62), RED[0], SACK, (0, .768, .10), None, .003)
    for i in range(5):
        can(p, (-.72 + i * .11, .775, .12 + .05 * (i % 2)), [RED[0], "a8873a", TEAL[0]][i % 3])
    for i in range(3):
        p.put(things.bottle(i + 2, .075, .25, ["6d8a86", "7a5a34", "5f7a58"][i]), (-.68 + i * .13, .76, -.18))
    fuel_can(p, (.10, .775, -.08), "565a42", rot(Y, 1.2))
    p.put(carton(4, .34, .24, .26), (.58, .76, -.12), rot(Y, .2))
    p.put(things.papers(5, .3, .01, .3), (.42, .776, .22), rot(Y, -.3))
    return p


def barrel(seed, tone, open_top=False):
    from scrap import drum
    p = Piece(seed)
    drum(p, (0, 0, 0), rot(Y, seed), tone, open_top, .018)
    return p


def billboard(seed, n):
    """A highway billboard: lattice legs, a catwalk with three lamps, and sheet panels whose paper has been coming off since the war."""
    p = Piece(seed)
    r = p.rng
    face, band = [("3f6a66", "cabd9b"), ("8c3a2a", "cabd9b"), ("43586a", "c4b48c"), ("7a4531", "cabd9b")][n]
    for s in (-1, 1):
        x = s * 4.
        box(p, .86, .95, .92, POUR[1], STONE, (x, -.52, 0), None, .05)
        for dx, dz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            p.bar((.07, 9.5, .07), STEEL[2], IRON, (x + dx * .14, 2.85, dz * .15), None, .008)
        for k in range(11):
            y = .5 + k * .68
            for dz in (-.15, .15):
                p.bar((.30, .035, .012), STEEL[2], IRON, (x, y, dz), rot(Z, .75 if k % 2 else -.75), .003)
        # a raking strut behind, down to its own block
        p.tube([(x, 6.9, -.16), (x, .05, -3.2)], .055, STEEL[2], IRON, 8)
        box(p, .55, .35, .55, POUR[1], STONE, (x, -.16, -3.2), None, .04)
    for s in (-1, 1):
        p.tube([(-4 * s, 1.0, -.16), (4 * s, 7.6, -.16)], .03, STEEL[2], IRON, 6)
    for y in (4.35, 5.5, 6.7, 7.85):
        p.bar((13.6, .10, .09), STEEL[1], IRON, (0, y, -.05), None, .01)
    # panels, and the poster on them in sheets
    for i in range(18):
        x = (i - 8.5) * .758
        gone = (i, n) in ((13, 1), (4, 3), (16, 0))
        top = 8.02 if not gone else 6.3
        p.bar((.750, top - 4.18, .03), SHEETS[1] if i % 3 else "77736a", IRON, (x, (4.18 + top) / 2, .045), rot(Z, r.normal() * .0015), .006)
    poster(p, r, face, band)
    p.bar((13.75, .13, .07), STEEL[1], PAINT, (0, 4.15, .07), None, .012)
    p.bar((13.75, .13, .07), STEEL[1], PAINT, (0, 8.06, .07), None, .012)
    for s in (-1, 1):
        p.bar((.13, 4.0, .07), STEEL[1], PAINT, (s * 6.86, 6.1, .07), None, .012)
    # catwalk
    for z in (.02, .42, .82):
        p.bar((13.6, .05, .05), STEEL[2], IRON, (0, 3.93, z), None, .006)
    for i in range(46):
        if r.random() < .09:
            continue
        p.bar((.25, .03, .96), TIMBER[int(r.integers(4))], WOOD, (-6.75 + i * .30, 3.98, .42), rot(Y, r.normal() * .02), .005)
    for x in (-6.5, -4, -1.3, 1.3, 4, 6.5):
        p.bar((.05, .62, .05), STEEL[2], IRON, (x, 3.72, .42), rot(X, .95), .006)
    for i, x in enumerate((-5., 0., 5.)):
        p.tube([(x, 3.98, .86), (x, 4.05, 1.35), (x, 4.25, 1.55)], .022, STEEL[2], IRON, 7)
        p.lathe([(.05, .10), (.07, .08), (.17, -.05), (.165, -.055), (.05, .06)], TEAL[1], PAINT, 14, (x, 4.27, 1.56), rot(X, -.9) if i != 1 else rot(X, 1.9), .006)
    return p


def cut(u, t, field):
    """The part of a grid where field < 0, its edge drawn through the cells and not along them. Gives points and triangles."""
    P, F, seen = [], [], {}
    ny, nx = u.shape

    def corner(j, i):
        k = (j, i)
        if k not in seen:
            seen[k] = len(P); P.append((u[j, i], t[j, i]))
        return seen[k]

    def edge(a, b):
        k = (min(a, b), max(a, b))
        if k not in seen:
            fa, fb = field[a], field[b]
            q = fa / (fa - fb)
            seen[k] = len(P); P.append((u[a] + (u[b] - u[a]) * q, t[a] + (t[b] - t[a]) * q))
        return seen[k]

    for j in range(ny - 1):
        for i in range(nx - 1):
            cs = ((j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i))
            if all(field[c] >= 0 for c in cs):
                continue
            for tri in ((cs[0], cs[1], cs[2]), (cs[0], cs[2], cs[3])):
                poly = []
                for a, b in zip(tri, tri[1:] + tri[:1]):
                    if field[a] < 0:
                        poly.append(corner(*a))
                    if (field[a] < 0) != (field[b] < 0):
                        poly.append(edge(a, b))
                F += [[poly[0], poly[k], poly[k + 1]] for k in range(1, len(poly) - 1)]
    return np.array(P), F


def poster(p, r, face, band):
    """The paper: coats that peel along noise, each curling at its edge."""
    w, h = 13.4, 3.76
    nx, ny = 168, 48
    u, t = np.meshgrid(np.linspace(-w / 2, w / 2, nx + 1), np.linspace(4.22, 4.22 + h, ny + 1))
    waves = [(r.uniform(.4, 3.2), r.random() * 6, r.uniform(.8, 4.5), r.random() * 6) for _ in range(7)]
    small = [(r.uniform(6, 15), r.random() * 6, r.uniform(6, 15), r.random() * 6) for _ in range(6)]

    def worn(x, y):
        q = sum(np.sin(x * a + b) * np.sin(y * c + d) for a, b, c, d in waves) / 2.6
        q = q + .06 * sum(np.sin(x * a + y * 2 + b) * np.sin(y * c - x * 2 + d) for a, b, c, d in small)
        return q + .5 * np.exp(-((y - 8.0) / .5) ** 2) + .25 * np.exp(-((y - 4.2) / .3) ** 2) + .35 * np.abs(x / 6.7) ** 6

    # a low sun over four strips of prairie, and a border, as the board always had: how far outside them a point is
    slab_ = lambda x, y, cx, cy, a, b: np.maximum(np.abs(x - cx) - a, np.abs(y - cy) - b)
    sun = np.maximum(np.hypot(u + 4.68, t - 6.45) - 1., 6.02 - t)
    marks = [sun] + [slab_(u, t, -4.68, 5. + k * .24, 1.55 - k * .135, .075) for k in range(4)]
    marks += [slab_(u, t, s * 6.41, 6.11, .05, 1.68) for s in (-1, 1)] + [slab_(u, t, 0, y, 6.46, .05) for y in (4.48, 7.74)]
    for tone, limit, out, shapes, kind in (("9a8d70", .98, .064, None, BONE), (face, .62, .070, None, PAINT), (band, .60, .0745, marks, PAINT), ("27231f", .60, .0735, [slab_(u, t, 1.6, 5.1, 4.45, .31)], PAINT)):		# a dark strip, so that the small line can be read
        for shape in shapes or [None]:
            f = (worn(u, t) - limit) * .35
            P, F = cut(u, t, f if shape is None else np.maximum(f, shape))
            if F:
                curl = out + .035 * np.clip((worn(P[:, 0], P[:, 1]) + .12 - limit) * 4, 0, 1)
                p.add(np.column_stack([P, curl]), F, P * .7, tone, kind)


def fence(seed):
    """Six metres of patched iron fence along one side of a lot, centred on its middle, running along Z."""
    p = Piece(seed)
    r = p.rng
    q = rot(Y, math.pi / 2)
    for z in (-2.7, .15, 3.0):
        p.tube([(0, -.1, z), (r.normal() * .03, 2.5, z + r.normal() * .03)], .045, STEEL[2], IRON, 9)
    for y in (.45, 1.25):
        p.tube([(-.05, y, -2.9), (-.05, y + .02, 3.05)], .024, STEEL[2], IRON, 7)
    z = -2.9
    while z < 2.9:
        w = min(r.uniform(.6, .95), 3.02 - z)
        if r.random() > .05:
            p.sheet(w + .04, r.uniform(1.45, 2.15), SHEETS[int(r.integers(len(SHEETS)))], IRON if r.random() < .65 else PAINT, (.02 + r.uniform(0, .03), .02, z + w / 2), q @ rot(Z, r.normal() * .02), bend=.03, torn=.25, fine=4, rise=.3)
        z += w
    return p


def signpost(seed, tone):
    """The price sign by the road: a pole, a lit box gone dark, and a strip of colour. The words hang in front of it."""
    p = Piece(seed)
    r = p.rng
    p.lathe([(.28, -.1), (.28, .10), (.17, .16), (.11, .20), (.10, 2.8)], STEEL[2], IRON, 14, (0, 0, 0))
    box(p, 2.74, 1.65, .24, "262f32", PAINT, (0, 2.775, 0), None, .05)
    for s in (-1, 1):
        t = rot(Y, 0 if s > 0 else math.pi)
        box(p, 2.60, .46, .03, tone, PAINT, t @ np.array([0, 3.92, .125]), t, .012)
        for y in (2.83, 3.30, 3.86, 4.38):
            p.bar((2.66, .035, .035), STEEL[0], PAINT, t @ np.array([0, y, .125]), t, .008)
        for x in (-1.31, 1.31):
            p.bar((.045, 1.58, .04), STEEL[0], PAINT, t @ np.array([x, 3.6, .125]), t, .008)
    # an arrow of dead bulbs over the top, pointing in
    path = [(-1.5, 4.55, .0), (-.4, 4.86, .0), (.7, 4.82, .0), (1.42, 4.50, .0), (1.62, 4.05, 0)]
    p.tube(path, .05, tone, PAINT, 8)
    k = np.linspace(0, 4, 13)
    h = np.array(path)
    for i in k:
        c = np.array([np.interp(i, range(5), h[:, a]) for a in range(3)])
        if r.random() > .2:
            p.lathe([(0, .05), (.022, .035), (.026, 0)], "cfc3a0", BONE, 8, c + (0, 0, .05), rot(X, math.pi / 2))
    return p


def kerb(seed):
    """Low wall at the lot's mouth, with its warning paint nearly gone."""
    p = Piece(seed)
    r = p.rng
    x = -.925
    for i in range(3):
        w = (.62, .66, .57)[i]
        box(p, w - .012, .50 - (.1 if i == seed % 3 else 0), .48, LIME[int(r.integers(4))], STONE, (x + w / 2, 0, r.normal() * .012), rot(Y, r.normal() * .015), .05)
        x += w
    for i in range(4):
        box(p, .17, .40, .012, "a8873a", PAINT, (-.69 + i * .45, .04, .248), rot(Z, .30), .003)
    rock(p, (.7, .04, .42), .11, 5, LIME[0], None)
    rock(p, (-.2, .03, .40), .07, 8, LIME[1], None)
    return p


STOPS = {
    "station": lambda: station(3), "pump_a": lambda: pump(3), "pump_b": lambda: pump(4),
    "market": lambda: market(5, True), "market_bare": lambda: market(5, False), "rest": lambda: rest(7), "table_a": lambda: table(3), "table_b": lambda: stall(6), "table_c": lambda: table(9, False),
    "board_0": lambda: billboard(3, 0), "board_1": lambda: billboard(4, 1), "board_2": lambda: billboard(5, 2), "board_3": lambda: billboard(6, 3),
    "fence_a": lambda: fence(3), "fence_b": lambda: fence(8), "sign_red": lambda: signpost(3, RED[0]), "sign_teal": lambda: signpost(4, TEAL[0]), "drum_0": lambda: barrel(3, TEAL[0]), "drum_1": lambda: barrel(4, "7d4a2c"), "drum_2": lambda: barrel(5, "3a3f3c", True),
    "kerb_a": lambda: kerb(3), "kerb_b": lambda: kerb(4),
}

if __name__ == "__main__":
    only = sys.argv[2].split(",") if len(sys.argv) > 2 else STOPS
    save(sys.argv[1], {k: STOPS[k]() for k in only})
