"""Bundle a tested x64 export and its notices outside the repository."""
from pathlib import Path
import argparse
import hashlib
import os
import tempfile
import zipfile

HERE = Path(__file__).resolve().parent


def archive_entries(root, target, here=HERE):
    build = root / "build" / target
    notices = root / "notices"
    program = "LoneStar.exe" if target == "Windows" else "LoneStar.x86_64"
    libraries = sorted(build.glob("*.dll" if target == "Windows" else "*.so"))
    if len(libraries) != 2:
        raise ValueError("Missing extension libraries")
    name = "Lone-Star-" + target
    entries = [(f, name + "/" + f.name)
               for f in [build / program, build / "LoneStar.pck", *libraries, here / "START-HERE.txt"]]
    for license in ["godot-COPYRIGHT.txt", "godot-LICENSE.txt", "Nunito-OFL.txt"]:
        entries.append((notices / license, name + "/Notices/" + license))
    addons = here.parents[1] / "src/addons"
    for f in sorted(addons.rglob("*LICENSE*")):
        if f.is_file():
            entries.append((f, name + "/Notices/" + "-".join(f.relative_to(addons).parts)))
    if len({path for _, path in entries}) != len(entries):
        raise ValueError("Duplicate archive inventory names")
    for f, path in entries:
        if f.is_symlink() or not f.is_file():
            raise ValueError("Missing or non-regular archive member: " + path)
    return entries


def verify_archive(path, entries):
    expected = [name for _, name in entries]
    with zipfile.ZipFile(path) as archive:
        if archive.namelist() != expected:
            raise ValueError("Archive member inventory differs from the planned release")
        bad = archive.testzip()
        if bad:
            raise ValueError("CRC failure: " + bad)


def sha256_file(path):
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for data in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(data)
    return digest.hexdigest()


def pack(root, target, here=HERE):
    if target not in {"Linux", "Windows"}:
        raise ValueError("Unknown release target")
    root = root.resolve()
    if root.is_relative_to(here.parents[1].resolve()):
        raise ValueError("Do not put binaries in git")
    dest = root / ("Lone-Star-" + target + ".zip")
    if dest.exists() or dest.is_symlink():
        raise FileExistsError("Use a fresh release archive destination; prior output is untouched")
    entries = archive_entries(root, target, here)
    # Same filesystem, uniquely attributable temporary directory. A hard link
    # publishes the already verified complete file atomically, without replacing
    # any output that appeared after preflight. Unsupported filesystems fail closed.
    with tempfile.TemporaryDirectory(prefix=".lone-star-pack-", dir=root) as scratch:
        pending = Path(scratch) / dest.name
        with zipfile.ZipFile(pending, "w", zipfile.ZIP_DEFLATED, compresslevel=5) as archive:
            for f, path in entries:
                archive.write(f, path)
        verify_archive(pending, entries)
        size = pending.stat().st_size
        digest = sha256_file(pending)
        os.link(pending, dest)
    return dest, size, digest


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("root", type=Path, help="Parent of build/{Linux,Windows} and notices/")
    parser.add_argument("target", choices=["Linux", "Windows"])
    args = parser.parse_args()
    try:
        dest, size, digest = pack(args.root, args.target)
    except (ValueError, OSError, zipfile.BadZipFile) as error:
        raise SystemExit(str(error)) from error
    print(dest, size, digest)


if __name__ == "__main__":
    main()
