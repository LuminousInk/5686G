"""Prepare one planted armed motion and privately verify its source, grip and contact."""
import argparse
from pathlib import Path
import subprocess

import numpy as np

import calibration
import contacts
import donor_audit
import guard_solve
import impact_solve
import reaction
import strike
import sweep_solve
import take_audit
import take_io
from prepare import checked, ENTRIES, read_motion
from regions import surface
from source import external, require
from stride import dump, record


def grip(profile, matrices):
    """Check the relative hand transform on the native player, including subframes."""
    model = profile.target.model
    indices = [profile.roles[side + "_hand"] for side in ("r", "l")]
    hands = matrices[:, indices] @ np.linalg.inv(model.bind[indices])
    frames = np.tile(np.eye(4), (len(hands), 2, 1, 1))
    frames[:, :, :3] = hands
    relative = np.linalg.inv(frames[:, 0]) @ frames[:, 1]
    error = float(np.max(np.abs(relative - relative[0])))
    require(error < 0.0002, "Hands changed relative transform")
    return error


def measure(args, profile, take, data):
    target = profile.target
    mesh, native, bakes, display = take_audit.fetch(
        target.model, data, args.godot, args.rendered, args.detail, args.detail_pin)
    region = surface(target.model, mesh, profile.roles)
    report = take_audit.compare(target, take, mesh, native, bakes, region)
    body = native[1:-1]
    if display is not None:
        report["display"] = display
    report["loop"] = take_audit.loop_quality(mesh, body[::take_io.SUBSTEPS])
    report["relative_hand_error"] = grip(profile, body)
    if take.action == "sweep":
        report["carrier"] = sweep_solve.carrier(profile, body).round(9).tolist()
    report["contact"] = contacts.evaluate(mesh, region, body, take_io.SUBSTEPS * take_io.RATE, args.blender)
    take_audit.intact(report)
    take_audit.planted_feet(report)
    return report


def run(args):
    folder = external(args.output)
    require(folder.parent.is_dir() and not folder.exists(), "Supply a new external output folder")
    raw = checked(external(args.style).read_bytes(), args.style_pin, "style")
    require(not (args.braced and args.sweep), "A sweep requires its own calibrated stance")
    if args.sweep or args.guard or args.braced:
        require(args.rendered and args.detail and args.detail_pin, "Check the motion on the detailed display")
    if args.guard:
        solve, source = guard_solve, guard_solve
    else:
        solve, source = (sweep_solve, strike) if args.sweep else (impact_solve, reaction)
    style = solve.parse(raw)
    profile = calibration.load(args.roles, args.calibration)
    donor = read_motion(source.KEY, external(args.motion).read_bytes())
    errors = donor_audit.check(source.KEY, args.motion, args.godot, args.rendered)
    options = {"braced": True} if args.braced else {}
    take = solve.solve(profile, style, external(args.hold).read_bytes(), donor, **options)
    pin = solve.motion_pin(raw, donor, **options)
    data = take_io.encode(profile, pin, take)
    result = measure(args, profile, take, data)
    report = {
        "action": style.action, "source": profile.target.model.digest, "calibration": profile.digest,
        "style_sha256": args.style_pin, "hold_sha256": style.hold_sha256,
        "donor": source.KEY, "donor_action": source.NAME, "raw_motion": ENTRIES[source.KEY]["sha256"],
        "decoded_motion": donor.digest, "donor_errors_mm_deg_relative_scale": errors.tolist(),
        "source_seconds": take.source_times.tolist(), "key_ticks": take.key_ticks.tolist(),
        "motion": pin, "graphical": args.rendered, "result": result,
    }
    if args.braced:
        report["braced"] = True
    folder.mkdir(mode=0o700)
    payload = record(folder, "take", data)
    report["take_sha256"] = payload["sha256"]
    record(folder, "report", dump(report))
    print(f"PASS private {style.action} | {result['poses']} poses, {len(result['bake_ticks'])} graphics bakes")
    print("PRIVATE take SHA-256", payload["sha256"])


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    for key in ("roles", "calibration", "hold", "motion", "style", "output"):
        cli.add_argument("--" + key, type=Path, required=True)
    cli.add_argument("--style-pin", required=True)
    cli.add_argument("--detail", type=Path)
    cli.add_argument("--detail-pin")
    cli.add_argument("--godot", default="godot")
    cli.add_argument("--blender", default="blender")
    cli.add_argument("--rendered", action="store_true")
    cli.add_argument("--braced", action="store_true", help="Plant the feet of a closed, offset hold")
    mode = cli.add_mutually_exclusive_group()
    mode.add_argument("--sweep", action="store_true", help="Use the two-hand cross and measure its carrier")
    mode.add_argument("--guard", action="store_true", help="Fit the periodic torso layer to the equipped hold")
    try:
        run(cli.parse_args())
    except (OSError, ValueError, KeyError, IndexError, TypeError, OverflowError,
            np.linalg.LinAlgError, subprocess.SubprocessError) as error:
        cli.exit(1, f"Impact preparation failed. {error}\n")


if __name__ == "__main__":
    main()
