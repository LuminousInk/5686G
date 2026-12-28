"""Verify the owner archives and isolate the eight original rigs outside Git."""
from argparse import ArgumentParser
from hashlib import sha256
import json
from pathlib import Path
from struct import unpack_from
from tempfile import TemporaryDirectory
from zipfile import BadZipFile, ZipFile

ROOT = Path(__file__).resolve().parents[3]
LAB = ROOT / "src/tests/mutant_lab"
ROSTER = json.loads((LAB / "roster.json").read_bytes())


def digest(path):
    with path.open("rb") as source:
        result = sha256()
        for block in iter(lambda: source.read(1024 * 1024), b""):
            result.update(block)
    return result.hexdigest()


def external(path):
    path = path.resolve()
    if path.is_relative_to(ROOT):
        raise ValueError("Keep the private files outside the checkout")
    return path


def verify(folder):
    """The original models refer to tiles split across two *other* ZIPs."""
    for name, expected in ROSTER["files"].items():
        path = folder / name
        if not path.resolve().is_relative_to(folder) or digest(path) != expected:
            raise ValueError(f"Unexpected source bytes for {name}")
        if path.suffix == ".png":
            with path.open("rb") as image:
                if unpack_from(">II", image.read(24), 16) != (1024, 1024):
                    raise ValueError(f"Expected the original 1K tile for {name}")
    meta = json.loads((folder / "manifest.json").read_bytes())
    for key, row in ROSTER["actors"].items():
        record = next(item for item in meta["models"] if item["id"] == key)
        if (record["name"], record["nation"], record["joints"]) != (row["name"], row["faction"], 20):
            raise ValueError(f"Unexpected owner identity for {key}")
        model = json.loads((folder / f"{key}.gltf").read_bytes())
        if model["buffers"][0]["uri"] != f"{key}.bin" or model["nodes"][0]["name"] != row["root"]:
            raise ValueError(f"Unexpected costume or buffer for {key}")
        if [clip["name"] for clip in model["animations"]] != ["Watch", "March"]:
            raise ValueError(f"Source motion mismatch for {key}")
        if {image["uri"] for image in model["images"]} != {
            name for name in ROSTER["files"] if name.endswith(".png")
        }:
            raise ValueError(f"Texture dependency mismatch for {key}")


def prepare(source, folder):
    source = external(source)
    folder = external(folder)
    if folder == source or folder.is_relative_to(source):
        raise ValueError("Choose a staging directory separate from the input archives")
    for name, expected in ROSTER["archives"].items():
        if digest(source / name) != expected:
            raise ValueError(f"Archive SHA-256 mismatch for {name}")
    if folder.exists():
        verify(folder)  # Never overwrite sources or partially repair another build.
        return
    folder.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=folder.parent) as tmp:
        stage = Path(tmp) / "cast"
        (stage / "textures").mkdir(parents=True)
        for name in ROSTER["archives"]:
            with ZipFile(source / name) as archive:
                for member in sorted(ROSTER["files"].keys() & set(archive.namelist())):
                    path = stage / member
                    if not path.resolve().is_relative_to(stage):
                        raise ValueError(f"Unexpected archive member {member}")
                    with path.open("xb") as output:
                        output.write(archive.read(member))
        verify(stage)
        stage.rename(folder)


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Folder containing PBR Uniforms 01–03.zip")
    parser.add_argument("destination", type=Path, help="Fresh external directory, or a verified prior stage")
    args = parser.parse_args()
    try:
        prepare(args.source, args.destination)
    except (OSError, ValueError, BadZipFile) as error:
        parser.exit(1, f"Cannot stage mutants. {error}\n")
    print(f"Verified {len(ROSTER['archives'])} archives and {len(ROSTER['files'])} members")
    for key, row in ROSTER["actors"].items():
        print(f"{key:16s} {row['triangles']:6d} tris  {row['name']}")
    print(f"Set MUTANT_LAB_DIR to {args.destination.resolve()}")
