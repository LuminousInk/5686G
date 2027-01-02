"""What stands in two rooms: the vault at Dealey Crater and the control room at Poseidon. rooms.glb. python3 tools/look/rooms.py <rooms.glb>
Pieces stand on the floor with their backs at z = 0 and face +Z unless they say otherwise. See scrap.py for the tools."""
import math
import sys

import numpy as np

import scrap
import things
from mart import Piece
from plant import cog
from scrap import BONE, CLOTH, IRON, NEON, PAINT, RUBBER, SACK, STONE, WIRE, WOOD, X, Y, Z, aim, candles, rag, rot, save
from things import box, carton

BRASS = ["8a6d34", "7c6130", "977a40"]
STEEL = ["77746b", "696760", "5b5952", "84817a"]
BLACK = ["1d1c1a", "262421"]
ENAMEL = ["5d6b5c", "54614f", "667362"]
OAK = ["4a3421", "55402a", "3e2c1c"]
SAFE = ["7b7a72", "74726a", "84827a"]
NOTES = ["7f8a66", "8c9472", "747d5b", "99a07f"]
PAPER = ["b9ad8c", "a89b79", "c4b998", "93876a"]
AMBER, RED, GREEN = "ff9a3c", "ff3a24", "58d68a"


def words(p, *rest, **more):
    scrap.words(p, *rest, **{"loose": 0., "px": 12, **more})


def dial(p, at, r, turn, r_, needle=None, rim=BRASS[0]):
    """A pressure gauge: brass rim, pale face, ticks, a needle."""
    t = np.eye(3) if turn is None else turn
    q = Piece(5)
    q.lathe([(r, 0), (r * 1.06, .012), (r * 1.04, .035), (r * .9, .035), (r * .88, .016)], rim, PAINT, 22, (0, 0, 0), rot(X, math.pi / 2))
    q.lathe([(0, .0165), (r * .89, .016)], "a99d7e", BONE, 22, (0, 0, 0), rot(X, math.pi / 2))
    for i in range(9):
        a = math.radians(225 - i * 33.75)
        q.bar((r * .15, r * .03, .003), BLACK[0], RUBBER, (math.cos(a) * r * .74, math.sin(a) * r * .74, .018), rot(Z, a), .0005)
    a = math.radians(225 - 270 * (r_.random() ** 2 if needle is None else needle))
    q.bar((r * .78, r * .05, .004), "7a2a1e", PAINT, (math.cos(a) * r * .28, math.sin(a) * r * .28, .022), rot(Z, a), .0008)
    q.lathe([(0, .03), (r * .09, .028), (r * .1, .018)], rim, PAINT, 10, (0, 0, 0), rot(X, math.pi / 2))
    p.put(q, at, t)


def bulb(p, at, r, turn, tone, lit):
    """A pilot lamp in a brass collar."""
    t = np.eye(3) if turn is None else turn
    p.lathe([(r * 1.35, 0), (r * 1.3, .012), (r, .014)], BRASS[1], PAINT, 12, at, t @ rot(X, math.pi / 2))
    p.lathe([(r, .010), (r * .85, .010 + r * .55), (r * .4, .010 + r * .9), (0, .010 + r)], tone if lit else {"ff9a3c": "4d351c", "ff3a24": "451a14", "58d68a": "23402e"}[tone], NEON if lit else PAINT, 12, at, t @ rot(X, math.pi / 2))


def wheel(p, at, r, turn, tone="7a2a1e"):
    """A valve's handwheel, facing along turn's z."""
    t = np.eye(3) if turn is None else turn
    q = Piece(3)
    a = np.linspace(0, 2 * math.pi, 25)
    q.tube(np.column_stack([np.cos(a) * r, np.sin(a) * r, a * 0]), r * .085, tone, PAINT, 7)
    for k in range(5):
        b = k * 2 * math.pi / 5; q.tube([(0, 0, -.01), (math.cos(b) * r, math.sin(b) * r, 0)], r * .06, tone, PAINT, 6)
    q.lathe([(0, .03), (r * .2, .025), (r * .2, -.03), (r * .1, -.10), (r * .1, -.22)], STEEL[1], IRON, 10, (0, 0, 0), rot(X, math.pi / 2))
    p.put(q, at, t)


def lever(p, at, L, lean, turn):
    """A switch lever out of its slot, a black ball on the end."""
    t = (np.eye(3) if turn is None else turn) @ rot(X, lean)
    a = np.asarray(at, float)
    p.tube([a, a + t @ (0, L, 0)], .009, STEEL[3], IRON, 7)
    p.lathe([(0, 0), (.024, .010), (.030, .028), (.022, .05), (0, .058)], BLACK[0], RUBBER, 10, a + t @ (0, L - .01, 0), t)


# ---- the vault

def boxes(seed, W=3., H=2.9, D=.55):
    """A wall of safe deposit boxes. Somebody had a week and a crowbar."""
    p = Piece(seed)
    r = p.rng
    box(p, W, H, .03, "242321", PAINT, (0, 0, .015)); box(p, W, .09, D, "4a4842", PAINT, (0, H - .09, D / 2)); box(p, W, .14, D, "3a3935", PAINT, (0, 0, D / 2))
    for x in (-W / 2 + .03, W / 2 - .03):
        box(p, .06, H, D, "4a4842", PAINT, (x, 0, D / 2))
    rows = [.42, .42, .30, .30, .21, .21, .21, .21, .15, .15]
    y, no = .14, 100 * seed
    for h in rows:
        n = 6 if h > .4 else 8 if h > .25 else 12
        w = (W - .12) / n
        box(p, W - .12, .012, D - .02, "3a3935", PAINT, (0, y - .006, D / 2), None, .002)
        for i in range(n):
            x = -W / 2 + .06 + w * (i + .5)
            no += 1
            fate = r.random()
            if fate < .70:
                turn, hinge = None, 0.
                box(p, w - .014, h - .014, .018, SAFE[int(r.integers(3))], PAINT, (x, y, D - .006), None, .004)
                p.lathe([(.020, 0), (.020, .008), (.010, .010), (0, .004)], BRASS[int(r.integers(3))], PAINT, 9, (x - w * .18, y + h * .42, D + .003), rot(X, math.pi / 2))
                if w > .3 or r.random() < .7:
                    p.lathe([(.020, 0), (.020, .008), (.010, .010), (0, .004)], BRASS[0], PAINT, 9, (x + w * .18, y + h * .42, D + .003), rot(X, math.pi / 2))
                box(p, .062, .026, .004, BRASS[2], PAINT, (x, y + h * .74, D + .003), None, .001)
                continue
            box(p, .010, h, D - .04, "3a3935", PAINT, (x - w / 2, y, D / 2), None, .002); box(p, .010, h, D - .04, "3a3935", PAINT, (x + w / 2, y, D / 2), None, .002)
            if fate < .90:
                # The door hangs off its hinge, bent.
                a = r.uniform(1.0, 2.3)
                t = rot(Y, -a) @ rot(Z, r.normal() * .07)
                c = np.array([x - w / 2 + .01, y, D]) + t @ (w / 2, 0, 0)
                box(p, w - .016, h - .016, .016, SAFE[int(r.integers(3))], PAINT, c, t, .004)
            if fate > .80:
                # The tin is half out.
                out = r.uniform(.05, .34)
                q = Piece(no)
                tw, th, td = w - .05, h * .62, D - .12
                box(q, tw, .006, td, "8b887c", PAINT, (0, 0, 0), None, .001)
                for s in (-1, 1):
                    box(q, .005, th, td, "8b887c", PAINT, (s * tw / 2, 0, 0), None, .001); box(q, tw, th, .005, "8b887c", PAINT, (0, 0, s * td / 2), None, .001)
                if r.random() < .5:
                    for k in range(5):
                        box(q, tw * .7, .003, .2, PAPER[k % 4], BONE, (r.normal() * .01, th * .7 + k * .006, r.normal() * .03), rot(Y, r.normal() * .2), .0005)
                p.put(q, (x, y + .006, D / 2 + out), rot(X, out * .25))
        y += h
    return p


