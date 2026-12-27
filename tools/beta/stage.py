"""Build an isolated, self-contained Godot 4.6 friend playtest project."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument("out", type=Path)
parser.add_argument("--windows",type=Path,help="Extracted addons folder with matching Windows DLLs")
parser.add_argument("--photos",type=Path,help="Native CITY_PRINT stills")
args = parser.parse_args()
dest = args.out.resolve()
if dest.is_relative_to(ROOT) or (dest.exists() and any(dest.iterdir())):
    raise SystemExit("Use a fresh staging directory outside the repository")
shutil.copytree(ROOT/"src",dest,ignore=shutil.ignore_patterns(".godot","tests","*.tmp"))
if args.windows:
    shutil.copytree(args.windows,dest/"addons",dirs_exist_ok=True)
shutil.copytree(ROOT/"content",dest/"content")
for f in (dest/"content/dialogue").glob("*.dialogue"):
    f.rename(f.with_suffix(".txt"))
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
photos=args.photos or ROOT/"artifacts/visuals"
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
print(f"Matched {len(tracked)} runtime files byte for byte")
