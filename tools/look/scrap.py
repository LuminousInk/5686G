"""Everything that turns the Stockyards gate into a stronghold, modelled from scratch. numpy, scikit-image.
python3 tools/look/scrap.py src/world/look/maps/scrap.glb
One mesh per piece, in metres, origin on the ground. UV runs in metres (u along the grain).
Vertex colour is the paint; its alpha says what the piece is made of (times 15, see scrap.gdshader):
1 bare rusted iron, 2 painted iron, 3 timber, 4 rubber, 5 bone, 6 hung cloth, 7 stone and brick, 8 wire, 9 sacking.
"""
import math
import sys
import numpy as np
from skimage import measure

OUT = sys.argv[1]
IRON, PAINT, WOOD, RUBBER, BONE, CLOTH, STONE, WIRE, SACK = range(1, 10)
X, Y, Z = np.eye(3)


def rot(axis, a):
    axis = np.asarray(axis, float) / np.linalg.norm(axis)
    c, s = math.cos(a), math.sin(a)
    x, y, z = axis
    return np.array([[c + x * x * (1 - c), x * y * (1 - c) - z * s, x * z * (1 - c) + y * s],
                     [y * x * (1 - c) + z * s, c + y * y * (1 - c), y * z * (1 - c) - x * s],
                     [z * x * (1 - c) - y * s, z * y * (1 - c) + x * s, c + z * z * (1 - c)]])


def aim(d, up=Y):
    """Rotation that carries +Y to d."""
    d = np.asarray(d, float) / np.linalg.norm(d)
    side = np.cross(d, up if abs(np.dot(d, up)) < .95 else Z)
    side /= np.linalg.norm(side)
    return np.stack([side, d, np.cross(side, d)], 1)


def smooth(rng, n, rough=3):
    """A slow random curve over n steps, about unit size."""
    t = np.linspace(0, 1, n)
    return sum(rng.normal() / k * np.sin(2 * math.pi * (k * t * .7 + rng.random())) for k in range(1, rough + 1))


