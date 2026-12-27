"""Validate every content file, rejecting unknown categories and duplicate keys."""
from hashlib import sha256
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
sectors = read(content / "zones/sector_index.json")["sectors"]
by_id = {row["id"]:row["xz"] for row in sectors}
if len(by_id)!=len(sectors) or any(not (content / f"zones/{key}.json").is_file() for key in by_id):
    raise ValueError("Duplicate or missing sector")
archive = read(content / "assets/archive_manifest.json")
sector_schema = Draft202012Validator(read(ROOT / "tools/schemas/sector.json"))
for path in files:
    relative = path.relative_to(content)
    # File-specific opt-in schemas allow each content lane to validate independently.
    # Roundhouse always retains the original schema and capsule check.
    specific_schema = ROOT / "tools/schemas/content" / relative
    roundhouse = relative.parent == Path("zones") and relative.name.startswith("roundhouse")
    if relative.parent == Path("zones") and path.stem in by_id:
        validator = sector_schema
        data = read(path)
        meta = next(r for r in sectors if r["id"]==path.stem)
        if any(meta[k]!=data[k] for k in ("vehicle_spawn","title")):
            raise ValueError("Travel marker differs from sector")
        keys = [item["id"] for item in data["objects"]]
        if data["id"]!=path.stem or by_id[path.stem]!=data["xz"] or len(keys)!=len(set(keys)):
            raise ValueError(f"Invalid sector index or duplicate object in {relative}")
        for item in data["objects"]:
            ref = archive["references"][item["ls_tag"]]
            if ref["tier"] != item["tier"] or item["archive_key"] not in archive["slots"]:
                raise ValueError(f"Unbound tag {item['id']}")
            if ref["size"] and item["fallback_greybox"]["size"] != ref["size"]:
                raise ValueError(f"Envelope mismatch {item['id']}")
            if item["instance_id"] != path.stem+"_"+item["id"]:
                raise ValueError(f"Ambiguous instance {item['id']}")
    elif specific_schema.is_file() and not roundhouse:
        local_schema = read(specific_schema)
        Draft202012Validator.check_schema(local_schema)
        validator = Draft202012Validator(local_schema)
    else:
        validator = validators.get(str(relative.parent))
    if validator is None:
        raise SystemExit(f"No schema for {relative}")
    zone = read(path)
    validator.validate(zone)
    if relative.as_posix()=="audio/sfx_manifest.json" and zone["status"]=="SYNTHESIZED":
        for cue in zone["assets"]:
            wav = f"beta/sound/{cue['id']}.wav"
            if cue["asset"]["local_path"]!="res://"+wav:
                raise ValueError(f"Wrong project sound path for {cue['id']}")
            payload = (ROOT / "src" / wav).read_bytes()
            if payload[:4]!=b"RIFF" or payload[8:12]!=b"WAVE" or sha256(payload).hexdigest()!=cue["asset"]["sha256"]:
                raise ValueError(f"Invalid synthesized sound or digest for {cue['id']}")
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
        if points[0] == points[-1] or min(p.imag for p in track)<-15:
            raise ValueError(f"{name}: closed loop or running track behind the depot")
        if name in ("main","passing","transfer","sorting","storage"):
            continue
        (x,z),(u,v) = points[:2]
        if abs(math.hypot(x,z)-7.85) > .001 or abs(x*v-z*u) > .001 or x*u+z*v <= x*x+z*z:
            raise ValueError(f"{name}: turntable approaches must leave the rim radially")
    if tracks["main"][0].imag!=90 or tracks["main"][-1]!=90+24j or tracks["passing"][-1]!=90+28j:
        raise ValueError("Expected southwest single and east double outlets")
    for name, parent in [("passing","main"),("storage","main"),("transfer","main"),("sorting","transfer")]:
        start = tracks[name][0]
        line = tracks[parent]
        if not any(abs(abs(b-a)-abs(start-a)-abs(start-b))<1e-5 for a,b in zip(line,line[1:])):
            raise ValueError(f"Disconnected turnout: {name}")
    for lead in ("east_lead", "west_lead"):
        join = tracks[lead][-1]
        main = tracks["main"]
        idx = min(range(len(main)),key=lambda i:abs(main[i]-join))
        if abs(main[idx]-join) > .01 or idx in (0,len(main)-1):
            raise ValueError(f"{lead}: missing connection to mainline")
        tangent = (main[idx+1]-main[idx-1])/(join-tracks[lead][-2])
        if abs(tangent.imag)/abs(tangent) > .06:
            raise ValueError(f"{lead}: abrupt angle into mainline")
    for lane, axis in zip(plan["lanes"], (1,-1,1j)):
        entry, end, pad = [complex(*lane[field]) for field in ("entry","end","pad")]
        if end != 9*axis or abs(entry)<32 or entry/abs(entry) != axis:
            raise ValueError(f"{lane['name']}: expected radial approach from beyond build range")
        local = pad/axis
        if not (10<=local.real<=20 and 1.5<=abs(local.imag)<=4):
            raise ValueError(f"{lane['name']}: turret point outside flank")
    footprints = []
    for x,z,turn,levels,color in plan["stacks"]:
        w,d = (1.22,3.05) if turn else (3.05,1.22)
        if any(abs(x-a)<w+u and abs(z-b)<d+v for a,b,u,v in footprints):
            raise ValueError(f"Overlapping containers at {x},{z}")
        footprints.append((x,z,w,d))
        for name, track in tracks.items():
            if any(abs(q.real-x)<w+1.2 and abs(q.imag-z)<d+1.2 for q in track):
                raise ValueError(f"Container fouls {name} track at {x},{z}")
    for route, offset, cars in plan["consists"]:
        if route not in plan["routes"] or not cars:
            raise ValueError(f"{relative}: invalid freight group on {route}")
        track = tracks[route]
        length = sum(abs(a-b) for a,b in zip(track,track[1:]))
        if offset < 3.45 or offset + CAR_SPACING*(len(cars)-1) + 3.45 > length:
            raise ValueError(f"{route}: freight exceeds usable length")
    print(f"PASS {relative} including radial alignment, rail joins and freight clearance")
