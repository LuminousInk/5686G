"""Build an isolated, self-contained Godot 4.6 friend playtest project."""
import argparse
import ctypes
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent


def stage_into(dest, windows=None, photos=None):
    """Build and verify a project in an unpublished directory."""
    shutil.copytree(ROOT/"src",dest,ignore=shutil.ignore_patterns(".godot","tests","*.tmp"))
    if windows:
        shutil.copytree(windows,dest/"addons",dirs_exist_ok=True)
    shutil.copytree(ROOT/"content",dest/"content")
    # ContentPath.file() uses .txt for packaged dialogue books at every depth.
    # Preflight the entire unpublished tree before renaming any source copy.
    aliases = [(f, f.with_suffix(".txt"))
               for f in sorted((dest/"content").rglob("*.dialogue")) if f.is_file()]
    for _, alias in aliases:
        if alias.exists() or alias.is_symlink():
            raise FileExistsError(f"Dialogue alias already exists: {alias.relative_to(dest)}")
    for original, alias in aliases:
        publish_no_replace(original, alias)
    profiles = []
    for i, (name,platform) in enumerate([("Linux","Linux"),("Windows","Windows Desktop")]):
        profiles.append(f'''[preset.{i}]
name="{name}"
platform="{platform}"
runnable=true
export_filter="all_resources"
include_filter="*.json,*.bin,*.txt"
exclude_filter="*.psd,*.blend,addons/proton_scatter/presets/*"
export_path=""
script_export_mode=2

[preset.{i}.options]
binary_format/architecture="x86_64"
binary_format/embed_pck=false
debug/export_console_wrapper=0
application/modify_resources=false
''')
    (dest/"export_presets.cfg").write_text("\n".join(profiles))
    photos=photos or ROOT/"artifacts/visuals"
    for name in ["capitol","walk","mission","stockyards","dealey","yard_overview"]:
        src = ROOT/"artifacts/phase3/yard_overview.png" if name=="yard_overview" else photos/(name+".png")
        if name=="yard_overview" and not src.exists():
            src = photos/"yard_overview.png"
        if not src.exists():
            continue
        with Image.open(src) as pic:
            pic.convert("RGB").resize((1280,720),Image.Resampling.LANCZOS).save(dest/"beta"/(name+".jpg"),quality=91)
    subprocess.run([sys.executable,str(HERE/"foley.py"),str(dest)],check=True)

    # Packaging may add data and platform libraries but never replace runtime code.
    def runtime_files(folder):
        return {p.relative_to(folder) for p in folder.rglob("*")
                if p.suffix in {".gd", ".tscn"} or p.name == "project.godot"
                if not {".godot", "tests"}.intersection(p.relative_to(folder).parts)}

    
    source = ROOT / "src"
    tracked = runtime_files(source)
    changed = tracked.symmetric_difference(runtime_files(dest))
    changed.update(p for p in tracked if (dest/p).is_file()
                   and (source/p).read_bytes() != (dest/p).read_bytes())
    if changed:
        raise SystemExit(f"Desktop and package sources differ: {sorted(changed)}")
    return len(tracked)


def publish_no_replace(work, dest):
    """Atomic rename that cannot replace a raced-in destination."""
    if os.name == "nt":
        # Windows rename refuses an existing destination.
        work.rename(dest)
        return
    if sys.platform.startswith("linux"):
        # Linux renameat2(RENAME_NOREPLACE), same filesystem by construction.
        library = ctypes.CDLL(None, use_errno=True)
        rename = getattr(library, "renameat2", None)
        if rename is None:
            raise OSError("Atomic no-replace staging is not supported here")
        rename.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_int, ctypes.c_char_p, ctypes.c_uint]
        rename.restype = ctypes.c_int
        if rename(-100, os.fsencode(work), -100, os.fsencode(dest), 1) != 0:
            error = ctypes.get_errno()
            raise OSError(error, os.strerror(error), str(dest))
        return
    # Do not risk replacing an empty directory on other POSIX systems.
    raise OSError("Atomic no-replace staging requires Linux or Windows")


def atomic_stage(out, build, root=ROOT):
    """Publish only a verified complete tree, and never reuse existing output."""
    root = root.resolve()
    requested = out.absolute()
    if requested.is_symlink() or requested.exists():
        raise ValueError("Use a fresh, nonexistent staging directory outside the repository")
    dest = requested.resolve()
    if dest.is_relative_to(root):
        raise ValueError("Use a fresh, nonexistent staging directory outside the repository")
    dest.parent.mkdir(parents=True, exist_ok=True)
    # A sibling temporary tree keeps publication on the same filesystem.
    # Cleanup owns only this unique directory, never the requested output.
    with tempfile.TemporaryDirectory(prefix=".lone-star-stage-", dir=dest.parent) as scratch:
        work = Path(scratch) / "project"
        count = build(work)
        if not work.is_dir() or work.is_symlink():
            raise ValueError("Staging did not produce a regular project directory")
        if dest.exists() or dest.is_symlink():
            raise FileExistsError("Staging output appeared during verification; left untouched")
        publish_no_replace(work, dest)
    return count


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path)
    parser.add_argument("--windows", type=Path, help="Extracted addons folder with matching Windows DLLs")
    parser.add_argument("--photos", type=Path, help="Native CITY_PRINT stills")
    args = parser.parse_args()
    try:
        count = atomic_stage(args.out, lambda dest: stage_into(dest, args.windows, args.photos))
    except (ValueError, FileExistsError) as error:
        raise SystemExit(str(error)) from error
    print(f"Matched {count} runtime files byte for byte")


if __name__ == "__main__":
    main()
