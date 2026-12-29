"""Read the reproducible CC0 build's standard sha256sum file."""
from pathlib import Path
import re


def checksums(folder):
    hashes = {}
    for line in Path(__file__).with_name("SHA256SUMS").read_text().splitlines():
        digest, name = line.split()
        match = re.fullmatch(r"(inputs|models)/([\w-]+)\.glb", name)
        if not match or not re.fullmatch("[a-f0-9]{64}", digest):
            raise ValueError("Bad build checksum")
        if match[1] == folder:
            if match[2] in hashes:
                raise ValueError("Duplicate file " + name)
            hashes[match[2]] = digest
    if not hashes:
        raise ValueError("Empty file set")
    return hashes


def provider(name):
    if name in ("derelict-railcar", "wooden-crate"):
        return "tevy:" + name + "-v1"
    if name.startswith("tevy-"):
        return "tevy:" + name[5:]
    return "polyhaven:" + name