def grille(seed, W=3., H=2.9, door=False):
    """The cage in front of the boxes: brass bars in a steel frame on an oak plinth. With a door, the gap is open and the leaf hangs."""
    p = Piece(seed)
    r = p.rng
    x0 = -W / 2
    gap = (.1, 1.2) if door else None
    for x in [x0 + .03, W / 2 - .03] + ([gap[0], gap[1]] if door else []):
        box(p, .07, H, .07, BRASS[1], PAINT, (x, 0, 0), None, .012)
        p.lathe([(0, .10), (.030, .085), (.042, .05), (.030, .015), (.045, 0)], BRASS[2], PAINT, 12, (x, H, 0))
    box(p, W, .07, .06, BRASS[1], PAINT, (0, H - .07, 0), None, .01); box(p, W, .05, .05, BRASS[1], PAINT, (0, 2.28, 0), None, .008)

    def run(q, a, b, lo=.62):
        n = max(2, int((b - a) / .105))
        box(q, b - a, lo - .04, .045, OAK[0], WOOD, ((a + b) / 2, .04, 0), None, .006)
        for k in range(max(1, int((b - a) / .7))):
            m = max(1, int((b - a) / .7)); w = (b - a) / m
            for z in (-.028, .028):
                box(q, w - .14, lo - .22, .014, OAK[1], WOOD, (a + w * (k + .5), .13, z), None, .006)
        box(q, b - a, .05, .08, BRASS[1], PAINT, ((a + b) / 2, lo, 0), None, .008)
        for k in range(1, n):
            x = a + (b - a) * k / n
            if r.random() < .05:
                continue
            bow = r.normal() * .05 if r.random() < .12 else 0
            q.tube([(x, lo + .04, 0), (x + bow * .6, 1.4, bow), (x, 2.28, 0)], .0085, BRASS[k % 3], PAINT, 7)
            q.lathe([(0, .02), (.016, .012), (.016, -.012), (0, -.02)], BRASS[2], PAINT, 8, (x + bow * .6, 1.4, bow))
            if k % 2:
                q.tube([(x, 2.33, 0), (x, H - .06, 0)], .0085, BRASS[1], PAINT, 6)

    if not door:
        run(p, x0 + .06, W / 2 - .06)
        return p
    run(p, x0 + .06, gap[0] - .03); run(p, gap[1] + .03, W / 2 - .06)
    leaf = Piece(seed + 1)
    for x in (.02, 1.02):
        box(leaf, .05, 2.2, .045, BRASS[1], PAINT, (x, .03, 0), None, .008)
    box(leaf, 1., .05, .045, BRASS[1], PAINT, (.52, 2.18, 0), None, .008)
    run(leaf, .05, 1.)
    box(leaf, .10, .20, .09, BRASS[0], PAINT, (.95, 1.02, 0), None, .01)
    p.put(leaf, (gap[0] + .05, 0, 0), rot(Y, 1.95) @ rot(Z, -.02))
    return p


