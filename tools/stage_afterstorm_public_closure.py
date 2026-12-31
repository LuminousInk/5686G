"""Stage only the exact public raw originals omitted from an owner desktop PCK.

Use on a disposable owner-first-watch desktop project stage, after writing its
actual export preset and before Godot export. Never write into the repository.
"""
import argparse
import configparser
import hashlib
import json
from pathlib import Path
import tempfile
import zipfile

MANIFESTS = {
    "afterstorm/current_service_asset_pins.json": "5a879110c3a4c4e328f135fc929cc1757bd1c18b",
    "afterstorm/audio/current_grid_effects.json": "216fcf2d95971f9e874950424a3ed6068ef8f796",
}
MEMBERS = (
    "afterstorm/audio/grid_breaker_1.ogg",
    "afterstorm/audio/grid_breaker_2.ogg",
    "afterstorm/audio/grid_breaker_3.ogg",
    "afterstorm/audio/grid_relay_1.ogg",
    "afterstorm/audio/grid_relay_2.ogg",
    "afterstorm/audio/grid_toggle_1.ogg",
    "afterstorm/audio/grid_toggle_2.ogg",
    "afterstorm/weather/outflow.png",
    "afterstorm/workshop/alloy_base.png",
    "afterstorm/workshop/alloy_normal.png",
    "afterstorm/workshop/alloy_orm.png",
    "afterstorm/workshop/arrester.gltf",
    "afterstorm/workshop/bell.gltf",
    "afterstorm/workshop/breaker.gltf",
    "afterstorm/workshop/plates.png",
    "afterstorm/workshop/semaphore.gltf",
    "afterstorm/workshop/whistle.gltf",
)
DIRECT = (
    "afterstorm/workshop/arrester.bin",
    "afterstorm/workshop/bell.bin",
    "afterstorm/workshop/breaker.bin",
    "afterstorm/workshop/semaphore.bin",
    "afterstorm/workshop/whistle.bin",
)
PACK_PATH = "afterstorm/public_source_closure.bin"
PACK_BYTES = 24270156
PACK_SHA256 = "81a85afdd3b46fd10e50f5920b01cc102e21b2e1684d780fe8cb36d8c3371097"
SOURCE_COMMIT = "73a0bcfeb1a81918ac922349561c7493d3c4f55e"
DESKTOP = {"Linux", "Windows Desktop", "macOS"}


def require(ok, why):
    if not ok:
        raise ValueError(why)


def blob_sha1(raw):
    return hashlib.sha1(("blob %d\0" % len(raw)).encode() + raw).hexdigest()


def beneath(root, rel):
    path = root / rel
    require(path.resolve().is_relative_to(root), "stage path escaped: " + rel)
    return path


def owner_desktop_preset(root, preset_name):
    cfg = configparser.ConfigParser(interpolation=None)
    cfg.read(beneath(root, "export_presets.cfg"), encoding="utf-8")
    matches = [
        cfg[key] for key in cfg.sections()
        if key.startswith("preset.") and not key.endswith(".options")
        and json.loads(cfg[key].get("name", '""')) == preset_name
    ]
    require(len(matches) == 1, "select one actual owner desktop export preset")
    preset = matches[0]
    platform = json.loads(preset.get("platform", '""'))
    features = {x.strip() for x in json.loads(preset.get("custom_features", '""')).split(",")}
    includes = {x.strip() for x in json.loads(preset.get("include_filter", '""')).split(",")}
    require(platform in DESKTOP and "owner_first_watch" in features, "not owner-first-watch desktop")
    require("*.bin" in includes or PACK_PATH in includes, "owner preset must include the exact public closure .bin")


def source_pins(root):
    expected = set(MEMBERS) | set(DIRECT)
    pins = {}
    for manifest, want in MANIFESTS.items():
        raw = beneath(root, manifest).read_bytes()
        require(blob_sha1(raw) == want, "original public manifest mismatch: " + manifest)
        doc = json.loads(raw)
        require(doc.get("source_commit") == SOURCE_COMMIT, "unexpected public source commit")
        for res, row in doc["resources"].items():
            require(res.startswith("res://"), "unexpected public resource format")
            name = res[6:]
            require(name in expected and name not in pins, "unexpected or duplicate public source path")
            raw = beneath(root, name).read_bytes()
            require(len(raw) == row["bytes"] and blob_sha1(raw) == row["git_blob"], "original public source mismatch: " + name)
            pins[name] = row
    require(set(pins) == expected and len(pins) == 22, "incomplete original public source closure")
    require(sum(pins[name]["bytes"] for name in MEMBERS) == 24267718, "unexpected raw closure payload size")
    return pins


def build(stage, preset_name):
    root = Path(stage).resolve()
    repo = Path(__file__).resolve().parents[1]
    require(not root.is_relative_to(repo), "use a disposable owner project stage outside the repository")
    require(beneath(root, "project.godot").is_file(), "stage is not a Godot project")
    owner_desktop_preset(root, preset_name)
    source_pins(root)
    path = beneath(root, PACK_PATH)
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, prefix=".public-source-", suffix=".tmp", delete=False) as f:
        tmp = Path(f.name)
    try:
        with zipfile.ZipFile(tmp, "w", compression=zipfile.ZIP_STORED, allowZip64=False) as archive:
            for name in sorted(MEMBERS):
                info = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
                info.compress_type = zipfile.ZIP_STORED
                info.create_system = 3
                info.external_attr = 0o100644 << 16
                archive.writestr(info, beneath(root, name).read_bytes())
        require(tmp.stat().st_size == PACK_BYTES, "public closure archive length differs")
        require(hashlib.sha256(tmp.read_bytes()).hexdigest() == PACK_SHA256, "public closure archive digest differs")
        tmp.replace(path)
    finally:
        tmp.unlink(missing_ok=True)
    return path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", type=Path)
    parser.add_argument("--preset", required=True, help="existing owner-first-watch desktop export preset name")
    args = parser.parse_args()
    result = build(args.stage, args.preset)
    print(f"Exact public owner desktop source closure: {len(MEMBERS)} entries, {PACK_BYTES} bytes, SHA256 {PACK_SHA256}")
    print(result)


if __name__ == "__main__":
    main()
