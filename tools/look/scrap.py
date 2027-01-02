"""Everything that turns the Stockyards gate into a stronghold, modelled from scratch. numpy, scikit-image.
python3 tools/look/scrap.py src/world/look/maps/scrap.glb        (the Stockyards)
python3 tools/look/scrap.py src/world/look/maps/fort.glb fort   (the Rangers' Capitol)
python3 tools/look/scrap.py src/world/look/maps/convent.glb convent   (Mission San José)
python3 tools/look/scrap.py src/world/look/maps/horde.glb horde   (Dealey Crater)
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
        wide = prof[:, 0].max()
        wide = .3 if wide < .9 else wide		# big drums are as wide in the picture as they are in the world
        for i, (r, y) in enumerate(prof):
            for k, t in enumerate(a):
                d = dent * (math.sin(2 * t + ph[0] + y * 3) * math.sin(y * 4 + ph[1]) + .6 * math.sin(3 * t + ph[2]) * math.sin(y * 7 + ph[3]))
                q = max(r - abs(d) * (r > .1), 0) + (wave(t, i) if wave else 0)
                v.append([q * math.cos(t), y, q * math.sin(t)]); uv.append([t * wide, run[i]])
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

    def sheet(self, w, h, tone, kind, at=(0, 0, 0), turn=None, rib=.019, pitch=.076, bend=.06, torn=.25, fine=6, rise=.10):
        """Corrugated iron: real ribs, a bent body, curled corners and eaten edges."""
        nx, ny = max(8, int(w / pitch * fine)), max(6, int(h / rise))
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


BAGS = ["7a6a4c", "6d6047", "857455"]


def bag(p, at, yaw, seed, step=.046):
    q = np.random.default_rng(seed)
    a = q.random(6) * 6

    def field(g):
        d = np.abs(g / np.array([.27, .085, .165]))
        k = (d[..., 0] ** 4 + d[..., 1] ** 2.4 + d[..., 2] ** 3.2) ** (1 / 3.) - 1
        return k * .085 + .006 * np.sin(g[..., 0] * 22 + a[0]) * np.sin(g[..., 2] * 25 + a[1]) + .004 * np.sin(g[..., 0] * 60 + g[..., 2] * 40)

    p.solid(field, (-.32, -.12, -.21), (.32, .12, .21), step, BAGS[seed % 3], SACK, at=at, turn=rot(Y, yaw))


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


# ---- the Rangers' pieces: square, repeated, kept up

OLIVE, CREAM, LONE, ROUGE = "5c6045", "cfc4a8", "27344f", "7c2a20"


def star(p, at, r, tone, kind, turn=None, thick=.02):
    """Five points, both faces raised to the middle."""
    a = np.arange(10) * math.pi / 5 + math.pi / 2
    rr = np.where(np.arange(10) % 2 == 0, r, r * .40)
    ring = np.column_stack([np.cos(a) * rr, np.sin(a) * rr, np.zeros(10)])
    for z in (thick, -thick):
        v = np.vstack([[0, 0, z], ring])
        f = [[0, i + 1, (i + 1) % 10 + 1] if z > 0 else [0, (i + 1) % 10 + 1, i + 1] for i in range(10)]
        p.add(v, f, v[:, :2].copy(), tone, kind, at=at, turn=turn)


def parapet(seed, w=4.5):
    """Sandbags laid in bond, five courses, two deep at the foot."""
    p = Piece(seed)
    r = p.rng
    for lv in range(5):
        for deep in range(2 if lv < 3 else 1):
            n = 9 - lv % 2
            for i in range(n):
                bag(p, ((i - (n - 1) / 2) * .495 + r.normal() * .012, .08 + lv * .150, (deep - .5) * .30 * (lv < 3) + r.normal() * .014), r.normal() * .05, seed * 77 + lv * 20 + deep * 10 + i, .07)
    return p


def concertina(seed, w=4.5):
    p = Piece(seed)
    for x in (-w / 2 + .15, 0, w / 2 - .15):
        p.bar((.045, 1.15, .045), "4a4a44", IRON, (x, .5, 0), steps=2)
    coil(p, (-w / 2, .30, 0), (w / 2, .30, 0), .30, int(w / .15))
    for y in (.32, .85):
        p.tube([(-w / 2, y, .02), (0, y - .03, .02), (w / 2, y, .02)], .004, "55524a", WIRE, 3)
    return p


# The end of a poured wall with a foot: eight corners up one side and down the other, and hollow where the foot meets
# the wall. A plain fan would stick out of the hollows.
ENDS = [[0, 1, 6], [0, 6, 7], [1, 2, 5], [1, 5, 6], [2, 3, 4], [2, 4, 5]]


def jersey(seed, w=3.):
    """Poured road barrier, with what shrapnel left of its edges and a band of old paint."""
    p = Piece(seed)
    prof = np.array([[-.30, 0], [-.30, .08], [-.14, .32], [-.085, .80], [.085, .80], [.14, .32], [.30, .08], [.30, 0]])
    n = 25
    x = np.linspace(-w / 2, w / 2, n)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
    v, uv, f = [], [], []
    bite = np.clip(p.rng.normal(0, 1, (n, 8)) - 1.15, 0, 1) * .06
    for i in range(n):
        for j, (z, y) in enumerate(prof):
            v.append([x[i], y - bite[i, j] * (j in (3, 4)), z * (1 - bite[i, j])]); uv.append([x[i], t[j]])
    for i in range(n - 1):
        for j in range(7):
            a = i * 8 + j
            f += [[a, a + 1, a + 9], [a, a + 9, a + 8]]
    v, uv, f = np.array(v), np.array(uv), np.array(f)
    for k in range(7):      # flat shaded, face by face
        q = f[(f[:, 0] % 8 == k) | ((f[:, 0] % 8 == k) & (f[:, 2] % 8 == k))]
        q = q[q.size and slice(None)]
        ids, inv = np.unique(q, return_inverse=True)
        p.add(v[ids], inv.reshape(-1, 3), uv[ids], "9a948a" if k != 3 else "a49c8c", STONE)
    for s in (-1, 1):
        e = np.array([[s * w / 2, y, z] for z, y in prof])
        p.add(e, ENDS, e[:, [2, 1]], "8f897f", STONE)
    for s in (-.8, .8):
        p.tube([(s - .12, .78, 0), (s - .12, .90, 0), (s + .12, .90, 0), (s + .12, .78, 0)], .012, "5e4536", IRON, 6)
    for i in range(6):
        k = -1.25 + i * .5
        z = .088
        q = np.array([[k, .58, z + .024], [k + .22, .58, z + .024], [k + .34, .76, z + .003], [k + .12, .76, z + .003]])
        p.add(q, [[0, 1, 2], [0, 2, 3]], q[:, :2], ROUGE, PAINT)
    return p


def basket(seed, n=3):
    """Wire baskets of earth in a row, each 1.1 m."""
    p = Piece(seed)
    r = p.rng
    for i in range(n):
        x = (i - (n - 1) / 2) * 1.10
        a = r.random(4) * 6

        def field(g, a=a):
            q = np.abs(g) - np.array([.535, .56, .535])
            d = np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - .03
            return d + .020 * np.sin(g[..., 0] * 11 + a[0]) * np.sin(g[..., 1] * 9 + a[1]) + .018 * np.sin(g[..., 2] * 10 + a[2]) * np.sin(g[..., 1] * 12)

        p.solid(field, (-.62, -.64, -.62), (.62, .64, .62), .115, ["968763", "8c7d5b", "9d8e69"][i % 3], SACK, at=(x, .58, 0))
        for k in range(8):
            y = .06 + k * .15
            c = .60
            p.tube([(x - c, y, c), (x + c, y, c), (x + c, y, -c), (x - c, y, -c)], .0045, "6b6a62", WIRE, 3, closed=True)
            u = -c + .02 + k * (2 * c - .04) / 7
            for z in (-c, c):
                p.tube([(x + u, 0, z), (x + u, 1.14, z)], .0045, "6b6a62", WIRE, 3)
        for k in range(3):
            rock(p, (x + r.normal() * .25, 1.17, r.normal() * .25), r.uniform(.10, .24, 3), seed * 13 + i * 5 + k, "7d7055")
    return p


def boom(seed):
    """A barrier arm, up, with its counterweight and a sign. Post at the origin, arm along +X."""
    p = Piece(seed)
    p.bar((.16, 1.15, .16), OLIVE, PAINT, (0, .57, .0)); p.bar((.5, .06, .5), "8f897f", STONE, (0, .03, 0))
    a = 1.15
    d = np.array([math.cos(a), math.sin(a), 0])
    o = np.array([0, 1.05, .13])
    for i in range(9):
        p.tube([o + d * (i * .62), o + d * (i * .62 + .62)], .048, CREAM if i % 2 else ROUGE, PAINT, 10)
    p.tube([o, o - d * .75], .04, OLIVE, PAINT, 8)
    p.bar((.34, .40, .22), "6c6a62", STONE, o - d * .85, rot(Z, a - math.pi / 2))
    links(p, o + d * 5.4, o + d * 5.4 + [0, -1.1, 0], .04)
    return p


def post(seed, h=4.2):
    """A timber watch post: four square posts, braced, a deck, a bagged rail and a plank roof. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    a = 1.2
    legs = [(-a, -a), (a, -a), (a, a), (-a, a)]
    for x, z in legs:
        p.bar((.20, h + 2.5 + (z > 0) * .25, .20), "5a4532", WOOD, (x, (h + 2.5) / 2, z), steps=8, warp=.006, rough=.003)
    for i in range(4):
        (x0, z0), (x1, z1) = legs[i], legs[(i + 1) % 4]
        m = np.array([(x0 + x1) / 2, 0, (z0 + z1) / 2]) * 1.09
        L = math.hypot(2 * a, h - .9)
        side = np.array([x1 - x0, 0, z1 - z0]) / (2 * a)
        for s in (-1, 1):
            p.bar((.13, L, .045), "65503a", WOOD, m + [0, (h - .3) / 2 + .1, 0] + np.array([x0 + x1, 0, z0 + z1]) * .02 * (s > 0), aim(side * s * 2 * a + [0, h - .9, 0], np.cross(side, Y)), steps=5, warp=.005, rough=.003)
        for y in (h - .12, h + 1.0):
            if y > h and z0 == z1 and z0 < 0:
                continue
            p.bar((.15, 2 * a + .2, .06), "5f4a36", WOOD, m + [0, y, 0], aim(side, Y), steps=5, warp=.004)
    for i in range(13):
        p.bar((.20, 2 * a + .45, .045), ["725d45", "665039", "7a654c"][i % 3], WOOD, (-a - .08 + i * .214, h, 0), rot(X, math.pi / 2), steps=5, warp=.005, rough=.002)
    for side, yaw in ((0, 0), (1, math.pi / 2), (-1, -math.pi / 2)):
        for lv in range(4):
            for i in range(5 - lv % 2):
                c = rot(Y, yaw) @ np.array([(i - (4 - lv % 2) / 2) * .49, h + .11 + lv * .15, a - .12])
                bag(p, c, yaw + r.normal() * .05, seed * 50 + lv * 7 + i + side * 31, .07)
    for i in range(14):
        p.bar((.20, 3.3, .03), ["6b5640", "5c4936", "77624a"][i % 3], WOOD, (-1.36 + i * .209, h + 2.62 + r.normal() * .008, 0), rot(X, math.pi / 2 - .09), steps=5, warp=.008, rough=.003)
    for i in range(int(h / .32)):
        p.bar((.5, .05, .05), "65503a", WOOD, (0, .3 + i * .32, -a - .12))
    star(p, (0, h - .55, a + .17), .36, "b89a5a", PAINT)
    # A lamp on the corner, looking out.
    p.lathe([(0, 0), (.12, .01), (.20, .12), (.22, .28), (.205, .28), (.18, .13), (0, .07)], "55564a", PAINT, 18, (a + .05, h + 1.35, a + .1), rot(X, math.pi / 2 + .5))
    return p


def colours(seed, h=10.5, w=3.0, t=2.0):
    """A pole with the Lone Star flag: blue at the hoist, white over red. Faded, mended, torn at the fly."""
    p = Piece(seed)
    q = p.rng
    y = np.linspace(0, h, 6)
    p.tube(np.column_stack([np.zeros(6), y, np.zeros(6)]), .055, "b9b2a0", PAINT, 10, taper=[1.3, 1.1, 1., .9, .8, .7])
    p.solid(lambda g: ell(g, (0, 0, 0), (.09, .09, .09)), (-.12,) * 3, (.12,) * 3, .03, "b89a5a", PAINT, at=(0, h + .05, 0))
    p.bar((.5, .35, .5), "8f897f", STONE, (0, .1, 0))
    a = q.random(4) * 6
    for x0, x1, y0, y1, tone in ((0, w / 3, 0, t, LONE), (w / 3, w, t / 2, t, CREAM), (w / 3, w, 0, t / 2, ROUGE)):
        nx, ny = int((x1 - x0) / .06), int((y1 - y0) / .08)
        u, v = np.meshgrid(np.linspace(x0, x1, nx + 1), np.linspace(y0, y1, ny + 1))
        k = u / w
        fly = np.where(u > w - .01, -.28 * np.abs(np.sin(v * 9 + a[3])) - .12 * np.abs(np.sin(v * 31)), 0) * (u >= w - .001)
        pos = np.column_stack([(u + fly).ravel() * .95 + .06, (h - .25 - t + v - .42 * k ** 1.5 - .04 * np.sin(u * 5 + a[0])).ravel(), (k * (.20 * np.sin(u * 3.6 + a[1] + v * .5) + .07 * np.sin(u * 8.4 + v * 1.9 + a[2]))).ravel()])
        f = []
        for j in range(ny):
            for i in range(nx):
                b = j * (nx + 1) + i
                f += [[b, b + 1, b + nx + 2], [b, b + nx + 2, b + nx + 1]]
        # The second map axis runs out along the fly, so the wind has more to work with there.
        p.add(pos, f, np.column_stack([v.ravel(), u.ravel() * .75]), tone, CLOTH)
    for s in (-1, 1):
        k = (w / 6) / w
        star(p, (w / 6 * .95 + .06, h - .25 - t / 2 - .42 * k ** 1.5, k * .20 * math.sin(w / 6 * 3.6 + a[1] + t / 4) + .02 * s), .30, CREAM, CLOTH, thick=.004)
    return p


def mast(seed, h=15.):
    """A lattice radio mast with stays."""
    p = Piece(seed)
    legs = [np.array([math.cos(a), 0, math.sin(a)]) * .32 for a in (0, 2.094, 4.189)]
    for d in legs:
        p.tube([d, d * .9 + [0, h * .5, 0], d * .7 + [0, h, 0]], .024, "77756c", IRON, 6)
    n = int(h / .6)
    for i in range(n):
        for k in range(3):
            a, b = legs[k] * (1 - .3 * i / n) + [0, i * .6, 0], legs[(k + 1) % 3] * (1 - .3 * i / n) + [0, (i + 1) * .6, 0]
            p.tube([a, b], .010, "6d6a60", IRON, 4, cap=False)
    for k in range(3):
        d = legs[k] / .32
        p.tube([d * .28 + [0, h * .8, 0], d * 3.0 + [0, h * .38, 0], d * 5.5], .006, "5a574e", WIRE, 3)
        p.bar((.12, .5, .12), "4c3a2a", WOOD, d * 5.5 + [0, .15, 0])
    p.tube([(0, h, 0), (0, h + 2.4, 0)], .014, "8a877a", IRON, 5)
    for y, L in ((h + .6, 1.5), (h + 1.2, 1.2), (h + 1.8, .9)):
        p.tube([(-L / 2, y, 0), (L / 2, y, 0)], .009, "8a877a", IRON, 4)
    prof = [(0, .0), (.25, .03), (.45, .11), (.60, .22), (.60, .235), (.44, .125), (0, .02)]
    p.lathe(prof, "a8a392", PAINT, 24, (.1, h * .72, .42), rot(X, math.pi / 2 - .1))
    return p


