"""A late-afternoon Texas sky with real air and real cloud volumes, baked once. numpy, numba, Pillow.
python tools/open_sky.py out.webp width
The map is the upper half of the sky: x is heading, y is elevation from 90 degrees down to -4.
Stored as log2(1+16 v)/5.6 so 8 bits hold the bright edge of a cloud and the blue behind it.
"""
import math, sys, time
import numpy as np
from numba import njit, prange
from PIL import Image

OUT = sys.argv[1]
W = int(sys.argv[2])
# "foul": dust in the air, a low sun and a heavy broken deck. "late": the same hour with less dust, so blue shows through.
# "front": behind a cold front, when the air is clean and the light is steel. Default: a clear dry afternoon.
MOOD = sys.argv[3] if len(sys.argv) > 3 else ""
FOUL = MOOD in ("foul", "late")
H = int(round(W / 360 * 94))
SUN = np.array([-0.68, 0.24, 0.62]) if FOUL else np.array([-0.68, 0.40, 0.62])
SUN /= np.linalg.norm(SUN)
RG, RT = 6360., 6420.
BR = np.array([5.802e-3, 13.558e-3, 33.1e-3])
BM = 3.996e-3 * (17.0 if FOUL else 1.9)    # dusty air
# Dust and smoke swallow blue light first.
BAS = np.array([.35, 1.0, 2.5]) * 4.40e-3 * 5.5 if FOUL else np.array([1., 1., 1.]) * 4.40e-3
BO = np.array([.650e-3, 1.881e-3, .085e-3])
rng = np.random.default_rng(77)


def perlin_worley(n, k, seed):
    r = np.random.default_rng(seed)
    f = np.fft.fftfreq(n) * n
    z, y, x = np.meshgrid(f, f, f, indexing="ij")
    rad = np.sqrt(x * x + y * y + z * z)
    amp = np.where(rad >= k, 1 / np.maximum(rad, 1) ** 2.05, 0) * np.exp(-(rad / (n * .36)) ** 2)
    v = np.fft.ifftn(np.fft.fftn(r.standard_normal((n, n, n))) * amp).real
    v = (v - v.mean()) / v.std()
    return v.astype(np.float32)


@njit(parallel=True, fastmath=True, cache=True)
def worley(n, k, pts):
    out = np.zeros((n, n, n), np.float32)
    for a in prange(n):
        for b in range(n):
            for c in range(n):
                p0, p1, p2 = a / n * k, b / n * k, c / n * k
                i, j, l = int(p0), int(p1), int(p2)
                best = 9.
                for di in range(-1, 2):
                    for dj in range(-1, 2):
                        for dl in range(-1, 2):
                            q = pts[(i + di) % k, (j + dj) % k, (l + dl) % k]
                            d = (i + di + q[0] - p0) ** 2 + (j + dj + q[1] - p1) ** 2 + (l + dl + q[2] - p2) ** 2
                            if d < best:
                                best = d
                out[a, b, c] = 1 - min(1., math.sqrt(best))
    return out


@njit(fastmath=True, cache=True)
def tex(v, x, y, z):
    n = v.shape[0]
    x = (x - math.floor(x)) * n; y = (y - math.floor(y)) * n; z = (z - math.floor(z)) * n
    i, j, k = int(x), int(y), int(z)
    u, w, t = x - i, y - j, z - k
    i %= n; j %= n; k %= n
    a, b, c = (i + 1) % n, (j + 1) % n, (k + 1) % n
    return ((v[i, j, k] * (1 - u) + v[a, j, k] * u) * (1 - w) + (v[i, b, k] * (1 - u) + v[a, b, k] * u) * w) * (1 - t) + \
           ((v[i, j, c] * (1 - u) + v[a, j, c] * u) * (1 - w) + (v[i, b, c] * (1 - u) + v[a, b, c] * u) * w) * t


@njit(fastmath=True, cache=True)
def sphere(h, mu, r):
    """Distance from height h (km above ground) along cos-zenith mu to radius r, or -1."""
    o = RG + h
    d = o * o * (mu * mu - 1) + r * r
    if d < 0:
        return -1.
    return -o * mu + math.sqrt(d)


