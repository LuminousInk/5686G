"""Hand-daubed raider paint: one white-on-clear sheet, 8 cells of 512 px, 4 across. numpy, scipy, Pillow.
python3 tools/look/crude_paint.py src/world/look/maps/daub.png
Red: how wet the coat went on. Alpha: cover. Cells: 0 half-life mark, 1 skull, 2 TURN BACK, 3 PAY OR BLEED,
4 a hand, 5 a crossed-out man, 6 tally marks, 7 a splash.
"""
import math
import sys
import numpy as np
from scipy import ndimage as nd
from PIL import Image

S = 1024
rng = np.random.default_rng(77)
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / S
G = {"A": [[(0, 1), (.5, 0), (1, 1)], [(.2, .62), (.8, .6)]], "B": [[(0, 0), (0, 1)], [(0, 0), (.8, .1), (.75, .42), (0, .5), (.95, .62), (.8, .97), (0, 1)]],
     "C": [[(1, .1), (.4, 0), (0, .45), (.3, 1), (1, .9)]], "D": [[(0, 0), (0, 1), (.7, .9), (1, .5), (.7, .08), (0, 0)]], "E": [[(.95, 0), (0, .02), (0, 1), (1, .97)], [(0, .5), (.75, .48)]],
     "K": [[(0, 0), (0, 1)], [(.95, 0), (.05, .55), (1, 1)]], "L": [[(0, 0), (.02, 1), (.95, .96)]], "N": [[(0, 1), (0, 0), (.95, 1), (1, 0)]], "O": [[(.5, 0), (0, .4), (.35, 1), (.95, .7), (.8, .1), (.45, .02)]],
     "P": [[(0, 1), (0, 0), (.9, .1), (.85, .5), (0, .56)]], "R": [[(0, 1), (0, 0), (.9, .1), (.8, .48), (0, .54), (.95, 1)]], "T": [[(0, .02), (1, 0)], [(.5, 0), (.48, 1)]],
     "U": [[(0, 0), (.05, .9), (.5, 1), (.95, .85), (1, 0)]], "Y": [[(0, 0), (.5, .5), (1, 0)], [(.5, .5), (.45, 1)]]}