def great_door(seed, R=1.52):
    """The round door, off its frame and leaned on the wall: bolts out all round, the wheel still on it. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    q = Piece(seed + 1)
    f = rot(X, math.pi / 2)
    q.lathe([(0, 0), (R * .92, 0), (R, .05), (R, .20), (R * .94, .24), (R * .94, .32), (R * .84, .36), (R * .80, .36), (R * .79, .33), (R * .44, .33), (R * .42, .36), (R * .30, .36), (R * .28, .33), (0, .33)], STEEL[0], PAINT, 72, (0, 0, 0), f)
    for k in range(20):
        a = k * 2 * math.pi / 20; u = np.array([math.cos(a), math.sin(a), 0])
        q.lathe([(0, .24), (.050, .235), (.062, .21), (.062, 0)], STEEL[3], IRON, 14, u * (R - .03) + (0, 0, .125), aim(u))
        q.lathe([(0, .02), (.028, .018), (.030, 0)], BRASS[1], PAINT, 8, u * R * .88 + (0, 0, .36), f)
    for k in range(8):
        a = k * math.pi / 4 + .2; u = np.array([math.cos(a), math.sin(a), 0]); t = rot(Z, a)
        q.bar((R * .36, .075, .05), BRASS[k % 3], PAINT, u * R * .62 + (0, 0, .36), t, .012)
        q.lathe([(0, .05), (.05, .045), (.06, .02), (.06, 0)], STEEL[1], IRON, 12, u * R * .76 + (0, 0, .36), f)
    for k in range(5):
        a = k * 2 * math.pi / 5 + .3; u = np.array([math.cos(a), math.sin(a), 0])
        q.tube([(0, 0, .58), u * .44 + (0, 0, .58)], .020, STEEL[3], IRON, 8); q.lathe([(0, .10), (.03, .09), (.034, .05), (.026, 0)], BLACK[0], RUBBER, 10, u * .42 + (0, 0, .58), aim(u))
    q.lathe([(0, .66), (.07, .65), (.10, .60), (.10, .54), (.05, .50), (.05, .34)], BRASS[0], PAINT, 18, (0, 0, 0), f)
    for s in (-1, 1):
        q.lathe([(0, .44), (.055, .43), (.075, .40), (.075, .36)], BRASS[1], PAINT, 16, (s * .24, .30, 0), f)
        q.lathe([(0, .441), (.05, .44)], "a99d7e", BONE, 16, (s * .24, .30, .001), f)
    p.put(q, (0, R + .20, .02), rot(X, -.13) @ rot(Z, .7))
    for s in (-1, 1):
        box(p, .22, .20, .62, OAK[2], WOOD, (s * .62, 0, .34), rot(Y, r.normal() * .1), .015)
    return p


def strap(p, at, yaw, tone, r, h=.045):
    """A bundle of notes in its paper band."""
    t = rot(Y, yaw) @ rot(X, r.normal() * .03)
    box(p, .156, h, .067, tone, BONE, at, t, .003); box(p, .034, h + .004, .070, "b9ad8c", BONE, np.asarray(at, float) - (0, .002, 0), t, .001)


def money(seed, layers=8):
    """A pallet of old money. Nobody has wanted it for two hundred years but the mice."""
    p = Piece(seed)
    r = p.rng
    for z in (-.42, 0, .42):
        box(p, 1.2, .09, .09, OAK[1], WOOD, (0, .02, z))
    for k in range(7):
        box(p, .13, .022, 1., OAK[k % 3], WOOD, (-.53 + k * .177, .11, 0), None, .004)
    for j in range(layers):
        for a in range(6):
            for b in range(12):
                edge = a in (0, 5) or b in (0, 11)
                if not edge and j < layers - 3 and (a - 5) * .9 + (11 - b) * -.5 + j * .8 < -2.5:
                    continue
                # One corner has slid off.
                if (a - 5) * .9 + (11 - b) * -.5 + j * .8 > 1.2 + r.normal() * .9:
                    continue
                strap(p, (-.45 + a * .18, .134 + j * .050, -.44 + b * .080), r.normal() * .05, NOTES[int(r.integers(4))], r)
    for k in range(26):
        strap(p, (.70 + abs(r.normal()) * .24, .004 + (k % 3) * .03, r.uniform(-.1, .75)), r.uniform(0, 3.1), NOTES[k % 4], r)
    rag(p, (0, .60, -.42), 1.3, .55, "6f6a52", rot(X, .08), seed, .7)
    return p


def drift(seed, R=1.5, n=130):
    """Slips, notes and ledgers all over the floor."""
    p = Piece(seed)
    r = p.rng
    for k in range(n):
        a, d = r.uniform(0, 6.28), R * math.sqrt(r.random())
        w, h = (.066, .156) if r.random() < .5 else (.21, .28) if r.random() < .6 else (.10, .14)
        t = rot(Y, r.uniform(0, 6.28)) @ rot(X, r.normal() * .04) @ rot(Z, r.normal() * .04)
        x, z = np.meshgrid(np.linspace(-w / 2, w / 2, 3), np.linspace(-h / 2, h / 2, 4), indexing="ij")
        lift = r.uniform(.0, .05) if r.random() < .3 else .004
        v = np.column_stack([x.ravel(), (.005 + k * .00006 + lift * (np.abs(x / w * 2) ** 2 + (z / h * 2) ** 2 * r.random()) / 2).ravel(), z.ravel()])
        f = [q for i in range(2) for j in range(3) for q in ([i * 4 + j, i * 4 + j + 1, i * 4 + j + 5], [i * 4 + j, i * 4 + j + 5, i * 4 + j + 4])]
        p.add(v, f, v[:, [0, 2]], (NOTES if w < .08 else PAPER)[int(r.integers(4))], BONE, at=(math.cos(a) * d, 0, math.sin(a) * d * .8), turn=t)
    for k in range(5):
        a, d = r.uniform(0, 6.28), R * r.uniform(.2, .8)
        ledger(p, (math.cos(a) * d, .004, math.sin(a) * d * .8), rot(Y, r.uniform(0, 6)), k + seed, r.random() < .5)
    return p


def ledger(p, at, turn, k, open_=False):
    tone = ["4b2a20", "2c3a34", "3d3524", "5a2c22"][k % 4]
    at = np.asarray(at, float)
    if open_:
        for s in (-1, 1):
            t = turn @ rot(Z, s * .07)
            box(p, .24, .018, .34, PAPER[k % 4], BONE, at + t @ (s * .122, .006, 0), t, .004); box(p, .25, .006, .36, tone, BONE, at + t @ (s * .125, 0, 0), t, .002)
    else:
        box(p, .25, .045, .35, PAPER[k % 4], BONE, at + turn @ (.004, .006, 0), turn, .003)
        box(p, .26, .006, .36, tone, BONE, at, turn, .002); box(p, .26, .006, .36, tone, BONE, at + turn @ (0, .051, 0), turn, .002); box(p, .012, .055, .36, tone, BONE, at + turn @ (-.130, .001, 0), turn, .003)


def shelves(seed, W=2.4, H=2.5, D=.42):
    """Steel shelving: ledgers on their ends, tied files, boxes. A bay or two has let go."""
    p = Piece(seed)
    r = p.rng
    for x in (-W / 2, 0, W / 2):
        for z in (.03, D - .03):
            box(p, .035, H, .035, STEEL[1], PAINT, (x, 0, z), None, .004)
    for b in range(2):
        cx = -W / 4 + b * W / 2
        for j in range(5):
            y = .12 + j * .52
            sag = rot(Z, .16 * (1 if b else -1)) if r.random() < .14 else None
            box(p, W / 2 - .03, .025, D, STEEL[0], PAINT, (cx, y, D / 2), sag, .004)
            if sag is not None:
                continue
            x = cx - W / 4 + .05
            kind = r.random()
            while x < cx + W / 4 - .08 and j < 4:
                if kind < .55:
                    w = r.uniform(.035, .075); h = r.uniform(.30, .40)
                    if r.random() < .84:
                        lean = rot(Z, r.normal() * .05 if r.random() < .8 else -.25)
                        box(p, w, h, .27, ["4b2a20", "2c3a34", "3d3524", "5a2c22", "6a5a3a"][int(r.integers(5))], BONE, (x + w / 2, y + .026, D / 2 + .03), lean, .006)
                        box(p, w * .7, .04, .005, BRASS[2], PAINT, np.array([x + w / 2, y + .026, D / 2 + .03]) + lean @ (0, h * .7, .136), lean, .001)
                    x += w + .006
                elif kind < .8:
                    w = r.uniform(.30, .36)
                    if x + w < cx + W / 4 - .02:
                        p.put(carton(seed * 9 + j, w, r.uniform(.22, .30), .34), (x + w / 2, y + .026, D / 2), rot(Y, r.normal() * .06))
                    x += w + .03
                else:
                    w = .24
                    for k in range(int(r.integers(4, 13))):
                        box(p, w, .020, .32, PAPER[int(r.integers(4))], BONE, (x + w / 2 + r.normal() * .006, y + .026 + k * .021, D / 2 + .02), rot(Y, r.normal() * .04), .003)
                    x += w + .05
    return p


def counting(seed):
    """The counting table: green baize, a coin scale, sacks, trays, a lamp with a glass shade still burning. Middle at the origin."""
    p = Piece(seed)
    r = p.rng
    W, D, H = 2.3, 1.05, .78
    box(p, W, .05, D, OAK[0], WOOD, (0, H - .05, 0), None, .01); box(p, W - .16, .008, D - .16, "33463a", SACK, (0, H - .002, 0), None, .002)
    for x in (-W / 2 + .1, W / 2 - .1):
        for z in (-D / 2 + .1, D / 2 - .1):
            p.lathe([(.032, 0), (.045, .05), (.028, .12), (.050, .35), (.036, .60), (.055, H - .06)], OAK[1], WOOD, 14, (x, 0, z))
    box(p, W - .2, .12, .03, OAK[1], WOOD, (0, H - .17, D / 2 - .09)); box(p, W - .2, .12, .03, OAK[1], WOOD, (0, H - .17, -D / 2 + .09))
    # scale
    p.lathe([(0, .03), (.10, .025), (.12, 0)], BRASS[0], PAINT, 20, (-.55, H, -.1)); p.tube([(-.55, H + .02, -.1), (-.55, H + .42, -.1)], .011, BRASS[2], PAINT, 8)
    p.tube([(-.78, H + .37, -.1), (-.55, H + .41, -.1), (-.32, H + .43, -.1)], .008, BRASS[2], PAINT, 7)
    for x, y in ((-.78, .37), (-.32, .43)):
        for k in range(3):
            a = k * 2.1; p.tube([(x, H + y, -.1), (x + math.cos(a) * .085, H + y - .28, -.1 + math.sin(a) * .085)], .0018, BRASS[1], PAINT, 4)
        p.lathe([(0, .0), (.06, .008), (.095, .028), (.09, .028), (.055, .012), (0, .005)], BRASS[0], PAINT, 18, (x, H + y - .30, -.1))
    for k in range(40):
        a, d = r.uniform(0, 6.28), .05 * math.sqrt(r.random())
        p.lathe([(0, .003), (.012, .003), (.012, 0)], BRASS[k % 3], PAINT, 9, (-.78 + math.cos(a) * d, H + .08 + k * .0006, -.1 + math.sin(a) * d), rot(X, r.normal() * .2))
    # coins in columns, and a sack that has split
    for i in range(7):
        for j in range(3):
            n = int(r.integers(2, 16)); p.lathe([(0, n * .0035), (.0135, n * .0035), (.0135, 0)], BRASS[(i + j) % 3], PAINT, 10, (.05 + i * .036, H + .006, .22 + j * .036))
    for k, (x, z, s) in enumerate(((.72, -.18, 1.), (.95, .05, .85), (.60, .12, .7))):
        p.lathe([(0, 0), (.10 * s, 0), (.135 * s, .05 * s), (.125 * s, .14 * s), (.055 * s, .21 * s), (.05 * s, .23 * s), (.075 * s, .27 * s), (.03 * s, .265 * s), (0, .24 * s)], "7d7152", SACK, 18, (x, H + .004, z), wave=lambda t, i: .010 * math.sin(5 * t + i + k))
        words(p, "$", .09 * s, .003, BLACK[1], PAINT, (x, H + .08 * s, z + .134 * s), rot(X, -.1))
    # lamp
    p.lathe([(0, .03), (.085, .025), (.10, 0)], BRASS[1], PAINT, 20, (.18, H, -.30)); p.tube([(.18, H + .02, -.30), (.18, H + .36, -.30)], .010, BRASS[2], PAINT, 8)
    n = 16
    a = np.linspace(-1.25, 1.25, n)
    for s, d in ((.082, 0.), (.078, .001)):
        v = np.array([[x + .18, H + .33 + math.cos(b) * s, -.27 + math.sin(b) * s] for x in (-.15, .15) for b in a])
        f = [q for i in range(n - 1) for q in ([i, i + 1, n + i + 1], [i, n + i + 1, n + i])]
        p.add(v, f if s > .08 else [q[::-1] for q in f], np.column_stack([np.repeat([0, .3], n), np.tile(a * .08, 2)]), "1f5a3c" if s > .08 else "7ab88c", PAINT if s > .08 else NEON)
    p.tube([(.06, H + .36, -.27), (.30, H + .36, -.27)], .016, "ffd79a", NEON, 8)
    for k in range(3):
        ledger(p, (-.15 + k * .05, H + .006 + k * .055 * (k < 2), .02 + k * .12), rot(Y, r.normal() * .5), k + 2, k == 2)
    for k in range(6):
        strap(p, (-.98 + (k % 3) * .17, H + .006 + (k // 3) * .046, .25), r.normal() * .06, NOTES[k % 4], r)
    return p


# ---- the control room

def console(seed, W=3.2):
    """A length of control desk: gauges in the upstand, lamps and levers on the slope. Backs on a wall, faces +Z."""
    p = Piece(seed)
    r = p.rng
    T = ENAMEL[seed % 3]
    box(p, W, .80, .62, T, PAINT, (0, .08, .40), None, .02); box(p, W - .06, .08, .52, BLACK[0], RUBBER, (0, 0, .38))
    for k in range(4):
        x = -W / 2 + W * (k + .5) / 4
        box(p, W / 4 - .07, .60, .02, ENAMEL[(seed + 1) % 3], PAINT, (x, .17, .71), None, .008)
        for j in range(5):
            box(p, W / 4 - .32, .010, .012, BLACK[1], RUBBER, (x, .28 + j * .035, .722), None, .002)
        box(p, .10, .014, .03, BRASS[0], PAINT, (x, .62, .73), None, .004)
    s = rot(X, .34)		# the slope
    top = np.array([0, .885, .50])
    box(p, W, .05, .56, T, PAINT, top, s, .012)
    box(p, W - .05, .008, .50, BLACK[1], PAINT, top + s @ (0, .05, 0), s, .003)
    box(p, W, .56, .20, T, PAINT, (0, .90, .14), None, .02); box(p, W - .08, .46, .012, BLACK[1], PAINT, (0, .95, .242), None, .004)
    box(p, W + .03, .035, .25, BRASS[1], PAINT, (0, 1.45, .14), None, .01)
    n = int(W / .32)
    for i in range(n):
        x = -W / 2 + .2 + i * (W - .4) / (n - 1)
        big = (i + seed) % 3 == 0
        if r.random() < .9:
            dial(p, (x, 1.20, .248), .115 if big else .078, None, r)
        else:
            p.tube([(x, 1.2, .24), (x + .03, 1.14, .34), (x - .02, 1.02, .36)], .006, "7a2a1e", RUBBER, 5)		# the gauge is gone, its wires are not
        box(p, .13, .030, .004, BRASS[2], PAINT, (x, 1.015, .250), None, .001)
    for i in range(int(W / .135)):
        x = -W / 2 + .16 + i * .135
        c = top + s @ (x, .058, -.17)
        bulb(p, c, .018, s @ rot(X, -math.pi / 2), [AMBER, RED, GREEN][int(r.integers(3))], r.random() < .22)
        if i % 2 == 0:
            c = top + s @ (x, .058, .0)
            box(p, .030, .006, .16, BRASS[1], PAINT, c, s, .002); lever(p, c, r.uniform(.11, .15), r.choice([-.5, .5, .42, -.1]), s)
        else:
            c = top + s @ (x, .058, .02)
            p.lathe([(0, .03), (.022, .03), (.026, .012), (.034, .0)], BLACK[0], RUBBER, 12, c, s); p.bar((.006, .004, .03), "b9ad8c", PAINT, c + s @ (0, .032, 0), s @ rot(Y, r.uniform(-2, 2)), .001)
        box(p, .07, .004, .022, PAPER[1], BONE, top + s @ (x, .058, .16), s, .001)
    return p


def switchboard(seed, W=3., H=3.1):
    """Slate panels in an iron frame: knife switches, meters, fuses, bus bars over the top. Backs on a wall, faces +Z."""
    p = Piece(seed)
    r = p.rng
    F = .42
    for x in (-W / 2, -W / 6, W / 6, W / 2):
        box(p, .06, H, .06, BLACK[1], IRON, (x, 0, F - .04), None, .008); p.tube([(x, H - .3, F - .04), (x, H - .1, .02)], .016, BLACK[1], IRON, 6)
    for y in (.06, H - .06):
        box(p, W + .06, .06, .07, BLACK[1], IRON, (0, y, F - .04), None, .008)
    for k in range(3):
        cx = -W / 3 + k * W / 3
        w = W / 3 - .08
        for y, h in ((.16, .86), (1.06, 1.10), (2.20, .76)):
            box(p, w, h, .035, ["2b2e2f", "313332", "282a2c"][int(r.integers(3))], RUBBER, (cx, y, F), None, .006)
            for u in (-1, 1):
                for v in (.05, h - .05):
                    p.lathe([(0, .012), (.012, .010), (.014, 0)], BRASS[1], PAINT, 8, (cx + u * (w / 2 - .04), y + v, F + .018), rot(X, math.pi / 2))
        for j in range(2):
            dial(p, (cx - .2 + j * .4, 2.60, F + .018), .145, None, r, None, BLACK[0])
        for j in range(4):
            bulb(p, (cx - .27 + j * .18, 2.32, F + .018), .022, None, [RED, AMBER, GREEN, AMBER][j], r.random() < .3)
        # knife switches
        for j in range(3):
            x = cx - .28 + j * .28
            a = r.choice([.0, 1.1, 1.25])
            box(p, .15, .05, .03, "a99d7e", BONE, (x, 1.24, F + .018)); box(p, .15, .05, .03, "a99d7e", BONE, (x, 1.66, F + .018))
            t = rot(X, a)
            for s in (-.045, .045):
                box(p, .012, .05, .05, "9a5a34", PAINT, (x + s, 1.66, F + .05)); box(p, .016, .42, .008, "9a5a34", PAINT, np.array([x + s, 1.265, F + .06]), t, .002)
            c = np.array([x, 1.265, F + .06])
            box(p, .13, .03, .02, BLACK[0], RUBBER, c + t @ (0, .42, 0), t, .006); p.lathe([(.012, 0), (.018, .04), (.014, .10), (0, .11)], BLACK[0], RUBBER, 9, c + t @ (0, .43, .01), t @ rot(X, .9))
            box(p, .11, .03, .004, BRASS[2], PAINT, (x, 1.84, F + .019), None, .001)
        # fuses and meters low down
        for j in range(4):
            x = cx - .27 + j * .18
            if r.random() < .8:
                p.lathe([(.026, 0), (.030, .02), (.022, .03), (.022, .15), (.030, .16), (.026, .18), (0, .18)], "b5aa8c", BONE, 11, (x, .32, F + .05))
            box(p, .05, .03, .05, BRASS[1], PAINT, (x, .29, F + .04)); box(p, .05, .03, .05, BRASS[1], PAINT, (x, .50, F + .04))
        dial(p, (cx, .78, F + .018), .09, None, r)
    for j in range(3):
        y = H + .10 + j * .12
        p.bar((W, .05, .010), "9a5a34", PAINT, (0, y, .16 + j * .07), None, .002)
        for x in (-W / 2 + .2, 0, W / 2 - .2):
            p.lathe([(.02, 0), (.034, .02), (.022, .04), (.034, .06), (.02, .08)], "8c5a3c", BONE, 10, (x, y - .09, .16 + j * .07))
    for k in range(5):
        x = r.uniform(-W / 2, W / 2); p.tube([(x, .9, F), (x + .05, .5, F + .12), (x + r.normal() * .2, .03, F + .25 + .2 * r.random()), (x + r.normal() * .5, .012, F + .6)], .011, [BLACK[0], "5a2a20", "4a4636"][k % 3], RUBBER, 6)
    return p


def mimic(seed, W=4.6, H=2.0):
    """The board that shows the plant: mains, tanks and valves in brass on dark enamel, its lamps half dead. Hangs at z = 0, faces +Z; y from its foot."""
    p = Piece(seed)
    r = p.rng
    box(p, W, H, .06, "20302c", PAINT, (0, 0, .03), None, .01)
    for y in (0, H):
        box(p, W + .10, .07, .10, BRASS[1], PAINT, (0, y - .035, .05), None, .012)
    for x in (-W / 2, W / 2):
        box(p, .07, H, .10, BRASS[1], PAINT, (x, 0, .05), None, .012)
    words(p, "POSEIDON WORKS", .15, .012, BRASS[2], PAINT, (0, H - .29, .066))
    z = .068
    lines = [[(-2., .45), (-1.1, .45), (-1.1, 1.2), (-.3, 1.2), (-.3, .8), (.6, .8)], [(-2., 1.45), (-1.5, 1.45), (-1.5, .8), (-1.1, .8)], [(.6, .8), (.6, 1.5), (1.5, 1.5), (1.5, .5), (2.05, .5)], [(-.3, .8), (-.3, .3), (1.1, .3), (1.1, .9), (1.5, .9)], [(.6, 1.2), (-.1, 1.2), (-.1, 1.55), (-.7, 1.55)]]
    for k, run in enumerate(lines):
        for (a, b), (c, d) in zip(run, run[1:]):
            box(p, abs(c - a) + .03, abs(d - b) + .03, .012, [BRASS[0], "8c4a34", "5f7f78", BRASS[2], "8c4a34"][k], PAINT, ((a + c) / 2, min(b, d) - .015, z), None, .003)
            bulb(p, ((a + c) / 2, (b + d) / 2, z + .008), .017, None, [AMBER, RED, GREEN][int(r.integers(3))], r.random() < .45)
    for x, y, s in ((-2., .45, 0), (-2., 1.45, 0), (.6, .8, 1), (2.05, .5, 0), (-.7, 1.55, 1), (1.5, 1.5, 1), (-1.1, .8, 1)):
        if s:
            p.lathe([(0, .02), (.10, .02), (.11, 0)], "5f7f78", PAINT, 18, (x, y, z), rot(X, math.pi / 2)); dial(p, (x, y, z + .016), .06, None, r)
        else:
            box(p, .22, .32, .03, "9a8f70", PAINT, (x, y - .16, z), None, .01); box(p, .05, .22 * r.uniform(.3, 1), .012, AMBER, NEON, (x, y - .11, z + .02), None, .003)
    for k in range(10):
        box(p, .20, .045, .005, PAPER[k % 4], BONE, (r.uniform(-2, 2), r.uniform(.12, 1.6), z), rot(Z, r.normal() * .1), .001)
    return p


def manifold(seed, W=3.4, H=6.5):
    """Mains coming up through the floor and away into the roof, with their valves at hand height. Backs on a wall, faces +Z."""
    p = Piece(seed)
    r = p.rng
    for k, (x, s) in enumerate(((-1.35, .11), (-.95, .07), (-.45, .15), (.10, .09), (.50, .09), (1.05, .13), (1.45, .06))):
        tone = ["6a4636", "7a6a4a", "5d6b5c", "6b675d", "6a4636", "5b5952", "7a6a4a"][k]
        z = .30 + (k % 2) * .05
        p.tube([(x, 0, z), (x, H, z)], s, tone, PAINT, 18)
        for y in (.10, 2.3 + .25 * (k % 3), 4.2):
            p.lathe([(s * 1.55, 0), (s * 1.55, .05), (s, .05)], tone, PAINT, 18, (x, y, z)); p.lathe([(s, 0), (s * 1.55, 0), (s * 1.55, .045), (s, .045)], STEEL[1], IRON, 18, (x, y + .055, z))
            for i in range(8):
                a = i * math.pi / 4; p.lathe([(0, .115), (.012, .11), (.012, -.012), (0, -.016)], STEEL[2], IRON, 6, (x + math.cos(a) * s * 1.32, y, z + math.sin(a) * s * 1.32))
        y = [1.1, 1.5, 1.25, .95, 1.55, 1.2, 1.05][k]
        p.lathe([(s, -.16), (s * 1.5, -.10), (s * 1.6, 0), (s * 1.5, .10), (s, .16)], tone, PAINT, 18, (x, y, z))
        wheel(p, (x, y, z + s * 1.5 + .17), .09 + s * .75, rot(Y, r.normal() * .03), ["7a2a1e", "8a6d34", "7a2a1e", "3d5a52"][k % 4])
        if k % 2 == 0:
            p.tube([(x + s, y + .55, z), (x + s + .07, y + .55, z), (x + s + .07, y + .66, z)], .010, BRASS[1], PAINT, 7); dial(p, (x + s + .07, y + .74, z + .02), .072, None, r)
    for y in (1.95, 4.0):
        box(p, W, .07, .07, STEEL[2], IRON, (0, y, .10)); box(p, W, .04, .02, STEEL[2], IRON, (0, y + .015, .47))
    p.tube([(-.45, 3.2, .32), (.1, 3.2, .36)], .07, "5d6b5c", PAINT, 14); p.tube([(.5, 3.55, .34), (1.05, 3.55, .32)], .06, "6a4636", PAINT, 14)
    rag(p, (-.45, 2.05, .50), .30, .42, "7d7152", rot(X, .03), seed, .6)
    return p


def tray(seed, L=6.):
    """A ladder of cable under the roof, some of it hanging. Runs along X from its middle; y down from its hangers."""
    p = Piece(seed)
    r = p.rng
    for z in (-.20, .20):
        box(p, L, .07, .02, STEEL[2], IRON, (0, -.50, z), None, .004)
    for k in range(int(L / .35)):
        box(p, .03, .02, .40, STEEL[2], IRON, (-L / 2 + .17 + k * .35, -.50, 0), None, .003)
    for k in range(4):
        x = -L / 2 + .4 + k * (L - .8) / 3
        for z in (-.20, .20):
            p.tube([(x, 0, z), (x, -.48, z)], .007, STEEL[1], IRON, 5)
    t = np.linspace(-L / 2, L / 2, 14)
    for k in range(9):
        z = -.16 + k * .04
        p.tube(np.column_stack([t, -.455 + np.abs(r.normal(size=14)) * .012 + (k % 2) * .02, z + np.cumsum(r.normal(size=14)) * .006]), r.uniform(.010, .020), [BLACK[0], BLACK[1], "4a2a20", "3e4a38"][k % 4], RUBBER, 6)
    for k in range(4):
        a = r.uniform(-L / 2 + .3, L / 2 - 1.3); w = r.uniform(.5, 1.2); d = r.uniform(.3, .95)
        u = np.linspace(0, 1, 12)
        p.tube(np.column_stack([a + u * w, -.47 - d * 4 * u * (1 - u), .2 * np.sin(u * 3 + k)]), .012, BLACK[k % 2], RUBBER, 6)
    x = L * .22
    p.tube([(x, -.47, .1), (x + .04, -.9, .12), (x - .03, -1.5, .1), (x + .05, -1.9, .16)], .012, BLACK[0], RUBBER, 6)
    for k in range(3):
        p.tube([(x + .05, -1.9, .16), (x + .05 + r.normal() * .04, -1.97, .16 + r.normal() * .04)], .004, "9a5a34", PAINT, 4)
    return p


def icon(seed):
    """The order's shrine: the great gear over a gauge, prayer strips, candles on the step. Backs on a wall, faces +Z."""
    p = Piece(seed)
    r = p.rng
    box(p, 2.4, .22, .9, "5f5a50", STONE, (0, 0, .45), None, .02); box(p, 1.9, .22, .6, "56524a", STONE, (0, .22, .32), None, .02)
    for x in (-.86, .86):
        box(p, .22, 2.3, .22, STEEL[1], IRON, (x, .44, .14), None, .02)
        for y in (.9, 1.6, 2.3):
            box(p, .28, .05, .28, BRASS[1], PAINT, (x, y, .14), None, .01)
    box(p, 2.1, .16, .30, BRASS[1], PAINT, (0, 2.74, .15), None, .03)
    rag(p, (0, 2.7, .10), 1.5, 2.1, "5a1c18", None, seed, .35)
    cog(p, (0, 1.95, .20), .62, None, BRASS[2])
    dial(p, (0, 1.95, .36), .20, None, r, .93, BRASS[2])
    for k in range(18):
        a = k * 2 * math.pi / 18 + .1
        L = .95 if k % 2 else .80
        u = np.array([math.cos(a), math.sin(a), 0]); p.bar((.018, L - .64, .018), BRASS[0], PAINT, np.array([0, 1.95, .17]) + u * (.64 + (L - .64) / 2), aim(u), .004)
    for k in range(14):
        x = -.8 + k * .123; h = r.uniform(.22, .55)
        rag(p, (x, 1.18 + .05 * math.sin(k), .27), .045, h, PAPER[k % 4], rot(X, r.normal() * .04), seed + k, .15)
    p.tube([(-.86, 1.2, .26), (0, 1.14, .30), (.86, 1.2, .26)], .006, BLACK[0], WIRE, 5)
    for s, c in ((-.45, 3), (.45, 8)):
        p.put(candles(seed + c, 16), (s, .20, .62), None, .62)
    for k in range(9):
        x = r.uniform(-.8, .8); h = r.uniform(.10, .26); y = .44
        p.lathe([(0, 0), (.035, 0), (.024, .03), (.022, h), (.012, h - .005), (0, h - .01)], "cfc2a2", BONE, 10, (x, y, .30 + r.uniform(0, .2)))
        if k % 2:
            p.lathe([(0, 0), (.008, .012), (.006, .03), (0, .05)], "ffb45a", NEON, 6, (x, y + h, .30 + r.uniform(0, .0) + .0))
    for k in range(5):
        wheel(p, (-.7 + k * .35, .50, .56), .07 + .02 * (k % 2), rot(X, -.5) @ rot(Z, k), ["8a6d34", "7a2a1e"][k % 2])
    return p


