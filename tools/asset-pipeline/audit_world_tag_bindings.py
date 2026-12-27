#!/usr/bin/env python3
"""Read-only safety audit: shared LS filenames are not automatically model classes."""
import argparse
from collections import defaultdict
import json
from pathlib import Path

ROOT=Path(__file__).resolve().parents[2]

def read(path): return json.loads(path.read_text())

def groups(root=ROOT):
    content=root/"content"
    out=defaultdict(list)
    for zone in read(content/"zones/sector_index.json")["sectors"]:
        file=f"content/zones/{zone['id']}.json"
        for i in read(root/file)["objects"]:
            tag=i.get("ls_tag")
            if not tag: continue
            fg=i["fallback_greybox"]
            out[tag].append({"binding":f"{file}:{i['id']}","asset_tag":i["asset_tag"],
                "archive_key":i["archive_key"],"mesh_path":i["mesh_path"],"collision":i["collision"],
                "shape":fg["shape"],"size":fg["size"]})
    return out

def signatures(entries):
    return {json.dumps({k:v for k,v in i.items() if k!="binding"},sort_keys=True) for i in entries}

def check_asset(asset, root=ROOT):
    tag=asset["ls_tag"]; data=groups(root).get(tag,[])
    actual={i["binding"] for i in data}
    expected=set(asset["bindings"])
    if not data or actual!=expected:
        raise ValueError(f"{tag}: exact scope differs (actual {len(actual)}, approved {len(expected)}); review all bindings")
    if len(signatures(data))!=1:
        raise ValueError(f"{tag}: mixed semantic/path/envelope bindings; shared GLB forbidden")
    intended="res://assets/archive/"+tag+".glb"
    if asset["target_path"]!="src/assets/archive/"+tag+".glb" or any(i["mesh_path"]!=intended or i["asset_tag"]!=asset["asset_tag"] for i in data):
        raise ValueError(f"{tag}: path or semantic slot mismatch")
    if any(i["size"]!=asset["candidate_fallback_size_m"] for i in data):
        raise ValueError(f"{tag}: actual source fallback envelope differs")
    return data

def main():
    ap=argparse.ArgumentParser();ap.add_argument("--tag");args=ap.parse_args()
    out=groups(); mixed=[]
    for tag,records in sorted(out.items()):
        if args.tag and tag!=args.tag:continue
        if len(signatures(records))>1:mixed.append({"ls_tag":tag,"placements":len(records),"semantic_slots":sorted({i["asset_tag"] for i in records}),"signature_count":len(signatures(records))})
    print(json.dumps({"scope":"authored sector JSON in sector_index only; not roadside runtime-generated tags","placements":sum(map(len,out.values())),"tags":len(out),"mixed_shared_tag_hold":sorted(mixed,key=lambda x:-x["placements"])},indent=2))
if __name__=="__main__":main()
