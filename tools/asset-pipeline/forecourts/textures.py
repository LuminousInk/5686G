"""Configure only the private pack's generated texture sidecars between imports."""
import argparse
import json
from pathlib import Path
import re

# Godot 4.6 extracts 170 images from this pinned set of 89 GLBs.
EXPECTED = 170


def configure(project: Path, check: bool) -> None:
    base = project.resolve(strict=True)
    pack = base / "archive" / "forecourts"
    if pack.resolve(strict=True) != pack or not (base / "project.godot").is_file():
        raise ValueError("Expected an imported private project")
    index = json.loads((pack / "index.json").read_text(encoding="utf8"))
    pins = json.loads(Path(__file__).with_name("models.json").read_text(encoding="utf8"))
    if {k: v["s"] for k, v in index.items()} != pins:
        raise ValueError("Wrong pack revision")
    edits = {}
    images = [p for p in pack.iterdir() if p.suffix in {".jpg", ".png"}]
    if len(images) != EXPECTED:
        raise ValueError(f"Expected {EXPECTED} extracted images, found {len(images)}. Run the first import.")
    for image in images:
        sidecar = image.with_name(image.name + ".import")
        role, _, number = image.stem.rpartition("_")
        if image.is_symlink() or sidecar.is_symlink() or role not in pins or not number.isdecimal():
            raise ValueError(f"Unexpected image path {image.name}")
        data = sidecar.read_text(encoding="utf8")
        source = f'source_file="res://archive/forecourts/{image.name}"'
        if source not in data.splitlines() or 'importer="texture"' not in data or 'mipmaps/generate=true' not in data:
            raise ValueError(f"Unexpected texture import settings for {image.name}")
        modes = re.findall(r"^compress/mode=(\d+)$", data, re.M)
        if check:
            if modes != ["2"] or '"vram_texture": true' not in data:
                raise ValueError(f"Run the second Godot import for {image.name}")
        elif modes == ["0"]:
            edits[sidecar] = data.replace("compress/mode=0", "compress/mode=2")
        elif modes != ["2"]:
            raise ValueError(f"Custom compression setting for {image.name}")
    # Validate all files first. Atomic replacement preserves other links and
    # a second run leaves already configured sidecars alone.
    for path, text in edits.items():
        tmp = path.with_name(path.name + ".tmp")
        with tmp.open("x", encoding="utf8") as handle:
            handle.write(text)
        tmp.replace(path)
    print(f"Forecourt textures={len(images)} changed={len(edits)} verified={check}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", required=True, type=Path)
    parser.add_argument("--check", action="store_true", help="Verify the result after reimport")
    args = parser.parse_args()
    try:
        configure(args.project, args.check)
    except (KeyError, ValueError, OSError) as exc:
        parser.error(str(exc))
