"""Build an isolated, self-contained Godot 4.6 friend playtest project."""
import argparse
from pathlib import Path
import shutil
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
shutil.copytree(ROOT/"src",dest,ignore=shutil.ignore_patterns(".godot","tests","*.tmp","private","LoneStar-Sources","LoneStarModels.pck","LoneStarCities.pck","Lone-Star-81-Downloaded-Asset-Index.json"))
if args.windows:
    shutil.copytree(args.windows,dest/"addons",dirs_exist_ok=True)
shutil.copytree(ROOT/"content",dest/"content")
if args.photos:
    for name in ("capitol","walk","mission","stockyards","dealey","yard_overview"):
        photo = args.photos / (name + ".png")
        if photo.exists():
            with Image.open(photo) as pic:
                pic.convert("RGB").resize((1280,720),Image.Resampling.LANCZOS).save(dest/"beta"/(name+".jpg"),quality=91)
