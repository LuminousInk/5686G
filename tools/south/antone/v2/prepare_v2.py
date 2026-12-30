#!/usr/bin/env python3
"""Reproduce South v2 privately without selecting or changing the live v1 pack."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
PINS = {
    "prepare.py": "52155cd2b202b6d042ea9c32ef99477d8ae413d4",
    "source.py": "533af8e618d8a457b889a6ec72664e11c15e122d",
    "sheets.py": "c2de2a448f509443c0e5eaad7997d329cc47bd3d",
    "pieces.py": "79c23521f68edaf4f5044327d9da537d4cd28acc",
    "sources.csv": "84039972cba3f56a6b638ab0aab83be7b08d8679",
}
EXPECTED_SHA256 = "ed306468956c8ba369f960d1ad5e200b2afc548080406647fabccaa83884d9ee"
EXPECTED_BYTES = 248846949
OUTPUT = "LoneStarSanAntonio-v2-verified.zip"


def digest_blob(data):
    return hashlib.sha1(f"blob {len(data)}\0".encode("ascii") + data).hexdigest()


def private_path(path):
    path = path.resolve()
    if path == REPO or REPO in path.parents or path in REPO.parents:
        raise ValueError("Use a standalone private directory outside the repository.")
    return path


def build(source, destination):
    source = private_path(source)
    destination = private_path(destination)
    if not source.is_dir():
        raise ValueError("The owner source directory must exist.")
    if source == destination or source in destination.parents or destination in source.parents:
        raise ValueError("Source and destination must be separate private directories.")
    destination.mkdir(parents=True, exist_ok=True)
    output = destination / OUTPUT
    if output.exists() or output.is_symlink():
        raise FileExistsError("The verified v2 output already exists; refusing overwrite.")
    with tempfile.TemporaryDirectory(prefix="antone-v2-", dir=destination) as directory:
        stage = Path(directory)
        for name, pin in PINS.items():
            parent = HERE if name in ("pieces.py", "sources.csv") else HERE.parent
            data = (parent / name).read_bytes()
            if digest_blob(data) != pin:
                raise ValueError(f"Source tooling revision changed: {name}")
            (stage / name).write_bytes(data)
        # Never reuse an unverified texture cache, install packages, or obtain inputs.
        subprocess.run([sys.executable, "-B", str(stage / "prepare.py"),
                        str(source), str(stage)], cwd=stage, check=True)
        generated = stage / "LoneStarSanAntonio.zip"
        with generated.open("rb") as stream:
            checksum = hashlib.file_digest(stream, "sha256").hexdigest()
        if generated.stat().st_size != EXPECTED_BYTES or checksum != EXPECTED_SHA256:
            raise ValueError("This build does not match the known exact v2 archive.")
        with ZipFile(generated) as archive:
            book = json.loads(archive.read("book.json"))
            if (book["version"], len(book["sources"]), len(book["models"]),
                    book["layers"], len(archive.namelist())) != (3, 47, 323, 462, 834):
                raise ValueError("Unexpected v2 archive inventory.")
            if archive.testzip() is not None:
                raise ValueError("Archive CRC verification failed.")
        # Atomic, no-overwrite publication to this private destination only.
        # The distinct filename is intentionally not a live runtime mount name.
        os.link(generated, output)
    print("Verified private South v2 archive:", output.name, checksum)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Authorized owner export directory")
    parser.add_argument("destination", type=Path, help="Separate private output directory")
    args = parser.parse_args()
    build(args.source, args.destination)
