"""Stage separate offline asset ZIPs or loose files without modifying the game."""

import hashlib
import json
from pathlib import Path
import shutil
import stat
import struct
import tempfile
import zipfile

from PIL import Image

CACHE = Path(__file__).resolve().parents[1] / ".cache/v0"
LIMIT = 2 * 1024**3


def inventory(path):
    record = {"bytes": path.stat().st_size}
    with path.open("rb") as stream:
        record["sha256"] = hashlib.file_digest(stream, "sha256").hexdigest()
    suffix = path.suffix.lower()
    if suffix in (".png", ".jpg", ".jpeg", ".webp"):
        with Image.open(path) as image:
            record["size"] = image.size
            record["channels"] = image.mode
            if max(image.size) > 2048:
                raise ValueError(f"Exceeds 2K: {path.name}")
            image.verify()
    if suffix == ".glb":
        with path.open("rb") as stream:
            magic, version, length, count, kind = struct.unpack("<4sIII4s", stream.read(20))
            if (magic, version, length, kind) != (b"glTF", 2, record["bytes"], b"JSON"):
                raise ValueError(f"Invalid GLB: {path.name}")
            doc = json.loads(stream.read(count))
        triangles = 0
        for mesh in doc["meshes"]:
            for primitive in mesh["primitives"]:
                if primitive.get("mode", 4) != 4:
                    raise ValueError("Expected a triangle list")
                index = primitive.get("indices", primitive["attributes"]["POSITION"])
                elements = doc["accessors"][index]["count"]
                if elements % 3:
                    raise ValueError("Incomplete triangle")
                triangles += elements // 3
        record["mesh_triangles"] = triangles
    return record


def stage(inputs):
    """Keep each batch separate. Review provenance and validators before promotion."""
    CACHE.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=CACHE) as scratch:
        root = Path(scratch) / "files"
        root.mkdir()
        total = 0
        for source in inputs:
            if source.suffix.lower() != ".zip":
                total += source.stat().st_size
                if total > LIMIT:
                    raise ValueError("Batch exceeds 2 GiB")
                with source.open("rb") as src, (root / source.name).open("xb") as out:
                    shutil.copyfileobj(src, out)
                continue
            with zipfile.ZipFile(source) as archive:
                for item in archive.infolist():
                    name = Path(item.filename.replace("\\", "/"))
                    if name.is_absolute() or ".." in name.parts or stat.S_ISLNK(item.external_attr >> 16):
                        raise ValueError(f"Unsafe member: {item.filename}")
                    if item.is_dir():
                        continue
                    total += item.file_size
                    if total > LIMIT:
                        raise ValueError("Batch exceeds 2 GiB")
                    target = root / name
                    target.parent.mkdir(parents=True, exist_ok=True)
                    with archive.open(item) as src, target.open("xb") as out:
                        shutil.copyfileobj(src, out)
        files = {str(p.relative_to(root)): inventory(p) for p in sorted(root.rglob("*")) if p.is_file()}
        if not files:
            raise ValueError("No files to stage")
        report = json.dumps(files, indent=2) + "\n"
        key = hashlib.sha256(report.encode()).hexdigest()
        (Path(scratch) / "inventory.json").write_text(report)
        batch = CACHE / key
        if not batch.exists():
            Path(scratch).rename(batch)
        print(f"Staged {len(files)} files for review in {batch}")
    return batch / "files"


def verify_relay(archive):
    """Pin the GitHub ZIP and validate its decoded assets against Dot's source receipt."""
    with archive.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != (
            "e936960b5f9adfb09b1e4c2be94ce986ee4b6b2723cd416cc1a4076af480eaf5"
        ):
            raise ValueError("Expected GitHub Actions artifact 17931523415")
    root = stage([archive])
    expected = json.loads(Path(__file__).with_name("v0_relay_receipt.json").read_text())
    index = json.loads((root.parent / "inventory.json").read_text())
    for material in expected["materials"]:
        roles = {m["role"] for m in material["maps"]}
        if roles != {"Diffuse", "nor_gl", "arm", "Displacement"} or material["license"] != "CC0-1.0":
            raise ValueError(material["asset"])
        for m in material["maps"]:
            file = m["file"]
            entry = index[file]
            if entry["sha256"] != m["sha256"] or entry["size"] != [2048, 2048]:
                raise ValueError(file)
            with Image.open(root / file) as image:
                rgb = image.convert("RGB")
                lo, hi = rgb.getextrema()[1]
                if m["role"] == "arm" and lo == hi:
                    raise ValueError("Uniform roughness")
                if m["role"] == "Diffuse":
                    clamped = rgb.point(lambda v: max(40, min(v, 240)))
                    with Image.open(root / m["clamped_copy"]["file"]) as copy:
                        if copy.convert("RGB").tobytes() != clamped.tobytes():
                            raise ValueError("Albedo clamp mismatch")
    bench = expected["bench"]
    for item in bench["source_files"]:
        if index[bench["asset"] + "/" + item["path"]]["sha256"] != item["sha256"]:
            raise ValueError(item["path"])
    glb = index[bench["asset"] + "/" + bench["glb"]]
    if glb["sha256"] != bench["sha256"] or glb["mesh_triangles"] != 630:
        raise ValueError("Bench does not match relay")
    print("Verified three CC0 sets and 630-triangle bench", root)
