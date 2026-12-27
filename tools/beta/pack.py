"""Bundle a tested x64 export and its notices outside the repository."""
from pathlib import Path
import argparse
import hashlib
import zipfile

here = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument("root",type=Path,help="Parent of build/{Linux,Windows} and notices/")
parser.add_argument("target",choices=["Linux","Windows"])
parser.add_argument("--models",type=Path,help="Private directory containing the cooked resource pack and its credits")
args = parser.parse_args()
root = args.root.resolve()
if root.is_relative_to(here.parents[1]):
    raise SystemExit("Do not put binaries in git")
build = root/"build"/args.target
notices = root/"notices"
program = "LoneStar.exe" if args.target=="Windows" else "LoneStar.x86_64"
libraries = sorted(build.glob("*.dll" if args.target=="Windows" else "*.so"))
if len(libraries)!=2:
    raise SystemExit("Missing extension libraries")
name = "Lone-Star-"+args.target
if args.models:
    name += "-Private"
    models = args.models.resolve()
    if models.is_relative_to(here.parents[1]):
        raise SystemExit("Keep the private pack outside Git")
    for file in ["LoneStarModels.pck","Model-Credits.txt"]:
        if not (models/file).is_file():
            raise SystemExit("Missing "+file)
dest = root/(name+".zip")
with zipfile.ZipFile(dest, "w", zipfile.ZIP_DEFLATED,compresslevel=5) as archive:
    for f in [build/program,build/"LoneStar.pck",*libraries,here/"START-HERE.txt"]:
        archive.write(f,name+"/"+f.name)
    for sheet in ["texas-corridor.png","local-model-map.png"]:
        archive.write(here.parents[1]/"docs"/sheet,name+"/Maps/"+sheet,compress_type=zipfile.ZIP_STORED)
    if args.models:
        archive.write(models/"LoneStarModels.pck",name+"/LoneStarModels.pck",compresslevel=2)
        archive.write(models/"Model-Credits.txt",name+"/Notices/Model-Credits.txt")
        atlas = models/"Model-Atlas.png"
        if atlas.is_file():
            archive.write(atlas,name+"/Maps/Model-Atlas.png",compress_type=zipfile.ZIP_STORED)
    for license in ["godot-COPYRIGHT.txt","godot-LICENSE.txt","Nunito-OFL.txt"]:
        archive.write(notices/license,name+"/Notices/"+license)
    for f in sorted((here.parents[1]/"src/addons").rglob("*LICENSE*")):
        if f.is_file():
            archive.write(f,name+"/Notices/"+"-".join(f.relative_to(here.parents[1]/"src/addons").parts))
with zipfile.ZipFile(dest) as archive:
    bad = archive.testzip()
    if bad:
        raise SystemExit("CRC failure: "+bad)
sha = hashlib.sha256()
with dest.open("rb") as src:
    for part in iter(lambda: src.read(1<<20), b""):
        sha.update(part)
print(dest,dest.stat().st_size,sha.hexdigest())
