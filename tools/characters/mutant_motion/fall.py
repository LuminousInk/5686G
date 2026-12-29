"""Prepare one private terminal body take. Equipment release is a separate check."""
import argparse
import json
from pathlib import Path
import subprocess

import numpy as np

import braced_fall
import calibration
import donor_audit
import fall_audit
from fall_plan import CLIP, KEY, parse
from fall_solve import motion_pin, solve
from prepare import checked, ENTRIES, read_motion
from source import external, require
from stride import dump, record
from take_io import encode


def run(args):
    folder = external(args.output)
    require(folder.parent.is_dir() and not folder.exists(), "Supply a new external output folder")
    raw = checked(external(args.style).read_bytes(), args.style_pin, "style")
    style = parse(raw)
    release, controls = None, None
    require((args.release is None) == (args.release_pin is None), "Pair release path and SHA-256")
    if args.release is not None:
        release = checked(external(args.release).read_bytes(), args.release_pin, "release controls")
        controls = braced_fall.parse(release, style)
    profile = calibration.load(args.roles, args.calibration)
    donor = read_motion(KEY, external(args.motion).read_bytes())
    clothing = fall_audit.fitting(args, profile, style)
    take = solve(profile, style, external(args.hold).read_bytes(), donor, clothing[0], release=controls)
    pin = motion_pin(raw, donor, release=release)
    packet = encode(profile, pin, take)
    errors = donor_audit.check(KEY, args.motion, args.godot, True)
    result = fall_audit.measure(args, profile, style, clothing, take, packet,
                                release_tick=controls.tick if controls else None)
    report = {
        "action": take.action, "source": profile.target.model.digest, "calibration": profile.digest,
        "style_sha256": args.style_pin, "hold_sha256": style.hold_sha256, "kit_sha256": style.kit_sha256,
        "detail_sha256": style.detail_sha256, "stream_sha256": style.stream_sha256,
        "donor": KEY, "donor_action": CLIP, "raw_motion": ENTRIES[KEY]["sha256"],
        "decoded_motion": donor.digest, "donor_errors_mm_deg_relative_scale": errors.tolist(),
        "source_seconds": take.source_times.tolist(), "nearest_ticks": take.key_ticks.tolist(),
        "motion": pin, "result": result,
    }
    if controls is not None:
        report.update(release_sha256=args.release_pin, release_tick=controls.tick, yaw=controls.yaw)
    # No prepared take is published until all independent checks have passed.
    folder.mkdir(mode=0o700)
    report["take_sha256"] = record(folder, "take", packet)["sha256"]
    record(folder, "report", dump(report))
    print("PRIVATE support", json.dumps(result["support"], allow_nan=False))
    print(f"PASS private body fall | {result['poses']} poses, {len(result['bake_ticks'])} graphics bakes")
    print("PRIVATE take SHA-256", report["take_sha256"])


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    for key in ("roles", "calibration", "hold", "motion", "style", "settings", "stream", "detail", "output"):
        cli.add_argument("--" + key, type=Path, required=True)
    cli.add_argument("--style-pin", required=True)
    cli.add_argument("--release", type=Path, help="Private controls for a braced stance and turned fall")
    cli.add_argument("--release-pin", help="SHA-256 of the private release controls")
    cli.add_argument("--godot", default="godot")
    cli.add_argument("--blender", default="blender")
    cli.add_argument("--workers", default=1, type=int, choices=range(1, 5))
    try:
        run(cli.parse_args())
    except (OSError, ValueError, KeyError, IndexError, TypeError, OverflowError,
            np.linalg.LinAlgError, subprocess.SubprocessError) as error:
        cli.exit(1, f"Fall preparation failed. {error}\n")


if __name__ == "__main__":
    main()
