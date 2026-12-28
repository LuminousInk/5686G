"""Prepare a level-ground movement track and privately verify the weighted ride and gait."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import subprocess

import numpy as np

import calibration
import donor_audit
import stride_plan
import stride_solve
import take_audit
import take_io
from prepare import checked, ENTRIES, read_motion
from source import external, require


def dump(data):
    return (json.dumps(data, indent=2, allow_nan=False) + "\n").encode()


def record(folder, stem, raw):
    path = folder / (stem + ".json")
    digest = sha256(raw).hexdigest()
    with path.open("xb") as output:
        output.write(raw)
    with path.with_suffix(".sha256").open("x", encoding="ascii") as output:
        output.write(digest + "\n")
    return {"path": str(path), "sha256": digest}


def run(args):
    folder = external(args.output)
    require(folder.parent.is_dir() and not folder.exists(), "Supply a new external output folder")
    raw = checked(external(args.style).read_bytes(), args.style_pin, "style")
    style = stride_plan.parse(raw, braced=args.braced)
    hold = external(args.hold).read_bytes()
    profile = calibration.load(args.roles, args.calibration)
    donor = read_motion(style.key, external(args.motion).read_bytes())
    pin = stride_solve.motion_pin(raw, donor)
    take, forward = stride_solve.solve(profile, style, hold, donor)
    data = take_io.encode(profile, pin, take)
    errors = donor_audit.check(style.key, args.motion, args.godot, args.rendered)
    path = stride_solve.displacement(forward)
    results = take_audit.measure(profile, take, data, args.godot, args.blender,
                                 args.rendered, args.detail, args.detail_pin, path)
    print("PRIVATE ride and gait", json.dumps(results, allow_nan=False))
    take_audit.intact(results)
    events = stride_solve.footfalls(results, style)
    receipt = {
        "action": style.action, "source": profile.target.model.digest, "calibration": profile.digest,
        "style_sha256": args.style_pin, "hold_sha256": style.hold_sha256,
        "donor": style.key, "donor_action": ENTRIES[style.key]["action"],
        "raw_motion": ENTRIES[style.key]["sha256"], "decoded_motion": donor.digest,
        "source_seconds": take.source_times.tolist(), "motion": pin,
        "donor_errors_mm_deg_relative_scale": errors.tolist(),
        "forward_m": float(forward[-1]), "footfalls": events, "event_hz": results["contact"]["hz"],
        "graphical": args.rendered, "result": results,
    }
    if args.braced:
        receipt["braced"] = True
    folder.mkdir(mode=0o700)
    payload = record(folder, "take", data)
    track = record(folder, "track", dump({
        "format": "mutant-lab-stride-1", "action": style.action, "stance": style.hold_sha256,
        "take": payload, "forward": forward.tolist(),
    }))
    receipt.update(take_sha256=payload["sha256"], track_sha256=track["sha256"])
    record(folder, "report", dump(receipt))
    print(f"PASS private {style.action} | {results['poses']} poses, {len(events)} steps, "
          f"{len(results['bake_ticks'])} graphics bakes")
    print("PRIVATE track SHA-256", track["sha256"])


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--roles", type=Path, required=True)
    cli.add_argument("--calibration", type=Path, required=True)
    cli.add_argument("--hold", type=Path, required=True, help="Equipped hold take")
    cli.add_argument("--motion", type=Path, required=True, help="Verified donor GLB")
    cli.add_argument("--style", type=Path, required=True, help="External fitted walking or rushing settings")
    cli.add_argument("--style-pin", required=True)
    cli.add_argument("--detail", type=Path)
    cli.add_argument("--detail-pin")
    cli.add_argument("--output", type=Path, required=True, help="New external private directory")
    cli.add_argument("--godot", default="godot")
    cli.add_argument("--blender", default="blender")
    cli.add_argument("--braced", action="store_true", help="Keep one leading foot and the closed firing pose")
    cli.add_argument("--rendered", action="store_true")
    try:
        run(cli.parse_args())
    except (OSError, ValueError, KeyError, IndexError, TypeError, OverflowError,
            np.linalg.LinAlgError, subprocess.SubprocessError) as error:
        cli.exit(1, f"Stride preparation failed. {error}\n")


if __name__ == "__main__":
    main()
