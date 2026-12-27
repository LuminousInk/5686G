"""Road cuts and rail embankments over the compressed Texas height survey."""
import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates
from scipy.spatial import cKDTree

PADS = [(8, 3308, 42, 34, -7.), (-771, 7538, 31, 34, -4.5),
        (-972, 7363, 25, 54, -7.), (-2614, -5959, 81, 59, -12.5)]


def ease(x, start, end):
    t = np.clip((x-start)/(end-start), 0, 1)
    return t*t*(3-2*t)


def pads(x, z):
    for cx, cz, sx, sz, y in PADS:
        yield np.hypot(np.maximum(abs(x-cx)-sx, 0), np.maximum(abs(z-cz)-sz, 0)), y


def rivers(survey, x, z):
    for rx, rz, y in survey['rivers']:
        dx = x-rx
        channel = rz+42*np.sin(dx*.014)+7*np.sin(dx*.039)
        yield abs(z-channel), abs(dx), y


def profile(raw, points, name, survey):
    # Use distance along the lane rather than point index. The editor's
    # spline bake interval is not uniform through the tighter bends.
    arc = np.r_[0, np.cumsum(np.hypot(*np.diff(points, axis=0).T))]
    station = np.linspace(0, arc[-1], int(arc[-1]/2)+2)
    x, z = (np.interp(station, arc, axis) for axis in points.T)
    h = map_coordinates(raw, [(z+7680)/8, (x+4800)/8], order=1)
    rail = name.startswith('rail')
    h = gaussian_filter1d(h, (38 if rail else 24)/station[1], mode='nearest')
    for d, y in pads(x, z):
        h = y+(h-y)*ease(d, 12, 114)
    for d, dx, y in rivers(survey, x, z):
        h = y+(h-y)*np.maximum(ease(d, 90, 188), ease(dx, 310, 442))

    # Intersect ascending and descending grade envelopes, then split the
    # cut and fill evenly. Retain the undulations between sharp crests.
    limit = station*(.118 if rail else .176)

    def lower(values):
        left = np.minimum.accumulate(values-limit)+limit
        right = np.minimum.accumulate((values+limit)[::-1])[::-1]-limit
        return np.minimum(left, right)

    h = (lower(h)-lower(-h))*.5
    h = gaussian_filter1d(h, 11/station[1], mode='nearest')
    return np.stack((x, z), axis=-1), h


def excavate(survey, old, land, X, Z):
    # Blend the alignments into one bed at junctions. A shallow shoulder
    # grades back to the original craters and exposed strata over 45 m.
    height = np.zeros_like(land)
    weight = np.zeros_like(land)
    distance = np.full_like(land, 100.)
    for name, path in survey['roads'].items():
        points, h = profile(old, np.asarray(path), name, survey)
        x0, z0 = points.min(0)-78
        x1, z1 = points.max(0)+78
        window = (X>=x0) & (X<=x1) & (Z>=z0) & (Z<=z1)
        positions = np.stack((X[window], Z[window]), axis=-1)
        d, i = cKDTree(points).query(positions, distance_upper_bound=76.)
        chosen = d < 76.
        hit = tuple(axis[chosen] for axis in np.where(window))
        w = np.exp(-.5*(d[chosen]/13.2)**2)
        height[hit] += h[i[chosen]]*w
        weight[hit] += w
        distance[hit] = np.minimum(distance[hit], d[chosen])
    target = height/np.maximum(1.e-9, weight)
    target = gaussian_filter(target, .84)
    draw = 1.-ease(distance, 15., 60.)
    draw *= ease(np.maximum(abs(X), abs(Z)), 130., 213.)
    for d, _ in pads(X, Z):
        draw *= ease(d, 0., 18.)
    for d, dx, _ in rivers(survey, X, Z):
        draw *= np.maximum(ease(d, 45., 77.), ease(dx, 315., 440.))
    return land+draw*(target-land)
