"""Optional existing MIT avatars. Download pinned source bytes and normalize sparse view metadata only."""
import copy
import hashlib
import json
import pathlib
import struct
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent
SIZES = {5120:1,5121:1,5122:2,5123:2,5125:4,5126:4}
COUNTS = {"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}

def digest(data):
    return hashlib.sha256(data).hexdigest()

def exact_source(row):
    u=urllib.parse.urlsplit(row["source_url"])
    if u.scheme!="https" or u.netloc!="huggingface.co" or not u.path.startswith("/datasets/rxr1/rocketbox-avatars-glb/resolve/main/engine/"):
        raise ValueError("Unexpected source")
    path=ROOT/".source-cache"/(row["id"]+".glb")
    path.parent.mkdir(parents=True,exist_ok=True)
    existing=path.read_bytes() if path.is_file() else b""
    if len(existing)==row["bytes"] and digest(existing)==row["sha256"]:
        return existing
    with urllib.request.urlopen(row["source_url"],timeout=45) as response:
        data=response.read(row["bytes"]+1)
    if len(data)!=row["bytes"] or digest(data)!=row["sha256"]:
        raise ValueError("Source SHA256 mismatch")
    path.write_bytes(data)
    return data

def split_views(data):
    n,kind=struct.unpack_from("<I4s",data,12)
    if data[:4]!=b"glTF" or kind!=b"JSON":
        raise ValueError("Not glTF binary")
    d=json.loads(data[20:20+n]); before=copy.deepcopy(d)
    off=20+n;nbytes,kind=struct.unpack_from("<I4s",data,off)
    if kind!=b"BIN\x00": raise ValueError("No binary payload")
    blob=data[off+8:off+8+nbytes]
    if len(blob)!=nbytes: raise ValueError("Truncated binary")
    edits=[]
    for idx,a in enumerate(d["accessors"]):
        sparse=a.get("sparse")
        if not sparse: continue
        for kind in ("indices","values"):
            item=sparse[kind];v=d["bufferViews"][item["bufferView"]];offset=item.get("byteOffset",0)
            size=sparse["count"]*(SIZES[item["componentType"]] if kind=="indices" else SIZES[a["componentType"]]*COUNTS[a["type"]])
            start=v.get("byteOffset",0)+offset
            if not (0<=offset and offset+size<=v["byteLength"] and start+size<=len(blob) and v["buffer"]==0 and "byteStride" not in v):
                raise ValueError("Invalid source sparse view range")
            if kind=="indices":
                fmt={5121:"B",5123:"H",5125:"I"}[item["componentType"]]
                vals=struct.unpack_from("<"+fmt*sparse["count"],blob,start)
                if not all(x<a["count"] for x in vals) or not all(x<y for x,y in zip(vals,vals[1:])):
                    raise ValueError("Invalid sparse index order")
            newidx=len(d["bufferViews"]);d["bufferViews"].append({"buffer":v["buffer"],"byteOffset":start,"byteLength":size})
            item["bufferView"]=newidx;item["byteOffset"]=0;edits.append((idx,kind))
    restored=copy.deepcopy(d);restored["bufferViews"]=restored["bufferViews"][:len(before["bufferViews"])]
    for idx,kind in edits:restored["accessors"][idx]["sparse"][kind]=before["accessors"][idx]["sparse"][kind]
    if restored!=before: raise ValueError("Unintended metadata edit")
    raw=json.dumps(d,separators=(",",":"),ensure_ascii=False).encode();raw+=b" "*((-len(raw))%4)
    result=struct.pack("<4sII",b"glTF",2,12+8+len(raw)+8+len(blob))+struct.pack("<I4s",len(raw),b"JSON")+raw+struct.pack("<I4s",len(blob),b"BIN\x00")+blob
    return result,len(edits)

def main():
    p=ROOT/"manifest.json"
    world=json.loads(p.read_text())
    sources=json.loads((ROOT/"rocketbox_sources.json").read_text())["assets"]
    ready=[]
    for row in sources:
        ident=row["id"]
        try:
            data=exact_source(row)
            derived,edits=split_views(data)
            if digest(derived)!=row["derived_sha256"] or edits!=row["source_sparse_subranges"]: raise ValueError("Compatibility receipt mismatch")
            target=ROOT/"assets"/ident/"model.glb";target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(derived)
            asset={"id":ident,"name":row["name"],"visual_grade":"B+","provenance":"Existing Rocketbox MIT rigged model; published converter; sparse metadata-only compatibility fix","source_url":row["source_url"],"license":"MIT; see ROCKETBOX-LICENSE.md","asset_path":"res://assets/"+ident+"/model.glb","sha256":row["derived_sha256"],"source_sha256":row["sha256"],"display_scale":row["display_scale"],"bytes":len(derived),"notes":"Debug-only 100× display transform corrects source centimeter root; all original binary geometry, skin, morphs and textures unchanged. No animations included."}
            ready.append(asset);print("VERIFIED",ident,edits,"exact sparse subviews",flush=True)
        except Exception as error:
            print("HOLD",ident,error);world["hold"].append({"id":ident,"name":row["name"],"status":str(error)})
    ids={x["id"] for x in sources};world["assets"]=[a for a in world["assets"] if a["id"] not in ids]+ready
    p.write_text(json.dumps(world,indent=2)+"\n")
    return 0 if len(ready)==len(sources) else 1

if __name__=="__main__":raise SystemExit(main())
