"""Stage the owner's two world packs and CC0 salvage in a fresh local copy."""

import argparse
import os
import re
from pathlib import Path
import shutil
import subprocess
import tempfile

import exchange
from pack_io import ROOT, digest, install, run, verify

PRIOR_PICKUPS = {
    "LS-6903686B3A.glb": "metal_toolbox.glb",
    "LS-CBDF58DC61.glb": "circuit_board.glb",
    "LS-05E05DF8C6.glb": "old_tyre.glb",
}
PICKUPS = {**PRIOR_PICKUPS,
    "LS-9C39454851.glb": "wooden-crate.glb",
    "LS-C64C02443B.glb": "plastic_bottle_gallon.glb",
}


def assemble(source: Path, target: Path) -> Path:
    """Handle ordinary PCKs or numbered pieces without relying on a shell."""
    name = "LoneStarNorth.pck"
    full = source / name
    if full.is_file():
        return full
    pieces = sorted(source.glob(name + ".[0-9][0-9][0-9]"))
    if not pieces:
        raise FileNotFoundError(f"Missing {name} or its numbered pieces")
    result = target / name
    with result.open("xb") as out:
        for number, piece in enumerate(pieces, start=1):
            if piece.name != f"{name}.{number:03d}":
                raise ValueError(f"Missing {name}.{number:03d}")
            with piece.open("rb") as src:
                shutil.copyfileobj(src, out, 1024 * 1024)
    return result


def pickups(source: Path, dest: Path, inspection: bool = True) -> None:
    # Reuse the exact models verified by the existing Iron Exchange recipe.
    sums = (ROOT / "tools/waco_exchange/SHA256SUMS").read_text().splitlines()
    checks = {name: sha for sha, name in (line.split() for line in sums if line.strip() and not line.startswith("#"))}
    dest.mkdir(parents=True, exist_ok=True)
    for tag, model in (PICKUPS if inspection else PRIOR_PICKUPS).items():
        expected = checks["models/" + model]
        out = dest / tag
        if not out.is_file():
            shutil.copyfile(source / tag, out)
        verify(out, expected)


def stage(folder: Path, output: Path, godot: str) -> None:
    folder, output = folder.resolve(strict=True), output.resolve()
    if not folder.is_dir() or folder.is_relative_to(ROOT):
        raise ValueError("Use the downloaded private files outside the checkout")
    if output.exists() or output.is_relative_to(ROOT) or output.is_relative_to(folder):
        raise ValueError("Choose a new destination outside the checkout and the downloads")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as work:
        temp = Path(work)
        game = temp / "game"
        models = game / "models"
        north = assemble(folder, temp)
        # Match the runtime's exact three-generation whitelist without duplicating pins.
        loader_path = ROOT / "src/world/north/library.gd"
        versions = dict(re.findall(r'const (DIGEST|BUILD02_DIGEST|LEGACY_DIGEST) := "([a-f0-9]{64})"', loader_path.read_text()))
        if set(versions) != {"DIGEST", "BUILD02_DIGEST", "LEGACY_DIGEST"} or len(set(versions.values())) != 3:
            raise ValueError("Invalid North pack version whitelist")
        north_digest = digest(north)
        if north_digest not in versions.values():
            raise ValueError(f"Unexpected content in {north.name} ({north_digest})")
        old_digests = (versions["BUILD02_DIGEST"], versions["LEGACY_DIGEST"])
        for source, loader in ((north, "north/library.gd"), (folder / "LoneStarEden.pck", "eden/hollow.gd")):
            if not source.is_file():
                raise FileNotFoundError(source)
            # Both inputs here are complete native packs. The shared installer
            # validates against this checkout and never rebuilds an unknown file.
            install(source, models, godot, loader, None, old_digests if source == north else ())
        shutil.copytree(ROOT / "src", game / "src", ignore=shutil.ignore_patterns(".godot", "*.tmp"))
        shutil.copytree(ROOT / "content", game / "content")
        exchange.unpack(folder, game / "src/assets/archive")
        pickups(folder, game / "src/assets/archive", north_digest == versions["DIGEST"])
        run([godot, "--headless", "--path", "src", "--import"], game)
        game.rename(output)
    print("Private game ready:", output)
    print("Set LONESTAR_MODELS to", output / "models")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("files", type=Path, help="Folder with both packs and the matching salvage assets")
    parser.add_argument("destination", type=Path, help="New folder outside this checkout")
    parser.add_argument("--godot", default="godot", help="Godot 4.6.3 executable on PATH or absolute path")
    parser.add_argument("--play", action="store_true", help="Open the normal game after a successful import")
    args = parser.parse_args()
    output = args.destination.resolve()
    stage(args.files, output, args.godot)
    if args.play:
        env = dict(os.environ, LONESTAR_MODELS=str(output / "models"))
        subprocess.run([args.godot, "--path", str(output / "src")], env=env, check=True)


if __name__ == "__main__":
    main()
