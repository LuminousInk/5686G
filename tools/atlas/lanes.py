"""Pack the existing Texas survey as nearest street segments for Terrain3D.

Run from any directory with Python, NumPy and Pillow after changing city_atlas.
Each texel stores two clipped endpoints in tenths of a metre relative to
its centre. Sorting the endpoints keeps a bit for arterial vs local paving.
"""
import json
from pathlib import Path
import re

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SIDE = 1024
STRIDE = 1017


def trace(plane, origin, cell_size, network):
    # Bake the closest segment to each sample. A wide road wins when its
    # edge would extend farther than an overlapping narrow lane.
    score = np.full(plane.shape[:2], 30., dtype=float)
    for kind, width in [('edges', 3.45), ('roads', 5.25)]:
        for lane in network[kind]:
            points = np.reshape(lane, (-1, 2))
            for a, b in zip(points, points[1:]):
                delta = b - a
                length = np.linalg.norm(delta)
                if length < .4:
                    continue
                direction = delta / length
                reach = width + 5.5
                start = 3 + (np.minimum(a, b) - origin - reach) / cell_size
                end = 3 + (np.maximum(a, b) - origin + reach) / cell_size
                x0, y0 = np.clip(np.floor(start).astype(int), 3, SIDE - 3)
                x1, y1 = np.clip(np.ceil(end).astype(int) + 1, 3, SIDE - 3)
                if x0 >= x1 or y0 >= y1:
                    continue
                y, x = np.mgrid[y0:y1, x0:x1]
                p = (np.stack((x, y), -1) - 3) * cell_size + origin
                t = np.clip((p - a) @ direction, 0., length)
                offset = a + t[...,None] * direction - p
                rank = np.linalg.norm(offset, axis=-1) - width
                keep = (rank < 5.5) & (rank < score[y, x])
                if not keep.any():
                    continue
                x, y, t = x[keep], y[keep], t[keep]
                centre = offset[keep]
                # Six metres to either side includes all interpolation
                # neighbours without losing the true stop at a dead end.
                near = centre - np.minimum(6., t[:,None]) * direction
                far = centre + np.minimum(6., length - t[:,None]) * direction
                packet = np.concatenate((near, far), axis=-1)
                packet = np.clip(128. + np.rint(10. * packet), 1, 255).astype(np.uint8)
                ax, az, bx, bz = packet.T
                order = (ax < bx) | ((ax == bx) & (az < bz))
                reverse = order != (kind == 'roads')
                packet[reverse] = packet[reverse][:, [2,3,0,1]]
                plane[y,x] = packet
                score[y,x] = rank[keep]


def build():
    road_data = json.loads((ROOT/'content/zones/city_atlas.json').read_text())
    plan = (ROOT/'src/world/cities/plan.gd').read_text()
    bounds = re.findall(r'"(\w+)":Rect2\(([^)]+)\)', plan)
    if len(bounds) != 4:
        raise ValueError('Expected the four quadrants of the city map')
    atlas = np.zeros((2*SIDE, 2*SIDE, 4), dtype=np.uint8)
    for index, (name, box) in enumerate(bounds):
        origin, span = np.array(list(map(float, box.split(',')))).reshape(2, 2)
        y, x = np.multiply(divmod(index, 2), SIDE)
        trace(atlas[y:y+SIDE, x:x+SIDE], origin, span / STRIDE, road_data[name])
    Image.fromarray(atlas).save(ROOT/'src/world/cities/lanes.png', compress_level=9)


if __name__ == '__main__':
    build()