class Piece:
    def __init__(self, seed=0):
        self.v, self.n, self.t, self.c, self.f, self.count = [], [], [], [], [], 0
        self.rng = np.random.default_rng(seed)

    def add(self, v, f, uv, tone, kind, n=None, at=(0, 0, 0), turn=None):
        v = np.asarray(v, float)
        f = np.asarray(f, int)
        if n is None:
            n = np.zeros_like(v)
            face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
            for k in range(3):
                np.add.at(n, f[:, k], face)
        n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        if turn is not None:
            v, n = v @ turn.T, n @ turn.T
        self.v.append(v + np.asarray(at, float))
        self.n.append(n)
        self.t.append(np.asarray(uv, float))
        rgb = [int(tone[i:i + 2], 16) for i in (0, 2, 4)]
        self.c.append(np.tile(rgb + [round(kind / 15 * 255)], (len(v), 1)))
        self.f.append(f + self.count)
        self.count += len(v)

    def put(self, other, at=(0, 0, 0), turn=None, scale=1.):
        turn = np.eye(3) if turn is None else turn
        for v, n, t, c, f in zip(other.v, other.n, other.t, other.c, other.f):
            self.v.append(v * scale @ turn.T + np.asarray(at, float))
            self.n.append(n @ turn.T)
            self.t.append(t * scale)
            self.c.append(c)
        base = self.count
        for f in other.f:
            self.f.append(f + base)
        self.count += other.count

    # ---- solids
    def bar(self, size, tone, kind, at=(0, 0, 0), turn=None, bevel=None, warp=0., steps=1, rough=0.):
        """A block with struck edges, its long side along Y if steps > 1. Warped and chipped on demand."""
        sx, sy, sz = np.asarray(size, float) / 2
        b = min(sx, sy, sz) * .30 if bevel is None else bevel
        ring = np.array([[-sx + b, -sz], [sx - b, -sz], [sx, -sz + b], [sx, sz - b], [sx - b, sz], [-sx + b, sz], [-sx, sz - b], [-sx, -sz + b]])
        hs = np.linspace(-sy + b, sy - b, steps + 1)
        rings, ys = [ring - np.sign(ring) * b * .9], [-sy]
        bend = smooth(self.rng, steps + 1) * warp if steps > 1 else np.zeros(steps + 1)
        bend2 = smooth(self.rng, steps + 1) * warp if steps > 1 else np.zeros(steps + 1)
        for h, p, q in zip(hs, bend, bend2):
            rings.append(ring + [p, q] + self.rng.normal(size=ring.shape) * rough)
            ys.append(h)
        rings.append(ring - np.sign(ring) * b * .9 + [bend[-1], bend2[-1]])
        ys.append(sy)
        m = len(ring)
        v, uv, f = [], [], []
        per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([ring, ring[:1]]), axis=0), axis=1))])
        off = self.rng.random(2) * 5
        for r, y in zip(rings, ys):
            for k in range(m + 1):
                v.append([r[k % m][0], y, r[k % m][1]])
                uv.append([y + off[0], per[k] + off[1]])
        for i in range(len(rings) - 1):
            for k in range(m):
                a = i * (m + 1) + k
                f += [[a, a + m + 1, a + 1], [a + 1, a + m + 1, a + m + 2]]
        v, uv, f = np.array(v), np.array(uv), np.array(f)
        # faces stay flat, struck edges roll: weight normals by area
        self.add(v, f, uv, tone, kind, at=at, turn=turn)
        for end, y, flip in ((0, -sy, 1), (len(rings) - 1, sy, -1)):
            r = rings[end]
            cap = np.column_stack([r[:, 0], np.full(m, y), r[:, 1]])
            fan = np.array([[0, k, k + 1][::flip] for k in range(1, m - 1)])
            self.add(cap, fan, r[:, ::-1] + off, tone, kind, at=at, turn=turn)

    def tube(self, path, radius, tone, kind, seg=7, closed=False, cap=True, taper=None):
        p = np.asarray(path, float)
        n = len(p)
        d = np.gradient(p, axis=0) if not closed else np.roll(p, -1, 0) - np.roll(p, 1, 0)
        d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
        side = np.cross(d[0], Y if abs(d[0][1]) < .9 else X)
        side /= np.linalg.norm(side)
        v, nn, uv, f = [], [], [], []
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
        off = self.rng.random() * 9
        radii = np.full(n, radius) if taper is None else radius * np.asarray(taper)
        for i in range(n):
            side = side - d[i] * np.dot(side, d[i])
            side /= max(np.linalg.norm(side), 1e-9)
            up = np.cross(d[i], side)
            for k in range(seg + 1):
                a = 2 * math.pi * k / seg
                o = side * math.cos(a) + up * math.sin(a)
                v.append(p[i] + o * radii[i]); nn.append(o); uv.append([run[i] + off, a * max(radius, .01)])
        rows = n if closed else n - 1
        for i in range(rows):
            for k in range(seg):
                a, b = i * (seg + 1) + k, ((i + 1) % n) * (seg + 1) + k
                f += [[a, a + 1, b], [a + 1, b + 1, b]]
        self.add(v, f, uv, tone, kind, n=np.array(nn))
        if cap and not closed and radius > .008:
            for i, flip in ((0, 1), (n - 1, -1)):
                r = np.array(v[i * (seg + 1):i * (seg + 1) + seg])
                self.add(r, [[0, k, k + 1][::flip] for k in range(1, seg - 1)], r[:, :2], tone, kind)

    def lathe(self, prof, tone, kind, seg=24, at=(0, 0, 0), turn=None, dent=0., wave=None):
        prof = np.asarray(prof, float)
        a = np.linspace(0, 2 * math.pi, seg + 1)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
        v, uv = [], []
        ph = self.rng.random(4) * 6.28
        for i, (r, y) in enumerate(prof):
            for k, t in enumerate(a):
                d = dent * (math.sin(2 * t + ph[0] + y * 3) * math.sin(y * 4 + ph[1]) + .6 * math.sin(3 * t + ph[2]) * math.sin(y * 7 + ph[3]))
                q = max(r - abs(d) * (r > .1), 0) + (wave(t, i) if wave else 0)
                v.append([q * math.cos(t), y, q * math.sin(t)]); uv.append([t * .3, run[i]])
        f = []
        m = seg + 1
        for i in range(len(prof) - 1):
            for k in range(seg):
                p = i * m + k
                f += [[p, p + m, p + 1], [p + 1, p + m, p + m + 1]]
        v = np.array(v)
        f = np.array(f)
        n = np.zeros_like(v)
        face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        for k in range(3):
            np.add.at(n, f[:, k], face)
        for i in range(len(prof)):
            n[i * m] = n[i * m + seg] = n[i * m] + n[i * m + seg]
        self.add(v, f, uv, tone, kind, n=n, at=at, turn=turn)

    def sheet(self, w, h, tone, kind, at=(0, 0, 0), turn=None, rib=.019, pitch=.076, bend=.06, torn=.25, fine=6):
        """Corrugated iron: real ribs, a bent body, curled corners and eaten edges."""
        nx, ny = max(8, int(w / pitch * fine)), max(6, int(h / .10))
        u, t = np.meshgrid(np.linspace(0, w, nx + 1), np.linspace(0, h, ny + 1))
        r = self.rng
        z = rib * .5 * np.sin(u / pitch * 2 * math.pi) if rib else np.zeros_like(u)
        for _ in range(4):
            z += bend * r.normal() * .5 * np.sin(u / w * r.uniform(1, 4) + r.random() * 6) * np.sin(t / h * r.uniform(1, 5) + r.random() * 6)
        for cx, cy in ((0, 0), (w, 0), (0, h), (w, h)):
            k = np.exp(-(((u - cx) / .28) ** 2 + ((t - cy) / .28) ** 2))
            z += k * r.normal() * bend * 2.2
        v = np.column_stack([(u - w / 2).ravel(), t.ravel(), z.ravel()])
        uv = np.column_stack([t.ravel(), u.ravel()]) + r.random(2) * 7
        # rust eats in from the edges
        edge = np.minimum(np.minimum(u, w - u), np.minimum(t, h - t))
        bite = sum(np.sin(u * r.uniform(5, 22) + r.random() * 6) * np.sin(t * r.uniform(5, 22) + r.random() * 6) for _ in range(5)) / 2.2
        gone = (bite * torn > edge + .05)
        f = []
        for j in range(ny):
            for i in range(nx):
                if gone[j, i] and gone[j + 1, i + 1]:
                    continue
                a = j * (nx + 1) + i
                f += [[a, a + 1, a + nx + 1], [a + 1, a + nx + 2, a + nx + 1]]
        self.add(v, f, uv, tone, kind, at=at, turn=turn)

    def solid(self, field, lo, hi, step, tone, kind, at=(0, 0, 0), turn=None, scale=1., uvs=1.):
        """Skin of a distance field: bone, sandbags, rubble."""
        ax = [np.arange(a, b + step, step) for a, b in zip(lo, hi)]
        g = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
        v, f, n, _ = measure.marching_cubes(field(g), 0., spacing=(step,) * 3)
        v = (v + lo) * scale
        uv = np.column_stack([v[:, 0] + v[:, 1] * .3, v[:, 2] + v[:, 1] * .7]) * uvs
        self.add(v, f[:, ::-1], uv, tone, kind, n=-n if _sign(v, f[:, ::-1], n) else n, at=at, turn=turn)


def _sign(v, f, n):
    face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    return (face * n[f].mean(1)).sum() < 0


