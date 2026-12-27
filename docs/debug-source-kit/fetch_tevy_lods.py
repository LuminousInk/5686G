"""Fetch exact existing publisher LOD variants, separate from the base-model kit."""
from pathlib import Path
import argparse, hashlib, json, os, re, shutil, struct, subprocess, sys
import urllib.parse, urllib.request

ROOT=Path(__file__).resolve().parent
TOOLS=ROOT/"tevy"
def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
def verified(p,size,sha):
    if not p.is_file() or p.stat().st_size!=size or digest(p)!=sha or p.read_bytes()[:4]!=b"glTF":
        raise ValueError(f"GLB checksum/format mismatch: {p.name}")

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--ktx",required=True,type=Path,help="Official KTX 4.4.2 binary")
    args=ap.parse_args()
    ktx=args.ktx.resolve(strict=True)
    if "4.4.2" not in subprocess.check_output([str(ktx),"--version"],text=True):
        raise ValueError("Require pinned KTX 4.4.2")
    env={**os.environ,"KTX_BIN":str(ktx)}
    rows=json.loads((TOOLS/"lod-variants.json").read_text())
    ready=[]; held=[]
    for row in rows:
        ident=row["id"]
        try:
            if not re.fullmatch(r"tevy-[a-z0-9-]+-v[0-9]+-lod[12]",ident) or row["license"]!="CC0-1.0":
                raise ValueError("Unexpected source identity/license")
            url=urllib.parse.urlsplit(row["source_file"])
            if url.scheme!="https" or url.netloc!="tevy.dev" or not re.fullmatch(r"/models/[a-z0-9-]+/v[0-9]+/lod[12]\.glb",url.path) or not 0<row["bytes"]<=20_000_000:
                raise ValueError("Unexpected source URL or length")
            p=ROOT/".source-cache"/"tevy-lods"/ident;p.mkdir(parents=True,exist_ok=True)
            src=p/"source.glb"
            if not src.exists():
                with urllib.request.urlopen(row["source_file"],timeout=45) as response:
                    if response.geturl()!=row["source_file"]: raise ValueError("Unexpected redirect")
                    data=response.read(row["bytes"]+1)
                if len(data)!=row["bytes"] or hashlib.sha256(data).hexdigest()!=row["sha256"]:
                    raise ValueError("Source checksum mismatch")
                src.write_bytes(data)
            verified(src,row["bytes"],row["sha256"])
            data=src.read_bytes(); n,kind=struct.unpack_from("<I4s",data,12)
            gltf=json.loads(data[20:20+n])
            if kind!=b"JSON" or any("uri" in x for x in gltf.get("buffers",[])+gltf.get("images",[])):
                raise ValueError("Source is not self-contained")
            (p/"source-record.json").write_text(json.dumps(row))
            subprocess.run([sys.executable,str(TOOLS/"decode_ktx.py"),str(p)],env=env,check=True,timeout=150)
            native=p/"native.glb"
            subprocess.run(["node",str(TOOLS/"decode_meshopt_batch.mjs"),str(p/"ktx-decoded.glb"),str(native),row["name"],str(row["decoded_triangles"]),str(p/"meshopt-format-receipt.json")],cwd=TOOLS,check=True,timeout=60)
            verified(native,row["derived_bytes"],row["derived_sha256"])
            target=ROOT/"assets"/"lod_variants"/ident/"model.glb"
            target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(native,target)
            ready.append(dict(id=ident,name=row["name"],source_url=row["source_url"],license=row["license"],visual_grade="Independently licensed existing LOD variant",provenance="Exact source format normalization only",asset_path=f"res://assets/lod_variants/{ident}/model.glb",sha256=row["derived_sha256"],source_sha256=row["sha256"],display_scale=1,bytes=row["derived_bytes"],provider_reported_triangles=row["provider_reported_triangles"],source_decoded_triangles=row["decoded_triangles"],notes="Optional native inspection, not a new distinct base model or automatic LOD switching"))
            print("VERIFIED",ident)
        except Exception as exc:
            print("HOLD",ident,exc)
            held.append(dict(id=ident,status=str(exc)))
    # Never replace the ordinary base-model manifest; users may inspect variants in a separate project copy.
    (ROOT/"lod-manifest.json").write_text(json.dumps(dict(scope="Separate existing publisher LOD variants",assets=ready,hold=held),indent=2)+"\n")
    return 0 if len(ready)==len(rows) and not held else 1
if __name__=="__main__":
    raise SystemExit(main())