def tent(seed, w=3.4, d=5.0, h=2.3):
    """A wall tent in patched canvas. Opens at +Z."""
    p = Piece(seed)
    q = p.rng
    for z in (-d / 2, d / 2):
        p.tube([(0, 0, z), (0, h + .12, z)], .035, "65503a", WOOD, 7)
    nx, nz = 14, 16
    a = q.random(4) * 6
    for s in (-1, 1):
        u, v = np.meshgrid(np.linspace(0, 1, nx + 1), np.linspace(0, 1, nz + 1))
        wall = .62
        x = np.where(u < wall, u / wall * w / 2, w / 2 + (u - wall) * .15)
        y = np.where(u < wall, h - (h - .95) * u / wall - .10 * np.sin(u / wall * math.pi) * np.sin(v * math.pi) - .05 * np.sin(v * math.pi * 3) ** 2 * u, .95 * (1 - (u - wall) / (1 - wall)))
        z = (v - .5) * d
        y = y + .012 * np.sin(v * 31 + u * 9 + a[0]) + .02 * np.sin(v * 7 + a[1]) * u
        f = []
        for j in range(nz):
            for i in range(nx):
                b = j * (nx + 1) + i
                f += [[b, b + 1, b + nx + 2], [b, b + nx + 2, b + nx + 1]]
        p.add(np.column_stack([(s * x).ravel(), y.ravel(), z.ravel()]), f, np.column_stack([v.ravel() * d, u.ravel() * 2.2]), "7a7455" if s > 0 else "736d50", SACK)
        g = np.array([[0, h, -d / 2], [s * w / 2, .95, -d / 2], [s * (w / 2 + .05), 0, -d / 2], [0, 0, -d / 2]])
        p.add(g, [[0, 1, 2], [0, 2, 3]], g[:, :2], "6a654a", SACK)
        g = np.array([[s * .12, h - .15, d / 2], [s * w / 2, .95, d / 2], [s * (w / 2 + .05), 0, d / 2], [s * .95, 0, d / 2 + .25]])
        p.add(g, [[0, 1, 2], [0, 2, 3]], g[:, :2], "7a7455", SACK)
        for zz in (-d / 2, 0, d / 2):
            p.tube([(s * w / 2, .95, zz), (s * (w / 2 + 1.1), 0, zz * 1.1)], .006, "8a8068", WIRE, 3)
            p.bar((.04, .3, .04), "5a4532", WOOD, (s * (w / 2 + 1.1), .08, zz * 1.1))
    return p


def grave(seed):
    """A board cross over a low mound, with a hat on some."""
    p = Piece(seed)
    q = p.rng
    lean = q.normal() * .05
    p.bar((.11, 1.25, .035), "8a7d68", WOOD, (0, .55, 0), rot(Z, lean), steps=5, warp=.006, rough=.004)
    p.bar((.11, .72, .035), "84775f", WOOD, (-math.sin(lean) * .88, .88, .035), rot(Z, math.pi / 2 + lean + q.normal() * .04), steps=4, warp=.005, rough=.004)
    a = q.random(3) * 6
    p.solid(lambda g: ell(g, (0, 0, 0), (.48, .24, 1.0)) + .03 * np.sin(g[..., 0] * 9 + a[0]) * np.sin(g[..., 2] * 7 + a[1]), (-.6, -.05, -1.15), (.6, .3, 1.15), .09, "7c6548", SACK, at=(0, .0, 1.05))
    if seed % 2:
        prof = [(0, .13), (.085, .125), (.10, .08), (.105, .01), (.20, .0), (.205, .012), (.11, .025)]
        p.lathe(prof, "6b5436", SACK, 20, (.0, 1.16, .0), rot(X, .16), wave=lambda t, i: .012 * math.sin(2 * t) if i in (4, 5) else 0)
    star(p, (-math.sin(lean) * .88, .88, .062), .07, "a88d55", PAINT, thick=.008)
    return p


def stores(seed):
    """Ammunition boxes, a water can and a tarp."""
    p = Piece(seed)
    q = p.rng
    for x, y, z, s, yaw in ((0, .22, 0, (1.05, .44, .55), .05), (.08, .62, .02, (.95, .36, .5), -.12), (1.1, .25, .1, (.9, .5, .6), .25), (-.15, .17, .75, (.8, .34, .45), .5)):
        t = rot(Y, yaw)
        p.bar((s[0], s[1], s[2]), OLIVE, PAINT if q.random() < .5 else WOOD, (x, y, z), t, steps=2)
        for k in (-.32, .32):
            p.bar((.07, s[1] + .03, s[2] + .03), "4a4635", IRON, np.array([x, y, z]) + t @ np.array([k * s[0], 0, 0]), t, steps=2)
        star(p, np.array([x, y, z]) + t @ np.array([0, 0, s[2] / 2 + .012]), .10, CREAM, PAINT, t, .004)
    drum(p, (-1.1, 0, .1), rot(Y, 1), "4f5540")
    return p


FORT = {
    "parapet": lambda: parapet(3), "concertina": lambda: concertina(4), "jersey_a": lambda: jersey(5), "jersey_b": lambda: jersey(12), "basket": lambda: basket(6),
    "boom": lambda: boom(7), "post": lambda: post(8), "colours": lambda: colours(9), "mast": lambda: mast(10), "tent": lambda: tent(11),
    "grave_a": lambda: grave(13), "grave_b": lambda: grave(14), "stores": lambda: stores(15),
    "hedgehog": lambda: hedgehog(4), "fire_drum": lambda: fire_drum(2), "rubble_a": lambda: rubble(4), "rubble_b": lambda: rubble(9, 1.0, 18), "bags": lambda: bags(3, 5), "tyres": lambda: tyres(7),
}

# ---- the convent's pieces: old stone, linen, oak and wax

LINEN, ROSE, OAKEN = "b9ab90", "7c1a1c", "5c4028"


def dyke(seed, w=4.):
    """A low wall of fitted stones with a rough cope."""
    p = Piece(seed)
    r = p.rng
    for s in (-1, 1):
        v, uv, f = [], [], []
        nx, ny = 24, 6
        for j in range(ny + 1):
            for i in range(nx + 1):
                x, y = (i / nx - .5) * w, j / ny * .86
                v.append([x, y, s * (.27 - .05 * j / ny) + r.normal() * .012]); uv.append([x + s, y])
        for j in range(ny):
            for i in range(nx):
                a = j * (nx + 1) + i
                f += [[a, a + 1, a + nx + 2], [a, a + nx + 2, a + nx + 1]]
        v = np.array(v); p.add(v, f, np.array(uv), "b39b73", STONE, n=np.tile([0, 0, float(s)], (len(v), 1)))
    for s in (-1, 1):
        e = np.array([[s * w / 2, 0, -.27], [s * w / 2, 0, .27], [s * w / 2, .86, .22], [s * w / 2, .86, -.22]])
        p.add(e, [[0, 1, 2], [0, 2, 3]], e[:, [2, 1]], "a8916b", STONE)
    x = -w / 2
    k = 0
    while x < w / 2 - .1:
        L = r.uniform(.30, .62)
        rock(p, (min(x + L / 2, w / 2 - .1), .90, r.normal() * .02), (L * 1.15, r.uniform(.15, .24), r.uniform(.46, .56)), seed * 60 + k, ["bfa77d", "a8916b", "b79f78"][k % 3], rot(Y, r.normal() * .08), 9)
        x += L; k += 1
    for i in range(5):
        rock(p, (r.uniform(-w / 2, w / 2), .05, r.choice([-1, 1]) * r.uniform(.34, .6)), r.uniform(.10, .26, 3), seed * 90 + i, "b39b73")
    return p


def cask(p, at, h=.86, r0=.27, turn=None, tone=OAKEN):
    prof = [(0, .03), (r0 * .84, .03), (r0 * .84, 0)]
    for t in np.linspace(0, 1, 11):
        prof.append((r0 * (.86 + .16 * math.sin(math.pi * t)), t * h))
    prof += [(r0 * .82, h), (r0 * .82, h - .04), (0, h - .04)]
    p.lathe(prof, tone, WOOD, 28, at, turn, wave=lambda t, i: -.004 * (abs(math.sin(t * 9)) < .12) if 2 < i < 14 else 0)
    turn = np.eye(3) if turn is None else turn
    for y in (.10, .30, .70, .90):
        q = np.linspace(0, 2 * math.pi, 25)[:-1]
        R = r0 * (.865 + .16 * math.sin(math.pi * y)) + .004
        p.lathe([(R, y * h - .018), (R + .005, y * h - .018), (R + .005, y * h + .018), (R, y * h + .018)], "4a3a30", IRON, 24, at, turn)


def casks(seed):
    p = Piece(seed)
    cask(p, (0, 0, 0)); cask(p, (.60, 0, .10), turn=rot(Y, 1)); cask(p, (.28, 0, .58), .70, .24, rot(Y, 2))
    p.lathe([(0, .02), (.12, .02), (.16, .20), (.165, .20), (.125, 0), (0, 0)], "6d6a60", PAINT, 18, (.28, .70, .58))
    return p


def cot(seed):
    """A field cot, made up. Head at -Z."""
    p = Piece(seed)
    r = p.rng
    for x in (-.36, .36):
        p.bar((.045, 1.9, .045), "6b523a", WOOD, (x, .42, 0), rot(X, math.pi / 2), steps=3)
        for z in (-.8, 0, .8):
            p.bar((.04, .62, .04), "5f4833", WOOD, (x * .55, .22, z), rot(Z, .62 * np.sign(x)), steps=2)
    n, m = 12, 24
    u, v = np.meshgrid(np.linspace(-1, 1, n + 1), np.linspace(-1, 1, m + 1))
    a = r.random(5) * 6

    def quilt(lift, lo, hi, over, tone):
        z = lo + (v + 1) / 2 * (hi - lo)
        x = u * (.37 + over)
        drop = np.maximum(0, np.abs(x) - .36)
        y = .46 + lift + .012 * np.sin(z * 9 + a[0]) * np.sin(x * 11 + a[1]) + .010 * np.sin(z * 21 + x * 7 + a[2]) - drop * 1.6 + .05 * np.exp(-((z + .1) / .5) ** 2) * (1 - u ** 2) * (over > 0)
        f = [[j * (n + 1) + i + q for q in tri] for j in range(m) for i in range(n) for tri in ((0, 1, n + 2), (0, n + 2, n + 1))]
        p.add(np.column_stack([np.clip(x, -.385, .385).ravel(), y.ravel(), z.ravel()]), f, np.column_stack([x.ravel(), z.ravel()]), tone, SACK)

    quilt(0, -.95, .95, 0, LINEN); quilt(.05, -.35, .96, .14, ["6c5a48", "7a3b32", "56604f"][seed % 3])
    bag(p, (0, .53, -.74), 0, seed, .06)
    return p


def awning(seed, w=4.6, d=3.4, h=2.5):
    """Patched canvas on four poles, sagging."""
    p = Piece(seed)
    r = p.rng
    for x in (-1, 1):
        for z in (-1, 1):
            p.tube([(x * w / 2, 0, z * d / 2), (x * w / 2, h + (z < 0) * .35 + .1, z * d / 2)], .032, "65503a", WOOD, 7)
            p.tube([(x * w / 2, h + (z < 0) * .35, z * d / 2), (x * (w / 2 + 1.), 0, z * (d / 2 + .8))], .006, "8a8068", WIRE, 3)
    n, m = 24, 18
    u, v = np.meshgrid(np.linspace(-1, 1, n + 1), np.linspace(-1, 1, m + 1))
    a = r.random(4) * 6
    y = h + .35 * (1 - v) / 2 - .24 * (1 - u ** 2) * (1 - v ** 2) + .03 * np.sin(u * 9 + a[0]) * np.sin(v * 7 + a[1])
    edge = np.maximum(np.abs(u), np.abs(v)) > .999
    y = y - edge * (.16 + .05 * np.sin(u * 23 + v * 19))
    f = [[j * (n + 1) + i + q for q in tri] for j in range(m) for i in range(n) for tri in ((0, 1, n + 2), (0, n + 2, n + 1))]
    p.add(np.column_stack([(u * w / 2).ravel(), y.ravel(), (v * d / 2).ravel()]), f, np.column_stack([(u * w / 2).ravel(), (v * d / 2).ravel()]), LINEN, SACK)
    return p


def rosette(p, at, r, turn):
    q = np.linspace(0, 2 * math.pi, 15)[:-1]
    disc = lambda c, rr, z, tone: p.add(np.vstack([[c[0], c[1], z + rr * .12], np.column_stack([c[0] + np.cos(q) * rr, c[1] + np.sin(q) * rr, np.full(14, z)])]),
                                        [[0, i + 1, (i + 1) % 14 + 1] for i in range(14)], np.zeros((15, 2)), tone, CLOTH, at=at, turn=turn)
    for i in range(7):
        a = i * 2 * math.pi / 7
        disc((math.cos(a) * r * .60, math.sin(a) * r * .60), r * .40, .006, "cbb89a")
    for i in range(5):
        a = i * 2 * math.pi / 5 + .3
        disc((math.cos(a) * r * .28, math.sin(a) * r * .28), r * .28, .014, "d8c6a8")
    disc((0, 0), r * .17, .022, ROSE)


def standard(seed, h=4.2):
    """A processional banner of the Ashen Rose on a pole."""
    p = Piece(seed)
    p.tube([(0, 0, 0), (0, h, 0)], .034, "6b523a", WOOD, 8)
    p.tube([(-.62, h - .25, .05), (.62, h - .25, .05)], .020, "6b523a", WOOD, 7)
    p.tube([(0, h, 0), (0, h + .42, 0)], .016, "9a8148", PAINT, 6); p.tube([(-.13, h + .28, 0), (.13, h + .28, 0)], .016, "9a8148", PAINT, 6)
    rag(p, (0, h - .25, .07), 1.12, 2.5, ROSE, None, seed, .28)
    for s in (1, -1):
        rosette(p, (0, h - 1.15, .07 + .07 * s), .36, np.eye(3) if s > 0 else rot(Y, math.pi))
    rock(p, (0, .05, 0), (.55, .30, .5), seed, "b39b73")
    return p


def candles(seed, n=22):
    """Votive candles on a stone step, some burnt to stubs. Wax everywhere."""
    p = Piece(seed)
    r = p.rng
    p.bar((1.5, .22, .55), "b39b73", STONE, (0, .11, 0), rough=.004); p.bar((1.3, .18, .30), "a8916b", STONE, (0, .31, -.12), rough=.004)
    for i in range(n):
        back = i % 2
        x, z = r.uniform(-.62, .62), (-.12 if back else .17) + r.normal() * .035
        y0, h, w = (.40 if back else .22), r.uniform(.04, .24), r.uniform(.018, .034)
        p.lathe([(0, 0), (w * 1.7, 0), (w * 1.15, .012), (w, .03), (w * .96, h), (w * .6, h - .006), (0, h - .01)], "cfc2a2", BONE, 10, (x, y0, z), wave=lambda t, k: .004 * math.sin(3 * t) if k in (1, 2) else 0)
    return p


def fuel(seed):
    """Deliverance's fuel: two bottles on a stand, a hose and a valve."""
    p = Piece(seed)
    for x, tone in ((-.24, "6e2a20"), (.24, "7a3022")):
        prof = [(0, 0), (.17, .01), (.19, .05)] + [(.19, y) for y in np.linspace(.1, 1.1, 6)] + [(.17, 1.2), (.10, 1.27), (.045, 1.29), (.045, 1.36), (0, 1.36)]
        p.lathe(prof, tone, PAINT, 22, (x, .12, 0))
        p.tube([(x - .07, 1.46, 0), (x + .07, 1.46, 0)], .014, "8a7a4a", PAINT, 6)
    for z in (-.22, .22):
        p.bar((.05, 1.1, .05), "4a4038", IRON, (0, .08, z), rot(Z, math.pi / 2)); p.bar((.05, .95, .05), "4a4038", IRON, (0, .75, z), rot(Z, math.pi / 2))
        for x in (-.5, .5):
            p.bar((.05, 1.2, .05), "4a4038", IRON, (x, .6, z))
    t = np.linspace(0, 1, 30)
    p.tube(np.column_stack([.24 + .55 * t + .22 * np.sin(t * 15) * t, 1.42 * (1 - t) ** 2.2 + .03, .15 + .5 * t + .22 * np.cos(t * 15) * t]), .018, "24211f", RUBBER, 7)
    return p


