"""Validate every content file, rejecting unknown categories and duplicate keys."""
import json
import math
import sys
from pathlib import Path

from jsonschema import Draft202012Validator

ROOT = Path(__file__).resolve().parents[1]


sys.path.insert(0,str(ROOT / "assets/props"))
from track_plan import CAR_SPACING, path as sample_curve


def unique(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError("Duplicate JSON key")
    return result


def read(path):
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique)


schema = read(ROOT / "tools/schemas/zone.json")
Draft202012Validator.check_schema(schema)
validators = {"zones": Draft202012Validator(schema)}
content = ROOT / "content"
files = sorted(content.rglob("*.json"))
if content / "zones/roundhouse_greybox.json" not in files:
    raise SystemExit("Missing Roundhouse")
for path in files:
    relative = path.relative_to(content)
    # File-specific opt-in schemas allow each content lane to validate independently.
    # Roundhouse always retains the original schema and capsule check.
    specific_schema = ROOT / "tools/schemas/content" / relative
    roundhouse = relative.parent == Path("zones") and relative.name.startswith("roundhouse")
    if specific_schema.is_file() and not roundhouse:
        local_schema = read(specific_schema)
        Draft202012Validator.check_schema(local_schema)
        validator = Draft202012Validator(local_schema)
    else:
        validator = validators.get(str(relative.parent))
    if validator is None:
        raise SystemExit(f"No schema for {relative}")
    zone = read(path)
    validator.validate(zone)
    if not roundhouse:
        print(f"PASS {relative}")
        continue
    if zone["ticket"]["height"] < 2 * zone["ticket"]["radius"]:
        raise SystemExit(f"{relative}: capsule shorter than diameter")
    plan = zone["yard"]
    if any(b-a != plan["pitch"] for a,b in zip(plan["angles"],plan["angles"][1:])):
        raise ValueError(f"{relative}: stall pitch and rail angles differ")
    if plan["rear"] <= plan["front"]:
        raise ValueError(f"{relative}: stalls must extend outward")
    tracks = {}
    for name, points in plan["routes"].items():
        if (len(points)-1) % 3:
            raise ValueError(f"{name}: expected connected cubic Bezier segments")
        track = sample_curve([complex(x,z) for x,z in points])
        tracks[name] = track
        if min(map(abs,track)) < 7.8 or any(a == b for a,b in zip(track,track[1:])):
            raise ValueError(f"{name}: collapsed rail or track crosses the pit")
        if points[0] == points[-1]:
            continue
        (x,z),(u,v) = points[:2]
        if abs(math.hypot(x,z)-7.85) > .001 or abs(x*v-z*u) > .001 or x*u+z*v <= x*x+z*z:
            raise ValueError(f"{name}: turntable approaches must leave the rim radially")
    for lead in ("east_lead", "west_lead"):
        join = tracks[lead][-1]
        main = tracks["main"]
        idx = min(range(len(main)),key=lambda i:abs(main[i]-join))
        if abs(main[idx]-join) > .01 or idx in (0,len(main)-1):
            raise ValueError(f"{lead}: missing connection to mainline")
        tangent = (main[idx+1]-main[idx-1])/(join-tracks[lead][-2])
        if abs(tangent.imag)/abs(tangent) > .06:
            raise ValueError(f"{lead}: abrupt angle into mainline")
    for route, offset, cars in plan["consists"]:
        if route not in plan["routes"] or not cars:
            raise ValueError(f"{relative}: invalid freight group on {route}")
        track = tracks[route]
        length = sum(abs(a-b) for a,b in zip(track,track[1:]))
        if offset < 3.45 or offset + CAR_SPACING*(len(cars)-1) + 3.45 > length:
            raise ValueError(f"{route}: freight exceeds usable length")
    print(f"PASS {relative} including radial alignment, rail joins and freight clearance")
