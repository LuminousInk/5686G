"""Offline joins for the private road recipe and the two placement manifests."""

import argparse
from collections import Counter
import json
import math
from pathlib import Path
import re

from jsonschema import Draft202012Validator

HERE = Path(__file__).resolve().parent
WORLD = HERE.parents[1] / "src/world"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def keys(pairs):
    data = dict(pairs)
    require(len(data) == len(pairs), "Duplicate JSON key")
    return data


def load(path):
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=keys)


def recipe():
    parts = {}
    for source, pack in load(HERE / "parts.json")["packs"].items():
        require(source.isdigit() and re.fullmatch("[a-f0-9]{64}", pack["sha256"]), source)
        require(pack["grade"] in {"A", "A-HOLD", "B"}, source)
        for key, spec in pack["parts"].items():
            require(key not in parts and re.fullmatch("[a-z][a-z0-9_]*", key), key)
            require(spec.get("collision", "surface") in {"surface", "hull", "none"}, key)
            indices = [spec["node"], *spec.get("omit", [])]
            require(len(indices) == len(set(indices)) and
                    all(isinstance(n, int) and n >= 0 for n in indices), key)
            parts[key] = source
    return parts


def roads(stops, parts):
    schema = load(HERE / "stops.schema.json")
    Draft202012Validator.check_schema(schema)
    Draft202012Validator(schema).validate(stops)
    sites, poses, placements = set(), set(), {}
    for stop in stops:
        name = stop["id"]
        require(name not in sites, f"Repeated location {name}")
        sites.add(name)
        origin = stop["items"][0][2:4]
        for item in stop["items"]:
            key = name + "_" + item[0]
            require(key not in placements and item[1] in parts, f"Duplicate or unbound {key}")
            require(all(map(math.isfinite, item[2:])), key)
            pose = tuple(item[1:])
            require(pose not in poses, f"Coincident copy of {key}")
            # The first part owns streaming. Keep the whole stop close enough
            # to be live on arrival from either end, even on the long spans.
            require(math.dist(origin, item[2:4]) < min(500, stop["reach"] - 65),
                    f"Split the outlying placement {key} into its own stop")
            poses.add(pose)
            placements[key] = item
    return placements


def check(strict=False):
    stops = load(WORLD / "north/stops.json")
    parts = recipe()
    rows = roads(stops, parts)
    for name, walk in load(HERE / "walks.json").items():
        require(walk["part"] in rows and len(walk["points"]) > 1, name)
        for point in walk["points"]:
            require(len(point) == 2 and all(map(math.isfinite, point)), name)
            require(-2500 <= point[0] <= 2500 and 9300 < point[1] < 14000, name)
    used = Counter(row[1] for row in rows.values())
    for corridor in ("chalk", "trinity"):
        prefix = f"grid_{corridor}_"
        segments = [item for name, item in rows.items() if name.startswith(prefix)]
        require(len(segments) == 11 and all(t[1].startswith("tower") for t in segments), prefix)
        require({t[0] for t in segments} == {f"span_{n:02d}" for n in range(1, 12)}, prefix)
    print(f"North road: {len(stops)} streaming groups, {len(rows)} placements, "
          f"{len(used)} parts from {len({parts[name] for name in used})} files")
    works = load(WORLD / "eden/works.json")
    used.update(row[1] for group in works for row in group["items"])
    require(used.keys() <= parts.keys(), "Unbound Eden placement")
    unused = sorted(parts.keys() - used.keys())
    if strict:
        require(not unused, "Remove unused selections from the production pack: " + str(unused))
    print(f"Shared pack: {len(used)} used parts, {len(unused)} preview-only parts")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--strict", action="store_true", help="Reject unused preview selections")
    check(cli.parse_args().strict)
