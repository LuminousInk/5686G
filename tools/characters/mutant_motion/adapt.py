"""Prepare one private reaction after source, native playback and contact checks."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import subprocess

import numpy as np

import calibration
import donor_audit
import reaction
import take_audit
import take_io
from prepare import ENTRIES, read_motion
from source import external, require


def run(args):
    folder = external(args.output)
    require(folder.parent.is_dir() and not folder.exists(), "Supply a new external output folder")
    profile = calibration.load(args.roles, args.calibration)
    key = reaction.KEY
    donor = read_motion(key, external(args.motion).read_bytes())
    donor_errors = donor_audit.check(key, args.motion, args.godot, args.rendered)
    take = reaction.solve(profile, donor)
    data = take_io.encode(profile, donor, take)
    report = take_audit.measure(profile, take, data, args.godot, args.blender, args.rendered)
    print("PRIVATE pose, strain and contacts", json.dumps(report, allow_nan=False))
    take_audit.planted(report)
    digest = sha256(data).hexdigest()
    receipt = {
        "sha256": digest, "action": take.action, "source": profile.target.model.digest,
        "calibration": profile.digest, "donor": key, "raw_motion": ENTRIES[key]["sha256"],
        "decoded_motion": donor.digest, "source_action": reaction.NAME, "hz": take_io.RATE,
        "donor_errors_mm_deg_relative_scale": donor_errors.tolist(),
        "source_seconds": take.source_times.tolist(), "take_ticks": take.key_ticks.tolist(),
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
    cli.add_argument("--motion", type=Path, required=True, help="Prepared chest reaction GLB")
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
