#!/usr/bin/env python3
"""Pin and package creator-authorized glTF plus textures as an ignored GLB.
No scene, collider, tag, material, geometry or placement modification.
"""
import argparse
import hashlib
import json
import pathlib
import struct
import urllib.parse
import urllib.request
from audit_world_tag_bindings import check_asset

ROOT = pathlib.Path(__file__).resolve().parents[2]
MANIFEST = pathlib.Path(__file__).with_name("verified_world_intake.json")
UA = "FalloutLoneStarPipeline/1.0 (https://github.com/LuminousInk/5686G; texture-fetcher)"
MAX_TOTAL = 64 * 1024 * 1024

def digest(data):
    return hashlib.sha256(data).hexdigest()

def safe_relative(name):
    path=pathlib.PurePosixPath(name)
    if path.is_absolute() or ".." in path.parts or "\\" in name:
        raise ValueError(f"Unsafe source path: {name}")
    return path

def acquire(cache, file):
    p = cache / safe_relative(file["file"])
    if p.exists():
        data=p.read_bytes()
    else:
        url=urllib.parse.urlsplit(file["url"])
        if url.scheme!="https" or url.hostname!="dl.polyhaven.org":
            raise ValueError("Unapproved model host")
        req=urllib.request.Request(file["url"], headers={"User-Agent":UA})
        with urllib.request.urlopen(req,timeout=45) as response:
            data=response.read(file["bytes"]+1)
        if len(data)!=file["bytes"] or digest(data)!=file["sha256"]:
            raise ValueError("Source drift: "+file["file"])
        p.parent.mkdir(parents=True,exist_ok=True)
        p.write_bytes(data)
    if len(data)!=file["bytes"] or digest(data)!=file["sha256"] or hashlib.md5(data).hexdigest()!=file["md5"]:
        raise ValueError("Pinned cache check failed: "+file["file"])
    return data

def pack(doc, files):
    if doc["asset"].get("version")!="2.0" or len(doc["buffers"])!=1 or doc.get("extensionsRequired"):
        raise ValueError("Unsupported glTF source container")
    buf=doc["buffers"][0]
    raw=files[str(safe_relative(buf.pop("uri")))]
    if len(raw)!=buf["byteLength"]:
        raise ValueError("Geometry buffer differs from source")
    data=bytearray(raw)
    for image in doc.get("images",[]):
        name=str(safe_relative(image.pop("uri")))
        if image.get("mimeType") not in ("image/jpeg","image/png"):
            raise ValueError("Unsupported image format")
        blob=files[name]
        data.extend(b"\0"*((-len(data))%4))
        offset=len(data)
        data.extend(blob)
        image["bufferView"]=len(doc["bufferViews"])
        doc["bufferViews"].append({"buffer":0,"byteOffset":offset,"byteLength":len(blob)})
    buf["byteLength"]=len(data)
    json_chunk=json.dumps(doc,separators=(",", ":")).encode("utf-8")
    json_chunk+=b" "*((-len(json_chunk))%4)
    data.extend(b"\0"*((-len(data))%4))
    total=12+8+len(json_chunk)+8+len(data)
    return struct.pack("<4sII",b"glTF",2,total)+struct.pack("<II",len(json_chunk),0x4E4F534A)+json_chunk+struct.pack("<II",len(data),0x004E4942)+data

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("tag", help="Exact approved manifest tag")
    ap.add_argument("--cache",type=pathlib.Path,help="Existing verified source cache, optional")
    args=ap.parse_args()
    asset=next((a for a in json.loads(MANIFEST.read_text())["assets"] if a["ls_tag"]==args.tag),None)
    if not asset or asset["license"]!="CC0-1.0":
        raise ValueError("No approved exact CC0 asset record")
    check_asset(asset, ROOT) # no shared filename may replace mixed or unreviewed placements
    if sum(x["bytes"] for x in asset["source_files"])>MAX_TOTAL:
        raise ValueError("Source byte budget exceeded")
    cache=args.cache or ROOT/".cache/world-intake"/args.tag
    files={f["file"]:acquire(cache,f) for f in asset["source_files"]}
    glb=pack(json.loads(files[asset["source_gltf"]]),files)
    sha=digest(glb)
    if asset.get("derived_sha256") and sha!=asset["derived_sha256"]:
        raise ValueError("Derived GLB digest drift")
    destination=ROOT/safe_relative(asset["target_path"])
    if destination.exists() and digest(destination.read_bytes())!=sha:
        raise FileExistsError(f"Existing model differs; preserve it: {destination}")
    destination.parent.mkdir(parents=True,exist_ok=True)
    if not destination.exists():
        destination.write_bytes(glb)
    print(json.dumps({"tag":args.tag,"bytes":len(glb),"sha256":sha,"model":str(destination.relative_to(ROOT))}))

if __name__=="__main__":
    main()
