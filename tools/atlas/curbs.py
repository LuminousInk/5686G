"""Find long, clear pavements on the existing city atlas for neighbourhood life."""
from collections import defaultdict
from itertools import pairwise
import json
from math import atan2, dist, floor, hypot
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONTENT = ROOT/"content"/"zones"
# Hand-dressed markets, loading yards and walking approaches get first choice.
SPECIAL = [
    (-117, 3298), (-125, 3367), (-48, 3341), (244, 3347), (335, 3607),
    (-7, -2060), (-592, -1436), (-1423, -6213), (-2606, -5799), (-215, -6527),
    (-925, 7215), (-958, 7241), (-441, 6749),
]


def data(name):
    return json.loads((CONTENT/(name+".json")).read_text())


class Bins:
    def __init__(self, size, points=()):
        self.size = size
        self.bins = defaultdict(list)
        for point in points:
            self.add(point)

    def cell(self, p):
        return floor(p[0]/self.size), floor(p[1]/self.size)

    def add(self, p):
        self.bins[self.cell(p)].append(p)

    def near(self, p, radius):
        x, y = self.cell(p)
        return any(dist(p, r) < radius for i in (x-1, x, x+1) for j in (y-1, y, y+1)
                   for r in self.bins.get((i, j), ()))


def highways():
    roads = Bins(48)
    data_set = data("i35_corridor")
    x0, z0 = data_set["yard_origin"]
    for lane in ("i35", "nw", "se", "sw", "sh130", "access", "chalk", "rail_south", "rail_north"):
        for a, b in pairwise(data_set[lane]):
            n = int(dist(a[:2], b[:2])/3)+1
            for j in range(n+1):
                roads.add((a[0]-x0+(b[0]-a[0])*j/n, a[1]-z0+(b[1]-a[1])*j/n))
    return roads


def positions(atlas, reserved, lanes):
    parcels = Bins(24, (p[:2] for p in atlas["sites"]))
    visited = Bins(192, SPECIAL)
    yards = Bins(36, (p[:2] for p in atlas["sites"]))
    # Quantise only the clearance query. The recorded centre remains on
    # the true survey line, including half-metre intersections.
    crossways = Bins(12)
    for streets in ("roads", "edges"):
        for line in atlas[streets]:
            for a, b in pairwise(zip(line[::2], line[1::2])):
                n = int(dist(a, b)/2)+1
                for j in range(n+1):
                    crossways.add((a[0]+(b[0]-a[0])*j/n, a[1]+(b[1]-a[1])*j/n))
    rows = []
    for kind in ("roads", "edges"):
        for line in atlas[kind]:
            for a, b in pairwise(zip(line[::2], line[1::2])):
                length = dist(a, b)
                if length < 31:
                    continue
                x, z = (a[0]+b[0])*.5, (a[1]+b[1])*.5
                if visited.near((x, z), 168) or reserved.near((x, z), 150) or lanes.near((x, z), 37):
                    continue
                if any(hypot(x-c[0], z-c[1]) < c[2]+23 for c in atlas["impacts"]):
                    continue
                # Test both sides, including two metres behind the stalls.
                for side in (1, -1):
                    dx = side*(b[0]-a[0])/length
                    dz = side*(b[1]-a[1])/length
                    points = ((x+u*dx-v*dz, z+u*dz+v*dx)
                              for u in (-11, -6, 0, 6, 11) for v in (4.2, 7.1))
                    if any(parcels.near(point, 13.75) for point in points):
                        continue
                    rear = (x-16.75*dz, z+16.75*dx)
                    lot = not (yards.near(rear, 22.) or crossways.near(rear, 10.84)
                               or lanes.near(rear, 28.) or reserved.near(rear, 148))
                    rows.append([x, z, round(atan2(-dz, dx), 5), int(kind == "roads"), int(lot)])
                    visited.add((x, z))
                    break
    return rows


if __name__ == "__main__":
    streets = data("city_atlas")
    posts = Bins(200, (s["xz"] for s in data("sector_index")["sectors"]))
    routes = highways()
    result = {k: positions(streets[k], posts, routes) for k in ("dfw", "waco", "austin", "antone")}
    out = ROOT/"src"/"world"/"population"/"curbs.json"
    out.write_text("{\n"+",\n".join('  "'+k+'": [\n    '+',\n    '.join(map(json.dumps, v))+
                                     '\n  ]' for k, v in result.items())+"\n}\n")
    print({k: len(r) for k, r in result.items()})