def tiles(seed, W=18.9, D=18.9, n=20, tones=(("8f8b80", "847f74", "999487"), ("2b2a28", "343230", "242321")), lost=.05):
    """A floor of stone squares, laid dark and light: cracked across, sunk, a few gone to the screed. Middle at the origin, its top a finger's breadth up."""
    p = Piece(seed)
    r = p.rng
    m = round(n * D / W)
    w, d = W / n, D / m
    for i in range(n):
        for j in range(m):
            x, z = -W / 2 + w * (i + .5), -D / 2 + d * (j + .5)
            tone = tones[(i + j) % 2][int(r.integers(3))]
            if r.random() < lost:
                for k in range(3):
                    a = r.uniform(.05, .16); box(p, a, .012, a * r.uniform(.5, 1), tone, BONE, (x + r.normal() * w * .25, 0, z + r.normal() * d * .25), rot(Y, r.uniform(0, 3)), .003)
                continue
            h = .016 + r.normal() * .0015
            c = [(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)]
            parts = [c]
            if r.random() < .16:
                # Broken from one side to the other: two shards, a hair apart.
                a, b = r.uniform(.2, .8), r.uniform(.2, .8)
                u, v = (-w / 2 + w * a, -d / 2), (-w / 2 + w * b, d / 2)
                parts = [[c[0], u, v, c[3]], [u, c[1], c[2], v]]
            for k, q in enumerate(parts):
                q = np.array(q); mid = q.mean(0); q = mid + (q - mid) * (1 - .006 / w * 2)
                y = h - (k * .004)
                tip = r.normal(size=2) * (.006 if len(parts) > 1 else .0016)
                top = np.array([[x + a, y + tip @ [a, b], z + b] for a, b in q])
                off = r.random(2) * 5
                p.add(top, [[0, 2, 1], [0, 3, 2]], q + off, tone, BONE, n=np.tile([0, 1., 0], (4, 1)))
                foot = top * [1, 0, 1]
                for s_ in range(4):
                    t = (s_ + 1) % 4; e = q[t] - q[s_]; nn = np.array([e[1], 0, -e[0]])
                    p.add(np.array([top[s_], top[t], foot[t], foot[s_]]), [[0, 1, 2], [0, 2, 3]], np.array([[0, 0], [w, 0], [w, .02], [0, .02]]) + off, tone, BONE, n=np.tile(nn, (4, 1)))
    return p