def cart(seed):
    """A handcart with what somebody could carry away."""
    p = Piece(seed)
    r = p.rng
    for i in range(6):
        p.bar((.16, 1.7, .03), ["6b5640", "5c4936"][i % 2], WOOD, (-.42 + i * .168, .62, 0), rot(X, math.pi / 2), steps=4, warp=.005, rough=.003)
    for x in (-.5, .5):
        p.bar((.04, 1.75, .26), "65503a", WOOD, (x, .74, 0), rot(X, math.pi / 2) @ rot(Y, 0), steps=3)
        p.tube([(x, .60, .8), (x * .9, .72, 1.9)], .026, "5f4833", WOOD, 6)
        q = np.linspace(0, 2 * math.pi, 29)[:-1]
        p.tube(np.column_stack([np.full(28, x * 1.18), .44 + np.cos(q) * .42, np.sin(q) * .42]), .026, "5c4936", WOOD, 7, closed=True)
        for k in range(8):
            a = k * math.pi / 4
            p.tube([(x * 1.18, .44, 0), (x * 1.18, .44 + math.cos(a) * .41, math.sin(a) * .41)], .014, "65503a", WOOD, 5)
    for i in range(7):
        bag(p, (r.normal() * .22, .78 + .15 * (i // 3), r.uniform(-.55, .55)), r.random() * 3, seed * 8 + i, .06)
    p.bar((.5, .30, .36), "5a4230", WOOD, (.12, 1.16, -.35), rot(Y, .3), steps=2)
    cask(p, (-.25, .66, .55), .5, .17)
    return p


def washing(seed, w=5.):
    """Bandages and sheets drying on a line."""
    p = Piece(seed)
    r = p.rng
    for x in (-w / 2, w / 2):
        p.bar((.09, 2.3, .09), "65503a", WOOD, (x, 1.1, 0), steps=4, warp=.01)
    t = np.linspace(-1, 1, 13)
    p.tube(np.column_stack([t * w / 2, 2.1 - .16 * (1 - t ** 2), np.zeros(13)]), .005, "8a8068", WIRE, 3)
    x = -w / 2 + .35
    while x < w / 2 - .4:
        k = r.choice([.14, .18, .75, 1.0])
        y = 2.1 - .16 * (1 - (2 * (x + k / 2) / w) ** 2)
        rag(p, (x + k / 2, y, 0), k, r.uniform(.9, 1.5) if k > .5 else r.uniform(.7, 1.3), ["cbbfa4", "b9ab90", "c4b698", "8f4a40"][r.integers(4) if k < .5 else r.integers(3)], None, int(r.integers(99)), .12)
        x += k + r.uniform(.06, .25)
    return p


def limb(g, a, b, ra, rb):
    """A rounded cone from a to b."""
    a, b = np.array(a, float), np.array(b, float)
    t = np.clip(((g - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(g - (a + t[..., None] * (b - a)), axis=-1) - (ra + (rb - ra) * t)


SKIN = "b07a58"


def superior(seed=1):
    """Mother Superia: red habit, white scapular, dark visor, iron on her shoulders. Faces -Z like the kit's people, 1.78 m."""
    p = Piece(seed)
    flat = np.diag([1., 1., .80])
    fold = lambda t, k: k * (.55 * math.sin(7 * t + .6) + .45 * math.sin(11 * t + 2.1 + k * 9) + .30 * math.sin(17 * t + 4))
    # skirt, in long folds that open to the hem
    ys = np.linspace(0, 1, 15)
    prof = [(.335 - .165 * y ** .75, .02 + 1.03 * y) for y in ys]
    p.lathe(prof, "7e1f1b", CLOTH, 72, (0, 0, 0), flat, wave=lambda t, i: fold(t, .050 * (1 - ys[i]) ** .8))
    # bodice
    p.solid(lambda g: blend(ell(g, (0, 1.24, 0), (.185, .24, .125)), ell(g, (0, 1.37, .0), (.215, .10, .115)), .05), (-.26, .96, -.18), (.26, 1.52, .18), .022, "7e1f1b", CLOTH)
    # mantle over the shoulders
    ms = np.linspace(0, 1, 9)
    p.lathe([(.075 + .205 * m ** .62, 1.525 - .30 * m ** 1.5) for m in ms][::-1], "6a1a18", CLOTH, 60, (0, 0, .005), np.diag([1., 1., .84]), wave=lambda t, i: fold(t, .016 * (1 - i / 8)))
    # sleeves, wide at the wrist, hands met over the belt
    for s in (-1, 1):
        q = lambda g, s=s: blend(limb(g, (.215 * s, 1.38, .0), (.285 * s, 1.13, .015), .078, .074), limb(g, (.285 * s, 1.13, .015), (.085 * s, 1.085, -.225), .070, .092), .03)
        cuff = lambda g, s=s, q=q: carve(q(g) + .005 * np.sin(g[..., 0] * 60 + g[..., 1] * 45), limb(g, (.15 * s, 1.097, -.155), (.04 * s, 1.075, -.27), .05, .074), .006)
        p.solid(cuff, (min(s * .01, s * .40), .95, -.34), (max(s * .01, s * .40), 1.50, .12), .019, "7e1f1b", CLOTH)
        p.solid(lambda g, s=s: blend(limb(g, (.13 * s, 1.095, -.17), (.035 * s, 1.085, -.262), .032, .030), ell(g, (.012 * s, 1.085, -.285), (.046, .036, .026)), .02), (-.2, .99, -.34), (.2, 1.2, -.1), .010, "2b2420", RUBBER)
        # iron on the shoulder, two lames
        for k in range(2):
            p.solid(lambda g, s=s, k=k: np.maximum(ell(g, ((.222 + .034 * k) * s, 1.385 - .062 * k, 0), (.100 - .006 * k, .085, .110 - .004 * k)), (1.352 - .062 * k) - g[..., 1]), (s * .23 - .17, 1.24, -.15), (s * .23 + .17, 1.50, .15), .0135, "46423d", PAINT)
    # scapular with the rose, front and back
    for side in (-1, 1):
        n, m = 6, 30
        u, v = np.meshgrid(np.linspace(-1, 1, n + 1), np.linspace(0, 1, m + 1))
        y = 1.235 - v * .995
        r0 = np.where(y > 1.05, np.interp(y, [1.05, 1.16, 1.36, 1.43], [.155, .165, .160, .132]), np.interp(y, [.2, .6, 1.05], [.265, .215, .148]))
        z = side * (r0 + .012 + .010 * np.sin(u * 5 + v * 7) * v) - side * .018 * u ** 2
        if side < 0:
            z = np.where((y > .93) & (y < 1.22), z - .0, z)
        f = [[j * (n + 1) + i + q for q in tri] for j in range(m) for i in range(n) for tri in ((0, 1, n + 2), (0, n + 2, n + 1))]
        p.add(np.column_stack([(u * (.105 + .02 * v)).ravel(), y.ravel(), z.ravel()]), f, np.column_stack([u.ravel() * .1, y.ravel()]), "c9bca2", CLOTH)
    q = Piece(seed + 1); rosette(q, (0, 0, 0), .070, np.eye(3)); p.put(q, (0, .74, -.222), rot(Y, math.pi) @ rot(X, .12))
    # belt, buckle, rosary
    p.lathe([(.176, 1.015), (.182, 1.015), (.182, 1.065), (.176, 1.065)], "3a271a", RUBBER, 40, (0, 0, 0), np.diag([1., 1., .82]))
    t = np.linspace(0, 1, 26)
    for x in range(26):
        a = t[x]
        p.lathe([(0, -.008), (.007, -.005), (.007, .005), (0, .008)], "2a1c14", RUBBER, 7, (.13 + .05 * math.sin(a * math.pi), 1.02 - .38 * math.sin(a * math.pi * .5), -.150 - .07 * a))
    p.bar((.016, .10, .010), "8a7440", PAINT, (.182, .60, -.232)); p.bar((.060, .016, .010), "8a7440", PAINT, (.182, .615, -.232))
    # head: face, white coif, red veil
    def face(g):
        m = g.copy(); m[..., 0] = np.abs(m[..., 0])
        d = ell(m, (0, 1.625, -.012), (.070, .100, .088))
        d = blend(d, ell(m, (0, 1.555, -.050), (.040, .034, .040)), .03)
        d = blend(d, ell(m, (.036, 1.600, -.066), (.024, .024, .022)), .02)
        d = blend(d, limb(m, (0, 1.640, -.092), (0, 1.604, -.116), .008, .0125), .012)
        d = blend(d, ell(m, (0, 1.573, -.092), (.022, .0065, .010)), .008)
        d = carve(d, ell(m, (0, 1.5725, -.106), (.022, .0018, .012)), .003)
        d = blend(d, ell(m, (.026, 1.658, -.082), (.026, .007, .012)), .010)
        return d
    p.solid(face, (-.09, 1.50, -.14), (.09, 1.74, .09), .0075, "a06c4e", SACK, uvs=.02)
    hollow = lambda g: ell(g, (0, 1.612, -.110), (.062, .088, .090))
    p.solid(lambda g: carve(blend(ell(g, (0, 1.635, .004), (.094, .122, .108)), limb(g, (0, 1.54, .0), (0, 1.46, .0), .078, .098), .03), hollow(g), .008), (-.14, 1.40, -.14), (.14, 1.78, .14), .011, "cfc4ae", CLOTH)
    wide = lambda g: ell(g, (0, 1.612, -.135), (.090, .128, .118))
    p.solid(lambda g: carve(blend(ell(g, (0, 1.655, .016), (.114, .135, .122)), blend(limb(g, (.07, 1.60, .05), (.12, 1.37, .07), .060, .055), limb(g, (-.07, 1.60, .05), (-.12, 1.37, .07), .060, .055), .07), .05) + .003 * np.sin(g[..., 0] * 75) * np.clip((1.62 - g[..., 1]) * 9, 0, 1), wide(g), .010), (-.21, 1.28, -.14), (.21, 1.82, .17), .0135, "6a1a18", CLOTH)
    # visor
    p.solid(lambda g: np.maximum(np.abs(ell(g, (0, 1.634, -.014), (.082, .30, .102))) - .006, np.abs(g[..., 1] - 1.634) - .021) + .03 * (g[..., 2] > .0), (-.10, 1.60, -.14), (.10, 1.67, .02), .006, "15120f", RUBBER)
    # boots
    for s in (-1, 1):
        p.solid(lambda g, s=s: np.maximum(ell(g, (.10 * s, .035, -.235), (.050, .060, .120)), -g[..., 1]), (.10 * s - .07, -.01, -.38), (.10 * s + .07, .11, -.09), .012, "1d1713", RUBBER)
    return p


CONVENT = {
    "superior": lambda: superior(21),
    "dyke": lambda: dyke(3), "casks": lambda: casks(4), "cot_a": lambda: cot(3), "cot_b": lambda: cot(4), "awning": lambda: awning(5), "standard": lambda: standard(6),
    "candles": lambda: candles(7), "fuel": lambda: fuel(8), "cart": lambda: cart(9), "washing": lambda: washing(10), "tent": lambda: tent(11), "grave_b": lambda: grave(14),
    "fire_drum": lambda: fire_drum(2), "rubble_b": lambda: rubble(9, 1.0, 18), "bags": lambda: bags(3, 5), "stores": lambda: stores(15),
}

# ---- the Horde's pieces: ship's plate, slag, ladles, chain

SLAG = 10
PLATE = ["4a4039", "5b4436", "3b3835", "6a4630", "50473f"]


def slab(p, w, h, t, at, turn, tone, studs=True):
    """A thick torch-cut plate with a bead of weld and a row of studs."""
    r = p.rng
    n = 14
    x = np.linspace(-w / 2, w / 2, n + 1)
    top, low = h / 2 + np.convolve(r.normal(0, .035, n + 1), [.25, .5, .25], "same"), -h / 2 + np.convolve(r.normal(0, .03, n + 1), [.25, .5, .25], "same")
    for s in (-1, 1):
        m = 6
        v, uv, f = [], [], []
        for j in range(m + 1):
            y = low + (top - low) * j / m
            v.append(np.column_stack([x, y, np.full(n + 1, s * t / 2) + .012 * np.sin(x * 3 + j * 1.7 + at[0])])); uv.append(np.column_stack([y, x]) + at[0] * .7)
        for j in range(m):
            for i in range(n):
                a = j * (n + 1) + i
                f += [[a, a + 1, a + n + 2], [a, a + n + 2, a + n + 1]] if s > 0 else [[a, a + n + 2, a + 1], [a, a + n + 1, a + n + 2]]
        p.add(np.vstack(v), f, np.vstack(uv), tone, IRON if r.random() < .28 else PAINT, at=at, turn=turn)
    for edge, up in ((top, 1), (low, -1)):
        v = np.vstack([np.column_stack([x, edge, np.full(n + 1, t / 2)]), np.column_stack([x, edge, np.full(n + 1, -t / 2)])])
        f = [[i, i + 1, i + n + 2] for i in range(n)] + [[i, i + n + 2, i + n + 1] for i in range(n)]
        p.add(v, f if up > 0 else [q[::-1] for q in f], v[:, [0, 2]] * 2, "7a4a2c", IRON, at=at, turn=turn)
    for s in (-1, 1):
        y = np.linspace(-h / 2, h / 2, 2)
        v = np.array([[s * w / 2, q, z] for q in y for z in (-t / 2, t / 2)])
        p.add(v, [[0, 2, 1], [1, 2, 3]] if s > 0 else [[0, 1, 2], [1, 3, 2]], v[:, [2, 1]] * 2, "7a4a2c", IRON, at=at, turn=turn)
    if studs:
        for i in range(max(2, int(w / .32))):
            for q in (-1, 1):
                c = np.array([-w / 2 + .12 + i * (w - .24) / max(1, int(w / .32) - 1), q * (h / 2 - .11), t / 2])
                p.lathe([(.040, 0), (.034, .016), (0, .026)], "5c4a3e", IRON, 8, np.asarray(at) + turn @ c, turn @ rot(X, math.pi / 2))


def bulwark(seed, w=5.2, h=3.7):
    """The Horde's barricade: overlapped ship's plate raked back on beams, ram spikes, chain. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    lean = rot(X, -.16)
    for x in (-w / 2 + .3, -.9, .9, w / 2 - .3):
        p.bar((.30, h + .5, .05), "3f342d", IRON, (x, h / 2, -.52), lean, steps=3); p.bar((.05, h + .5, .30), "3f342d", IRON, (x, h / 2, -.52), lean, steps=3)
        p.bar((.24, 3.6, .24), "4a3a30", IRON, (x, 1.25, -1.55), rot(X, .78), steps=3)
    x = -w / 2
    k = 0
    while x < w / 2 - .5:
        sw = r.uniform(1.1, 1.9)
        for y in (.95, 2.55):
            sh = r.uniform(1.6, 2.1)
            slab(p, sw, sh, .05, (min(x + sw / 2, w / 2 - sw * .42), y + r.normal() * .1, .10 - .16 * y + .055 * ((k + (y > 2)) % 2)), lean @ rot(Z, r.normal() * .05), PLATE[r.integers(5)])
        x += sw * .84; k += 1
    slab(p, 1.25, .85, .05, (r.uniform(-1, 1), 1.9, .0), lean @ rot(Z, .24), "7a3a22")
    for i in range(6):
        sx = -w / 2 + .5 + i * (w - 1) / 5
        y = r.uniform(.9, 1.7)
        a, b = np.array([sx, y, .0]), np.array([sx + r.normal() * .1, y + r.uniform(.25, .6), r.uniform(1.0, 1.6)])
        t = np.linspace(0, 1, 5)
        p.tube(a + np.outer(t, b - a), .062, "57483d", IRON, 8, taper=[1, 1, .85, .5, .05])
    for i in range(7):
        sx = -w / 2 + .3 + i * (w - .6) / 6
        p.tube([(sx, h - .3, -.55), (sx + r.normal() * .15, h + r.uniform(.3, 1.0), -.55 + r.uniform(-.1, .25))], .045, "4a3a30", IRON, 6, taper=[1, .06])
    for i in range(3):
        a = np.array([r.uniform(-w * .45, -.2), r.uniform(2.3, 3.2), -.18]); b = np.array([r.uniform(.2, w * .45), r.uniform(2.3, 3.2), -.18]); q = np.linspace(0, 1, 7)
        pts = a + np.outer(q, b - a); pts[:, 1] -= .55 * 4 * q * (1 - q); pts[:, 2] += .18 * (3.2 - pts[:, 1]) + .10
        for c, d in zip(pts[:-1], pts[1:]):
            links(p, c, d, .075, "453a33")
    p.put(cow(seed + 2), (r.uniform(-.8, .8), 2.75, -.12), rot(X, -.1), 1.7)
    return p


def slag(seed, R=2.4, H=1.15):
    """Tipped from a ladle while it still ran: dark crust, and fire in the cracks."""
    p = Piece(seed)
    r = p.rng
    a = r.random(6) * 6

    def field(g):
        d = np.hypot(g[..., 0], g[..., 2]); th = np.arctan2(g[..., 2], g[..., 0])
        edge = R * (1 + .16 * np.sin(3 * th + a[0]) + .10 * np.sin(7 * th + a[1]))
        top = H * np.clip(1 - d / edge, 0, 1) ** .75 * (1 + .25 * np.sin(g[..., 0] * 3.1 + a[2]) * np.sin(g[..., 2] * 3.7 + a[3]))
        lump = .07 * np.sin(g[..., 0] * 9 + a[4]) * np.sin(g[..., 2] * 8 + a[5]) + .035 * np.sin(g[..., 0] * 21) * np.sin(g[..., 2] * 23 + g[..., 1] * 9)
        return (g[..., 1] - top - lump * (top > .03)) * .6

    p.solid(field, (-R * 1.3, -.06, -R * 1.3), (R * 1.3, H * 1.5, R * 1.3), .085, "ff7a1e", SLAG, uvs=.5)
    for i in range(12):
        t = r.random() * 6
        rock(p, (math.cos(t) * R * r.uniform(.8, 1.25), .06, math.sin(t) * R * r.uniform(.8, 1.25)), r.uniform(.18, .55, 3), seed * 70 + i, "3a332e")
    return p


def molten(p, r0, at, turn=None):
    q = np.linspace(0, 2 * math.pi, 33)[:-1]
    v = np.vstack([[0, 0, 0], np.column_stack([np.cos(q) * r0 * .5, np.zeros(32), np.sin(q) * r0 * .5]), np.column_stack([np.cos(q) * r0, np.zeros(32), np.sin(q) * r0])])
    f = [[0, (i + 1) % 32 + 1, i + 1] for i in range(32)] + [t for i in range(32) for t in ([i + 1, (i + 1) % 32 + 1, (i + 1) % 32 + 33], [i + 1, (i + 1) % 32 + 33, i + 33])]
    p.add(v, f, v[:, [0, 2]] * .5, "ffd070", SLAG, at=at, turn=turn)


def ladle(seed):
    """A pouring ladle on its trunnions, full."""
    p = Piece(seed)
    prof = [(0, 0), (.80, 0), (.86, .05), (.98, 1.45), (1.06, 1.45), (1.08, 1.58), (.98, 1.60), (.92, 1.45), (.82, .30)]
    p.lathe(prof, "453a33", IRON, 36, (0, 1.0, 0), rot(X, .10), dent=.02)
    for y in (.45, 1.05):
        p.lathe([(.90 + .06 * y, y - .06), (.97 + .06 * y, y - .06), (.97 + .06 * y, y + .06), (.90 + .06 * y, y + .06)], "5b4436", IRON, 36, (0, 1.0, 0), rot(X, .10))
    molten(p, .92, (0, 2.38, -.13), rot(X, .0))
    for s in (-1, 1):
        p.tube([(s * .9, 2.0, 0), (s * 1.45, 2.0, 0)], .11, "57483d", IRON, 12)
        for z in (-.75, .75):
            p.bar((.20, 2.5, .20), "3f342d", IRON, (s * 1.32, 1.05, z * .55), rot(X, -.34 * np.sign(z)), steps=3)
        p.bar((.24, 2.2, .24), "3f342d", IRON, (s * 1.32, .12, 0), rot(X, math.pi / 2), steps=3)
    t = np.linspace(0, 1, 14)
    p.tube(np.column_stack([.0 * t, 2.55 - 2.45 * t ** 1.8, .98 + .55 * t]), .07, "ffd070", SLAG, 8, taper=1 - .35 * t)
    return p


def moulds(seed, n=6):
    """Ingot moulds in a row, the last ones still bright."""
    p = Piece(seed)
    for i in range(n):
        x = (i - (n - 1) / 2) * .62
        for a, b, c, d in ((.06, .34, 1.5, -.25), (.06, .34, 1.5, .25)):
            p.bar((a, c, b), "4a3a30", IRON, (x + d, .19, 0), rot(X, math.pi / 2), steps=3)
        for z in (-.74, .74):
            p.bar((.50, .34, .06), "4a3a30", IRON, (x, .17, z), steps=2)
        v = np.array([[x - .22, .27, -.71], [x + .22, .27, -.71], [x + .22, .27, .71], [x - .22, .27, .71]])
        p.add(v, [[0, 2, 1], [0, 3, 2]], v[:, [0, 2]] * .5, ["40201a", "6a2a14", "a8451a", "ff7a1e", "ffa03c", "ffd070"][min(i, 5)], SLAG)
    return p


def mouth(seed, w=4.4, h=3.6):
    """A furnace mouth: a ring of plate round the fire, bars across it, slag run down its lip. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    q = np.linspace(0, math.pi, 19)
    edge = lambda k: [(w / 2 * k, 0)] + [(math.cos(a) * w / 2 * k, h - w / 2 + math.sin(a) * w / 2 * k) for a in q] + [(-w / 2 * k, 0)]
    a, b = np.array(edge(1.)), np.array(edge(1.26))
    for z0, z1, u, v in ((.42, .42, a, b), (.42, -.2, b, b), (.42, -.5, a, a)):
        V = np.vstack([np.column_stack([u, np.full(len(u), z0)]), np.column_stack([v, np.full(len(v), z1)])]); n = len(u)
        f = [t for i in range(n - 1) for t in ([i, i + 1, i + n + 1], [i, i + n + 1, i + n])]
        p.add(V, f if u is v and v is a else [t[::-1] for t in f], V[:, :2] * .7, "4a4039", PAINT)
    for i in range(13):
        k = i * (len(a) - 1) / 12
        c = (a[int(k)] + b[int(k)]) / 2
        p.lathe([(.07, 0), (.06, .03), (0, .05)], "5c4a3e", IRON, 8, (c[0], c[1], .42), rot(X, math.pi / 2))
    g = 12
    u, v = np.meshgrid(np.linspace(-1, 1, g + 1), np.linspace(0, 1, g + 1))
    top = h - w / 2 + np.sqrt(np.maximum(0, 1 - u ** 2)) * w / 2
    V = np.column_stack([(u * w / 2).ravel(), (v * top).ravel(), (-.06 + .07 * np.sin(u * 7) * np.sin(v * 9)).ravel()])
    p.add(V, [[j * (g + 1) + i + t for t in tri] for j in range(g) for i in range(g) for tri in ((0, 1, g + 2), (0, g + 2, g + 1))], V[:, :2] * .4, "ffc060", SLAG)
    for i in range(7):
        x = -w / 2 + (i + .7) * w / 7.4
        y = h - w / 2 + math.sqrt(max(0, 1 - (2 * x / w) ** 2)) * w / 2
        p.tube([(x, -.05, .1), (x + r.normal() * .05, y * .5, .13 + r.normal() * .03), (x, y + .05, .1)], .055, "2c2623", IRON, 8)
    p.bar((.12, w + .3, .12), "2c2623", IRON, (0, h * .46, .2), rot(Z, math.pi / 2), steps=5, warp=.01)
    t = np.linspace(0, 1, 12)
    for x, R in ((-.9, .26), (.3, .34), (1.1, .2)):
        p.tube(np.column_stack([x + .1 * np.sin(t * 5), .28 * (1 - t) ** 2 + .05, .2 + 2.4 * t * R * 2.4]), R * .5, "ff7a1e", SLAG, 9, taper=1.15 - .7 * t)
    return p


def gantry(seed, w=6.4, h=6.2):
    """An A-frame hoist with chain, hooks and somebody's engine."""
    p = Piece(seed)
    r = p.rng
    for s in (-1, 1):
        for z in (-1, 1):
            p.bar((.22, h + .35, .22), "4f3d31", IRON, (s * w / 2, h / 2, z * .78), rot(X, -.25 * z), steps=5, warp=.01)
        for y in (1.4, 3.2):
            p.bar((.12, 2.7 - y * .5, .12), "5b4436", IRON, (s * w / 2, y, 0), rot(X, math.pi / 2), steps=2)
    p.bar((.18, w + 1.2, .42), "4f3d31", IRON, (0, h, 0), rot(Z, math.pi / 2), steps=7, warp=.012)
    for x, L in ((-1.7, 2.1), (-1.45, 2.1), (.3, 3.4), (1.9, 1.5)):
        links(p, (x, h - .2, 0), (x + r.normal() * .03, h - .2 - L, 0), .10, "453a33")
    t = np.linspace(0, 4.3, 14)
    p.tube(np.column_stack([.3 + .17 * np.cos(t) - .17, h - 3.75 - .2 * np.sin(t), np.zeros(14)]), .034, "51443b", IRON, 8, taper=np.linspace(1, .15, 14))
    p.bar((.75, .62, .9), "4a4039", IRON, (-1.57, h - 2.65, 0), rot(Y, .3) @ rot(Z, .08), steps=2)
    for i in range(4):
        p.tube([(-1.85 + .18 * i, h - 2.35, .45), (-1.95 + .18 * i, h - 2.5, .72), (-1.95 + .18 * i, h - 2.95, .75)], .035, "5f4030", IRON, 7)
    for i in range(5):
        p.tube([(-w / 2 - .3 + i * w / 5, h + .2, 0), (-w / 2 - .3 + i * w / 5 + r.normal() * .2, h + r.uniform(.6, 1.2), r.normal() * .1)], .04, "4a3a30", IRON, 6, taper=[1, .06])
    return p


def totem(seed, h=5.4):
    """The Horde's mark: an axle, a saw blade, plates and who was in the way."""
    p = Piece(seed)
    r = p.rng
    p.tube([(0, -.2, 0), (.02, h * .5, 0), (0, h, 0)], .095, "453a33", IRON, 10)
    q = np.linspace(0, 2 * math.pi, 73)[:-1]
    R = np.where(np.arange(72) % 3 == 0, .98, .80)
    for s in (-1, 1):
        v = np.vstack([[0, 0, 0], np.column_stack([np.cos(q) * R, np.sin(q) * R, np.zeros(72)])])
        f = [[0, i + 1, (i + 1) % 72 + 1][::s] for i in range(72)]
        p.add(v, f, v[:, :2], "6a4630", IRON, at=(0, h - .5, .06 * s + .09), n=np.tile([0, 0, float(s)], (73, 1)))
    p.put(man(seed + 1), (0, h - .48, .22), rot(X, -.05), 2.1)
    for s in (-1, 1):
        slab(p, .95, .5, .04, (s * .55, h - 1.95, .1), rot(Z, .22 * s), PLATE[seed % 5], False)
        links(p, (s * .8, h - 2.1, .12), (s * .85, h - 3.1, .12), .07)
        p.put(man(seed + 3 + s), (s * .85, h - 3.22, .12), rot(Y, r.normal()), 1.15)
    rag(p, (0, h - 2.2, .13), .9, 1.9, "3a2a20", None, seed, .9)
    for i in range(6):
        rock(p, (r.normal() * .5, .1, r.normal() * .5), r.uniform(.3, .6, 3), seed * 20 + i, "4a423a")
    return p


def glass(seed):
    """Ground the bomb melted: thin curled sheets of green-black glass."""
    p = Piece(seed)
    r = p.rng
    for i in range(16):
        rock(p, (r.normal() * 1.3, r.uniform(.0, .12), r.normal() * 1.3), (r.uniform(.3, 1.1), r.uniform(.05, .22), r.uniform(.3, .9)), seed * 30 + i, ["1d2a20", "26352a", "172019"][i % 3], rot((1, 0, .4), r.normal() * .35) @ rot(Y, r.random() * 6))
    return p


def brute(seed, lord=False):
    """One of the Horde: 2.3 m of green muscle in ship's plate. Faces -Z like the kit's people. The Overlord is bigger and carries the hammer."""
    p = Piece(seed)
    r = p.rng
    k = 1.14 if lord else 1.0
    skin = ["6b6a4a", "736d50", "625f47"][seed % 3]
    mir = lambda g: np.stack([np.abs(g[..., 0]), g[..., 1], g[..., 2]], -1)
    a = r.random(4) * 6
    grip = np.array([-.52, .98, -.34]), np.array([.50, .86, -.20])

    def flesh(g):
        m = mir(g)
        d = ell(m, (0, 1.36, .02), (.34, .36, .23))                                   # barrel
        d = blend(d, ell(m, (.19, 1.55, -.10), (.19, .13, .13)), .06)                  # chest
        d = blend(d, ell(m, (.20, 1.74, .06), (.20, .13, .15)), .08)                   # trapezius
        d = blend(d, ell(m, (.06, 1.18, -.13), (.13, .17, .08)), .05)                  # belly
        d = blend(d, ell(m, (0, 1.00, .02), (.25, .17, .19)), .07)
        d = blend(d, ell(m, (.43, 1.66, .02), (.155, .155, .155)), .05)                # shoulder
        d = blend(d, limb(m, (.15, .98, .0), (.215, .52, -.03), .150, .105), .05)      # thigh, shin
        d = blend(d, limb(m, (.215, .52, -.03), (.225, .12, .03), .108, .075), .04)
        d = blend(d, ell(m, (.222, .40, .05), (.085, .15, .085)), .04)
        for s, h in ((-1, grip[0]), (1, grip[1])):
            sh, el = np.array([s * .45, 1.60, .02]), np.array([s * .60, 1.22, .06])
            d = blend(d, limb(g, sh, el, .125, .098), .05)
            d = blend(d, ell(g, sh * .5 + el * .5 + np.array([0, .0, -.05]), (.095, .15, .095)), .04)
            d = blend(d, limb(g, el, h, .108, .070), .04)
            d = blend(d, ell(g, h, (.088, .078, .088)), .03)
        return d + .006 * np.sin(g[..., 0] * 23 + a[0]) * np.sin(g[..., 1] * 19 + a[1]) * np.sin(g[..., 2] * 21 + a[2])

    def head(g):
        m = mir(g)
        d = ell(m, (0, 1.985, -.09), (.108, .135, .135))
        d = blend(d, ell(m, (0, 1.885, -.155), (.095, .072, .085)), .04)               # jaw
        d = blend(d, ell(m, (.045, 2.020, -.205), (.060, .020, .030)), .015)           # brow
        d = blend(d, ell(m, (.062, 1.965, -.180), (.032, .026, .030)), .02)
        d = blend(d, ell(m, (0, 1.965, -.222), (.026, .034, .026)), .012)              # broken nose
        d = carve(d, ell(m, (.046, 1.990, -.222), (.024, .014, .026)), .006)
        d = blend(d, limb(m, (0, 1.90, .02), (.05, 1.74, .05), .115, .15), .05)
        d = carve(d, ell(m, (0, 1.895, -.235), (.060, .010, .030)), .006)              # mouth
        d = blend(d, ell(m, (.112, 1.975, -.06), (.014, .036, .026)), .008)
        return d

    q = Piece(seed)
    q.solid(flesh, (-.86, .0, -.55), (.86, 1.98, .42), .036, skin, SACK, uvs=.05)
    q.solid(head, (-.24, 1.66, -.32), (.24, 2.16, .24), .0145, skin, SACK, uvs=.05)
    for s in (-1, 1):
        q.lathe([(0, -.011), (.011, 0), (0, .011)], "d8a040", RUBBER, 8, (s * .046, 1.990, -.212))
        for i in range(3):
            q.tube([(s * (.014 + .018 * i), 1.888, -.226), (s * (.016 + .018 * i), 1.912 + .006 * (i == 1), -.236)], .0055, "b9a878", BONE, 5, taper=[1, .3])
    # plate: chest, back, one shoulder, thighs, shins, all on straps
    for y, w, h, z, t in ((1.52, .62, .34, -.285, .18), (1.24, .50, .24, -.262, -.10)):
        slab(q, w, h, .030, (0, y, z), rot(Y, math.pi) @ rot(X, -t) @ rot(Z, r.normal() * .05), PLATE[r.integers(5)])
    slab(q, .66, .66, .030, (0, 1.50, .285), rot(X, -.12) @ rot(Z, r.normal() * .05), PLATE[r.integers(5)])
    sides = (-1, 1) if lord else (1 if seed % 2 else -1,)
    for s in sides:
        for j in range(3):
            q.solid(lambda g, s=s, j=j: np.maximum(ell(g, (s * (.455 + .035 * j), 1.70 - .085 * j, .02), (.205 - .01 * j, .175, .205 - .01 * j)), (1.655 - .085 * j) - g[..., 1]), (s * .48 - .28, 1.40, -.24), (s * .48 + .28, 1.90, .26), .026, PLATE[(seed + j) % 5], IRON)
        for j in range(3):
            q.tube([(s * (.42 + .08 * j), 1.84 - .03 * j, .02), (s * (.47 + .13 * j), 2.06 - .05 * j, .03)], .030, "57483d", IRON, 8, taper=[1, .05])
    for s in (-1, 1):
        slab(q, .24, .34, .025, (s * .20, .76, -.155), rot(Y, math.pi - s * .2) @ rot(X, .08), PLATE[r.integers(5)])
        slab(q, .19, .34, .025, (s * .225, .34, -.118), rot(Y, math.pi - s * .15), PLATE[r.integers(5)])
        q.solid(lambda g, s=s: np.maximum(ell(g, (s * .228, .03, -.07), (.105, .125, .190)), .005 - g[..., 1]), (s * .228 - .13, -.02, -.30), (s * .228 + .13, .18, .16), .024, "2a221b", RUBBER)
    q.lathe([(.265, .97), (.285, .97), (.285, 1.07), (.265, 1.07)], "2f241b", RUBBER, 32, (0, 0, .01), np.diag([1., 1., .82]))
    rag(q, (0, 1.0, -.215), .34, .52, "4a3a2b", rot(Y, math.pi), seed, .9); rag(q, (0, 1.0, .235), .40, .58, "4a3a2b", None, seed + 1, .9)
    links(q, (-.30, 1.72, -.24), (.26, 1.06, -.285), .060, "453a33")
    q.put(man(seed + 9), (-.20, .98, -.265), rot(Y, math.pi) @ rot(X, .1), 1.0)
    # what it holds
    d = grip[1] - grip[0]; u = d / np.linalg.norm(d)
    if lord:
        e0, e1 = grip[0] - u * .55, grip[1] + u * .42
        q.tube([e0, grip[0], grip[1], e1], .030, "4f3d31", IRON, 10)
        t = aim(u)
        q.bar((.34, .30, .58), "4a4039", IRON, e0, t, steps=3, bevel=.02); q.bar((.37, .06, .61), "5b4436", IRON, e0 + u * .09, t); q.bar((.37, .06, .61), "5b4436", IRON, e0 - u * .09, t)
        # a crown of valve stems
        for i in range(9):
            b = math.pi * (i / 8 - .5) * 1.5
            c = np.array([math.sin(b) * .118, 2.075, -.085 - math.cos(b) * .125])
            q.tube([c, c + np.array([math.sin(b) * .035, .13 + .03 * (i % 2), -math.cos(b) * .03])], .0135, "7a6a3a", PAINT, 7, taper=[1, .5])
        q.lathe([(.124, 0), (.134, 0), (.134, .045), (.124, .045)], "7a6a3a", PAINT, 28, (0, 2.055, -.085), np.diag([1., 1., 1.08]))
    else:
        e0, e1 = grip[0] - u * .60, grip[1] + u * .16
        q.tube([e0 + u * .35, grip[0], grip[1], e1], .026, ["4f3d31", "5b4633"][seed % 2], IRON if seed % 2 else WOOD, 9)
        t = aim(u)
        if seed % 2:
            slab(q, .30, .72, .018, e0 + t @ np.array([.07, .05, 0]), t, "6b6258", False)
        else:
            q.lathe([(0, -.16), (.11, -.14), (.13, 0), (.11, .14), (0, .16)], "4a4039", IRON, 14, e0 + u * .12, t)
            for i in range(10):
                b = i * 2.4; o = t @ np.array([math.cos(b), .25 * math.sin(i * 1.7), math.sin(b)])
                q.tube([e0 + u * .12 + o * .10, e0 + u * .12 + o * .22], .018, "57483d", IRON, 6, taper=[1, .05])
    p.put(q, (0, 0, 0), np.eye(3), k)
    return p


HORDE = {
    "brute_a": lambda: brute(1), "brute_b": lambda: brute(2), "brute_c": lambda: brute(3), "overlord": lambda: brute(4, True),
    "bulwark_a": lambda: bulwark(3), "bulwark_b": lambda: bulwark(8), "slag_a": lambda: slag(4), "slag_b": lambda: slag(9, 1.5, .7), "ladle": lambda: ladle(5), "moulds": lambda: moulds(6),
    "gantry": lambda: gantry(7), "mouth": lambda: mouth(13), "totem_a": lambda: totem(2), "totem_b": lambda: totem(11, 4.4), "glass": lambda: glass(12), "hedgehog": lambda: hedgehog(5), "cage": lambda: cage(4), "chains": lambda: chains(6),
    "fire_drum": lambda: fire_drum(2), "rubble_a": lambda: rubble(7), "rubble_b": lambda: rubble(9, 1.0, 18), "drums": lambda: drums(4), "pike": lambda: pike(3), "bones": lambda: bones(5, 6),
}

# ---- the road gang's pieces: pumps, the beaver, canopies, rigs

NEON = 11
ROUTE = ["2f4a3a", "33503f", "2c4638"]


def words(p, text, height, deep, tone, kind, at=(0, 0, 0), turn=None, gone=(), px=28, loose=.02):
    """Letters cut from sheet, standing on y = 0 and centred on x. Faces +Z. Letters in gone have fallen off. Fewer px, coarser letters. loose: how crooked they hang."""
    from PIL import Image, ImageDraw, ImageFont
    from scipy import ndimage
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", px)
    full = font.getlength(text)
    x = 0.
    k = height / 20.5 * 28 / px
    tall, base = round(40 * px / 28), 3 + 26 * px / 28
    for i, c in enumerate(text):
        wide = font.getlength(c)
        if c != " " and i not in gone:
            im = Image.new("L", (int(wide) + 8, tall))
            ImageDraw.Draw(im).text((4, 3), c, 255, font)
            a = np.asarray(im, float)[::-1] / 255 > .5
            d = np.pad(ndimage.distance_transform_edt(~a) - ndimage.distance_transform_edt(a), 1, constant_values=4.)
            d = ndimage.gaussian_filter(d, .55)
            vol = np.repeat(d.T[:, :, None], 3, 2)
            vol[:, :, 0] = vol[:, :, 2] = 1.
            v, f, n, _ = measure.marching_cubes(vol, 0., spacing=(k, k, deep))
            v += ((x - full / 2 - 5) * k, -(tall - base) * k, -deep)
            tilt = p.rng.normal() * loose
            v = (v - (0, 0, 0)) @ rot(Z, tilt).T
            f = f[:, ::-1]
            p.add(v, f, v[:, :2], tone, kind, n=-n if _sign(v, f, n) else n, at=at, turn=turn)
        x += wide


def atom(p, at, r, turn, tone, kind, thick=.012):
    """Three orbits round a ball."""
    t = np.linspace(0, 2 * math.pi, 41)[:-1]
    for i in range(3):
        e = np.column_stack([np.cos(t) * r, np.sin(t) * r * .34, np.full(40, .004 * i)]) @ rot(Z, i * math.pi / 3).T @ turn.T + np.asarray(at, float)
        p.tube(e, thick, tone, kind, 6, closed=True)
    p.lathe([(0, -r * .17), (r * .15, -r * .09), (r * .17, 0), (r * .15, r * .09), (0, r * .17)], tone, kind, 12, at, turn)


def pump(seed, state=0):
    """One island: a fat-shouldered pump with two hoses, on a kerb. 1.6 m. state 1 is opened up, state 2 is down to its frame."""
    p = Piece(seed)
    r = p.rng
    body, face = [("7a2f24", "c9b48a"), ("b9a884", "6e2f26"), ("4d6a66", "c0ad86")][seed % 3]
    p.bar((1.16, .13, .80), "8e887c", STONE, (0, .065, 0), rot(Y, r.normal() * .02), .035)
    if state < 2:
        p.solid(lambda g: np.maximum(np.maximum(np.abs(g[..., 0]) - (.40 - .05 * np.clip(g[..., 1] - 1.0, 0, 1)), np.abs(g[..., 2]) - .255), np.abs(g[..., 1] - .70) - .58) * .5 + .5 * (np.linalg.norm(np.maximum(np.stack([np.abs(g[..., 0]) - .34, np.abs(g[..., 1] - .70) - .52, np.abs(g[..., 2]) - .195], -1), 0), axis=-1) - .06) + .004 * np.sin(g[..., 0] * 9 + seed) * np.sin(g[..., 1] * 7), (-.48, .08, -.35), (.48, 1.36, .35), .062, body, PAINT)
    else:
        for x in (-.36, .36):
            for z in (-.2, .2):
                p.bar((.05, 1.12, .05), "4b3a30", IRON, (x, .69, z), rot(Z, r.normal() * .03))
        for y in (.3, .75, 1.22):
            p.bar((.05, .74, .05), "4b3a30", IRON, (0, y, .2), rot(Z, math.pi / 2)); p.bar((.05, .74, .05), "4b3a30", IRON, (0, y, -.2), rot(Z, math.pi / 2))
        p.lathe([(0, .14), (.15, .14), (.16, .2), (.16, .5), (.10, .56), (.05, .56), (.05, .75), (0, .75)], "5c5046", IRON, 18, (-.12, 0, 0))
        for i in range(5):
            t = np.linspace(0, 1, 9)
            a, b = np.array([r.uniform(-.3, .3), r.uniform(.5, 1.2), r.uniform(-.15, .15)]), np.array([r.uniform(-.4, .4), r.uniform(.15, .5), r.uniform(-.3, .3)])
            p.tube(a + np.outer(t, b - a) + np.outer(np.sin(t * math.pi), [r.normal() * .12, .05, r.normal() * .1]), .010, ["6a1e18", "2a2622", "51603c"][i % 3], RUBBER, 5)
    for z in (-1, 1):
        q = rot(Y, 0 if z > 0 else math.pi)
        if state < 2:
            # meter window, its frame, the price flaps and the lower door
            p.bar((.60, .34, .02), "15130f", RUBBER, q @ (0, 1.06, .262), q)
            for y in (.885, 1.235):
                p.bar((.03, .66, .03), "8d8577", PAINT, q @ (0, y, .275), q @ rot(Z, math.pi / 2))
            for x in (-.315, .315):
                p.bar((.03, .37, .03), "8d8577", PAINT, q @ (x, 1.06, .275), q)
            for k in range(7):
                if r.random() < .8:
                    p.bar((.060, .085, .012), "d8ceb4", PAINT, q @ (-.225 + .075 * k, 1.125, .277), q @ rot(X, r.normal() * .1))
            for k in range(5):
                if r.random() < .8:
                    p.bar((.060, .085, .012), "d8ceb4", PAINT, q @ (-.15 + .075 * k, 1.005, .277), q @ rot(X, r.normal() * .1))
            if state == 0 or z > 0:
                p.bar((.58, .50, .018), face, PAINT, q @ (0, .52, .262), q @ rot(Z, r.normal() * .01))
                atom(p, q @ (0, .53, .280), .15, q, body, PAINT, .008)
            else:
                p.bar((.56, .48, .02), "14110e", RUBBER, q @ (0, .52, .258), q)
                p.bar((.58, .50, .018), face, PAINT, q @ (.38, .30, .36), q @ rot(Y, .9) @ rot(Z, .25))
        # hose: holster, loop to the ground, nozzle
        s = z
        t = np.linspace(0, 1, 20)
        hang = r.uniform(.85, 1.0)
        out = np.column_stack([s * (.42 + .20 * np.sin(t * math.pi)), 1.02 - hang * np.sin(t * math.pi) ** .8 * (1 - .35 * t) - .18 * t, z * (.02 + .16 * np.sin(t * 2.6))])
        if r.random() < .75:
            p.tube(out, .019, "1d1b19", RUBBER, 7)
            p.bar((.05, .20, .07), "5f5a52", PAINT, (s * .445, .88, z * .07), rot(X, .3 * z), .012)
            p.tube([(s * .445, .80, z * .10), (s * .45, .74, z * .15), (s * .45, .70, z * .24)], .012, "8d8577", IRON, 6)
    if state == 0:
        # the crown: a frosted globe with the atom on it
        p.lathe([(.0, 1.27), (.13, 1.27), (.13, 1.31), (.09, 1.33)], "8d8577", PAINT, 18)
        p.lathe([(0, -.055), (.10, -.05), (.145, -.02), (.145, .02), (.10, .05), (0, .055)], "d9cfb4", BONE, 22, (0, 1.455, 0), rot(X, math.pi / 2) @ rot(Z, 0))
        for z in (-1, 1):
            atom(p, (0, 1.455, z * .060), .095, rot(Y, 0 if z > 0 else math.pi), body, PAINT, .006)
    else:
        p.lathe([(.0, 1.27), (.13, 1.27), (.13, 1.31), (.09, 1.33), (.09, 1.30), (0, 1.30)], "6d5a48", IRON, 18)
    return p


def beaver(seed=1):
    """The sign over Nuk-ee's: a fibreglass beaver in a welder's helmet on a lattice mast, arms wide, a fuel nozzle in one fist.
    Eighteen metres. Faces +Z. An original figure: no cap, no roundel."""
    p = Piece(seed)
    r = p.rng
    # mast, four legs inside the old sign's footprint
    for x in (-1.55, 1.55):
        for z in (-.75, .75):
            p.bar((.24, 7.1, .24), "5a4338", IRON, (x, 3.5, z), None, .03)
            p.bar((.62, .10, .62), "857d70", STONE, (x, .05, z), None, .02)
    for i, y in enumerate((.9, 2.9, 4.9, 6.9)):
        for z in (-.75, .75):
            p.bar((.14, 3.1, .10), "5a4338", IRON, (0, y, z), rot(Z, math.pi / 2), .02)
            if i < 3:
                L = math.hypot(3.1, 2.)
                for s in (-1, 1):
                    p.bar((.08, L, .06), "4b3a30", IRON, (0, y + 1., z + s * .05), rot(Z, s * math.atan2(3.1, 2.)), .01)
        for x in (-1.55, 1.55):
            p.bar((.10, 1.5, .14), "5a4338", IRON, (x, y, 0), rot(X, math.pi / 2), .02)
    # the name board, both faces
    p.bar((7.2, 2.1, .46), "3a3f3c", PAINT, (0, 5.7, 1.05), None, .10)
    words(p, "NUK-EE'S", 1.0, .10, "e2d6b4", BONE, (0, 5.2, 1.38), None, (5,))
    words(p, "ATOMIC TRAVEL PLAZA", .24, .05, "cdb67c", BONE, (0, 4.74, 1.34), None, (3, 11))
    frame = [(-3.5, 4.72), (3.5, 4.72), (3.5, 6.68), (-3.5, 6.68)]
    for i in range(4):
        a, b = np.array([*frame[i], 1.32]), np.array([*frame[(i + 1) % 4], 1.32])
        for j in range(5):
            if r.random() < .78:
                p.tube([a + (b - a) * (j + .06) / 5, a + (b - a) * (j + .94) / 5], .032, "7dff8a", NEON, 6)
    FUR, PALE, DARK = "8a5c36", "d6bd90", "4a3324"
    mir = lambda g: np.stack([np.abs(g[..., 0]), g[..., 1], g[..., 2]], -1)
    grip, palm = np.array([-3.15, 13.2, .9]), np.array([3.25, 14.1, .7])

    def body(g):
        m = mir(g)
        d = ell(m, (0, 9.7, 0), (1.85, 2.55, 1.35))
        d = blend(d, ell(m, (0, 11.6, .05), (1.50, 1.25, 1.10)), .5)
        d = blend(d, ell(m, (1.15, 8.05, .55), (.95, 1.00, 1.10)), .35)
        d = blend(d, limb(g, (-1.15, 11.9, .1), (-2.55, 11.9, .45), .58, .44), .3)
        d = blend(d, limb(g, (-2.55, 11.9, .45), grip, .44, .36), .2)
        d = blend(d, ell(g, grip, (.44, .40, .44)), .1)
        d = blend(d, limb(g, (1.15, 11.9, .1), (2.55, 12.35, .30), .58, .44), .3)
        d = blend(d, limb(g, (2.55, 12.35, .30), palm, .44, .34), .2)
        d = blend(d, ell(g, palm, (.42, .46, .26)), .1)
        for k in range(4):
            d = blend(d, limb(g, palm + (-.24 + .16 * k, .25, 0), palm + (-.34 + .24 * k, .70, .02), .105, .085), .06)
        return d + .018 * np.sin(g[..., 1] * 5.5 + np.sin(g[..., 0] * 3) * 1.5) * np.sin(g[..., 0] * 5 + g[..., 2] * 4)

    p.solid(body, (-4., 6.9, -1.6), (4., 15.2, 2.0), .125, FUR, BONE)
    p.solid(lambda g: np.maximum(ell(g, (0, 9.85, .30), (1.50, 2.35, 1.30)), -g[..., 2] + .3), (-1.7, 7.3, .2), (1.7, 12.4, 1.9), .11, PALE, BONE)

    def head(g):
        m = mir(g)
        d = ell(m, (0, 13.7, .10), (1.28, 1.15, 1.10))
        d = blend(d, ell(m, (.52, 13.15, .95), (.58, .46, .50)), .25)
        d = blend(d, ell(m, (.98, 13.3, .45), (.50, .55, .55)), .25)
        d = blend(d, ell(m, (1.12, 14.35, -.15), (.30, .36, .20)), .1)
        d = carve(d, ell(m, (0, 12.66, 1.05), (.74, .24, .62)), .08)
        d = carve(d, ell(m, (.47, 13.95, 1.00), (.30, .34, .26)), .06)
        return d

    p.solid(head, (-1.7, 12.2, -1.2), (1.7, 15., 1.8), .095, FUR, BONE)
    p.solid(lambda g: ell(mir(g), (0, 13.52, 1.44), (.30, .21, .20)), (-.4, 13.2, 1.1), (.4, 13.8, 1.8), .055, DARK, BONE)
    p.solid(lambda g: np.maximum(ell(g, (0, 12.72, .95), (.66, .34, .52)), g[..., 1] - 12.78), (-.8, 12.3, .3), (.8, 13.0, 1.6), .07, "5e2a22", BONE)
    for s in (-1, 1):
        # two great teeth, one of them chipped, and eyes that still light
        p.bar((.30, .62 if s < 0 else .44, .12), "d8cfae", BONE, (s * .165, 12.66 + (0 if s < 0 else .09), 1.40), rot(X, -.08), .03)
        p.lathe([(0, .10), (.16, .07), (.24, 0), (.26, -.10)], "d9d2b8", BONE, 20, (s * .47, 13.95, .98), rot(X, math.pi / 2))
        p.lathe([(0, .13), (.085, .10), (.10, .05)], "8dff74", NEON, 14, (s * .44, 13.97, 1.0), rot(X, math.pi / 2))
        p.tube([(s * .60, 13.08, 1.35), (s * 1.3, 13.02, 1.55), (s * 1.9, 12.80, 1.50)], .022, DARK, IRON, 5); p.tube([(s * .60, 13.20, 1.35), (s * 1.3, 13.28, 1.58), (s * 1.95, 13.25, 1.55)], .022, DARK, IRON, 5)
        # feet
        p.solid(lambda g, s=s: np.maximum(ell(g, (1.05 * s, 7.18, 1.15), (.72, .34, 1.05)) + .03 * np.cos((g[..., 0] - 1.05 * s) * 13) * (g[..., 2] > 1.4), 7.02 - g[..., 1]), (1.05 * s - .9, 6.9, 0), (1.05 * s + .9, 7.7, 2.4), .085, DARK, BONE)
    # helmet: a welder's lid pushed up, with lamp and atom
    p.solid(lambda g: np.maximum(np.abs(ell(g, (0, 14.0, -.02), (1.36, 1.30, 1.22))) - .05, 14.38 - g[..., 1] + .28 * g[..., 2]), (-1.6, 13.8, -1.5), (1.6, 15.5, 1.5), .085, "4d6a66", BONE)
    p.lathe([(1.36, 0), (1.52, .02), (1.52, .10), (1.34, .14)], "4d6a66", BONE, 40, (0, 14.42, -.02), rot(X, -.27) @ np.diag([1., 1., .92]))
    p.bar((1.5, .85, .10), "37403d", PAINT, (0, 15.35, .86), rot(X, -.95), .05); p.bar((.95, .34, .04), "15130f", RUBBER, (0, 15.42, .93), rot(X, -.95), .02)
    atom(p, (0, 14.88, 1.14), .30, rot(X, -.38), "d6c9a6", PAINT, .030)
    # tail: a scored paddle out to the side
    u, v = np.meshgrid(np.linspace(-1, 1, 25), np.linspace(0, 1, 33))
    wide = .95 * np.sin(np.clip(v * 1.05 + .12, 0, 1) * math.pi * .86) ** .7
    q = np.column_stack([(-1.1 - 2.9 * v + .25 * np.sin(v * 3)).ravel(), (8.1 + 1.15 * v ** 1.6 + u * wide * .95).ravel(), (-1.0 - .55 * v + .10 * (np.abs(np.sin((u * wide + v * 2.9) * 5.2)) + np.abs(np.sin((u * wide - v * 2.9) * 5.2)))).ravel()])
    f = [[j * 25 + i + t for t in tri] for j in range(32) for i in range(24) for tri in ((0, 1, 26), (0, 26, 25))]
    p.add(q, f, q[:, :2], "4a382a", BONE); p.add(q - (0, 0, .16), [t[::-1] for t in f], q[:, :2], "4a382a", BONE)
    # the nozzle, big as a man, and its hose down the mast
    p.bar((.42, 1.5, .55), "8a2f22", PAINT, grip + (0, .55, .1), rot(Z, .15), .08)
    p.tube([grip + (-.05, 1.3, .1), grip + (-.15, 1.7, .25), grip + (-.2, 1.95, .8), grip + (-.2, 1.9, 1.5)], .13, "9a9284", PAINT, 12)
    p.tube([grip + (.1, .9, -.2), grip + (.35, .5, -.3), grip + (.3, 0, -.35), grip + (.1, -.3, -.1)], .05, "5b5148", IRON, 7)
    t = np.linspace(0, 1, 22)
    p.tube(np.column_stack([grip[0] + .15 + 1.5 * t + .5 * np.sin(t * 3.1), grip[1] - .2 - 11.9 * t ** .9, .5 - .2 * t + .3 * np.sin(t * 5)]), .10, "1f1c1a", RUBBER, 9)
    # panels gone: ribs and mesh show, patched with road signs
    for x, y, z, yaw, a in ((.85, 9.1, 1.30, .45, .2), (-1.55, 10.9, .78, -.95, -.3), (1.72, 9.9, -.1, 1.5, .1)):
        p.bar((.95, .70, .035), ROUTE[int(abs(x) * 10) % 3], PAINT, (x, y, z), rot(Y, yaw) @ rot(Z, a), .01)
    # lamps along the board's top edge
    for x in np.linspace(-3., 3., 5):
        p.tube([(x, 6.75, 1.1), (x, 6.98, 1.35), (x, 6.93, 1.75)], .025, "4b3a30", IRON, 5); p.lathe([(.02, .10), (.05, .08), (.14, -.04), (.12, -.04), (0, .02)], "37403d", PAINT, 14, (x, 6.90, 1.78))
    return p


def route(p, w, h, at, turn, seed):
    """A highway sign: green enamel, white edge, arrow or bars of worn lettering, bullet holes."""
    r = np.random.default_rng(seed)
    p.bar((w, h, .03), ROUTE[seed % 3], PAINT, at, turn, .006)
    at = np.asarray(at, float)
    for y in (-1, 1):
        p.bar((.035, w * .95, .006), "b9b5a3", PAINT, at + turn @ (0, y * h * .46, .018), turn @ rot(Z, math.pi / 2), .002)
    for y in range(max(1, int(h / .42))):
        x = -w * .40
        while x < w * .34:
            L = r.uniform(.10, .30)
            p.bar((min(L, w * .4 - x), .16, .006), "b9b5a3", PAINT, at + turn @ (x + L / 2, h * .26 - y * .40, .018), turn, .002)
            x += L + r.choice([.04, .05, .14])
    for _ in range(4):
        q = at + turn @ (r.uniform(-.4, .4) * w, r.uniform(-.4, .4) * h, .019)
        p.lathe([(0, 0), (.018, .001), (.034, .004), (.040, 0)], "1a1512", IRON, 9, q, turn @ rot(X, math.pi / 2))


def signwall(seed, w=5.):
    """A barricade of highway signs on guard rail posts, with a rail across and glass bottles along the top. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    for x in np.linspace(-w / 2 + .2, w / 2 - .2, 4):
        p.bar((.15, r.uniform(2.3, 3.), .11), "55504a", IRON, (x, 1.3, -.10), rot(Z, r.normal() * .05) @ rot(X, r.normal() * .04), .01)
        p.bar((.09, 2.5, .09), "4b3a30", IRON, (x, .95, -.95), rot(X, .72), .01)
    x = -w / 2
    k = 0
    while x < w / 2 - .5:
        u = r.uniform(1.2, 2.2); u = min(u, w / 2 - x + .2)
        h = r.uniform(1.1, 1.7)
        route(p, u, h, (x + u / 2, h / 2 + r.uniform(.05, .2), .02 + .05 * (k % 2)), rot(Z, r.normal() * .05), seed * 7 + k)
        if r.random() < .8:
            u2 = u * r.uniform(.7, 1.)
            route(p, u2, .9, (x + u / 2 + r.normal() * .1, h + .55, -.02 + .05 * (k % 2)), rot(Z, r.normal() * .09), seed * 11 + k)
        x += u * .93; k += 1
    for y in (.75,):
        t = np.linspace(0, math.pi * 2, 9)
        prof = np.array([(-.155, 0), (-.10, .05), (-.05, .045), (0, 0), (.05, .045), (.10, .05), (.155, 0)])
        V = np.array([[X0, y + a, .16 + b + .02 * math.sin(X0 * 3)] for X0 in np.linspace(-w / 2 - .2, w / 2 + .2, 12) for a, b in prof])
        p.add(V, [[i * 7 + j + q for q in tri] for i in range(11) for j in range(6) for tri in ((0, 7, 8), (0, 8, 1))], V[:, :2], "8b867a", PAINT)
    for i in range(7):
        x = r.uniform(-w / 2, w / 2); spike(p, (x, 2.1, 0), (x + r.normal() * .3, r.uniform(2.7, 3.3), r.uniform(.0, .5)), .016)
    return p


def canopy(seed, w=13., d=15., h=5.3):
    """A forecourt roof on two columns: fascia, gutters, strip lamps, torn decking patched with signs. Columns at z = +-4.5."""
    p = Piece(seed)
    r = p.rng
    for z in (-4.5, 4.5):
        p.bar((.42, h, .42), "b3a688", PAINT, (0, h / 2, z), None, .03)
        p.bar((1.0, .95, 1.0), "8e887c", STONE, (0, .47, z), None, .06)
        for i in range(4):
            p.bar((.43, .16, .43), "6e2f26" if i % 2 else "b3a688", PAINT, (0, 1.2 + i * .18, z), None, .01)
        for s in (-1, 1):
            p.bar((.12, 2.4, .12), "5a4338", IRON, (s * .85, h - .75, z), rot(Z, s * .78), .01)
    for x in np.linspace(-w / 2 + .3, w / 2 - .3, 6):
        p.bar((.12, d - .3, .26), "5a4338", IRON, (x, h + .12, 0), rot(X, math.pi / 2), .015)
    for z in np.linspace(-d / 2 + .3, d / 2 - .3, 5):
        p.bar((.24, w - .3, .14), "5a4338", IRON, (0, h + .36, z), rot(Z, math.pi / 2), .015)
    n = 9
    for i in range(n):
        for j in range(2):
            if r.random() < .17:
                continue
            p.sheet(w / n + .06, d / 2 + .05, SHEETS[r.integers(7)] if r.random() < .35 else "8a8474", PAINT, (-w / 2 + (i + .5) * w / n, h + .50, -d / 2 * (1 - j) + .0), rot(X, math.pi / 2), .03, .24, .05, .12, 4, .45)
    for s in (-1, 1):
        for turn, run, off in ((rot(Y, 0 if s > 0 else math.pi), w, d / 2), (rot(Y, s * math.pi / 2), d, w / 2)):
            m = int(run / 2.1)
            for i in range(m):
                if r.random() < .12:
                    continue
                q = turn @ np.array([-run / 2 + (i + .5) * run / m, 0, off])
                p.bar((run / m - .03, .78, .07), "a89a7c", PAINT, q + (0, h + .25 - (r.random() < .12) * .22, 0), turn @ rot(Z, r.normal() * .008 if r.random() > .1 else .10), .02)
                p.bar((run / m - .03, .16, .03), "6e2f26", PAINT, q + turn @ (0, 0, .04) + (0, h + .10, 0), turn, .005)
    for x in (-w / 4, w / 4):
        for z in np.linspace(-d / 2 + 2, d / 2 - 2, 4):
            lit = r.random() < .45
            p.bar((.16, 1.5, .07), "6f6a5e", PAINT, (x, h - .06, z), rot(X, math.pi / 2), .01)
            p.tube([(x, h - .12, z - .68), (x, h - .12, z + .68)], .022, "ffd9a0" if lit else "8f8a7c", NEON if lit else PAINT, 6)
    for i in range(2):
        route(p, 2.4, 1.2, (r.uniform(-.3, .3) * w, h + .58, r.uniform(-.35, .35) * d), rot(X, -math.pi / 2) @ rot(Z, r.random() * 3), seed * 5 + i)
    links(p, (w / 2 - 1, h, -2), (w / 2 - 1.1, h - 2.1, -2.1), .06)
    return p


def rib(seed, span=31., rise=7.5, base=9.6):
    """One hoop of the arena's cage, sprung from wall to wall. Runs along X."""
    p = Piece(seed)
    r = p.rng
    a = np.linspace(0, math.pi, 31)
    for k, R in ((0, 1.), (.55, 1.)):
        p.tube(np.column_stack([np.cos(a) * (span / 2 - k * .4), base + np.sin(a) * (rise - k), np.zeros(31)]), .10 if k == 0 else .07, "5d4636", PAINT, 8)
    for i in range(30):
        t, u = a[i], a[i + 1]
        p.tube([(math.cos(t) * (span / 2 - (.22 if i % 2 else 0)), base + math.sin(t) * (rise - (.55 if i % 2 else 0)), 0), (math.cos(u) * (span / 2 - (0 if i % 2 else .22)), base + math.sin(u) * (rise - (0 if i % 2 else .55)), 0)], .035, "4b3a30", IRON, 5)
    for i in range(5):
        x = r.uniform(-.36, .36) * span
        y = base + rise * math.sqrt(1 - (2 * x / span) ** 2) - .5
        links(p, (x, y, 0), (x + r.normal() * .1, y - r.uniform(1., 3.4), 0), .09)
    return p


def stand(seed, w=7.):
    """Bleachers of scaffold and plank against the arena's wall, 4 rows, with a mesh of tyres and signs under them. Faces +Z, back on z = 0."""
    p = Piece(seed)
    r = p.rng
    for i in range(4):
        y, z = 3.6 + i * .95, 2.9 - i * .72
        for k in range(3):
            p.bar((.24, w - .05, .05), "6d5b45", WOOD, (r.normal() * .05, y, z + k * .22 - .2), rot(Z, math.pi / 2 + r.normal() * .006), .008, .012, 5)
    for x in np.linspace(-w / 2 + .2, w / 2 - .2, 4):
        for z, top in ((3.1, 4.7), (.35, 7.7)):
            p.tube([(x, 0, z), (x + r.normal() * .04, top, z)], .045, "6b4a35", IRON, 7)
        p.tube([(x, 3.3, 3.2), (x, 6.5, .5)], .04, "6b4a35", IRON, 7); p.tube([(x, .3, 3.1), (x, 3.2, .4)], .035, "6b4a35", IRON, 6)
    p.tube([(-w / 2, 4.65, 3.1), (0, 4.62, 3.12), (w / 2, 4.65, 3.1)], .035, "8a5a3a", IRON, 7)
    x = -w / 2 + .2
    k = 0
    while x < w / 2 - .8:
        u = r.uniform(1.3, 2.3)
        if r.random() < .55:
            route(p, u, r.uniform(1.1, 1.8), (x + u / 2, r.uniform(1.0, 1.5), 3.2), rot(Z, r.normal() * .08), seed * 3 + k)
        else:
            p.sheet(u, 2.6, SHEETS[r.integers(7)], PAINT, (x + u / 2, .05, 3.2), rot(Z, r.normal() * .03))
        x += u; k += 1
    for i in range(6):
        x = r.uniform(-.46, .46) * w; spike(p, (x, 3.3, 3.2), (x + r.normal() * .2, 4.0 + r.random() * .5, 4.0), .022)
    return p


def tyrewall(seed, w=3.8):
    """Stacked tyres, wired together, with a plank on top."""
    p = Piece(seed)
    r = p.rng
    n = int(w / .72)
    for i in range(n):
        top = r.integers(5, 8)
        for k in range(top):
            tyre(p, (-w / 2 + (i + .5) * w / n + r.normal() * .04, .11 + k * .212, r.normal() * .05), rot(X, r.normal() * .035) @ rot(Y, r.random() * 6), .355)
    for i in range(3):
        tyre(p, (r.uniform(-.4, .4) * w, .34, .52 + r.random() * .1), rot(X, 1.25 + r.normal() * .1), .35)
    return p


def rig(seed, kind=0):
    """A war rig on a car's bones, nose to +Z, 5 m: 0 a long-nosed coupe with a blower, 1 a tube buggy, 2 the coupe on blocks with its engine out."""
    p = Piece(seed)
    r = p.rng
    coat = ["6a2a20", "3a3632", "8d7c5c"][seed % 3]
    wheel, half = .39, .86
    for s in (-1, 1):
        for z, R in ((1.52, .36), (-1.45, .42)):
            if kind == 2 and (s + z > 0):
                p.bar((.35, .34, .35), "6d5b45", WOOD, (s * .78, .17, z), rot(Y, r.normal() * .2), .01)
                continue
            tyre(p, (s * half, R, z), rot(Z, math.pi / 2), R, .30)
            p.lathe([(0, .02), (.06, .05), (.10, .02), (R * .55, -.02), (R * .62, .05), (R * .62, -.10)], "8d8577", PAINT, 18, (s * (half + .10), R, z), rot(Z, -s * math.pi / 2))
            for k in range(3 if kind != 2 else 0):
                a = k * 2.1 + r.random(); spike(p, (s * (half + .1), R + math.cos(a) * .05, z + math.sin(a) * .05), (s * (half + .36), R + math.cos(a) * .09, z + math.sin(a) * .09), .018)
    if kind != 1:
        def shell(g):
            x, y, z = np.abs(g[..., 0]), g[..., 1], g[..., 2]
            wide = .86 - .10 * np.clip((z - 1.) / 1.5, 0, 1) ** 2 - .08 * np.clip((-z - 1.2) / 1.2, 0, 1) ** 2 - .22 * np.clip(y - .78, 0, 1)
            deck = np.interp(z, [-2.4, -2.1, -1.3, .9, 2.0, 2.42], [.86, .98, 1.00, .94, .86, .72])
            low = np.interp(z, [-2.4, -1.9, 1.9, 2.42], [.52, .32, .30, .44])
            q = np.stack([x - wide + .09, np.maximum(y - deck, low - y) + .09, np.abs(z) - 2.33], -1)
            d = np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - .09
            # glasshouse
            t = np.clip((y - .95) / .46, 0, 1)
            c = np.stack([x - (.74 - .18 * t), y - 1.40, z - np.interp(t, [0, 1], [.66, .10]), np.interp(t, [0, 1], [-1.62, -1.02]) - z, .9 - y], -1).max(-1)
            d = blend(d, c, .05)
            for w in (1.52, -1.45):
                d = carve(d, np.maximum(np.hypot(y - .40, z - w) - .49, .52 - x), .02)
            if kind == 2 or True:
                d = carve(d, np.maximum(np.maximum(x - .36, np.abs(z - 1.35) - .46), .62 - y), .02)
            # open sides and screens: nothing is glazed any more
            win = np.maximum(np.abs(y - 1.17) - .145, np.maximum(z - (.30 - .5 * (y - 1.17)), -1.02 - z - .2 * (y - 1.17)))
            d = carve(d, np.maximum(win, .40 - x), .015)
            d = carve(d, np.maximum(np.maximum(x - .56, np.abs(y - 1.18) - .13), .12 - z), .015)
            d = carve(d, np.maximum(np.maximum(x - .60, np.abs(z + .42) - .62), np.abs(y - .98) - .34), .01)
            d = d + .006 * np.sin(z * 4.1 + seed) * np.sin(y * 8 + x * 5)
            return d
        p.solid(shell, (-.95, .24, -2.5), (.95, 1.50, 2.5), .042, coat, PAINT)
        # bolted plate on the doors, bars on the screen, ram on the nose
        for s in (-1, 1):
            slab(p, 1.25, .46, .03, (s * .90, .72, -.35), rot(Y, s * math.pi / 2) @ rot(Z, r.normal() * .04), PLATE[r.integers(5)])
            for k in range(3):
                p.tube([(s * .73, 1.00, -.75 + k * .36), (s * .62, 1.36, -.72 + k * .32)], .015, "4b3a30", IRON, 5)
            p.tube([(s * .55, .62, 1.05), (s * .94, .60, .95), (s * 1.0, .46, .5), (s * 1.0, .42, -1.0)], .055, "7d6a55", IRON, 9)
            for k in range(4):
                p.tube([(s * .30, .84, 1.08 + k * .17), (s * .52, .98, 1.05 + k * .17), (s * .60, 1.20, .98 + k * .17)], .030, "8a7a66", IRON, 7)
        for k in range(5):
            p.tube([(-.44 + k * .22, 1.00, .62), (-.34 + k * .17, 1.36, .20)], .014, "4b3a30", IRON, 5)
        V = np.array([(-.95, .18, 2.45), (.95, .18, 2.45), (.95, .74, 2.38), (-.95, .74, 2.38), (0, .14, 2.95), (0, .70, 2.72)], float)
        p.add(V, [[0, 4, 5], [0, 5, 3], [4, 1, 2], [4, 2, 5], [3, 5, 2], [0, 1, 4]], V[:, :2], "4a4039", PAINT)
        for k in range(7):
            x = -.84 + k * .28; spike(p, (x, .46, 2.86 - abs(x) * .42), (x * 1.05, .48, 3.22 - abs(x) * .42), .024)
    else:
        pipe = lambda *q: p.tube([np.array(a, float) for a in q], .036, coat, PAINT, 8)
        for s in (-1, 1):
            pipe((s * .42, .46, 2.2), (s * .62, .42, 1.0), (s * .72, .40, 0), (s * .66, .44, -1.2), (s * .45, .60, -2.1))
            pipe((s * .36, .78, 2.0), (s * .58, .92, .85), (s * .62, 1.62, .25), (s * .62, 1.68, -.6), (s * .50, 1.05, -1.7), (s * .42, .85, -2.1))
            pipe((s * .72, .40, .3), (s * .74, .95, .2), (s * .70, .96, -.9), (s * .66, .44, -1.1)); pipe((s * .62, .42, 1.0), (s * .58, .92, .85)); pipe((s * .62, 1.68, -.6), (s * .70, .96, -.9))
            p.tube([(s * .45, .42, 1.52), (s * .86, .38, 1.52)], .04, "4b3a30", IRON, 7); p.tube([(s * .45, .48, -1.45), (s * .86, .42, -1.45)], .05, "4b3a30", IRON, 7); coil_at = [(s * .52, .85, 1.45), (s * .74, .42, 1.50)]
            t = np.linspace(0, 1, 60); a, b = map(np.array, coil_at); p.tube(a + np.outer(t, b - a) + np.column_stack([np.cos(t * 40) * .05, t * 0, np.sin(t * 40) * .05]), .011, "a8402c", PAINT, 5)
            p.lathe([(.0, .10), (.10, .06), (.12, -.03), (.10, -.05), (0, -.02)], "d8ceb4", BONE, 16, (s * .34, 1.80, .32), rot(X, math.pi / 2))
        for y, z, w in ((1.62, .25, .62), (1.68, -.6, .62), (.92, .85, .58), (.46, 2.2, .42), (.78, 2.0, .36), (.85, -2.1, .42), (.96, -.9, .70)):
            pipe((-w, y, z), (w, y, z))
        slab(p, 1.1, 1.5, .02, (0, .38, .1), rot(X, math.pi / 2), PLATE[1]); slab(p, .9, .55, .02, (0, .70, 1.6), rot(X, -1.25), PLATE[3]); slab(p, 1.15, .9, .02, (0, 1.72, -.17), rot(X, math.pi / 2), PLATE[2])
        for x in (-.28, .28):
            p.solid(lambda g, x=x: blend(ell(g, (x, .58, -.18), (.24, .10, .26)), ell(g, (x, .92, -.44), (.22, .36, .09)), .05), (x - .3, .42, -.6), (x + .3, 1.34, .14), .03, "4a3626", SACK)
        p.tube([(-.28 + .15 * math.cos(a), .98 + .13 * math.sin(a), .36 - .07 * math.sin(a)) for a in np.linspace(0, 6.28, 17)[:-1]], .014, "1d1b19", RUBBER, 6, closed=True)
        for k in range(5):
            x = -.5 + k * .25; spike(p, (x, .60, 2.25), (x * 1.2, .62, 2.62), .020)
    # the engine, standing out of the nose (or, in the buggy, behind the seats)
    at = np.array([0, .80, 1.38]) if kind != 1 else np.array([0, .72, -1.4])
    if kind != 2:
        motor(p, at)
    return p


def bike(seed):
    """A long-forked road bike on its stand, 2.9 m, nose to +X."""
    p = Piece(seed)
    for x, R, w in ((1.12, .34, .12), (-.72, .33, .19)):
        tyre(p, (x, R, 0), rot(X, math.pi / 2), R, w)
        for k in range(9):
            a = k * math.pi / 4.5; p.tube([(x, R, 0), (x + math.cos(a) * R * .6, R + math.sin(a) * R * .6, 0)], .005, "8d8577", IRON, 4)
        p.lathe([(.0, -.06), (.05, -.06), (.05, .06), (0, .06)], "8d8577", PAINT, 12, (x, R, 0), rot(X, math.pi / 2))
    for s in (-1, 1):
        p.tube([(1.12, .34, s * .11), (.42, 1.02, s * .09)], .022, "a79c86", PAINT, 8)
        p.tube([(.42, 1.02, s * .09), (.38, 1.34, s * .20), (.20, 1.40, s * .36), (.08, 1.36, s * .40)], .014, "a79c86", PAINT, 7)
        p.tube([(.40, .92, s * .03), (.05, .30, s * .13), (-.35, .30, s * .13), (-.72, .33, s * .15)], .020, "2f2b27", PAINT, 7)
        p.tube([(.40, .95, 0), (-.25, .72, s * .06), (-.72, .33, s * .15)], .018, "2f2b27", PAINT, 7)
        p.tube([(.10, .52, s * .10), (.18, .38, s * .17), (-.2, .26, s * .19), (-1.05, .34, s * .19)], .030, "8a7a66", IRON, 9)
        p.bar((.36, .22, .12), "4b3626", SACK, (-.62, .62, s * .22), None, .03)
    p.solid(lambda g: blend(ell(g, (.10, .84, 0), (.28, .11, .13)), ell(g, (-.05, .80, 0), (.20, .08, .10)), .05), (-.35, .65, -.2), (.45, 1.02, .2), .022, "7a2f24", PAINT)
    p.solid(lambda g: blend(ell(g, (-.38, .74, 0), (.22, .05, .14)), ell(g, (-.60, .84, 0), (.08, .13, .12)), .06), (-.75, .62, -.2), (-.1, 1.02, .2), .022, "2b1f17", RUBBER)
    for t in (-.42, .42):
        p.bar((.13, .30, .15), "6b665c", IRON, np.array([-.02, .50, 0]) + rot(Z, t) @ (0, .05, 0), rot(Z, t), .02)
        for k in range(5):
            p.bar((.17, .012, .19), "8d8577", IRON, np.array([-.02, .50, 0]) + rot(Z, t) @ (0, -.03 + k * .04, 0), rot(Z, t), .003)
    p.solid(lambda g: np.maximum(np.abs(np.hypot(g[..., 0] + .72, g[..., 1] - .33) - .40) - .012, np.maximum(np.abs(g[..., 2]) - .12, .45 - g[..., 1])), (-1.2, .4, -.14), (-.2, .8, .14), .022, "7a2f24", PAINT)
    p.lathe([(0, .09), (.06, .07), (.085, 0), (.08, -.03)], "a79c86", PAINT, 16, (.50, 1.06, 0), rot(Z, -math.pi / 2))
    q = cow(seed, True); p.put(q, (.62, 1.18, 0), rot(Y, math.pi / 2), .55)
    p.tube([(-.1, .28, .1), (-.18, .0, .30)], .014, "4b3a30", IRON, 6)
    return p


def motor(p, at, turn=None):
    """A V8 with a blower and a scoop: 0.9 m long, nose to +Z."""
    q = Piece(5)
    q.bar((.34, .30, .70), "4a4a46", IRON, (0, 0, 0), None, .04)
    for s in (-1, 1):
        q.bar((.20, .24, .68), "5a564e", IRON, (s * .20, .14, 0), rot(Z, -s * .75), .03); q.bar((.17, .10, .66), "8a2f22", PAINT, (s * .29, .235, 0), rot(Z, -s * .75), .03)
    q.bar((.26, .22, .52), "8d8577", PAINT, (0, .36, -.02), None, .04)
    for k in range(9):
        q.bar((.28, .015, .012), "6b665c", PAINT, (0, .40, -.22 + k * .05))
    q.bar((.30, .13, .34), "6a2a20", PAINT, (0, .55, -.02), None, .04); q.bar((.25, .09, .03), "0f0d0c", RUBBER, (0, .56, .16))
    for y, R in ((-.02, .11), (.36, .085), (.17, .06)):
        q.lathe([(0, .02), (R * .4, .02), (R, .03), (R * .9, .0), (R, -.03), (0, -.03)], "3b3733", IRON, 18, (.0 if y != .17 else .13, y, .40), rot(X, math.pi / 2))
    belt = [(-.11, -.02), (-.085, .36), (.085, .36), (.15, .17), (.11, -.02), (0, -.13)]
    q.tube([(x, y, .41) for x, y in belt], .012, "191715", RUBBER, 5, closed=True)
    p.put(q, at, turn)


def hoist(seed):
    """An engine hanging from an A-frame, over a bench of parts."""
    p = Piece(seed)
    r = p.rng
    for x in (-1.15, 1.15):
        for z in (-1, 1):
            p.tube([(x, 0, z * .75), (x, 2.75, 0)], .05, "8a5a3a", PAINT, 8)
        p.tube([(x, .5, -.62), (x, .5, .62)], .03, "6b4a35", IRON, 6)
    p.bar((.12, 2.7, .18), "8a5a3a", PAINT, (0, 2.8, 0), rot(Z, math.pi / 2), .02)
    links(p, (0, 2.7, 0), (0, 1.75, 0), .07)
    motor(p, (0, 1.12, 0), rot(Y, .5) @ rot(Z, .08))
    p.bar((.95, .07, .55), "6d5b45", WOOD, (1.95, .82, .3), rot(Y, .2), .01)
    for x in (-.4, .4):
        for z in (-.2, .2):
            p.bar((.06, .8, .06), "6d5b45", WOOD, np.array([1.95, .4, .3]) + rot(Y, .2) @ (x, 0, z))
    for i in range(9):
        q = np.array([1.95, .87, .3]) + rot(Y, .2) @ (r.uniform(-.4, .4), 0, r.uniform(-.2, .2))
        p.lathe([(0, 0), (r.uniform(.03, .07), 0), (r.uniform(.03, .07), r.uniform(.03, .12)), (0, .1)], "4b4742", IRON, 10, q)
    p.lathe([(0, .004), (.5, .006), (.75, .002)], "0c0a09", RUBBER, 24, (0, .0, .1), np.diag([1., 1., .7]))
    return p


def facade(seed, w=5.5, h=9.):
    """One bay of the store's front: pier, a window boarded with signs and sheet, parapet with a neon run. Faces +Z, back on z = 0."""
    p = Piece(seed)
    r = p.rng
    p.bar((.7, h, .35), "a08f72", STONE, (-w / 2, h / 2, .17), None, .05)
    p.bar((.55, w - .6, .30), "8f7f66", STONE, (0, .30, .15), rot(Z, math.pi / 2), .04)
    for y in (5.1, 8.6):
        p.bar((.50, w, .45), "6e2f26" if y < 6 else "a08f72", PAINT if y < 6 else STONE, (0, y, .22), rot(Z, math.pi / 2), .04)
    p.bar((w - .7, 4.2, .05), "12100e", RUBBER, (0, 2.7, .03))
    for x in np.linspace(-w / 2 + .9, w / 2 - .9, 4):
        p.bar((.07, 4.2, .09), "5f5a52", PAINT, (x, 2.7, .09))
    k = 0
    for i in range(5):
        x, y = r.uniform(-w / 2 + .9, w / 2 - .9), r.uniform(1., 4.2)
        if r.random() < .5:
            route(p, r.uniform(1.2, 2.), r.uniform(.8, 1.3), (x, y, .16 + .03 * i), rot(Z, r.normal() * .12), seed * 13 + i)
        else:
            p.bar((.22, r.uniform(2., 3.4), .03), "6d5b45", WOOD, (x, y, .17 + .03 * i), rot(Z, 1.57 + r.normal() * .2), .004, .01, 4)
    p.sheet(1.6, 2.6, SHEETS[seed % 7], PAINT, (r.uniform(-1., 1.), .5, .22), rot(Z, r.normal() * .05))
    for x in np.linspace(-w / 2, w / 2, 4)[:-1]:
        if r.random() < .7:
            p.tube([(x + .1, 5.42, .48), (x + w / 3 - .1, 5.42, .48)], .035, "ff5a3c", NEON, 6)
    for i in range(3):
        x = r.uniform(-.45, .45) * w; spike(p, (x, 8.8, .3), (x + r.normal() * .3, r.uniform(9.6, 10.6), .5), .028)
    return p


def porch(seed):
    """The store's way in: an eleven-metre hood with the gang's name cut from plate, on tyre-stacked posts. Faces +Z."""
    p = Piece(seed)
    r = p.rng
    for x in (-4.9, 4.9):
        p.bar((.34, 5.4, .34), "5a4338", IRON, (x, 2.7, 3.6), None, .03)
        for k in range(6):
            tyre(p, (x, .12 + k * .215, 3.6), rot(Y, r.random() * 6), .42, .21)
    p.bar((11., .22, 4.2), "6f6a5e", PAINT, (0, 5.5, 2.0), rot(X, .05), .03)
    p.bar((11.2, 1.5, .18), "37322d", PAINT, (0, 6.2, 4.05), rot(X, -.04), .04)
    words(p, "GAS  BLOOD  CHROME", .62, .07, "cdb67c", BONE, (0, 5.88, 4.2), None, (12,))
    for x in (-5.2, 5.2):
        q = cow(seed); p.put(q, (x, 6.5, 4.3), None, 1.7)
    for i in range(9):
        x = -5. + i * 1.25; spike(p, (x, 6.9, 4.05), (x + r.normal() * .2, 7.9 + r.random() * .5, 4.4), .03)
    for x in (-3., 0, 3.):
        p.tube([(x - .7, 5.33, 2.6), (x + .7, 5.33, 2.6)], .03, "ffd9a0", NEON, 6)
    p.bar((3.4, 3.9, .12), "0d0c0b", RUBBER, (0, 2.0, .05))
    for x in (-1.75, 1.75):
        p.bar((.16, 4.1, .2), "5f5a52", PAINT, (x, 2.05, .12))
    return p


def rawls(seed=3):
    """War-Chief Cutter Rawls: a big road captain in a cut-down duster, one plated shoulder, goggles pushed up. Faces -Z, 1.84 m."""
    p = Piece(seed)
    mir = lambda g: np.stack([np.abs(g[..., 0]), g[..., 1], g[..., 2]], -1)
    LEATHER, SHIRT, DENIM, HIDE = "3b2a1f", "6f6250", "3d4247", "9c6a4c"
    fist, hook = np.array([-.33, .90, -.16]), np.array([.34, .98, -.20])
    # legs and boots
    p.solid(lambda g: blend(blend(limb(mir(g), (.095, .97, 0), (.125, .52, -.02), .098, .068), limb(mir(g), (.125, .52, -.02), (.135, .12, .015), .068, .052), .03), ell(g, (0, .97, 0), (.175, .11, .125)), .05) + .004 * np.sin(g[..., 1] * 55) * np.sin(g[..., 0] * 30), (-.26, .08, -.16), (.26, 1.1, .17), .018, DENIM, SACK)
    for s in (-1, 1):
        p.solid(lambda g, s=s: np.maximum(blend(limb(g, (.135 * s, .34, .012), (.14 * s, .07, .02), .074, .060), ell(g, (.145 * s, .045, -.07), (.058, .060, .135)), .03), -g[..., 1]), (.14 * s - .1, -.01, -.22), (.14 * s + .1, .42, .12), .014, "241a13", RUBBER)
        p.bar((.13, .05, .05), "6a6258", IRON, (.145 * s, .30, -.07), None, .01); p.bar((.16, .12, .03), PLATE[1], PAINT, (.13 * s, .50, -.095), rot(X, .1), .02)
    # shirt, vest, belt
    p.solid(lambda g: blend(ell(g, (0, 1.20, 0), (.185, .26, .125)), ell(mir(g), (.085, 1.38, -.02), (.135, .10, .115)), .06), (-.28, .92, -.18), (.28, 1.52, .17), .018, SHIRT, SACK)
    p.solid(lambda g: carve(np.abs(blend(ell(g, (0, 1.19, .005), (.202, .30, .142)), ell(mir(g), (.10, 1.39, -.01), (.145, .105, .128)), .06)) - .010, np.maximum(np.abs(g[..., 0]) - .065 - .05 * (1.4 - g[..., 1]), g[..., 2]), .01), (-.30, .90, -.20), (.30, 1.53, .19), .016, LEATHER, RUBBER)
    p.lathe([(.188, .985), (.196, .985), (.196, 1.04), (.188, 1.04)], "2a1c13", RUBBER, 40, (0, 0, 0), np.diag([1., 1., .74])); p.lathe([(0, .008), (.045, .006), (.050, 0), (.046, -.006)], "a89668", PAINT, 18, (0, 1.012, -.155), rot(X, -math.pi / 2))
    # duster, sleeveless, open in front, long behind
    a = np.linspace(-2.25, 2.25, 49)
    ys = np.linspace(0, 1, 15)
    V, T = [], []
    for y in ys:
        for t in a:
            R = .215 + .10 * (1 - y) ** 1.2 + .018 * math.sin(t * 7 + 1) * (1 - y) + .010 * math.sin(t * 13) * (1 - y)
            V.append([math.sin(t) * R * 1.05, .30 + 1.06 * y, math.cos(t) * R * .82 + .02 + .05 * (1 - y)]); T.append([t * .3, y * 1.06])
    n = len(a); f = [[j * n + i + q for q in tri] for j in range(14) for i in range(n - 1) for tri in ((0, n + 1, 1), (0, n, n + 1))]
    p.add(V, f, T, "4f3f2e", CLOTH)
    # arms, bare to the glove
    for s, h in ((-1, fist), (1, hook)):
        sh, el = np.array([s * .235, 1.40, .0]), np.array([s * .335, 1.13, .045])
        p.solid(lambda g: blend(blend(limb(g, sh, el, .072, .050), limb(g, el, h, .052, .036), .02), ell(g, sh, (.082, .085, .080)), .03), np.minimum(sh, h) - .13, np.maximum(sh, el) + .13, .0135, HIDE, SACK, uvs=.05)
        d = (h - el) / np.linalg.norm(h - el)
        p.solid(lambda g: blend(limb(g, el + d * .10, h, .052, .044), ell(g, h + d * .03, (.050, .052, .050)), .02), h - .2, h + .2, .0125, "2b1f17", RUBBER)
    # one iron shoulder, made of a tyre tread and plate, with a strap
    for k in range(3):
        p.solid(lambda g, k=k: np.maximum(ell(g, (-.245 - .03 * k, 1.415 - .055 * k, 0), (.115 - .006 * k, .095, .120 - .005 * k)), (1.385 - .055 * k) - g[..., 1]), (-.44, 1.22, -.15), (-.10, 1.54, .15), .0135, PLATE[k], PAINT)
    for k in range(3):
        spike(p, (-.27 - .03 * k, 1.49 - .03 * k, 0), (-.33 - .05 * k, 1.62 - .05 * k, .01), .016)
    p.tube([(-.22, 1.44, -.10), (-.05, 1.25, -.165), (.12, 1.08, -.155)], .020, "2a1c13", RUBBER, 6)

    def head(g):
        m = mir(g)
        d = ell(m, (0, 1.695, .0), (.076, .100, .096))
        d = blend(d, ell(m, (0, 1.615, -.050), (.056, .042, .046)), .03)
        d = blend(d, ell(m, (.046, 1.668, -.064), (.026, .018, .024)), .02)
        d = blend(d, ell(m, (.030, 1.716, -.084), (.034, .011, .016)), .012)
        d = blend(d, limb(m, (0, 1.708, -.094), (0, 1.665, -.120), .009, .015), .012)
        d = blend(d, ell(m, (.082, 1.685, .005), (.012, .032, .022)), .008)
        d = carve(d, ell(m, (.031, 1.694, -.098), (.018, .010, .014)), .006)
        d = carve(d, ell(m, (0, 1.632, -.108), (.030, .0025, .014)), .004)
        d = blend(d, limb(g, (0, 1.60, .02), (0, 1.47, .025), .060, .072), .03)
        return d
    p.solid(head, (-.11, 1.46, -.15), (.11, 1.82, .12), .0072, HIDE, SACK, uvs=.02)
    for s in (-1, 1):
        p.lathe([(0, -.006), (.0085, 0), (0, .006)], "1b1714", RUBBER, 8, (s * .031, 1.694, -.094), rot(X, math.pi / 2))
    # beard, grey in it, hair tied back, scar
    p.solid(lambda g: carve(blend(ell(g, (0, 1.592, -.066), (.060, .060, .050)), ell(mir(g), (.052, 1.640, -.028), (.026, .060, .045)), .03), ell(g, (0, 1.634, -.125), (.028, .010, .035)), .006) + .0035 * np.sin(g[..., 0] * 260) * np.sin(g[..., 1] * 60), (-.11, 1.49, -.15), (.11, 1.73, .05), .0085, "6a6056", SACK)
    p.solid(lambda g: carve(blend(ell(g, (0, 1.728, .022), (.084, .088, .094)), limb(g, (0, 1.72, .10), (0, 1.45, .125), .035, .018), .03), ell(g, (0, 1.685, -.075), (.082, .085, .080)), .008) + .003 * np.sin(g[..., 0] * 190 + g[..., 2] * 40), (-.13, 1.40, -.11), (.13, 1.84, .17), .0095, "3a332c", SACK)
    p.tube([(.040, 1.735, -.082), (.050, 1.690, -.080), (.045, 1.640, -.076)], .0028, "c08a70", RUBBER, 5)
    # goggles on the brow
    p.lathe([(.087, -.012), (.093, -.012), (.093, .012), (.087, .012)], "2a1c13", RUBBER, 36, (0, 1.765, .008), rot(X, -.16) @ np.diag([1., 1., 1.08]))
    for s in (-1, 1):
        p.lathe([(.027, -.01), (.031, .0), (.031, .020), (.025, .022), (.025, .012), (0, .010)], "7d715c", PAINT, 18, (s * .036, 1.772, -.084), rot(X, -math.pi / 2 + .25))
    # a wrench as long as his leg in one fist
    a, b = fist + (0, .30, -.05), fist + (.03, -.62, -.10)
    p.tube([a, fist, b], .016, "6d675d", IRON, 8); p.bar((.10, .09, .03), "6d675d", IRON, a + (0, .04, 0), rot(Z, .3), .008); p.bar((.030, .10, .03), "6d675d", IRON, a + (-.045, .12, 0), rot(Z, .3), .006); p.bar((.030, .10, .03), "6d675d", IRON, a + (.025, .14, 0), rot(Z, .3), .006)
    p.lathe([(.016, 0), (.034, .01), (.034, .03), (.016, .04)], "6d675d", IRON, 12, b + (0, -.03, 0), rot(X, .1))
    return p


ROAD = {
    "pump_a": lambda: pump(3), "pump_b": lambda: pump(4), "pump_c": lambda: pump(5, 1), "pump_d": lambda: pump(6, 2), "beaver": lambda: beaver(1), "canopy_a": lambda: canopy(2), "canopy_b": lambda: canopy(9),
    "rib": lambda: rib(4), "stand": lambda: stand(6), "tyrewall_a": lambda: tyrewall(2), "tyrewall_b": lambda: tyrewall(5), "signwall_a": lambda: signwall(3), "signwall_b": lambda: signwall(8),
    "rig_a": lambda: rig(3), "rig_b": lambda: rig(4, 1), "rig_c": lambda: rig(5, 2), "rig_d": lambda: rig(7, 1), "bike": lambda: bike(4), "hoist": lambda: hoist(4), "facade_a": lambda: facade(2), "facade_b": lambda: facade(5), "porch": lambda: porch(3), "rawls": lambda: rawls(3),
    "fire_drum": lambda: fire_drum(2), "drums": lambda: drums(4), "tyres": lambda: tyres(6), "hedgehog": lambda: hedgehog(5), "rubble_b": lambda: rubble(9, 1.0, 18), "chains": lambda: chains(6), "pike": lambda: pike(3),
}

if __name__ == "__main__":
    kit = PIECES
    if "fort" in sys.argv[2:]:
        kit, BAGS[:] = FORT, ["a08e68", "93825f", "ab9a74"]
    if "horde" in sys.argv[2:]:
        kit = HORDE
    if "road" in sys.argv[2:]:
        kit = ROAD
    if "convent" in sys.argv[2:]:
        kit, BAGS[:] = CONVENT, ["a08e68", "93825f", "ab9a74"]
    save(OUT, {k: make() for k, make in kit.items()})
