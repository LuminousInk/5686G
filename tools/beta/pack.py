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
    contents = ["LoneStarModels.pck", "Model-Credits.txt"]
    if (models/"LoneStarCities.pck").is_file():
        contents.extend(["LoneStarCities.pck", "City-Credits.txt"])
    if (models/"LoneStarPeople.pck").is_file():
        contents.extend(["LoneStarPeople.pck", "People-Credits.txt"])
    for file in contents:
        if not (models/file).is_file():
            raise SystemExit("Missing "+file)
dest = root/(name+".zip")
with zipfile.ZipFile(dest, "w", zipfile.ZIP_DEFLATED,compresslevel=5) as archive:
    for title,flags in [("Free Roam","--range-debug"),
                        ("Mission Courtyard","--range-debug --visit --stop=mission"),
                        ("Guided Tour","--range-debug --tour --stop=capitol")]:
        if args.target=="Windows":
            archive.writestr(name+"/"+title+".cmd",
                             '@echo off\r\n"%~dp0LoneStar.exe" -- '+flags+'\r\n')
        else:
            launcher = zipfile.ZipInfo(name+"/"+title+".sh")
            launcher.create_system = 3
            launcher.external_attr = 0o100755 << 16
            archive.writestr(launcher, '#!/bin/sh\nexec "$(dirname "$0")/LoneStar.x86_64" -- '+flags+'\n')
    for f in [build/program,build/"LoneStar.pck",*libraries,here/"START-HERE.txt"]:
        archive.write(f,name+"/"+f.name)
    for sheet in ["texas-corridor.png","local-model-map.png","factions.png"]:
        archive.write(here.parents[1]/"docs"/sheet,name+"/Maps/"+sheet,compress_type=zipfile.ZIP_STORED)
    courtyard = root/"Mission-Courtyard-Map.png"
    if courtyard.is_file():
        archive.write(courtyard,name+"/Maps/"+courtyard.name,compress_type=zipfile.ZIP_STORED)
    if args.models:
        for file in contents:
            if file.endswith(".pck"):
                archive.write(models/file,name+"/"+file,compresslevel=2)
            else:
                archive.write(models/file,name+"/Notices/"+file)
        for guide in ["Model-Atlas.png","Finder.png","In-World.png","City-Route.png",
                      "Ranger-Posts.png","Ranger-Route.png","Texas-Route.png"]:
            path = models/guide
            if path.is_file():
                archive.write(path,name+"/Maps/"+guide,compress_type=zipfile.ZIP_STORED)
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