def plates(seed, W=12.9, D=11.9):
    """A floor of iron plates, studded, with a grating down the middle and cable under it. Middle at the origin."""
    p = Piece(seed)
    r = p.rng
    n, m = 8, 7
    w, d = W / n, D / m
    for i in range(n):
        for j in range(m):
            x, z = -W / 2 + w * (i + .5), -D / 2 + d * (j + .5)
            if i in (3, 4) and j in (2, 3, 4) and (i + j) % 2:
                for k in range(int(w / .055)):
                    box(p, .010, .022, d - .06, STEEL[2], IRON, (x - w / 2 + .04 + k * .055, .002, z), None, .002)
                for k in range(4):
                    box(p, w - .04, .016, .014, STEEL[1], IRON, (x, .006, z - d / 2 + .08 + k * (d - .16) / 3), None, .002)
                box(p, w - .03, .003, d - .03, BLACK[0], RUBBER, (x, 0, z), None, .0005)
                continue
            t = rot(X, r.normal() * .0012) @ rot(Z, r.normal() * .0012)
            box(p, w - .014, .014, d - .014, STEEL[int(r.integers(4))], IRON, (x, .002 + r.random() * .003, z), t, .003)
            for a in range(int(w / .30)):
                for b in range(int(d / .30)):
                    s_ = 1 if (a + b) % 2 else -1
                    p.bar((.085, .006, .018), STEEL[3], IRON, (x - w / 2 + .16 + a * .30, .020, z - d / 2 + .16 + b * .30), rot(Y, s_ * .785), .0025)
    return p