@njit(fastmath=True, cache=True)
def depth(h, mu):
    """Optical depths (rayleigh, mie, ozone) from h to space."""
    if mu < 0 and (RG + h) ** 2 * (mu * mu - 1) + RG * RG > 0:
        return 1e3, 1e3, 1e3
    L = sphere(h, mu, RT)
    n = 24
    a = b = c = 0.
    for i in range(n):
        s = ((i + .5) / n) ** 2 * L
        ds = L * ((i + 1) ** 2 - i * i) / (n * n)
        y = math.sqrt((RG + h) ** 2 + s * s + 2 * (RG + h) * s * mu) - RG
        a += math.exp(-y / 8.) * ds
        b += math.exp(-y / 1.2) * ds
        c += max(0., 1 - abs(y - 25) / 15) * ds
    return a, b, c


@njit(fastmath=True, cache=True)
def air(dx, dy, dz, sx, sy, sz, far, out, trans):
    """Scattered light along a ray from 2 m up, to `far` km."""
    mu = dy
    L = sphere(.002, mu, RT)
    g = (RG + .002) ** 2 * (mu * mu - 1) + RG * RG
    if mu < 0 and g > 0:
        L = -(RG + .002) * mu - math.sqrt(g)
    L = min(L, far)
    c = dx * sx + dy * sy + dz * sz
    pr = 3 / (16 * math.pi) * (1 + c * c)
    G = .78
    pm = 3 / (8 * math.pi) * (1 - G * G) * (1 + c * c) / ((2 + G * G) * max(1e-4, 1 + G * G - 2 * G * c) ** 1.5)
    n = 40
    od0 = od1 = od2 = 0.
    for k in range(3):
        out[k] = 0
    for i in range(n):
        s = ((i + .5) / n) ** 2 * L
        ds = L * ((i + 1) ** 2 - i * i) / (n * n)
        r = math.sqrt((RG + .002) ** 2 + s * s + 2 * (RG + .002) * s * mu)
        y = r - RG
        ry, my, oy = math.exp(-y / 8.) * ds, math.exp(-y / 1.2) * ds, max(0., 1 - abs(y - 25) / 15) * ds
        od0 += ry * .5; od1 += my * .5; od2 += oy * .5
        smu = ((RG + .002) * sy + s * c) / r
        a, b, o = depth(y, smu)
        up = .5 + .5 * smu
        for k in range(3):
            ext = BR[k] * od0 + (BM + BAS[k]) * od1 + BO[k] * od2
            t = math.exp(-ext - BR[k] * a - (BM + BAS[k]) * b - BO[k] * o)
            # light that bounced more than once: nearly even in direction, and less blue
            ms = math.exp(-ext) * (.0225 + .05 * up) * (1.15 if k == 0 else 1.05 if k == 1 else .96)
            out[k] += (BR[k] * ry * pr + BM * my * pm) * t + (BR[k] * ry + BM * my) * ms
        od0 += ry * .5; od1 += my * .5; od2 += oy * .5
    for k in range(3):
        trans[k] = math.exp(-BR[k] * od0 - (BM + BAS[k]) * od1 - BO[k] * od2)


BASE, TOP = (1.0, 3.9) if FOUL else (1.45, 3.9)
BARE = .245 if FOUL else .46
WIDE = .50 if FOUL else .62


@njit(fastmath=True, cache=True)
def cloud(shape, lumps, bits, x, y, z, h, coarse):
    t = (h - BASE) / (TOP - BASE)
    if t <= 0 or t >= 1:
        return 0.
    # where clouds stand, and how tall each grows
    where = tex(shape, x / 46., .31, z / 46.) * WIDE + tex(shape, x / 17. + .4, .77, z / 17.) * (1 - WIDE)
    grow = where - BARE
    if grow <= 0:
        return 0.
    tall = min(1., .16 + grow * .95)
    if t > tall:
        return 0.
    u = t / tall
    body = min(1., u / .09) * (1 - u ** 2.6)
    puff = tex(lumps, x / 7.5, h / 7.5, z / 7.5) * .62 + tex(lumps, x / 3.1 + .2, h / 3.1, z / 3.1) * .38
    d = min(1., grow * 2.6) * body - (1 - puff) * .92 + .24
    if d <= 0:
        return 0.
    if not coarse:
        e = tex(bits, x / 1.15, h / 1.15, z / 1.15) * .6 + tex(bits, x / .43, h / .43, z / .43) * .4
        wisp = (1 - e) if u > .25 else (1 - e) * .6 + e * .4 * (1 - u * 4)
        d -= wisp * .34 * (1 - min(1., d * 1.4))
        if d <= 0:
            return 0.
    return min(1., d * 2.4) * (.45 + .55 * u)


