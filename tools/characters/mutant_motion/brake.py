"""Prepare a private set of indexed stops from one previously checked equipped stride."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import subprocess

import numpy as np

import brake_plan
import calibration
import contacts
import stride_plan
import stride_solve
import take_audit
from prepare import checked, read_motion
from regions import foot_trace, surface
from rig import SIDES
from source import external, require, skin_points
from stride import dump, record
from take_io import RATE, SUBSTEPS, encode

FORMAT = "mutant-lab-stops-1"


def source_stride(raw, gait_raw, gait, profile, style, hold, donor):
    data = json.loads(checked(raw, style.track, "stride track"))
    require(isinstance(data, dict) and data.get("format") == "mutant-lab-stride-1" and
            data.get("action") == gait.action and data.get("stance") == gait.hold_sha256,
            "Inconsistent gait")
    take, forward = stride_solve.solve(profile, gait, hold, donor)
    require(data.get("forward") == forward.tolist() and isinstance(data.get("take"), dict),
            "Stride playback mismatch")
    key = stride_solve.motion_pin(gait_raw, donor)
    require(sha256(encode(profile, key, take)).hexdigest() == data["take"].get("sha256"),
            "This gait did not create the equipped stride")
    return take, forward


def review(mesh, region, poses, rows, limit):
    """Measure each stop separately. Never treat neighboring windows as adjacent time."""
    selected = []
    reports = []
    longest = 0
    separated = 0
    for row in rows:
        path = stride_solve.displacement(row["forward"])
        require(np.isfinite(path).all() and path[:, 2].min() >= -0.001 and
                path[:, 2].max() <= limit + 0.001, "Stop leaves the reserved route")
        i = row["frame"] * SUBSTEPS
        branch = poses[i:i + len(path)]
        require(len(branch) == len(path), "Stop length")
        selected.append(branch)
        points = np.stack([skin_points(mesh, q) for q in branch]) + path[:, None, :]
        feet = {side: foot_trace(points, region, side, RATE * SUBSTEPS) for side in SIDES}
        for foot in feet.values():
            require(foot["min_y_mm"][0] >= -1 and foot["peak_stance_excursion_mm"] < 1, "Check foot slide")
            require(foot["contact_ranges"] and foot["contact_ranges"][-1][1] == len(path) - 1,
                    "Missing final support")
        require(feet[row["support"]]["contact_ranges"] == [[0, len(path) - 1]], "Lost planted boot")
        reports.append({"entry": row["entry"], "feet": feet})
        longest = max(longest, (len(row["forward"]) - 1) // 2)
        separated += len(path)
    return np.concatenate(selected), {"stops": reports, "poses": separated, "longest_ticks_60hz": longest}


def audit(args, profile, take, packet, rows, limit):
    target = profile.target
    mesh, poses, bakes, display = take_audit.fetch(target.model, packet, args.godot, True,
                                                  args.detail, args.detail_pin)
    region = surface(target.model, mesh, profile.roles)
    report = take_audit.compare(target, take, mesh, poses, bakes, region)
    report["display"] = display
    body, report["playable"] = review(mesh, region, poses[1:-1], rows, limit)
    # The first slot begins in motion. Compare contacts to a checked
    # equipped hold, and discard the artificial concatenated foot timeline.
    active = np.concatenate([body[-1:], body])
    contact = contacts.evaluate(mesh, region, active, RATE * SUBSTEPS, args.blender)
    del contact["feet"]
    report["contact"] = contact
    take_audit.intact(report)
    return report


def run(args):
    folder = external(args.output)
    require(folder.parent.is_dir() and not folder.exists(), "Use a new external output directory")
    raw = checked(external(args.style).read_bytes(), args.style_pin, "brake style")
    style = brake_plan.parse(raw)
    gait_raw = checked(external(args.gait).read_bytes(), style.gait, "gait style")
    gait = stride_plan.parse(gait_raw, braced=args.braced)
    profile = calibration.load(args.roles, args.calibration)
    donor = read_motion(gait.key, external(args.motion).read_bytes())
    hold = external(args.hold).read_bytes()
    original, forward = source_stride(external(args.track).read_bytes(), gait_raw, gait, profile, style, hold, donor)
    take, rows = brake_plan.solve(profile, style, gait, hold, donor, original)
    pin = brake_plan.motion_pin(raw, donor)
    packet = encode(profile, pin, take)
    result = audit(args, profile, take, packet, rows, forward[-1])
    folder.mkdir(mode=0o700)
    payload = record(folder, "take", packet)
    plan = record(folder, "stops", dump({
        "format": FORMAT, "action": gait.action, "stride": style.track, "stance": gait.hold_sha256,
        "take": payload, "rows": rows,
    }))
    record(folder, "report", dump({
        "action": gait.action, "source": profile.target.model.digest, "calibration": profile.digest,
        "style_sha256": args.style_pin, "gait_sha256": style.gait, "stride_sha256": style.track,
        "hold_sha256": gait.hold_sha256, "detail_sha256": args.detail_pin, "donor": gait.key,
        "decoded_motion": donor.digest, "motion": pin, "take_sha256": payload["sha256"],
        "stops_sha256": plan["sha256"], "result": result,
    }))
    print(f"PASS private {gait.action} stops | {len(rows)} windows, "
          f"{result['playable']['poses']} playable poses, {len(result['bake_ticks'])} graphics bakes")
    print("PRIVATE stop index SHA-256", plan["sha256"])


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    for key in ("roles", "calibration", "hold", "motion", "gait", "track", "style", "detail", "output"):
        cli.add_argument("--" + key, type=Path, required=True)
    cli.add_argument("--style-pin", required=True)
    cli.add_argument("--detail-pin", required=True)
    cli.add_argument("--godot", default="godot")
    cli.add_argument("--braced", action="store_true", help="Match a staggered approach and its knee planes")
    cli.add_argument("--blender", default="blender")
    try:
        run(cli.parse_args())
    except (OSError, ValueError, TypeError, KeyError, IndexError, OverflowError,
            np.linalg.LinAlgError, subprocess.SubprocessError) as error:
        cli.exit(1, f"Stop preparation failed. {error}\n")


if __name__ == "__main__":
    main()