def stool(seed):
    """The watch's seat: iron, turned on a screw."""
    p = Piece(seed)
    p.lathe([(0, .62), (.17, .62), (.185, .60), (.17, .575), (.03, .57), (.03, .25), (.05, .23), (.05, .12)], "4b2a20", RUBBER, 18)
    for k in range(4):
        a = k * math.pi / 2 + .4; u = np.array([math.cos(a), 0, math.sin(a)]); p.tube([(0, .24, 0), u * .14 + (0, .16, 0), u * .25 + (0, .012, 0)], .014, BLACK[1], IRON, 7)
    t = np.linspace(0, 2 * math.pi, 21); p.tube(np.column_stack([np.cos(t) * .17, t * 0 + .15, np.sin(t) * .17]), .009, BLACK[1], IRON, 6)
    return p


# ---- the Brotherhood's two shelters

ARMY = ["5a5f4a", "4f5441", "666b55"]


def slabs(seed, W=19.9, D=12.9):
    """Poured floor in bays, ground smooth by boots, cracked at the corners, a drain down the middle. Middle at the origin."""
    return tiles(seed, W, D, 8, (("77746b", "716e65", "7c7970"), ("726f67", "6b6861", "797668")), 0.)


def lockers(seed, n=5):
    """A row of steel lockers, some open on coats and tins. Backs on a wall, faces +Z."""
    p = Piece(seed)
    r = p.rng
    w, H, D = .42, 1.9, .5
    for i in range(n):
        x = (i - (n - 1) / 2) * w
        T = ARMY[int(r.integers(3))]
        for s in (-1, 1):
            box(p, .012, H, D, T, PAINT, (x + s * w / 2, .06, D / 2), None, .002)
        box(p, w, .012, D, T, PAINT, (x, H + .05, D / 2), None, .002); box(p, w, .012, D, T, PAINT, (x, .06, D / 2), None, .002); box(p, w, H, .01, T, PAINT, (x, .06, .006), None, .002); box(p, w, .06, D - .06, BLACK[1], PAINT, (x, 0, D / 2 - .03))
        open_ = r.random() < .4
        t = rot(Y, -r.uniform(1.2, 2.2)) if open_ else np.eye(3)
        c = np.array([x - w / 2 + .012, .07, D + .006])
        box(p, w - .024, H - .03, .014, T, PAINT, c + t @ (w / 2 - .012, 0, 0), t, .004)
        for k in range(4):
            box(p, w * .5, .008, .008, BLACK[1], RUBBER, c + t @ (w / 2 - .012, H - .30 + k * .035, .009), t, .001)
        box(p, .02, .12, .025, STEEL[3], IRON, c + t @ (w - .07, H * .48, .018), t, .003); box(p, .09, .04, .003, PAPER[1], BONE, c + t @ (w / 2 - .012, H - .13, .009), t, .0005)
        if open_:
            box(p, w - .03, .010, D - .04, T, PAINT, (x, 1.60, D / 2), None, .002)
            rag(p, (x, 1.54, D * .5), w * .7, 1.0, ["4a4d3c", "5a4a34", "3c4440"][i % 3], None, seed + i, .2)
            for k in range(3):
                p.lathe([(0, .11), (.037, .11), (.04, .105), (.04, .004), (0, 0)], ["8a7f6a", "6d706c", "7a4a34"][k], PAINT, 12, (x - .11 + k * .11, 1.612, D * .5))
    return p


