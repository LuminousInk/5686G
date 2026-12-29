"""Build or install the northern route from the owner's supplied files only.

A directory input contains exported GLBs with the original names or <id>.glb.
Zip containers are searched by member name without bulk extraction. No asset
is searched online. All unpacked files and build products stay outside Git.
"""

import argparse
import json
from pathlib import Path
import re
import shutil
import sys
import zipfile

from pack_io import ROOT, dependencies, install, run, verify

HERE = Path(__file__).resolve().parent
RECIPE = HERE / "parts.json"
IDENTIFIER = re.compile(r"(?:^([0-9]+)|\(([0-9]+)\))\.glb$", re.IGNORECASE)


def identify(filename: str) -> str | None:
    match = IDENTIFIER.search(Path(filename).name)
    return (match[1] or match[2]) if match else None


def stage(folder: Path, dest: Path) -> None:
    if not folder.is_dir() or folder.is_relative_to(ROOT):
        raise ValueError("Choose an external directory of authorized private exports")
    packs = json.loads(RECIPE.read_text(encoding="utf-8"))["packs"]
    dest.mkdir()
    missing = set(packs)
    # Only read files named by this build. Never copy an archive member path.
    for path in folder.rglob("*.glb"):
        source_id = identify(path.name)
        if source_id in missing:
            target = dest / f"{source_id}.glb"
            shutil.copyfile(path, target)
            verify(target, packs[source_id]["sha256"])
            missing.remove(source_id)
    if missing:
        for path in folder.rglob("*.zip"):
            if not missing:
                break
            with zipfile.ZipFile(path) as bundle:
                for item in bundle.infolist():
                    source_id = identify(item.filename)
                    if source_id not in missing:
                        continue
                    target = dest / f"{source_id}.glb"
                    with bundle.open(item) as part, target.open("wb") as output:
                        shutil.copyfileobj(part, output)
                    verify(target, packs[source_id]["sha256"])
                    missing.remove(source_id)
    if missing:
        raise FileNotFoundError("Missing source IDs: " + ", ".join(sorted(missing)))


def country(folder: Path, output: Path) -> None:
    # Use the same four real modules as the existing country pavement. No
    # city or highway files from the other lane are needed.
    sys.path.insert(0, str(HERE.parent / "south"))
    from prepare_roads import COUNTRY, MODULES, Export, project
    from PIL import Image

    original = Export(folder, COUNTRY)
    atlas = Image.new("RGB", (2048, 1280))
    for index, module in enumerate(MODULES[COUNTRY]):
        atlas.paste(project(original, module, 1024, 640), (1024*(index % 2), 640*(index//2)))
    atlas.save(output)


def compile_pack(source: Path, scratch: Path, godot: str) -> Path:
    models, output = scratch / "original", scratch / "pieces"
    stage(source, models)
    asphalt = scratch / "country.png"
    country(models, asphalt)
    dependencies(HERE, scratch, ["extract.mjs"])
    run(["node", "extract.mjs", str(models), str(output), str(RECIPE)], scratch)
    run([godot, "--headless", "--path", str(ROOT / "src"), "-s", str(HERE / "bake.gd"),
         "--", str(output), str(scratch), str(asphalt)], scratch)
    return scratch / "LoneStarNorth.pck"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Private exports folder or verified LoneStarNorth.pck")
    parser.add_argument("destination", type=Path, help="External LONESTAR_MODELS directory")
    parser.add_argument("--godot", default="godot")
    args = parser.parse_args()
    install(args.source.resolve(strict=True), args.destination.resolve(), args.godot,
            "north/library.gd", compile_pack)
