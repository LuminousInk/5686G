"""Check stable anchor identity, provenance and local clearance independently of Godot."""
import json
import math
from pathlib import Path

from jsonschema import Draft202012Validator

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def keys(pairs):
    if len(dict(pairs)) != len(pairs):
        raise ValueError("duplicate JSON key")
    return dict(pairs)


def load(path):
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=keys)


def gap(x, z, start, end):
    dx, dz = end[0]-start[0], end[1]-start[1]
    u = ((x-start[0])*dx + (z-start[1])*dz)/(dx*dx+dz*dz)
    u = min(1., max(0., u))
    return math.hypot(x-start[0]-u*dx, z-start[1]-u*dz)


def check_works(sector):
    schema = load(HERE / "works.schema.json")
    works = load(ROOT / "src/world/eden/works.json")
    Draft202012Validator.check_schema(schema)
    Draft202012Validator(schema).validate(works)
    library = load(HERE.parent / "north/parts.json")["packs"]
    parts = {key: (source, value["node"]) for source, bundle in library.items()
             for key, value in bundle["parts"].items()}
    assert len(parts) == sum(len(bundle["parts"]) for bundle in library.values())
    slots = {row["id"]: row for row in sector["objects"]}
    protection = {"vault25_door_12", "scarlet_16"}
    piers = {"canyon_dam_00", "canyon_dam_06"}
    groups, placements, used = set(), set(), set()
    for group in works:
        name = group["id"]
        assert name not in groups and name not in protection
        groups.add(name)
        assert set(group["requires"]) <= slots.keys()
        if "mount" in group:
            assert group.get("shell") and group["mount"] in group["requires"] and name not in slots
        if name in piers:
            assert set(group["requires"]) == piers
        if name in slots:
            assert name in group["requires"] and slots[name]["collision"] == "static_box"
        for key, model, x, z, y, yaw, pitch, roll in group["items"]:
            label = f"eden_{name}_{key}"
            assert label not in placements and model in parts, label
            assert all(map(math.isfinite, (x, z, y, yaw, pitch, roll))), label
            placements.add(label)
            used.add(parts[model])
            # The interior shell is 19.84 m wide. Test the cap width of both
            # orientations here. The native check also probes the real door.
            if model == "pier":
                assert y >= 16. or abs(x - 15.) - (1.253 if yaw % 180 == 0 else 5.463) >= 9.92
            if model == "top_deck":
                assert y >= 29.5 and abs(z + 51.) < .001
    assert piers | {"collector", "eden_relay_14", "geothermal_15"} <= groups
    assert slots["spring_13"]["collision"] == "none"
    print(f"Eden works: {len(placements)} placements, {len(used)} source nodes, "
          f"{len({src for src, _ in used})} files")


def verify():
    schema = load(HERE / "groves.schema.json")
    forest = load(ROOT / "src/world/eden/groves.json")
    paths = load(HERE / "paths.json")
    src = load(HERE / "sources.json")["models"]
    sector = load(ROOT / "content/zones/eden.json")
    Draft202012Validator.check_schema(schema)
    Draft202012Validator(schema).validate(forest)
    check_works(sector)
    assert sector["xz"] == [-722, 5409] and sector["vehicle_spawn"][::2] == [0, 20]
    anchors = {row["id"]: row for row in sector["objects"] if row["asset_tag"] == "foliage.crimson_banyan"}
    assert set(anchors) == {r[0] for r in forest["sanctuary"]}
    for key, _, x, z, h, *_ in forest["sanctuary"]:
        base = anchors[key]
        assert base["transform"]["pos"] == [x, 0, z]
        assert base["fallback_greybox"]["size"][1] == h
        assert base["instance_id"] == "eden_" + key
    seen, used, points = set(), set(), set()
    segments = [(p, q) for line in paths.values() for p, q in zip(line, line[1:])]
    closest = math.inf
    tall = 0
    for grove, rows in forest.items():
        for key, number, x, z, h, _, sink in rows:
            tag = grove + "_" + key
            assert tag not in seen and (x, z) not in points, tag
            seen.add(tag)
            points.add((x, z))
            assert 0 < sink < h*.11, tag
            used.add(f"{number:02d}")
            tall += h >= 4.5
            if abs(x) < 110 and abs(z) < 60:
                closest = min(closest, min(gap(x, z, a, b) for a, b in segments))
                assert math.hypot(x, z-20) > 6.6, tag
    assert used == set(src)
    assert closest >= 1.8, closest
    print(f"Eden verified {len(seen)} unique stems, {tall} mature trees, {len(anchors)} original anchors, "
          f"{len(src)} sources, minimum trail centre distance {closest:.2f} m")


if __name__ == "__main__":
    verify()
