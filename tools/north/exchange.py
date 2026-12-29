"""Carry the previously checked Iron Exchange bindings between private builds."""

import argparse
from pathlib import Path
import re
import tempfile
import zipfile

from pack_io import ROOT, verify

NAME = "LoneStarIron.zip"
SHA256 = "003504cee8763eb445dfeabf8ff8aa077067141f2bf7505fd6bcb97db6f8dbec"
TAG = re.compile(r"LS-[0-9A-F]{10}\.glb")


def bundle(staged: Path, output: Path) -> None:
    """Pack exactly the original 83 components after --bound and the native audit."""
    output = output.resolve()
    if output.is_relative_to(ROOT) or not output.is_dir():
        raise ValueError("Choose a downloads folder outside the checkout")
    with tempfile.TemporaryDirectory(dir=output) as work:
        path = Path(work) / NAME
        with zipfile.ZipFile(path, "x") as archive:
            for component in sorted(staged.glob("LS-*.glb")):
                item = zipfile.ZipInfo(component.name)
                item.create_system = 3
                item.external_attr = 0o600 << 16
                archive.writestr(item, component.read_bytes())
        verify(path, SHA256)
        target = output / NAME
        if target.exists():
            verify(target, SHA256)
        else:
            path.rename(target)


def unpack(folder: Path, dest: Path) -> None:
    path = folder / NAME
    if not path.exists():
        return
    verify(path, SHA256)
    dest.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(path) as archive:
        for item in archive.infolist():
            if not TAG.fullmatch(item.filename):
                raise ValueError("Unexpected Iron Exchange member")
            target = dest / item.filename
            data = archive.read(item)
            if target.is_symlink() or (target.exists() and target.read_bytes() != data):
                raise ValueError("Occupied archive slot " + target.name)
            if not target.exists():
                target.write_bytes(data)
    print("Included the 83 verified Iron Exchange models")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path, help="Already audited src/assets/archive directory")
    parser.add_argument("output", type=Path, help="External downloads directory")
    args = parser.parse_args()
    bundle(args.archive, args.output)
