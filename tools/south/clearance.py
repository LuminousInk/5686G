"""Check actual Temple inventory footprints against the authored town in metres.

Use the output of inventory.gd. This screens horizontal extents, including
parked vehicles and cast waypoints. Physics tests measure stacked contacts,
terrain clearance, access and movement along the routes in the running game.
"""
import csv
import json
import math
import sys
from itertools import combinations
from pathlib import Path


def box(label, x, z, width, depth, yaw, low, high, member=False):
    angle = math.radians(yaw)
    c, s = math.cos(angle), math.sin(angle)
    corners = [(x+c*i+s*j, z-s*i+c*j)
               for i in (-width/2, width/2) for j in (-depth/2, depth/2)]
    return label, corners, [(c, -s), (s, c)], low, high, member


def town(data, retired):
    for lot in data["lots"]:
        design = data["designs"][lot["design"]]
        depth = design["deep"] * data["bay"]
        x, z = lot["at"]
        a = math.radians(lot["turn"])
        yield box(lot["id"], x-math.sin(a)*depth/2, z-math.cos(a)*depth/2,
                  design["bays"]*data["bay"]+.29, depth+.29, lot["turn"], -1, 7)
    for i, (_, x, z, yaw, tier) in enumerate(data["freight"]):
        yield box(f"Freight {i}", x, z, 6.06, 2.44, yaw, tier*2.58, (tier+1)*2.58, True)
    sizes = {"covered_car": (1.76, 4.3), "barrier": (1.52, .6),
             "barrier_tall": (1.56, .44), "street_lamp": (.24, .24),
             "power_pole": (.24, .24), "utility_box": (.52, .42),
             "hydrant": (.3, .3), "bench": (1.16, .5)}
    for name, group in data["props"].items():
        for x, z, yaw in group:
            if name != "covered_car" or (x, z) not in retired:
                yield box(f"{name} {x} {z}", x, z, *sizes[name], yaw, 0, 2)
    for actor in json.loads(Path("content/story/cast.json").read_text())["people"]:
        for spot in actor["spots"]:
            x, z = spot["at"]
            if x > 90:
                yield box(actor["id"], x, z, .62, .62, 0, -.2, 2.2)


def penetration(a, b, axis):
    ca = [x*axis[0]+z*axis[1] for x, z in a]
    cb = [x*axis[0]+z*axis[1] for x, z in b]
    return min(max(ca), max(cb)) - max(min(ca), min(cb))


def check(path):
    data = json.loads(Path("content/towns/temple.json").read_text())
    entries = {(site, row[1]): row for site, rows in data["worksites"].items() for row in rows}
    fixtures = json.loads(Path("content/story/fixtures.json").read_text())["fixtures"]
    case = next(f for f in fixtures if f["id"] == "medical_case")
    entries["DrugstoreQuest", case["id"]] = [case["drive_piece"], case["id"], *case["at"][::2]]
    retired = {tuple(r[7]) for r in entries.values() if len(r) == 8}
    stacks = {frozenset((key, (key[0], row[6]))) for key, row in entries.items()
              if len(row) >= 7 and isinstance(row[6], str)}
    props = list(town(data, retired))
    with open(path, newline="", encoding="utf-8") as stream:
        for row in csv.DictReader(stream):
            name = row["location"], row["role"]
            spec = entries.pop(name)
            x, y, z, w, h, d, yaw = (float(row[k]) for k in (
                "world_x", "world_y", "world_z", "width_m", "height_m", "depth_m", "yaw_deg"))
            if row["piece"] != spec[0] or math.dist((x, z), spec[2:4]) > .001:
                raise ValueError(f"Stale inventory row {name}")
            props.append(box(name, x, z, w, d, yaw, y, y+h, True))
    if entries:
        raise ValueError(f"Unplaced rows {list(entries)}")
    errors = []
    for (a, p, u, bottom, top, new), (b, q, v, base, cap, other) in combinations(props, 2):
        if not (new or other) or min(top, cap)-max(bottom, base) < .001:
            continue
        if frozenset((a, b)) in stacks:
            continue
        depth = min(penetration(p, q, axis) for axis in u+v)
        if depth > .002:
            errors.append(f"{a} overlaps {b} by {depth:.3f} m")
    if errors:
        raise SystemExit("\n".join(errors))
    print(f"PASS Temple footprints across {len(props)} objects and waypoints")


if __name__ == "__main__":
    check(sys.argv[1])
