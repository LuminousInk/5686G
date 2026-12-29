"""Prepare a private stationary take after source, native playback and contact checks."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import subprocess

import numpy as np

import calibration
import donor_audit
import idle
import reaction
import strike
import take_audit
import take_io
from prepare import ENTRIES, read_motion
from source import external, require


def prepare_take(args, profile):
    if args.action == "idle":
        require(args.style and args.arms, "Idle requires both --style and --arms")
        settings = external(args.style).read_bytes()
        idle.style_settings(settings, profile)
        body = read_motion(idle.BODY, external(args.motion).read_bytes())
        arms = read_motion(idle.ARMS, external(args.arms).read_bytes())
        errors = {}
        for key, motion in ((idle.BODY, args.motion), (idle.ARMS, args.arms)):
            errors[key] = donor_audit.check(key, motion, args.godot, args.rendered).tolist()
        take = idle.solve(profile, body, arms, settings)
        details = {
            "layers": take.layers, "style_sha256": sha256(settings).hexdigest(),
            "donor_errors_mm_deg_relative_scale": errors, "motion": take.digest,
        }
        return take, take_io.encode(profile, take.digest, take), details
    require(not args.arms, "Only idle takes a second donor")
    adapter = strike if args.action == "strike" else reaction
    require((args.style is not None) == (adapter is strike), "Supply --style for a strike only")
    key = adapter.KEY
    style = (external(args.style).read_bytes(),) if args.style else ()
    donor = read_motion(key, external(args.motion).read_bytes())
    donor_errors = donor_audit.check(key, args.motion, args.godot, args.rendered)
    take = adapter.solve(profile, donor, *style)
    details = {
        "donor": key, "raw_motion": ENTRIES[key]["sha256"], "decoded_motion": donor.digest,
        "source_action": adapter.NAME, "donor_errors_mm_deg_relative_scale": donor_errors.tolist(),
        "source_seconds": take.source_times.tolist(), "take_ticks": take.key_ticks.tolist(),
    }
    if style:
        details["style_sha256"] = sha256(style[0]).hexdigest()
    return take, take_io.encode(profile, donor.digest, take), details


def run(args):
    folder = external(args.output)
    require(folder.parent.is_dir() and not folder.exists(), "Supply a new external output folder")
    profile = calibration.load(args.roles, args.calibration)
    take, data, details = prepare_take(args, profile)
    report = take_audit.measure(profile, take, data, args.godot, args.blender, args.rendered,
                                args.detail, args.detail_pin)
    print("PRIVATE pose, strain and contacts", json.dumps(report, allow_nan=False))
    take_audit.planted(report)
    digest = sha256(data).hexdigest()
    receipt = {
        "sha256": digest, "action": take.action, "source": profile.target.model.digest,
        "calibration": profile.digest, "hz": take_io.RATE, **details,
        "graphical": args.rendered, "result": report,
    }
    summary = json.dumps(receipt, indent=2, allow_nan=False)
    # Only accepted takes leave temporary scratch. The source files stay read-only.
    folder.mkdir(mode=0o700)
    with (folder / "report.json").open("x", encoding="utf8") as output:
        output.write(summary + "\n")
    with (folder / "take.json").open("xb") as output:
        output.write(data)
    print(f"PASS private {take.action} | {report['poses']} poses, {report['weighted_samples']} "
          f"weighted samples, {len(report['bake_ticks'])} graphics bakes")
    print("PRIVATE take SHA-256", digest)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--roles", type=Path, required=True)
    cli.add_argument("--calibration", type=Path, required=True)
    cli.add_argument("--action", choices=("hurt", "idle", "strike"), default="hurt")
    cli.add_argument("--motion", type=Path, required=True, help="Verified main motion GLB")
    cli.add_argument("--arms", type=Path, help="Prepared Mesh2Motion idle GLB")
    cli.add_argument("--style", type=Path, help="Private settings for idle or strike")
    cli.add_argument("--detail", type=Path, help="Optional private display plan")
    cli.add_argument("--detail-pin", help="Required SHA-256 of the display plan when provided")
    cli.add_argument("--output", type=Path, required=True, help="New external private directory")
    cli.add_argument("--godot", default="godot")
    cli.add_argument("--blender", default="blender")
    cli.add_argument("--rendered", action="store_true")
    try:
        run(cli.parse_args())
    except (OSError, ValueError, TypeError, KeyError, IndexError, OverflowError, np.linalg.LinAlgError,
            subprocess.SubprocessError) as error:
        cli.exit(1, f"Adaptation failed. {error}\n")


if __name__ == "__main__":
    main()
