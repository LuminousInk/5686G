"""Mount verified North Corridor art in an isolated export. Never edit zone records."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys
import tempfile

from checksums import checksums, provider

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import world_intake

# These exact native pickups reuse the same checksum-bound CC0 models.
# Keep unrelated consumers of a shared archive path outside the install.
SHARED_SALVAGE = {
    "eden_governor_toolbox": "LS-6903686B3A",
    "eden_governor_board": "LS-CBDF58DC61",
    "trinity_wash_transponder": "LS-CBDF58DC61",
    "tin_wing_siphon_kit": "LS-6903686B3A",
    "tin_wing_rim": "LS-05E05DF8C6",
    "abbott_returns": "LS-9C39454851",
    "rinse_last_sample": "LS-C64C02443B",
}


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def public_models(source):
    for name, digest in checksums("models").items():
        label = provider(name)
        scope = "" if name in ("derelict-railcar", "wooden-crate") else "north:"
        code = "LS-" + hashlib.sha256((scope + label).encode()).hexdigest()[:10].upper()
        yield code, source / (name + ".glb"), label, digest


def bound_models(source, entries, manifest):
    # Load only the specific north-sector components referenced in this build.
    # Unselected variants of a shared tag (including older pumps) stay untouched.
    public = {code: (label, digest) for code, _, label, digest in public_models(source)}
    prefixes = ("waco_bridge_exchange_", "waco_bridge_strip_", "waco_bridge_evac_", "nukees_cotton_", "nukees_pump_",
                "fort_hood_t51_pool_05", "fort_hood_relay_", "fort_hood_triage_", "dealey_payroll_", "dealey_approach_", "dealey_press_", "dealey_handoff_", "stockyards_brass_",
                "comanche_peak_transfer_", "comanche_peak_circuitry_06", "nukees_motor_ad_", "nukees_bike_129",
                "stockyards_counter_06", "stockyards_counter_18", "stockyards_syndicate_",
                "stockyards_clinic_", "paluxy_lookout_", "stockyards_roll_", "stockyards_freight_")
    for path, rows in sorted(entries.items()):
        selected = [r for r in rows if r["instance_id"].startswith(prefixes) or
                    (SHARED_SALVAGE.get(r["instance_id"]) == r["ls_tag"] == Path(path).stem
                     and r["ls_tag"] in public) or
                    (r["instance_id"].startswith("nukees_fuel_pump_row_")
                     and r["ls_tag"] == "LS-5921009A8D")]
        if not selected:
            continue
        if len(rows) != len(selected):
            raise ValueError("Shared model would change another location " + path)
        code = Path(path).stem
        if not re.fullmatch(r"LS-[0-9A-F]{10}", code):
            raise ValueError("Malformed component ID")
        label = manifest["references"][code]["provider_id"]
        expected, digest = public.get(code, (label, None))
        if not digest and not label.startswith("roblox:"):
            raise ValueError("Unexpected model " + code)
        yield code, source / (code + ".glb"), expected, digest


def stage(dest, source, bound=False):
    dest = dest.resolve()
    if (any((d / ".git").exists() for d in (dest, *dest.parents)) or dest == ROOT
            or not (dest / "src/project.godot").is_file()):
        raise ValueError("Use an isolated copy of the game")
    manifest = load(dest / "content/assets/archive_manifest.json")
    entries = {}
    for zone in load(dest / "content/zones/sector_index.json")["sectors"]:
        for row in load(dest / "content/zones" / (zone["id"] + ".json"))["objects"]:
            entries.setdefault(row["mesh_path"], []).append(row)
    models = list(bound_models(source, entries, manifest) if bound else public_models(source))
    target = dest / "src/assets/archive"
    if not target.resolve().is_relative_to(dest):
        raise ValueError("Archive path leaves the export")
    target.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(dir=dest) as cache:
        pending = []
        for code, asset, label, digest in models:
            name = asset.stem
            path = "res://assets/archive/" + code + ".glb"
            rows = entries.get(path, [])
            if not rows or any(manifest["references"][r["ls_tag"]]["provider_id"] != label for r in rows):
                raise ValueError("Wrong slot for " + name)
            ref = manifest["references"][code]
            if ref["provider_id"] != label:
                raise ValueError("Unexpected reference for " + name)
            data = asset.read_bytes()
            if digest and hashlib.sha256(data).hexdigest() != digest:
                raise ValueError("Unexpected bytes for " + name)
            file = target / (code + ".glb")
            if file.is_symlink() or (file.exists() and file.read_bytes() != data):
                raise ValueError("Occupied " + str(file))
            print("Checking", name, flush=True)
            world_intake.check("godot", data, dict(path=path, items=rows), manifest)
            staged = Path(cache) / file.name
            staged.write_bytes(data)
            pending.append((staged, file))
        for staged, file in pending:
            if not file.exists():
                staged.replace(file)
    print("Validated", len(models), "source models")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("export", type=Path)
    parser.add_argument("models", type=Path)
    parser.add_argument("--bound", action="store_true",
                        help="Use supplied, preflighted LS-*.glb components from a local directory")
    args = parser.parse_args()
    stage(args.export, args.models, args.bound)
