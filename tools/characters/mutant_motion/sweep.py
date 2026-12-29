"""Fit a two-hand sweep to a private arsenal exported by Godot 4.6."""
import argparse
from hashlib import sha256
import json
from pathlib import Path

import numpy as np

from prepare import checked, ENTRIES
from source import external, require
from stride import dump, record
from strike import KEY
from sweep_edge import HZ, fit, read
from take_audit import intact, planted_feet

FORMAT = "mutant-lab-sweeps-1"


def reference(path, pin):
    data = json.loads(checked(external(path).read_bytes(), pin, path.name))
    require(isinstance(data, dict), "Expected a JSON object")
    return data, {"path": str(path), "sha256": pin}


def playback(folder, pin):
    report, proof = reference(folder / "report.json", pin)
    take, payload = reference(folder / "take.json", report["take_sha256"])
    require(take["action"] == report["action"] == "sweep" and report["graphical"] is True and
            report["decoded_motion"] == ENTRIES[KEY]["decoded_sha256"] and
            all(report[k] == take[k] for k in ("source", "calibration", "motion")), "Wrong sweep")
    result = report["result"]
    intact(result)
    planted_feet(result)
    require(result["poses"] == len(result["carrier"]) and result["contact"]["hz"] == HZ and
            result["display"]["bakes"] > 0 and result["relative_hand_error"] < 0.0002, "Incomplete proof")
    return proof, payload, report["hold_sha256"], np.asarray(result["carrier"], dtype=float)


def run(args):
    folder = external(args.output)
    require(folder.parent.is_dir() and not folder.exists(), "Supply a new external output folder")
    arsenal, ref = reference(external(args.arsenal), args.arsenal_pin)
    require(arsenal["format"] == "mutant-lab-arsenal-1" and 2 <= len(arsenal["loadouts"]) <= 8, "Arsenal")
    proof, payload, stance, path = playback(external(args.sweep), args.report_pin)
    inputs = external(args.inputs)
    rows = []
    cache = {}
    pins = set()
    for i, slot in enumerate(arsenal["loadouts"]):
        loadout = slot["ref"]["sha256"]
        require(loadout not in pins, "Duplicate loadout")
        pins.add(loadout)
        raw = external(inputs / f"item-{i}.bin").read_bytes()
        surface = read(raw, loadout, stance)
        if surface.digest not in cache:
            cache[surface.digest] = fit(surface, path, args.depth)
        rows.append(dict(loadout=loadout, surface=surface.digest, **cache[surface.digest]))
    plan = dump(dict(format=FORMAT, arsenal=ref, stance=stance, take=payload, report=proof, rows=rows))
    folder.mkdir(mode=0o700)
    record(folder, "sweeps", plan)
    print(f"PASS equipped sweep inputs | {len(rows)} wearers, {len(cache)} surfaces, {len(path)} poses")
    print("PRIVATE sweep index SHA-256", sha256(plan).hexdigest())


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    for key in ("arsenal", "sweep", "inputs", "output"):
        cli.add_argument("--" + key, type=Path, required=True)
    cli.add_argument("--arsenal-pin", required=True)
    cli.add_argument("--report-pin", required=True)
    cli.add_argument("--depth", type=float, required=True, help="Station offset in metres on visual +Z")
    try:
        run(cli.parse_args())
    except (OSError, ValueError, KeyError, IndexError, TypeError, OverflowError, np.linalg.LinAlgError) as error:
        cli.exit(1, f"Sweep fit failed. {error}\n")


if __name__ == "__main__":
    main()
