#!/usr/bin/env python3
"""Read-only local model inventory: no importing, executing, or licensing inference."""
import argparse, hashlib, json, os, stat, sys
from pathlib import Path
EXT={".glb",".gltf",".obj",".fbx",".blend",".dae",".stl",".ply",".usd",".usda",".usdc",".usdz",".nif",".3ds"}
def digest(p):
    h=hashlib.sha256()
    with p.open("rb") as f:
        for b in iter(lambda:f.read(1024*1024),b""): h.update(b)
    return h.hexdigest()
def inventory(root, hash_files=True, max_files=10000):
    root=Path(root).absolute()
    if not root.is_dir() or any(p.is_symlink() for p in [root,*root.parents]): raise ValueError("root must be a real directory")
    files=[];errors=[];seen={}
    def walk_error(e): errors.append({"path":str(getattr(e,"filename","")),"error":str(e)})
    for base,dirs,names in os.walk(root,followlinks=False,onerror=walk_error):
        dirs[:]=sorted(d for d in dirs if d not in {".git","node_modules",".polyhaven-cache","__pycache__"} and not (Path(base)/d).is_symlink())
        for name in sorted(names):
            p=Path(base)/name
            if p.suffix.lower() not in EXT: continue
            if len(files)>=max_files: raise ValueError("inventory max-files limit reached")
            try:
                st=p.lstat()
                if not stat.S_ISREG(st.st_mode):continue
                rel=p.relative_to(root).as_posix()
                row={"path":rel,"format":p.suffix.lower()[1:],"bytes":st.st_size,"license":"unverified","eligible_for_import":False}
                if hash_files:
                    key=(st.st_dev,st.st_ino,st.st_size,st.st_mtime_ns)
                    if key not in seen:seen[key]=digest(p)
                    row["sha256"]=seen[key]
                    after=p.stat()
                    if after.st_size!=st.st_size or after.st_mtime_ns!=st.st_mtime_ns: raise ValueError("file changed while hashing")
                files.append(row)
            except (OSError,ValueError) as e: errors.append({"path":str(p.relative_to(root)),"error":str(e)})
    files.sort(key=lambda r:r["path"])
    byhash={}
    for row in files:
        if "sha256" in row: byhash.setdefault(row["sha256"],[]).append(row["path"])
    return {"schema_version":1,"root":str(root),"hashes":hash_files,"number_of_files":len(files),"total_bytes":sum(x["bytes"] for x in files),"distinct_hashes":len(byhash) if hash_files else None,"duplicates":[{"sha256":k,"paths":v} for k,v in sorted(byhash.items()) if len(v)>1],"files":files,"errors":errors}
def main(argv=None):
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("root",type=Path);p.add_argument("--no-hash",action="store_true");p.add_argument("--max-files",type=int,default=10000)
    a=p.parse_args(argv)
    try:
        if not 1<=a.max_files<=100000:raise ValueError("invalid limit")
        out=inventory(a.root,not a.no_hash,a.max_files)
        print(json.dumps(out,indent=2,sort_keys=True))
        return 1 if out["errors"] else 0
    except (OSError,ValueError) as e:print("catalog HOLD: "+str(e),file=sys.stderr);return 1
if __name__=="__main__":sys.exit(main())