def bunk(seed):
    """Two steel bunks, one over the other, blankets left as they were. Head at the wall, runs out along +Z."""
    p = Piece(seed)
    r = p.rng
    W, L = .86, 1.98
    for x in (-W / 2, W / 2):
        for z in (.04, L):
            p.tube([(x, 0, z), (x, 1.72, z)], .021, ARMY[0], PAINT, 10); p.lathe([(.022, 0), (.026, .01), (.012, .03), (0, .032)], ARMY[0], PAINT, 9, (x, 1.72, z))
    for y in (.42, 1.34):
        for x in (-W / 2, W / 2):
            box(p, .03, .05, L - .04, ARMY[0], PAINT, (x, y - .03, L / 2 + .02), None, .005)
        for z in (.04, L):
            box(p, W, .05, .03, ARMY[0], PAINT, (0, y - .03, z), None, .005); p.tube([(-W / 2, y + .30, z), (W / 2, y + .30, z)], .013, ARMY[0], PAINT, 8)
        for k in range(9):
            p.tube([(-W / 2, y - .005, .2 + k * .2), (W / 2, y - .005, .2 + k * .2)], .003, STEEL[1], IRON, 4)
        s_ = seed * 7 + int(y * 10)
        g = np.random.default_rng(s_); q = g.uniform(0, 6, 4)
        p.solid(lambda c: np.maximum(np.maximum(np.abs(c[..., 0]) - W * .47, np.abs(c[..., 2] - L / 2) - L * .48), np.abs(c[..., 1] - .07) - .065 - .008 * np.sin(c[..., 0] * 9 + q[0]) * np.sin(c[..., 2] * 7 + q[1])), (-W / 2, -.02, 0), (W / 2, .17, L + .02), .055, "9a8f76", SACK, (0, y, .02))
        p.solid(lambda c: np.maximum(np.maximum(np.abs(c[..., 0]) - W * .51, np.abs(c[..., 2] - L * .63) - L * .34 - .05 * np.sin(c[..., 0] * 6 + q[2])), np.abs(c[..., 1] - .085) - .075 - .016 * np.sin(c[..., 0] * 11 + c[..., 2] * 5 + q[3]) * np.sin(c[..., 2] * 9)), (-W / 2 - .04, -.03, .2), (W / 2 + .04, .21, L + .06), .055, ["4d5140", "5b4c36"][int(y > 1)], SACK, (0, y, .02))
        p.solid(lambda c: np.sqrt((c[..., 0] / .30) ** 2 + ((c[..., 1] - .17) / .065) ** 2 + ((c[..., 2] - .24) / .17) ** 2) - 1 + .10 * np.sin(c[..., 0] * 17 + q[0]), (-.38, .05, .02), (.38, .28, .46), .055, "a59b82", SACK, (0, y, .02))
    for z in (L - .12, L - .42):
        p.tube([(W / 2 + .01, .10, z), (W / 2 + .01, 1.62, z)], .012, ARMY[0], PAINT, 8)
    for k in range(5):
        p.tube([(W / 2 + .01, .30 + k * .28, L - .12), (W / 2 + .01, .30 + k * .28, L - .42)], .010, ARMY[0], PAINT, 7)
    return p


def screen(seed, n=3):
    """A ward screen: three wheeled frames of old canvas. Middle at the origin."""
    p = Piece(seed)
    x, z, a = -.85, 0., .35
    for k in range(n):
        d = np.array([math.cos(a), 0, math.sin(a)])
        A, B = np.array([x, 0, z]), np.array([x, 0, z]) + d * .62
        for c in (A, B):
            p.tube([c + (0, .05, 0), c + (0, 1.72, 0)], .011, "a59f90", PAINT, 8); p.lathe([(0, .05), (.025, .04), (.028, .02), (.02, 0), (0, 0)], BLACK[0], RUBBER, 9, c)
        for y in (.18, 1.70):
            p.tube([A + (0, y, 0), B + (0, y, 0)], .009, "a59f90", PAINT, 7)
        rag(p, (A + B) / 2 + (0, 1.69, 0), .58, 1.42, ["a39a84", "978d76", "aca38c"][k], rot(Y, -a), seed + k, .12)
        x, z = B[0], B[2]; a = -a
    return p


def medicine(seed):
    """A glass-fronted cabinet of bottles, a green cross on it, one door open. Backs on a wall, faces +Z."""
    p = Piece(seed)
    r = p.rng
    W, H, D, T = .95, 1.75, .36, "a8a190"
    for s in (-1, 1):
        box(p, .02, H, D, T, PAINT, (s * W / 2, .10, D / 2), None, .004)
        for z in (.03, D - .03):
            box(p, .03, .10, .03, T, PAINT, (s * (W / 2 - .02), 0, z))
    box(p, W, H, .012, T, PAINT, (0, .10, .008)); box(p, W + .03, .03, D + .02, T, PAINT, (0, H + .10, D / 2), None, .006)
    for j in range(5):
        y = .12 + j * .36
        box(p, W - .03, .012, D - .03, T, PAINT, (0, y, D / 2), None, .002)
        x = -W / 2 + .07
        while x < W / 2 - .06 and j < 5:
            if r.random() < .72:
                h, q = r.uniform(.09, .22), r.uniform(.018, .036); c = ["5a3a1c", "6d8a86", "3f5a3a", "b5aa8c", "7a2f24"][int(r.integers(5))]
                p.lathe([(0, 0), (q, 0), (q, h * .7), (q * .45, h * .85), (q * .45, h), (0, h)], c, PAINT, 11, (x, y + .012, r.uniform(.10, D - .09)))
                box(p, q * 1.5, h * .25, .002, PAPER[2], BONE, (x, y + .03, D - .04 if r.random() < 0 else .30), None, .0004) if r.random() < .0 else None
            x += r.uniform(.06, .12)
    for s in (-1, 1):
        t = rot(Y, 1.9) if s > 0 else np.eye(3)
        h = np.array([s * (W / 2 - .01), .12, D + .008])
        for a, b, w, q in ((0, 0, .04, H - .04), (-s * (W / 2 - .05), 0, .04, H - .04)):
            box(p, w, q, .016, T, PAINT, h + t @ (a - s * .02, b, 0), t, .003)
        for y in (0, H * .46, H - .08):
            box(p, W / 2 - .03, .04, .016, T, PAINT, h + t @ (-s * (W / 4), y, 0), t, .003)
    box(p, .26, .08, .004, "3f6b46", PAINT, (0, H + .22, D), None, .001); box(p, .08, .26, .004, "3f6b46", PAINT, (0, H + .13, D), None, .001); box(p, .36, .34, .02, T, PAINT, (0, H + .09, D - .012), None, .004)
    return p


