"""Surface controls from the finished height field, including road cuts."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter


def neighbor(h, x, z):
    # Boundary pixels lie under the DEM transition outside the playing area.
    return np.roll(h, shift=(-z, -x), axis=(0, 1))


def runoff(downhill):
    # Each cell drains to its steepest lower neighbor. Use the incoming
    # edge counts to visit upstream cells before contributing downstream.
    size = downhill.size
    indices = downhill.ravel()
    valid = np.flatnonzero(indices >= 0)
    inflow = np.bincount(indices[valid], minlength=size)
    flow = np.ones(size, np.float32)
    active = valid[inflow[valid] == 0]
    while len(active):
        sinks = indices[active]
        np.add.at(flow, sinks, flow[active])
        np.add.at(inflow, sinks, -1)
        active = np.unique(sinks[(inflow[sinks] == 0) & (indices[sinks] >= 0)])
    return flow.reshape(downhill.shape)


def write_field(path, h):
    # R encodes the fraction of visible sky lost to nearby hills. G is
    # catchment area, and B distinguishes convex ridges from talus fans.
    indices = np.arange(h.size, dtype=np.int32).reshape(h.shape)
    downhill = np.full(h.shape, -1, np.int32)
    slope = np.zeros_like(h)
    horizon = np.zeros_like(h)
    for dx, dz in [(0,1),(1,1),(1,0),(1,-1),(0,-1),(-1,-1),(-1,0),(-1,1)]:
        rise = np.zeros_like(h)
        step = float(np.hypot(dx,dz)*8.)
        for n in (1, 2, 4, 7, 12, 19, 30):
            gradient = (neighbor(h, dx*n, dz*n)-h)/(step*n)
            rise = np.maximum(rise, gradient)
            if n == 1:
                takes = -gradient > slope
                downhill[takes] = neighbor(indices, dx, dz)[takes]
                slope = np.maximum(slope, -gradient)
        horizon += rise/np.sqrt(1+rise*rise)
    downhill[[0,-1],:] = -1
    downhill[:,[0,-1]] = -1
    flow = runoff(downhill)
    cut = (h-gaussian_filter(h, 1.65))*.32+(h-gaussian_filter(h, 5.2))*.061
    catchment = gaussian_filter(np.log(flow)*.24, .52)
    field = np.stack((horizon/4.8, catchment, .5+.5*np.tanh(cut)), axis=-1)
    Image.fromarray(np.rint(np.clip(field, 0., 1.)*255).astype('uint8')).save(path)
