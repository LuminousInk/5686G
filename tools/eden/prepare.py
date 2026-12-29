"""Build or install the optional CC0 tree pack, always outside the checkout."""

import argparse
import json
from pathlib import Path
import sys
import zipfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "north"))
from pack_io import ROOT, dependencies, install, run, verify

SOURCES = HERE / "sources.json"


def compile_pack(source: Path, scratch: Path, godot: str) -> Path:
    spec = json.loads(SOURCES.read_text(encoding="utf-8"))
    verify(source, spec["archive_sha256"])
    original, reduced = scratch / "original", scratch / "reduced"
    original.mkdir()
    with zipfile.ZipFile(source) as archive:
        for item in spec["models"].values():
            name = item["file"]
            target = original / name
            target.write_bytes(archive.read(f"3D_deciduous_trees_pack/models/{name}"))
            verify(target, item["sha256"])
    dependencies(HERE, scratch, ["reduce.mjs", "canopy.mjs"])
    run(["node", "reduce.mjs", str(original), str(reduced), str(SOURCES)], scratch)
    run([godot, "--headless", "--path", str(ROOT / "src"), "-s", str(HERE / "bake.gd"),
         "--", str(reduced), str(scratch), str(SOURCES)], scratch)
    return scratch / "LoneStarEden.pck"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Creator ZIP or verified LoneStarEden.pck")
    parser.add_argument("destination", type=Path, help="External LONESTAR_MODELS directory")
    parser.add_argument("--godot", default="godot")
    args = parser.parse_args()
    install(args.source.resolve(strict=True), args.destination.resolve(), args.godot,
            "eden/hollow.gd", compile_pack)
