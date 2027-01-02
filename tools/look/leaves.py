"""Live oak sprays, leaf by leaf: small leathery leaves on forking twigs, some dead. numpy, scipy, Pillow.
python3 tools/look/leaves.py src/world/look/maps/leaves.png      Four sprays in a square; colour and cover."""
import numpy as np, sys
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as g
S, N = 4, 1024
M = N * S // 2
rng = np.random.default_rng(41)
lin = lambda c: tuple(int(255 * max(0, min(1, v)) ** (1 / 2.2)) for v in c)
GREEN = [(.105, .125, .045), (.130, .145, .055), (.085, .105, .042), (.165, .165, .070), (.120, .120, .050)]
DEAD = [(.27, .19, .10), (.21, .135, .070), (.33, .25, .14)]


def leaf(d, x, y, a, L, col, k):
    """Half in light, half in shade, folded on its rib."""
    u = np.array([np.sin(a), -np.cos(a)]); v = np.array([-u[1], u[0]]); w = L * rng.uniform(.17, .25) * rng.uniform(.45, 1.)
    t = np.linspace(0, 1, 9); prof = np.sin(np.pi * t ** .85) ** .8 * w; bow = rng.normal(0, .10) * L * np.sin(np.pi * t)
    mid = np.array([x, y]) + t[:, None] * L * u + bow[:, None] * v
    lit = rng.uniform(.75, 1.25)
    for s, f in ((1, 1.15 * lit), (-1, .80 * lit)):
        d.polygon([tuple(q) for q in np.vstack([mid, (mid + s * prof[:, None] * v)[::-1]])], fill=lin([c * f * k for c in col]) + (255,))
    d.line([tuple(q) for q in mid], fill=lin([c * 1.5 * k for c in col]) + (255,), width=max(1, int(L * .020)))


def spray(dead):
    im = Image.new('RGBA', (M, M), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    todo = []
    ph = rng.random(4) * 6
    edge = lambda q: .36 + .055 * np.sin(3 * q + ph[0]) + .045 * np.sin(5 * q + ph[1]) + .035 * np.sin(11 * q + ph[2])      # no two sides reach as far

    def twig(x, y, a, L, w, depth):
        n = 9
        for i in range(n):
            a += rng.normal(0, .16); x1, y1 = x + np.sin(a) * L / n, y - np.cos(a) * L / n
            if np.hypot(x1 - M / 2, y1 - M / 2) > M * edge(np.arctan2(y1 - M / 2, x1 - M / 2)): return
            todo.append((rng.random() * .4, 'twig', (x, y, x1, y1, w * (1 - .6 * i / n)))); x, y = x1, y1
            if depth and i > 0 and rng.random() < .62: twig(x, y, a + rng.choice([-1, 1]) * rng.uniform(.45, 1.15), L * rng.uniform(.45, .68), w * .6, depth - 1)
            if depth < 2:
                for _ in range(3 if depth == 0 else 1):
                    todo.append((rng.random(), 'leaf', (x + rng.normal(0, 8), y + rng.normal(0, 8), a + rng.choice([-1, 1]) * rng.uniform(.25, 1.5), M * rng.uniform(.030, .052))))

    for k in range(7):
        q = k * 2 * np.pi / 7 + rng.normal(0, .2)
        twig(M / 2 + rng.normal(0, M * .03), M / 2 + rng.normal(0, M * .03), q, M * rng.uniform(.34, .48), M * .0085, 2)
    for z, what, p in sorted(todo, key=lambda r: r[0]):
        k = .42 + .78 * z
        if what == 'twig':
            d.line(p[:4], fill=lin([c * (k + .3) for c in (.16, .125, .09)]) + (255,), width=max(2, int(p[4])))
        elif rng.random() < .80:
            pal = DEAD if rng.random() < dead else GREEN
            leaf(d, *p, pal[rng.integers(len(pal))], k)
    return im


out = np.zeros((N, N, 4), np.float32)
for k, dead in enumerate((.06, .12, .22, .55)):
    im = np.array(spray(dead)).astype(np.float32); a = im[..., 3:] / 255; n = N // 2
    pre = (im[..., :3] * a).reshape(n, S, n, S, 3).mean((1, 3)); al = a.reshape(n, S, n, S, 1).mean((1, 3)); rgb = pre / np.maximum(al, 1e-3)
    fill = np.zeros_like(rgb); ww = np.zeros_like(al)      # bleed colour outwards so mipmaps keep no dark rim
    for s in (1, 3, 9, 30, 90):
        q = np.stack([g(pre[..., c], s) for c in range(3)], -1); qw = g(al[..., 0], s)[..., None]; m = (1 - ww) * np.clip(qw * 50, 0, 1); fill += m * q / np.maximum(qw, 1e-5); ww += m
    i, j = divmod(k, 2)
    out[i * n:i * n + n, j * n:j * n + n] = np.concatenate([np.clip(np.where(al > .5, rgb, fill), 0, 255), al * 255], -1)
    print("cover", round(float(al.mean()), 2))
Image.fromarray(out.astype('uint8'), 'RGBA').save(sys.argv[1], optimize=True)