def armoury(seed, n=7):
    """A rack of long guns behind a bar, helmets on the shelf over them, boxes of shells under. Backs on a wall, faces +Z."""
    p = Piece(seed)
    r = p.rng
    W = 1.9
    for x in (-W / 2, W / 2):
        box(p, .05, 1.85, .34, ARMY[1], PAINT, (x, 0, .17), None, .006)
    box(p, W, 1.8, .02, ARMY[1], PAINT, (0, .03, .012)); box(p, W, .04, .34, ARMY[1], PAINT, (0, .28, .17), None, .006); box(p, W, .03, .34, ARMY[1], PAINT, (0, 1.50, .17), None, .006); box(p, W, .05, .06, OAK[0], WOOD, (0, 1.02, .22), None, .006)
    p.tube([(-W / 2, 1.16, .33), (W / 2, 1.16, .33)], .012, STEEL[3], IRON, 8)
    for i in range(n):
        if r.random() < .15:
            continue
        x = -W / 2 + .18 + i * (W - .36) / (n - 1)
        t = rot(X, -.05)
        q = Piece(seed + i)
        long_ = i % 3
        box(q, .035, .30, .085, OAK[i % 3], WOOD, (0, 0, .0), rot(X, .10), .012); box(q, .032, .22, .055, BLACK[0], IRON, (0, .29, .005), None, .008)
        box(q, .028, .30, .042, OAK[(i + 1) % 3], WOOD, (0, .50, .004), None, .010); q.tube([(0, .40, .012), (0, 1.02 - .10 * (long_ == 1), .012)], .0095, BLACK[1], IRON, 9); q.tube([(0, .46, -.014), (0, .84, -.014)], .007, BLACK[1], IRON, 7)
        box(q, .020, .05, .07, BLACK[0], IRON, (0, .30, .05), rot(X, .3), .005)
        if long_ == 0:
            box(q, .022, .17, .05, BLACK[0], IRON, (0, .36, .055), rot(X, 1.35), .006)
        if long_ == 2:
            q.tube([(0, .36, -.045), (0, .58, -.045)], .014, BLACK[1], IRON, 10)
        q.tube([(0, .04, -.045), (.02, .35, -.07), (0, .78, -.018)], .006, "5a4a34", RUBBER, 5)
        p.put(q, (x, .32, .19), t)
    for i in range(5):
        x = -W / 2 + .24 + i * .36
        p.solid(lambda c: np.where(c[..., 1] < 0, 1., np.abs(np.sqrt((c[..., 0] / .125) ** 2 + (c[..., 1] / .115) ** 2 + (c[..., 2] / .145) ** 2) - 1) * .12 - .006), (-.15, -.02, -.17), (.15, .14, .17), .014, ARMY[i % 3], PAINT, (x, 1.535, .17))
    for i in range(3):
        p.put(things.case(seed + i, .46, .20, .26), (-.6 + i * .6, .0, .17), rot(Y, r.normal() * .05))
    return p


def map_table(seed):
    """A trestle with the sector on it: a sheet map, pins, a tin lamp. Middle at the origin."""
    p = Piece(seed)
    r = p.rng
    W, D, H = 2.2, 1.1, .76
    for k in range(5):
        box(p, W, .035, D / 5 - .006, OAK[k % 3], WOOD, (0, H - .035, -D / 2 + D / 10 + k * D / 5), None, .005)
    for x in (-.8, .8):
        for s in (-1, 1):
            p.bar((.06, H, .05), OAK[0], WOOD, (x, H / 2 - .02, s * .30), rot(X, s * .28), .006)
        box(p, .05, .06, .8, OAK[0], WOOD, (x, .30, 0), None, .006)
    box(p, 1.5, .003, .86, PAPER[1], BONE, (-.1, H, 0), rot(Y, .03), .0005)
    for k, tone in enumerate(("6d7f78", "8c5a3c", "5d6b5c", "7a2a1e")):
        t = np.linspace(0, 1, 12); x = -.75 + t * 1.3; z = .30 * np.sin(t * 3 + k * 1.4) * (.6 + .2 * k) - .05 * k
        p.tube(np.column_stack([x, t * 0 + H + .004, z]), .003, tone, PAINT, 4)
    for k in range(14):
        c = (r.uniform(-.75, .55), H + .003, r.uniform(-.36, .36)); p.tube([c, np.add(c, (0, .035, 0))], .0016, STEEL[3], IRON, 4); p.lathe([(0, .012), (.006, .006), (0, 0)], ["8c2a20", "3c5a78", "c0a040"][k % 3], PAINT, 7, np.add(c, (0, .033, 0)))
    p.lathe([(0, .02), (.07, .018), (.08, 0)], ARMY[1], PAINT, 16, (.86, H, -.3)); p.tube([(.86, H + .02, -.3), (.84, H + .34, -.3), (.66, H + .46, -.22)], .008, ARMY[1], PAINT, 7); p.lathe([(.03, .10), (.055, .08), (.10, 0), (.095, 0), (.05, .075)], ARMY[1], PAINT, 18, (.62, H + .38, -.20), rot(Z, -.3)); p.lathe([(0, 0), (.022, .01), (.022, .04), (0, .05)], "ffd79a", NEON, 9, (.625, H + .395, -.20))
    for k in range(3):
        p.lathe([(0, .004), (.034, .004), (.040, .0), (.040, .09), (.036, .09), (.034, .01)], ["8a7f6a", "54614f", "6a4636"][k], PAINT, 13, (.5 + k * .17, H, .34 - .1 * (k % 2)))
    for s, x in ((1, -.5), (1, .45), (-1, 0)):
        p.put(things.chair(seed + int(9 + x * 9), .42, .84, .42), (x, 0, s * .88), rot(Y, (math.pi if s > 0 else 0) + r.normal() * .3))
    return p


ROOMS = {
    "slabs": lambda: slabs(3), "lockers_a": lambda: lockers(3), "lockers_b": lambda: lockers(8, 3), "bunk_a": lambda: bunk(3), "bunk_b": lambda: bunk(8), "screen": lambda: screen(3),
    "medicine": lambda: medicine(3), "armoury": lambda: armoury(3), "map_table": lambda: map_table(3),
    "boxes_a": lambda: boxes(3), "boxes_b": lambda: boxes(6), "cage": lambda: grille(3), "cage_door": lambda: grille(5, 3., 2.9, True),
    "great_door": lambda: great_door(3), "money_a": lambda: money(3), "money_b": lambda: money(8, 5), "drift_a": lambda: drift(3), "drift_b": lambda: drift(8, 1.1, 80),
    "shelves_a": lambda: shelves(3), "shelves_b": lambda: shelves(9), "counting": lambda: counting(3),
    "console_a": lambda: console(3), "console_b": lambda: console(4, 2.4), "switchboard": lambda: switchboard(3), "mimic": lambda: mimic(3),
    "manifold": lambda: manifold(3), "tray": lambda: tray(3), "icon": lambda: icon(3), "tiles": lambda: tiles(3), "plates": lambda: plates(3), "stool": lambda: stool(3),
}

if __name__ == "__main__":
    save(sys.argv[1], {k: make() for k, make in ROOMS.items()})