def save(path, pieces):
    """A plain binary glTF: one node and mesh per piece."""
    import json, struct
    blob, views, acc, meshes, nodes = b"", [], [], [], []

    def put(a, target, kind, comp, norm=False, box=False):
        nonlocal blob
        raw = a.tobytes()
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(raw), "target": target})
        blob += raw + b"\0" * (-len(raw) % 4)
        d = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a) if a.ndim > 1 else a.size, "type": kind}
        if norm:
            d["normalized"] = True
        if box:
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        acc.append(d)
        return len(acc) - 1

    total = 0
    for name, p in pieces.items():
        v, n, t, c, f = (np.vstack(a) for a in (p.v, p.n, p.t, p.c, p.f))
        face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        keep = np.linalg.norm(face, axis=1) > 1e-10
        f, face = f[keep], face[keep]
        wrong = (face * n[f].mean(1)).sum(1) < 0
        f[wrong] = f[wrong][:, ::-1]
        at = {"POSITION": put(v.astype("<f4"), 34962, "VEC3", 5126, box=True), "NORMAL": put(n.astype("<f4"), 34962, "VEC3", 5126),
              "TEXCOORD_0": put(t.astype("<f4"), 34962, "VEC2", 5126), "COLOR_0": put(np.clip(c, 0, 255).astype(np.uint8), 34962, "VEC4", 5121, True)}
        meshes.append({"name": name, "primitives": [{"attributes": at, "indices": put(f.astype("<u2" if len(v) < 65536 else "<u4").ravel(), 34963, "SCALAR", 5123 if len(v) < 65536 else 5125)}]})
        nodes.append({"name": name, "mesh": len(meshes) - 1})
        total += len(f)
        print(f"{name:12s} {len(f):6d} triangles  size {np.round(v.max(0) - v.min(0), 2)}")
    doc = json.dumps({"asset": {"version": "2.0", "generator": "tools/look/scrap.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
                      "nodes": nodes, "meshes": meshes, "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}).encode()
    doc += b" " * (-len(doc) % 4)
    with open(path, "wb") as out:
        out.write(struct.pack("<4sII", b"glTF", 2, 28 + len(doc) + len(blob)) + struct.pack("<I4s", len(doc), b"JSON") + doc + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
    print(total, "triangles", len(blob) // 1024, "KB")


# ---- small parts

def ell(g, c, r):
    q = (g - np.array(c)) / np.array(r)
    k = np.linalg.norm(q, axis=-1)
    return (k - 1) * min(r)


def blend(a, b, k=.02):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def carve(a, b, k=.01):
    return -blend(-a, b, k)


def cow(seed=1, broken=False):
    """A steer's skull, nose down, facing +Z, horns along X. Origin between the horns."""
    p = Piece(seed)

    def field(g):
        m = g.copy()
        m[..., 0] = np.abs(m[..., 0])
        d = ell(m, (0, -.02, 0), (.125, .10, .09))
        d = blend(d, ell(m, (0, -.16, .015), (.098, .15, .075)), .05)
        d = blend(d, ell(m, (0, -.33, .01), (.060, .17, .050)), .05)
        d = blend(d, ell(m, (.035, -.47, .0), (.035, .07, .032)), .03)
        d = blend(d, ell(m, (.105, -.13, .01), (.040, .05, .05)), .03)      # brow over the eye
        d = blend(d, ell(m, (.075, -.27, -.01), (.022, .11, .035)), .02)    # cheek
        d = blend(d, ell(m, (.15, -.005, -.01), (.05, .035, .035)), .03)    # horn core
        d = carve(d, ell(m, (.098, -.165, .05), (.030, .038, .06)), .008)   # eye
        d = carve(d, ell(m, (.022, -.43, .05), (.016, .065, .045)), .008)   # nose
        d = carve(d, ell(m, (0, -.30, -.07), (.045, .16, .05)), .01)        # hollow back
        d += .0022 * np.sin(m[..., 1] * 70 + np.sin(m[..., 0] * 60) * 2) * np.sin(m[..., 0] * 90)
        return d

    p.solid(field, (-.26, -.58, -.13), (.26, .12, .13), .0125, "d9ccb0", BONE)
    for s in (-1, 1):
        if broken and s > 0:
            continue
        t = np.linspace(0, 1, 11)
        path = np.column_stack([s * (.16 + .34 * np.sin(t * 1.35)), -.005 + .26 * t ** 2.1, .0 + .07 * np.sin(t * 2.4)])
        p.tube(path, .036, "8a7a5e", BONE, 8, taper=(1 - t) ** .75 * .96 + .04)
    return p


def man(seed=1, fine=.0066):
    """A human skull facing +Z, no jaw."""
    p = Piece(seed)

    def field(g):
        m = g.copy()
        m[..., 0] = np.abs(m[..., 0])
        d = ell(m, (0, .03, -.012), (.073, .078, .092))
        d = blend(d, ell(m, (0, -.045, .045), (.050, .050, .040)), .03)
        d = blend(d, ell(m, (.055, -.020, .050), (.018, .014, .030)), .015)
        d = blend(d, ell(m, (.030, .012, .070), (.032, .010, .016)), .012)
        d = carve(d, ell(m, (.031, -.010, .088), (.020, .018, .034)), .005)
        d = carve(d, ell(m, (.004, -.040, .092), (.011, .018, .020)), .004)
        d = carve(d, ell(m, (0, -.10, -.01), (.04, .04, .05)), .01)
        teeth = (m[..., 1] < -.072) & (m[..., 2] > .05)
        return d + teeth * .0022 * (1 + np.sin(m[..., 0] * 560))

    p.solid(field, (-.10, -.115, -.12), (.10, .125, .115), fine, "d3c5a6", BONE)
    return p


def coil(p, a, b, r=.22, turns=None, tone="5b5148"):
    """Razor wire: a loose helix with its blades."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.linalg.norm(b - a)
    turns = turns or max(3, int(L / .17))
    n = turns * 14
    t = np.linspace(0, 1, n)
    d = (b - a) / L
    s = np.cross(d, Y); s /= np.linalg.norm(s)
    u = np.cross(s, d)
    ph = t * turns * 2 * math.pi
    rr = r * (1 + .16 * np.sin(t * 17 + p.rng.random() * 6) + .08 * np.sin(t * 41))
    sag = -.06 * np.sin(t * math.pi * max(1, round(L / 1.6))) ** 2
    path = a + np.outer(t, b - a) + np.outer(np.cos(ph) * rr, s) + np.outer(np.sin(ph) * rr + sag, u)
    p.tube(path, .0032, tone, WIRE, 3, cap=False)
    v, f, uv = [], [], []
    for i in range(1, n - 1, 2):
        e = path[i + 1] - path[i - 1]; e /= np.linalg.norm(e)
        o = np.cross(e, d); o /= max(np.linalg.norm(o), 1e-6)
        o = o * math.cos(i * 1.3) + np.cross(e, o) * math.sin(i * 1.3)
        k = len(v)
        v += [path[i] - e * .024 - o * .013, path[i] + e * .004, path[i] - e * .024 + o * .013, path[i] + e * .024 + o * .013, path[i] + e * .024 - o * .013]
        uv += [[0, 0], [.01, 0], [0, .01], [.02, .01], [.02, 0]]
        f += [[k, k + 1, k + 2], [k + 1, k + 4, k + 3]]
    p.add(v, f, uv, tone, WIRE)


def spike(p, a, b, r=.014, tone="6b4a35", kind=IRON):
    a, b = np.asarray(a, float), np.asarray(b, float)
    t = np.array([0, .3, .6, .84, 1])
    wob = np.column_stack([p.rng.normal(0, .012, 5), np.zeros(5), p.rng.normal(0, .012, 5)]) * (t * (1 - t) * 4)[:, None]
    p.tube(a + np.outer(t, b - a) + wob, r, tone, kind, 6, taper=[1, 1, 1, .95, .05])


def tyre(p, at, turn=None, r=.34, w=.20):
    prof = [(r * .58, -w * .36), (r * .60, -w * .48), (r * .80, -w * .52), (r * .94, -w * .47), (r * .985, -w * .40), (r, -w * .2), (r, w * .2),
            (r * .985, w * .40), (r * .94, w * .47), (r * .80, w * .52), (r * .60, w * .48), (r * .58, w * .36), (r * .62, 0), (r * .58, -w * .36)]
    squash = p.rng.random() * 6
    p.lathe(prof, "2a2826", RUBBER, 40, at, turn, wave=lambda t, i: (.010 if 4 <= i <= 7 and int(t * 40 / 6.2832) % 2 else 0) - .010 * math.sin(2 * t + squash))


def drum(p, at=(0, 0, 0), turn=None, tone="7d4a2c", open_top=False, dent=.012):
    r = .292
    prof = [(0, .01), (r * .96, .01), (r, .0), (r, .02)]
    for y in np.linspace(.05, .85, 22):
        rib = .011 * (math.exp(-((y - .30) / .018) ** 2) + math.exp(-((y - .58) / .018) ** 2))
        prof.append((r + rib, y))
    prof += [(r, .875), (r + .006, .885), (r - .006, .885)]
    prof += [(r - .012, .30), (0, .28)] if open_top else [(r - .012, .868), (0, .868)]
    p.lathe(prof, tone, PAINT, 28, at, turn, dent)


def bag(p, at, yaw, seed):
    q = np.random.default_rng(seed)
    a = q.random(6) * 6

    def field(g):
        d = np.abs(g / np.array([.27, .085, .165]))
        k = (d[..., 0] ** 4 + d[..., 1] ** 2.4 + d[..., 2] ** 3.2) ** (1 / 3.) - 1
        return k * .085 + .006 * np.sin(g[..., 0] * 22 + a[0]) * np.sin(g[..., 2] * 25 + a[1]) + .004 * np.sin(g[..., 0] * 60 + g[..., 2] * 40)

    p.solid(field, (-.32, -.12, -.21), (.32, .12, .21), .046, ["7a6a4c", "6d6047", "857455"][seed % 3], SACK, at=at, turn=rot(Y, yaw))


def rock(p, at, size, seed, tone="8d867a", turn=None, sides=7):
    """A broken lump: flat breaks, sharp edges."""
    q = np.random.default_rng(seed)
    cut = q.normal(size=(sides + 5, 3)); cut /= np.linalg.norm(cut, axis=1, keepdims=True)
    far = q.uniform(.55, .95, sides + 5)

    def field(g):
        d = np.max(g @ cut.T - far, axis=-1)
        return d + .035 * np.sin(g[..., 0] * 9 + seed) * np.sin(g[..., 1] * 8) * np.sin(g[..., 2] * 10)

    s = np.asarray(size, float) / 2
    p2 = Piece(seed)
    p2.solid(field, (-1.3,) * 3, (1.3,) * 3, .19, tone, STONE)
    for i in range(len(p2.v)):
        p2.v[i] = p2.v[i] * s; n = p2.n[i] / s; p2.n[i] = n / np.linalg.norm(n, axis=1, keepdims=True)
        p2.t[i] = p2.v[i][:, [0, 2]] + p2.v[i][:, [1, 1]] * .7
    p.put(p2, at, turn if turn is not None else rot(q.normal(size=3), q.random() * 6))


def links(p, a, b, size=.055, tone="4d4038"):
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.linalg.norm(b - a); n = max(2, int(L / (size * 1.55)))
    base = aim(b - a)
    t = np.linspace(0, 2 * math.pi, 11)[:-1]
    ring = np.column_stack([np.cos(t) * size * .42, np.sin(t) * size, np.zeros(10)])
    for i in range(n):
        turn = base @ rot(Y, math.pi / 2 * (i % 2) + .2)
        p.tube(ring @ turn.T + a + (b - a) * (i + .5) / n, size * .13, tone, IRON, 5, closed=True)


def rag(p, at, w, h, tone, turn=None, seed=0, torn=.5):
    """Hung cloth: folds that deepen on the way down, a ragged foot."""
    q = np.random.default_rng(seed)
    nx, ny = max(6, int(w / .07)), max(8, int(h / .09))
    u, t = np.meshgrid(np.linspace(0, 1, nx + 1), np.linspace(0, 1, ny + 1))
    a = q.random(5) * 6
    foot = h * (1 - torn * (.45 + .30 * np.sin(u[0] * 9 + a[0]) + .25 * np.sin(u[0] * 27 + a[1])) * .6)
    y = -t * foot[None]
    z = (.02 + .07 * t) * np.sin(u * w * 13 + a[2] + t * 1.6) + .05 * t * np.sin(t * 6 + a[3] + u * 2)
    x = (u - .5) * w * (1 - .10 * t) + .03 * np.sin(t * 5 + a[4]) * t
    v = np.column_stack([x.ravel(), y.ravel(), z.ravel()])
    f = []
    for j in range(ny):
        for i in range(nx):
            k = j * (nx + 1) + i
            if t[j, i] > .25 and q.random() < .015:
                continue
            f += [[k, k + 1, k + nx + 1], [k + 1, k + nx + 2, k + nx + 1]]
    p.add(v, f, np.column_stack([u.ravel() * w, -y.ravel()]), tone, CLOTH, at=at, turn=turn)


SHEETS = ["8a5a3a", "6f7470", "7b3f2c", "59665f", "8f8467", "5d4636", "6e2f24"]


# ---- pieces

def wall(seed, w=4., h=2.7):
    """Barricade, 4 m: posts behind, sheets on them, whatever was at hand on top. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    for x in (-w / 2 + .12, -.5, .75, w / 2 - .12):
        top = h + r.uniform(-.1, .65)
        p.bar((.19, top, .16), "4f3b2b", WOOD, (x, top / 2 - .1, -.16), rot(Z, r.normal() * .035), warp=.012, steps=7, rough=.004)
        p.bar((.12, 2.6, .12), "49362a", WOOD, (x, 1.0, -.95), rot(X, .62), steps=4, warp=.01)
    for y in (.55, 1.75):
        p.bar((.13, w, .07), "5b4633", WOOD, (0, y + r.normal() * .05, -.05), rot(Z, math.pi / 2 + r.normal() * .03), warp=.015, steps=7)
    x = -w / 2
    k = 0
    while x < w / 2 - .25:
        sw = r.uniform(.72, 1.25)
        sh = h * r.uniform(.72, 1.1)
        tone = SHEETS[r.integers(len(SHEETS))]
        p.sheet(sw, sh, tone, PAINT if r.random() < .62 else IRON, (min(x + sw / 2, w / 2 - sw * .4), r.uniform(-.06, .12), .03 + .05 * (k % 2)), rot(Z, r.normal() * .055) @ rot(X, r.normal() * .03),
                rib=.019 if r.random() < .75 else 0, bend=.05)
        x += sw * .86
        k += 1
    # patches: flat plate, planks, a grate
    for _ in range(3):
        px, py = r.uniform(-w * .38, w * .38), r.uniform(.5, h * .8)
        p.sheet(r.uniform(.5, .9), r.uniform(.45, .8), SHEETS[r.integers(len(SHEETS))], PAINT, (px, py, .13), rot(Z, r.normal() * .35), rib=0, bend=.03, torn=.1)
    for _ in range(3):
        L = r.uniform(1.3, 2.5)
        p.bar((.15, L, .03), "6b5640", WOOD, (r.uniform(-w * .3, w * .3), r.uniform(.5, h - .3), .17), rot(Z, math.pi / 2 + r.normal() * .5), warp=.012, steps=6, rough=.003)
    # steel leaning out at whoever comes
    for i in range(9):
        sx = -w / 2 + (i + .5) * w / 9 + r.normal() * .08
        y0 = r.uniform(.9, 2.1)
        spike(p, (sx, y0, .0), (sx + r.normal() * .22, y0 + r.uniform(.1, .55), r.uniform(.75, 1.25)), r.uniform(.011, .019))
    for i in range(7):
        sx = r.uniform(-w / 2, w / 2)
        spike(p, (sx, h - .5, -.05), (sx + r.normal() * .18, h + r.uniform(.5, 1.05), r.uniform(-.1, .3)), .016)
    coil(p, (-w / 2, h + .18, .05), (w / 2, h + .22, .02), .21)
    for i in range(3):
        tyre(p, (r.uniform(-w * .45, w * .45), .33, .36 + .1 * r.random()), rot(X, math.pi / 2 - r.uniform(.12, .3)) @ rot(Y, r.random() * 6))
    for i in range(7):
        rock(p, (r.uniform(-w / 2, w / 2), .05, r.uniform(.3, .95)), r.uniform(.12, .42, 3), seed * 40 + i, ["8d867a", "8a4b35", "857b6b"][i % 3])
    return p


def hedgehog(seed):
    p = Piece(seed)
    for axis in ((1, 1, .2), (-1, 1, .55), (.1, 1, -1.05)):
        t = aim(axis)
        for s in (0, 1):
            p.bar((.14, 2.3, .014) if s == 0 else (.014, 2.3, .14), "6a3d28", IRON, np.array([0, .74, 0]) + t @ np.array([0 if s == 0 else -.066, 0, -.066 if s == 0 else 0]), t, bevel=.003, steps=5)
    coil(p, (-.5, .9, .1), (.55, .8, -.1), .17)
    return p


def stakes(seed, w=3.2):
    """Cheval de frise: a log set with sharpened poles."""
    p = Piece(seed)
    r = p.rng
    t = np.linspace(-1, 1, 9)
    p.tube(np.column_stack([t * w / 2, .62 + .02 * np.sin(t * 5), .02 * np.cos(t * 4)]), .085, "4e3c2c", WOOD, 9)
    for i in range(13):
        x = -w / 2 + .15 + i * (w - .3) / 12
        s = 1 if i % 2 else -1
        d = np.array([r.normal() * .05, .86, s * .80 + r.normal() * .05])
        L = r.uniform(1.55, 1.95)
        c = np.array([x, .62, 0])
        q = np.linspace(-.42, .58, 6)
        p.tube(c + np.outer(q * L, d / np.linalg.norm(d)) + r.normal(0, .006, (6, 3)), .034, ["6d573f", "5a4632"][i % 2], WOOD, 7, taper=[1, 1, 1, .95, .86, .06])
    p.put(man(seed), (w * .22, 1.52, .78), rot(Y, .3) @ rot(X, -.2))
    return p


def tower(seed, h=5.6):
    """Lookout: scaffold, plank deck, shield plates, a tin roof, sandbags, a lamp on the rail. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    a = 1.15
    legs = [(-a, -a), (a, -a), (a, a), (-a, a)]
    for x, z in legs:
        p.tube([(x * 1.18, -.1, z * 1.18), (x * 1.05, h * .5, z * 1.05), (x, h + 2.35 + (z < 0) * .35, z)], .038, "6c5a4c", IRON, 9)
        p.bar((.34, .05, .34), "564033", IRON, (x * 1.18, .02, z * 1.18))
    for lv in range(3):
        y0, y1 = h * lv / 3 + .25, h * (lv + 1) / 3
        for i in range(4):
            (x0, z0), (x1, z1) = legs[i], legs[(i + 1) % 4]
            k0, k1 = 1.18 - .18 * y0 / h, 1.18 - .18 * y1 / h
            p.tube([(x0 * k1, y1, z0 * k1), (x1 * k1, y1 + r.normal() * .03, z1 * k1)], .028, "705040", IRON, 7)
            if (i + lv) % 2 == 0 or i == 2:
                p.tube([(x0 * k0, y0, z0 * k0), (x1 * k1, y1, z1 * k1)], .022, "5f5347", IRON, 6)
    for i in range(11):
        z = -a - .12 + i * (2 * a + .24) / 10
        L = 2 * a + r.uniform(.25, .8)
        p.bar((.045, L, .215), ["6f5a42", "5d4a36", "7a6650"][i % 3], WOOD, (r.normal() * .08, h + .06, z), rot(Z, math.pi / 2 + r.normal() * .008), warp=.006, steps=6, rough=.002)
    for side, (at, yaw) in enumerate([((0, 0, a + .06), 0), ((a + .06, 0, 0), math.pi / 2), ((-a - .06, 0, 0), -math.pi / 2)]):
        x = -a
        while x < a - .2:
            w = r.uniform(.6, 1.1)
            hh = r.uniform(.85, 1.3)
            o = rot(Y, yaw) @ np.array([min(x + w / 2, a - w * .3), h - .22 + r.normal() * .08, .0])
            p.sheet(w, hh, SHEETS[r.integers(len(SHEETS))], PAINT if r.random() < .6 else IRON, np.array(at) + o, rot(Y, yaw) @ rot(Z, r.normal() * .05), rib=.019 if r.random() < .6 else 0, bend=.035)
            x += w * .9
    p.sheet(3.1, 1.7, "7a4a31", IRON, (0, h + 2.46, -1.35), rot(X, math.pi / 2 + .14), bend=.07)
    p.sheet(2.9, 1.5, "6c6a60", PAINT, (.1, h + 2.27, .05), rot(X, math.pi / 2 + .14), bend=.07)
    for i in range(8):
        bag(p, (-.95 + .5 * (i % 4) + .2 * (i // 4), h + .2 + .17 * (i // 4), .82), r.normal() * .12, seed * 9 + i)
    for s in (-.2, .2):
        p.tube([(a + .32 + .5, 0, s), (a + .22, h + .9, s)], .022, "5d4a3c", IRON, 6)
    for i in range(int(h / .31)):
        t = i * .31 / (h + .9)
        x = (a + .82) * (1 - t) + (a + .22) * t
        p.tube([(x, .25 + i * .31, -.2), (x, .25 + i * .31, .2)], .013, "5d4a3c", IRON, 5)
    # lamp
    p.lathe([(0, 0), (.10, .01), (.17, .10), (.19, .24), (.20, .25), (.185, .25), (.16, .12), (0, .06)], "4a4a44", PAINT, 18, (.75, h + 1.35, a + .18), rot(X, math.pi / 2 + .45))
    p.tube([(.75, h + .9, a), (.75, h + 1.3, a + .10)], .018, "4a4038", IRON, 6)
    for i in range(6):
        sx = -a + i * .46
        spike(p, (sx, h - .1, a + .05), (sx + r.normal() * .1, h - .45 + r.normal() * .1, a + r.uniform(.5, .85)), .015)
    rag(p, (-.55, h - .15, a + .16), .8, 2.1, "6e2018", None, seed, .6)
    p.put(cow(seed), (.35, h - .25, a + .17), rot(X, -.12), 1.15)
    return p


def fire_drum(seed):
    p = Piece(seed)
    drum(p, tone="5a3422", open_top=True, dent=.02)
    for i in range(6):
        a = i * 1.05
        p.bar((.06, .7, .05), "1e1916", WOOD, (.1 * math.cos(a), .72, .1 * math.sin(a)), rot((math.cos(a + 1.5), 0, math.sin(a + 1.5)), .35), steps=3, warp=.01)
    return p


def drums(seed):
    p = Piece(seed)
    drum(p, (0, 0, 0), rot(Y, 1), "6b2d20")
    drum(p, (.63, 0, .1), rot(Y, 2), "55604f", dent=.02)
    drum(p, (.2, .30, .72), rot(Y, .6) @ rot(X, math.pi / 2), "8a6a35", dent=.03)
    return p


def tyres(seed):
    p = Piece(seed)
    r = p.rng
    for x, z, n in ((0, 0, 4), (.72, .1, 3), (.34, .64, 2)):
        for i in range(n):
            tyre(p, (x + r.normal() * .05, .11 + i * .205, z + r.normal() * .05), rot(X, r.normal() * .05) @ rot(Y, r.random() * 6))
    tyre(p, (-.52, .26, .5), rot(Z, 1.05), .36)
    return p


def pike(seed, h=2.9):
    """A pole with what is left of a visitor."""
    p = Piece(seed)
    r = p.rng
    p.tube([(0, -.2, 0), (.02, h * .5, .01), (0, h, 0)], .032, "54422f", WOOD, 7, taper=[1, .9, .6])
    spike(p, (0, h - .1, 0), (.01, h + .42, 0), .012)
    p.put(man(seed), (0, h + .12, .01), rot(Y, r.normal() * .3) @ rot(X, .12), 1.08)
    p.tube([(-.34, h - .42, .03), (.34, h - .38, .03)], .018, "5d4a36", WOOD, 6)
    rag(p, (-.02, h - .42, .05), .5, 1.0, ["5f1d16", "4a3a2b", "6f5f45"][seed % 3], None, seed, .8)
    return p


def cage(seed):
    """Hangs from its own origin."""
    p = Piece(seed)
    links(p, (0, 0, 0), (0, -1.0, 0))
    top, low, r0 = -1.15, -2.65, .40
    for y, r in ((top - .12, r0 * .72), (top - .45, r0), (low + .5, r0), (low, r0 * .9)):
        t = np.linspace(0, 2 * math.pi, 25)[:-1]
        p.tube(np.column_stack([np.cos(t) * r, np.full(24, y), np.sin(t) * r]), .013, "5b4234", IRON, 5, closed=True)
    for i in range(12):
        t = i * math.pi / 6
        q = np.array([[0, top, 0], [r0 * .72, top - .12, 0], [r0, top - .45, 0], [r0, low + .5, 0], [r0 * .9, low, 0]])
        p.tube(q @ rot(Y, t).T, .0085, "5b4234", IRON, 5)
    p.lathe([(0, low), (r0 * .9, low), (r0 * .9, low + .02), (0, low + .02)], "4d3a2e", IRON, 20)
    p.put(man(seed + 5), (.12, low + .12, .1), rot(Y, .6) @ rot(Z, .5))
    for i in range(5):
        a = p.rng.random() * 6
        p.tube([(.2 * math.cos(a), low + .04, .2 * math.sin(a)), (.2 * math.cos(a + 2), low + .07, .25 * math.sin(a + 2))], .013, "cbbd9c", BONE, 6, taper=[1.5, 1.4])
    rag(p, (0, low + .6, r0 * .9), .5, .9, "4b4033", None, seed, .9)
    return p


def skulls(seed):
    p = cow(seed)
    for s in (-.02, .03):
        p.tube([(s, .02, -.2), (s, .03, .1)], .008, "4a3a30", IRON, 5)
    return p


def bags(seed, n=7):
    p = Piece(seed)
    for lv in range(4):
        for i in range(n - lv % 2):
            bag(p, ((i - n / 2 + .5 * (lv % 2)) * .49, .085 + lv * .155, p.rng.normal() * .025), p.rng.normal() * .1, seed * 31 + lv * 10 + i)
    return p


def rubble(seed, spread=1.3, n=26):
    p = Piece(seed)
    r = p.rng
    for i in range(n):
        d = abs(r.normal()) * spread * .55
        a = r.random() * 6.28
        s = r.uniform(.10, .52) * (1.25 - .5 * d / spread)
        rock(p, (d * math.cos(a), max(.02, .34 - d * .42) * r.random(), d * math.sin(a)), s * r.uniform(.55, 1.1, 3), seed * 100 + i, ["8f887b", "8a4a34", "a09684", "7d3f2d"][i % 4])
    for i in range(5):
        a = r.random() * 6.28
        b = np.array([math.cos(a), 0, math.sin(a)])
        q = np.linspace(0, 1, 7)
        p.tube(np.outer(q * r.uniform(.5, 1.0), b) + np.outer(.15 + .5 * np.sin(q * 2.2) * r.uniform(.4, 1.1), Y), .009, "7a4a30", IRON, 5)
    for i in range(4):
        p.bar((.13, r.uniform(.8, 1.7), .035), "5d4a37", WOOD, (r.normal() * spread * .5, .12 + .1 * r.random(), r.normal() * spread * .5), rot(Y, r.random() * 6) @ rot(Z, math.pi / 2 + r.normal() * .22), steps=5, warp=.012, rough=.004)
    return p


def trash(seed):
    """Flat litter: boards, tins, a hubcap, bent sheet, bones."""
    p = Piece(seed)
    r = p.rng
    for i in range(5):
        p.bar((.12, r.uniform(.5, 1.5), .025), ["655240", "4f4031"][i % 2], WOOD, (r.normal(), .02, r.normal()), rot(Y, r.random() * 6) @ rot(Z, math.pi / 2 + r.normal() * .04), steps=4, warp=.01)
    for i in range(8):
        p.lathe([(0, 0), (.034, 0), (.036, .004), (.033, .01), (.033, .10), (.036, .106), (.03, .11), (0, .104)], ["8c8478", "7b3a2a", "6e6a52"][i % 3], PAINT, 12, (r.normal() * 1.1, .035, r.normal() * 1.1), rot(Y, r.random() * 6) @ rot(X, math.pi / 2), dent=.004)
    p.sheet(.9, .6, "7a4b33", IRON, (r.normal() * .6, .05, r.normal() * .6), rot(Y, r.random() * 6) @ rot(X, math.pi / 2 - .05), bend=.08, torn=.5)
    for i in range(4):
        q = np.array([r.normal() * .8, .02, r.normal() * .8]); a = r.random() * 6
        p.tube([q, q + [.11 * math.cos(a), .012, .11 * math.sin(a)], q + [.24 * math.cos(a), 0, .24 * math.sin(a)]], .011, "cfc1a0", BONE, 6, taper=[1.5, .8, 1.5])
    return p


def chains(seed):
    """Hangs from its own origin: three chains and a hook."""
    p = Piece(seed)
    for x, L in ((-.3, 1.3), (0, 1.9), (.35, .9)):
        links(p, (x, 0, 0), (x + .02, -L, 0), .05)
    t = np.linspace(0, 4.2, 12)
    p.tube(np.column_stack([.02 + .09 * np.cos(t) - .09, -1.95 - .10 * np.sin(t) - .05, np.zeros(12)]), .014, "51443b", IRON, 6, taper=np.linspace(1, .15, 12))
    return p


def wire(seed, w=4.):
    """Razor wire between short bent posts, for the tops of things."""
    p = Piece(seed)
    for x in (-w / 2 + .1, 0., w / 2 - .1):
        spike(p, (x, -.1, 0), (x + p.rng.normal() * .05, .62, .16), .013)
    coil(p, (-w / 2, .22, .05), (w / 2, .24, .05), .22)
    coil(p, (-w / 2, .52, .12), (w / 2, .50, .12), .16)
    return p


def banner(seed, w=1.7, h=4.6):
    """Hangs from a bar at its own origin."""
    p = Piece(seed)
    p.tube([(-w * .62, 0, 0), (w * .62, .03, 0)], .024, "4d3a2e", IRON, 7)
    rag(p, (0, 0, .03), w, h, "571812", None, seed, .5)
    for s in (-1, 1):
        links(p, (s * w * .55, 0, 0), (s * w * .5, .7, -.05), .04)
    return p


def collar(seed, r0=1.5):
    """Goes round a gate pillar: two belts of sharpened bar, chain, and plates bolted on. Origin on the axis."""
    p = Piece(seed)
    r = p.rng
    for y, n, far in ((0., 26, .95), (1.5, 20, .70)):
        t = np.linspace(0, 2 * math.pi, 41)[:-1]
        for dy in (-.12, .12):
            p.tube(np.column_stack([np.cos(t) * (r0 + .04), np.full(40, y + dy), np.sin(t) * (r0 + .04)]), .030, "54392a", IRON, 6, closed=True)
        for i in range(n):
            a = i * 2 * math.pi / n + r.normal() * .05
            d = np.array([math.cos(a), 0, math.sin(a)])
            spike(p, d * (r0 - .02) + [0, y - .14, 0], d * (r0 + far * r.uniform(.6, 1.1)) + [0, y + r.uniform(.05, .55), 0], r.uniform(.016, .026))
    for k in range(3):
        q = np.linspace(0, 2 * math.pi, 25)
        y = .42 + k * .26 + .10 * np.sin(q * 2 + k * 2)
        ring = np.column_stack([np.cos(q) * (r0 + .06), y, np.sin(q) * (r0 + .06)])
        for a, b in zip(ring[:-1], ring[1:]):
            links(p, a, b, .075)
    for i in range(7):
        a = r.uniform(.15, math.pi - .15) if i < 5 else r.uniform(math.pi, 6.2)
        w, h = r.uniform(.8, 1.3), r.uniform(.9, 1.7)
        q = Piece(seed + i)
        q.sheet(w, h, SHEETS[r.integers(len(SHEETS))], PAINT if i % 2 else IRON, rib=0, bend=.02, torn=.12)
        for v, nn in zip(q.v, q.n):    # bend it to the pillar
            b = v[:, 0] / r0
            v[:, 2], v[:, 0] = (r0 + .05 + v[:, 2]) * np.cos(b), (r0 + .05 + v[:, 2]) * np.sin(b)
            nz, nx = nn[:, 2].copy(), nn[:, 0].copy()
            nn[:, 2], nn[:, 0] = nz * np.cos(b) - nx * np.sin(b), nz * np.sin(b) + nx * np.cos(b)
        p.put(q, (0, -r.uniform(1.6, 3.2), 0), rot(Y, math.pi / 2 - a))
    for i in range(5):
        a = math.pi * (.14 + .18 * i) + r.normal() * .05
        d = np.array([math.cos(a), 0, math.sin(a)])
        p.put(man(seed + i, .010), d * (r0 + .30) + [0, .18, 0], rot(Y, math.pi / 2 - a) @ rot(X, .15), 1.1)
    return p


def crest(seed):
    """Middle of the gate: a steer's skull on a fan of blades. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    for i in range(23):
        a = math.pi * (.06 + .88 * i / 22)
        d = np.array([math.cos(a), math.sin(a), 0])
        spike(p, d * .25 + [0, 0, r.uniform(-.1, .05)], d * r.uniform(1.5, 2.5) + [0, 0, r.uniform(-.1, .35)], r.uniform(.018, .03))
    for i in range(9):
        a = math.pi * (.10 + .80 * i / 8) + r.normal() * .03
        L, w = r.uniform(1.0, 1.75), r.uniform(.16, .30)
        d, u = np.array([math.cos(a), math.sin(a), 0]), np.array([-math.sin(a), math.cos(a), 0])
        v = np.array([d * .2 - u * w * .4, d * .2 + u * w * .4, d * L * .6 + u * w * .5, d * L, d * L * .55 - u * w * .5]) + [0, 0, -.06 + .02 * i]
        p.add(v, [[0, 1, 2], [0, 2, 3], [0, 3, 4]], v[:, :2].copy(), SHEETS[i % 7], IRON if i % 2 else PAINT)
    p.put(cow(seed), (0, .55, .22), rot(X, -.10), 2.3)
    return p


def teeth(seed, w=4.):
    """Torn plate and bar standing up along an edge."""
    p = Piece(seed)
    r = p.rng
    x = -w / 2
    while x < w / 2:
        b, h, lean = r.uniform(.18, .42), r.uniform(.45, 1.25), r.normal() * .16
        z = r.uniform(-.08, .08)
        v = np.array([[x, -.1, z], [x + b, -.1, z], [x + b * .9 + lean * .5, h * .55, z], [x + b * .5 + lean, h, z + .04], [x + b * .2 + lean * .4, h * .6, z]])
        p.add(v, [[0, 1, 2], [0, 2, 3], [0, 3, 4]], v[:, :2].copy(), SHEETS[r.integers(7)], PAINT if r.random() < .5 else IRON)
        x += b * r.uniform(.7, 1.3)
        if r.random() < .6:
            spike(p, (x, -.1, .05), (x + r.normal() * .25, r.uniform(.8, 1.7), r.uniform(0, .4)), .017)
    coil(p, (-w / 2, .35, .16), (w / 2, .38, .16), .24)
    return p


def bones(seed, n=11):
    """A heap of skulls and long bones."""
    p = Piece(seed)
    r = p.rng
    for i in range(n):
        d, a = (.48 * math.sqrt(i / n), i * 2.4)
        p.put(man(seed + i, .0115), (d * math.cos(a), .10 + .17 * (1 - i / n) * 1.6, d * math.sin(a)), rot(Y, r.uniform(-1.2, 1.2)) @ rot(X, r.normal() * .4) @ rot(Z, r.normal() * .5))
    for i in range(14):
        a, c = r.random() * 6.28, r.normal(0, .42, 2)
        d = np.array([math.cos(a), r.normal() * .15, math.sin(a)]) * r.uniform(.15, .24)
        m = np.array([c[0], .05 + .05 * r.random(), c[1]])
        p.tube([m - d, m - d * .8, m, m + d * .8, m + d], .015, "cbbb98", BONE, 7, taper=[1.7, 1.1, .8, 1.1, 1.7])
    p.put(cow(seed), (.05, .42, .34), rot(X, -.75) @ rot(Z, .15), 1.1)
    return p


PIECES = {
    "collar": lambda: collar(31), "crest": lambda: crest(32), "teeth": lambda: teeth(33), "bones": lambda: bones(34),
    "wire": lambda: wire(21), "banner": lambda: banner(14),
    "wall_a": lambda: wall(3), "wall_b": lambda: wall(11, 4., 3.0), "wall_c": lambda: wall(19, 4., 2.4),
    "hedgehog": lambda: hedgehog(4), "stakes": lambda: stakes(6), "tower": lambda: tower(8, 8.2),
    "fire_drum": lambda: fire_drum(2), "drums": lambda: drums(5), "tyres": lambda: tyres(7),
    "pike_a": lambda: pike(3), "pike_b": lambda: pike(4, 2.4), "cage": lambda: cage(9), "cow": lambda: skulls(2), "cow_b": lambda: cow(6, True),
    "bags": lambda: bags(3), "rubble_a": lambda: rubble(4), "rubble_b": lambda: rubble(9, 1.0, 18), "trash_a": lambda: trash(5), "trash_b": lambda: trash(12), "chains": lambda: chains(1),
}

if __name__ == "__main__":
    only = sys.argv[2].split(",") if len(sys.argv) > 2 else list(PIECES)
    save(OUT, {k: PIECES[k]() for k in only})
