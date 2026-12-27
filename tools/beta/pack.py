"""Bundle a tested x64 export and its notices outside the repository."""
from pathlib import Path
import argparse
import hashlib
import zipfile

here = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument("root",type=Path,help="Parent of build/{Linux,Windows} and notices/")
parser.add_argument("target",choices=["Linux","Windows"])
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
dest = root/(name+".zip")
with zipfile.ZipFile(dest, "w", zipfile.ZIP_DEFLATED,compresslevel=5) as archive:
    for f in [build/program,build/"LoneStar.pck",*libraries,here/"START-HERE.txt"]:
        archive.write(f,name+"/"+f.name)
    for license in ["godot-COPYRIGHT.txt","godot-LICENSE.txt","Nunito-OFL.txt"]:
        archive.write(notices/license,name+"/Notices/"+license)
    for f in sorted((here.parents[1]/"src/addons").rglob("*LICENSE*")):
        if f.is_file():
            archive.write(f,name+"/Notices/"+"-".join(f.relative_to(here.parents[1]/"src/addons").parts))
with zipfile.ZipFile(dest) as archive:
    bad = archive.testzip()
    if bad:
        raise SystemExit("CRC failure: "+bad)
print(dest,dest.stat().st_size,hashlib.sha256(dest.read_bytes()).hexdigest())