class Cell:
    def __init__(self):
        self.a = np.zeros((S, S), np.float32)
        self.ends = []

    def stroke(self, pts, w):
        pts = np.array(pts, float)
        pts = pts + rng.normal(0, w * .10, pts.shape)
        seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
        n = max(6, int(seg.sum() * 260))
        t = np.concatenate([[0], np.cumsum(seg)]) / seg.sum()
        q = np.linspace(0, 1, n)
        p = np.column_stack([np.interp(q, t, pts[:, k]) for k in (0, 1)])
        p = nd.gaussian_filter1d(p, 2.2, axis=0, mode="nearest")
        # Bristles: many thin lines that run dry.
        d = np.gradient(p, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
        side = np.column_stack([-d[:, 1], d[:, 0]])
        for b in np.linspace(-.5, .5, int(w * 1000)):
            load = rng.uniform(.6, 1.9)
            wob = nd.gaussian_filter1d(rng.normal(0, 1, n), 9) * w * .22
            line = p + side * (b * w + wob)[:, None]
            dry = np.clip((load - q * seg.sum() * .8) * 2.2, 0, 1) * np.clip(1.25 - abs(b) * .9 * rng.uniform(.5, 1.4), 0, 1)
            fine = np.linspace(0, n - 1, n * 5)
            ix, iy, dr = (np.interp(fine, np.arange(n), v) for v in (line[:, 0] * S, line[:, 1] * S, dry))
            ok = (ix >= 0) & (iy >= 0) & (ix < S - 1) & (iy < S - 1)
            np.maximum.at(self.a, (iy[ok].astype(int), ix[ok].astype(int)), dr[ok].astype(np.float32))
        self.ends += [p[int(k)] for k in rng.integers(0, n, 3)] + [p[-1]]

    def drips(self, n, w=.006, far=.28):
        for p in [self.ends[i] for i in rng.integers(0, len(self.ends), n)]:
            x, y, L = p[0] + rng.normal() * .008, p[1], rng.exponential(far * .5)
            for k in range(int(L * S)):
                j = int(y * S) + k
                if j >= S - 6:
                    break
                r = w * (1 - .6 * k / (L * S)) + (w * .6 if k > L * S - 8 else 0)
                i0, i1 = int((x - r) * S), int((x + r) * S) + 1
                self.a[j, max(i0, 0):i1] = np.maximum(self.a[j, max(i0, 0):i1], .95)
                x += rng.normal() * .0002

    def word(self, text, x, y, w, h, b):
        step = w / len(text)
        for i, ch in enumerate(text):
            if ch in G:
                tip, up, k = rng.normal() * .05, rng.normal() * .03, rng.uniform(.9, 1.1)
                for s in G[ch]:
                    self.stroke([(x + step * (i + .10 + .70 * (px + tip * (1 - py))), y + up * h * 2 + h * k * py) for px, py in s], b)

    def dot(self, cx, cy, r, n=9):
        for i in range(n):
            a = i * math.pi / n * 1.02
            self.stroke([(cx - math.cos(a) * r * .8, cy - math.sin(a) * r * .8), (cx + math.cos(a) * r * .8, cy + math.sin(a) * r * .8)], r * .5)

    def done(self):
        a = nd.gaussian_filter(self.a, 1.3) * 1.75
        rough = nd.gaussian_filter(rng.standard_normal((S, S)), 1.6); rough /= rough.std()
        broad = nd.gaussian_filter(rng.standard_normal((S, S)), 20); broad /= broad.std()
        a = np.clip(a * (1.05 + .16 * rough + .10 * broad) - .12, 0, 1)
        a[:6] = a[-6:] = 0; a[:, :6] = a[:, -6:] = 0
        coat = np.clip(nd.gaussian_filter(self.a, 4) * 1.3, 0, 1)
        return np.stack([coat, a])


def mark():
    c = Cell()
    t = np.linspace(.3, 2 * math.pi + .55, 40)
    c.stroke(np.column_stack([.5 + .41 * np.cos(t), .46 + .40 * np.sin(t)]), .07)
    for k in range(3):
        m = -math.pi / 2 + k * 2 * math.pi / 3
        for r in np.linspace(.13, .31, 5):
            q = np.linspace(m - .5, m + .5, 9)
            if k == 1:
                continue
            c.stroke(np.column_stack([.5 + r * np.cos(q), .46 + r * np.sin(q)]), .06)
        if k == 1:
            q = np.linspace(m - .5, m + .5, 9)
            c.stroke([(.5 + .12 * math.cos(m - .5), .46 + .12 * math.sin(m - .5))] + [(.5 + .32 * math.cos(v), .46 + .32 * math.sin(v)) for v in q] + [(.5 + .12 * math.cos(m + .5), .46 + .12 * math.sin(m + .5))], .03)
    c.dot(.5, .46, .06, 5)
    c.drips(14)
    return c.done()


def skull():
    c = Cell()
    t = np.linspace(2.5, 2 * math.pi + .65, 30)
    c.stroke(np.column_stack([.5 + .33 * np.cos(t), .38 + .30 * np.sin(t)]), .06)
    c.stroke([(.24, .55), (.34, .68), (.35, .86), (.64, .87), (.66, .68), (.77, .55)], .055)
    c.dot(.37, .43, .085); c.dot(.63, .44, .09)
    c.stroke([(.5, .55), (.46, .65), (.55, .65)], .035)
    for x in (.43, .5, .57):
        c.stroke([(x, .73), (x + .005, .86)], .024)
    c.drips(16)
    return c.done()


def words(a, b, k=.055):
    c = Cell()
    c.word(a, .05, .10, .92, .34, k); c.word(b, .05, .52, .92, .34, k)
    c.drips(16, .005, .2)
    return c.done()


def hand():
    c = Cell()
    c.dot(.5, .62, .17, 8)
    for x0, x1, y1 in ((.38, .28, .18), (.47, .45, .08), (.56, .61, .11), (.64, .77, .24)):
        c.stroke([(x0, .55), ((x0 + x1) / 2, (.55 + y1) / 2), (x1, y1)], .075)
    c.stroke([(.36, .68), (.24, .58), (.14, .50)], .08)
    c.drips(10, .007, .3)
    return c.done()


def man():
    c = Cell()
    t = np.linspace(0, 2 * math.pi, 16)
    c.stroke(np.column_stack([.5 + .09 * np.cos(t), .18 + .09 * np.sin(t)]), .045)
    c.stroke([(.5, .28), (.5, .62)], .06); c.stroke([(.28, .40), (.72, .38)], .05); c.stroke([(.32, .92), (.5, .62), (.69, .92)], .055)
    c.stroke([(.10, .10), (.90, .93)], .075); c.stroke([(.90, .08), (.11, .92)], .075)
    c.drips(14)
    return c.done()


def tally():
    c = Cell()
    for r in range(3):
        for g in range(3 - r % 2):
            x0, y0 = .06 + g * .32, .08 + r * .31
            for i in range(4):
                c.stroke([(x0 + i * .055, y0), (x0 + i * .055 + rng.normal() * .008, y0 + .21)], .022)
            c.stroke([(x0 - .03, y0 + .17), (x0 + .21, y0 + .04)], .022)
    c.drips(4, .003, .1)
    return c.done()


def splash():
    c = Cell()
    d = nd.gaussian_filter(rng.standard_normal((S, S)), 26); d /= d.std()
    r = np.hypot(xx - .5, yy - .36)
    c.a = np.clip((.17 + .05 * d - r) * 26, 0, 1).astype(np.float32)
    for _ in range(170):
        a, q = rng.random() * 6.28, .1 + rng.exponential(.12)
        x, y, s = .5 + math.cos(a) * q, .36 + math.sin(a) * q * .9, rng.exponential(.006) + .002
        e = ((xx - x) * math.cos(a) + (yy - y) * math.sin(a)) ** 2 / 5 + ((yy - y) * math.cos(a) - (xx - x) * math.sin(a)) ** 2
        c.a = np.maximum(c.a, np.clip((s * s - e) / (s * s) * 3, 0, 1))
    c.ends = [(.5 + rng.normal() * .09, .44 + rng.random() * .06) for _ in range(20)]
    c.drips(24, .007, .5)
    return c.done()


cells = [mark(), skull(), words("TURN", "BACK"), words("PAY OR", "BLEED"), hand(), man(), tally(), splash()]
full = np.concatenate([np.concatenate(cells[:4], 2), np.concatenate(cells[4:], 2)], 1)
im = [Image.fromarray((np.clip(ch, 0, 1) * 255).astype(np.uint8)).resize((2048, 1024), Image.BOX) for ch in full]
Image.merge("LA", im).save(sys.argv[1], optimize=True)