@njit(fastmath=True, cache=True)
def hg(c, g):
    return (1 - g * g) / (4 * math.pi * max(1e-4, 1 + g * g - 2 * g * c) ** 1.5)


@njit(parallel=True, fastmath=True, cache=True)
def render(W, H, S, shape, lumps, bits, cirrus, sunlit, top, low):
    img = np.zeros((H, W, 3), np.float32)
    sx, sy, sz = S
    for j in prange(H):
        out, tr = np.zeros(3), np.zeros(3)
        mid, mtr = np.zeros(3), np.zeros(3)
        el = math.radians(90 - 94 * (j + .5) / H)
        ce, dy = math.cos(el), math.sin(el)
        seed = (j * 7919 + 13) % 2147483647
        for i in range(W):
            az = 2 * math.pi * (i + .5) / W
            dx, dz = math.sin(az) * ce, -math.cos(az) * ce
            air(dx, dy, dz, sx, sy, sz, 1e5, out, tr)
            c0, c1, c2 = out[0], out[1], out[2]
            c = dx * sx + dy * sy + dz * sz
            if dy > .004:
                # cirrus, 9 km
                s = sphere(.002, dy, RG + 9.)
                x, z = dx * s, dz * s
                a = tex(cirrus, x / 90. + .1, .5, z / 34.) * .6 + tex(cirrus, x / 31., .2, z / 12. + .3) * .4
                a = max(0., a - (.40 if FOUL else .50)) * 2.1 * (.35 + .65 * tex(shape, x / 120., .9, z / 120.))
                a = min(.62, a) * min(1., dy * 9)
                far = math.exp(-s / 130.)
                ph = .55 + 1.9 * hg(c, .55) * 4
                c0 += a * far * (sunlit[0] * ph * .16 - c0 * .55)
                c1 += a * far * (sunlit[1] * ph * .165 - c1 * .45)
                c2 += a * far * (sunlit[2] * ph * .175 - c2 * .30)
                a0 = sphere(.002, dy, RG + BASE)
                a1 = sphere(.002, dy, RG + TOP)
                if a0 < 75:
                    a1 = min(a1, a0 + 26)
                    n = 112
                    ds = (a1 - a0) / n
                    seed = (seed * 48271) % 2147483647
                    s = a0 + ds * (seed / 2147483647.)
                    T, r0, r1, r2, where = 1., 0., 0., 0., 0.
                    weight = 1e-9
                    p1 = .78 * hg(c, .80) + .22 * hg(c, -.22)
                    p2 = .78 * hg(c, .45) + .22 * hg(c, -.10)
                    p3 = .0796
                    skip = 0
                    for m in range(n):
                        x, z = dx * s, dz * s
                        h = math.sqrt((RG + .002) ** 2 + s * s + 2 * (RG + .002) * s * dy) - RG
                        d = cloud(shape, lumps, bits, x + 31., h, z + 12., h, False)
                        if d > .002:
                            tau = 0.
                            step = .05
                            q = .02
                            for l in range(7):
                                hh = h + sy * q
                                tau += cloud(shape, lumps, bits, x + 31. + sx * q, hh, z + 12. + sz * q, hh, l > 3) * step
                                q += step
                                step *= 1.75
                            tau *= 26.
                            u = (h - BASE) / (TOP - BASE)
                            powder = 1 - math.exp(-d * 9.)
                            lit = (p1 * math.exp(-tau) + .52 * p2 * math.exp(-tau * .32) + .36 * p3 * math.exp(-tau * .09)) * (.35 + .65 * powder) * 4 * math.pi * .36
                            amb = .35 + .65 * min(1., u * 2.2)
                            ext = d * 26. * ds
                            t = math.exp(-ext)
                            g = T * (1 - t)
                            r0 += g * (sunlit[0] * lit + top[0] * amb + low[0] * (1 - amb))
                            r1 += g * (sunlit[1] * lit + top[1] * amb + low[1] * (1 - amb))
                            r2 += g * (sunlit[2] * lit + top[2] * amb + low[2] * (1 - amb))
                            where += g * s; weight += g
                            T *= t
                            if T < .004:
                                break
                        s += ds
                    if T < .999:
                        # the air between us and the cloud
                        s = where / weight
                        air(dx, dy, dz, sx, sy, sz, s, mid, mtr)
                        al = 1 - T
                        c0 = c0 * T + r0 * mtr[0] + mid[0] * al
                        c1 = c1 * T + r1 * mtr[1] + mid[1] * al
                        c2 = c2 * T + r2 * mtr[2] + mid[2] * al
            img[j, i, 0] = c0; img[j, i, 1] = c1; img[j, i, 2] = c2
    return img


if __name__ == "__main__":
    t0 = time.time()
    norm = lambda v, s=.19: np.clip(.5 + v * s, 0, 1).astype(np.float32)
    shape = norm(perlin_worley(128, 2, 5), .21)
    w = lambda n, k, s: worley(n, k, np.random.default_rng(s).random((k, k, k, 3)))
    lumps = (w(128, 6, 1) * .58 + w(128, 13, 2) * .28 + w(128, 27, 3) * .14)
    lumps = ((lumps - lumps.min()) / (lumps.max() - lumps.min())).astype(np.float32)
    lumps = np.clip(lumps * .72 + norm(perlin_worley(128, 4, 9), .2) * .28, 0, 1)
    bits = (w(64, 6, 4) * .55 + w(64, 13, 5) * .30 + w(64, 25, 6) * .15)
    bits = ((bits - bits.min()) / (bits.max() - bits.min())).astype(np.float32)
    cirrus = norm(perlin_worley(128, 3, 21), .2)
    a, b, o = depth(2.5, SUN[1])
    sunlit = np.exp(-BR * a - (BM + BAS) * b - BO * o)
    a, b, o = depth(.0, SUN[1])
    ground_sun = np.exp(-BR * a - (BM + BAS) * b - BO * o)
    out, tr = np.zeros(3), np.zeros(3)
    air(0., .98, .2, *SUN, 1e5, out, tr)
    top = out * 1.5
    low = ground_sun * SUN[1] * np.array([.27, .20, .135]) / math.pi * .9 + out * .35
    if FOUL:
        # smoke under the deck: less light comes back up, and what does is brown
        low = low * np.array([.60, .50, .40])
        top = top * np.array([.95, .82, .68])
    print("sun at ground", ground_sun, "zenith", out, f"{time.time()-t0:.0f}s")
    img = render(W, H, SUN, shape, lumps, bits, cirrus, sunlit / math.pi, top, low)
    print("rendered", f"{time.time()-t0:.0f}s", "mean", img[:int(H * 90 / 94)].mean((0, 1)), "max", img.max())
    # a white card facing the sun would read pi times less than the sun's own light: scale so it reads 1
    img = img * math.pi
    if FOUL:
        # Dust takes the blue out and leaves brown, with fire low in the air where the sun is.
        up = (90 - 94 * (np.arange(len(img)) + .5) / len(img))[:, None, None]
        l = (img @ np.array([.25, .55, .20]))[..., None]
        foul = MOOD == "foul"
        low = np.exp(-np.maximum(up, 0) / (9 if foul else 11)) * np.clip(l / .5, 0, 1) ** .8
        high, glow = (([1.13, .97, .76], [1.42, .90, .46]) if foul else ([1.08, .98, .84], [1.40, .90, .48]))
        murk = l * (np.array(high) * (1 - low) + np.array(glow) * low)
        if foul:
            img = (img * .2 + murk * .8) * .72 * np.clip(l / .11, .35, 1.6) ** .45
        else:
            img = (img * .62 + murk * .38) * np.clip(l / .11, .4, 1.5) ** .22
    if MOOD == "front":
        l = (img @ np.array([.25, .55, .20]))[..., None]
        img = (img * .34 + l * np.array([.95, 1.0, 1.07]) * .66) * np.clip(l / .10, .30, 1.3) ** .40 * .80
    np.save(OUT + ".npy", img.astype(np.float16))
    v = np.log2(1 + 16 * np.maximum(img, 0)) / 5.6
    v = v * 255
    Image.fromarray(np.clip(v + .5, 0, 255).astype(np.uint8)).save(OUT, quality=97, method=6)
