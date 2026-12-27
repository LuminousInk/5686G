"""Private-only preflight for a user-supplied, already-converted authorized static original.
No account use, rehosting, extraction, downloading, conversion, automatic license inference,
or claim of Grade A. Human verification of the source and permission remains required.
"""
import argparse
import hashlib
import io
import json
import math
import pathlib
import re
import struct
import sys
from PIL import Image

MAX_BYTES = 64 * 1024 * 1024
MAX_JSON = 2 * 1024 * 1024
SAFE_EXTENSIONS = {
    "KHR_texture_transform", "KHR_materials_specular", "KHR_materials_ior",
    "KHR_materials_emissive_strength", "KHR_materials_transmission",
    "KHR_materials_volume", "KHR_materials_clearcoat", "KHR_materials_unlit",
}
REQUIRED_RECEIPT = (
    "game_title", "game_version", "master_file", "editor_id", "form_id",
    "archive_name", "archive_member", "original_sha256", "converted_sha256",
    "conversion_method", "conversion_version", "permission_reference",
)
EXPECTED_SCOPE = "private-local-godot-diagnostic"
HASH = re.compile(r"^[0-9a-f]{64}$")

def require(condition, message):
    if not condition:
        raise ValueError(message)

def strict_int(value, label):
    require(type(value) is int, "Expected exact integer: "+label)
    return value

def strict_json(data):
    def pairs(items):
        out={}
        for k,v in items:
            require(k not in out,"Duplicate JSON key")
            out[k]=v
        return out
    def bad_constant(name):
        raise ValueError("Non-finite JSON constant")
    obj=json.loads(data,object_pairs_hook=pairs,parse_constant=bad_constant)
    def walk(v):
        if isinstance(v,float):require(math.isfinite(v),"Non-finite JSON number")
        elif isinstance(v,list):
            for x in v:walk(x)
        elif isinstance(v,dict):
            for x in v.values():walk(x)
    walk(obj)
    return obj

def safe_path(path, root):
    path=pathlib.Path(path).absolute()
    root=pathlib.Path(root).resolve(strict=True)
    require(root.is_dir() and path.is_relative_to(root), "Path outside approved local intake folder")
    cur=root
    for part in path.relative_to(root).parts:
        require(part not in (".",".."),"Unsafe path component")
        cur=cur/part
        require(not cur.is_symlink(),"Symlink inside intake folder")
    require(path.resolve(strict=True)==path,"Noncanonical local input path")
    return path

def digest(path, expected=None):
    path = pathlib.Path(path)
    require(path.is_file() and not path.is_symlink(), "Expected regular nonsymlink file")
    require(0 < path.stat().st_size <= MAX_BYTES, "File size cap exceeded")
    data = path.read_bytes()
    sha = hashlib.sha256(data).hexdigest()
    if expected is not None:
        require(HASH.fullmatch(expected or "") and sha == expected, "SHA256 mismatch")
    return data, sha

def inspect_glb(path, expected=None):
    data, sha = digest(path, expected)
    require(len(data) >= 28, "Truncated GLB")
    magic, version, total, n, kind = struct.unpack_from("<5I", data)
    require((magic, version, total, kind) == (0x46546c67, 2, len(data), 0x4e4f534a), "GLB header mismatch")
    require(0 < n <= MAX_JSON and n % 4 == 0 and n+28 <= len(data), "JSON chunk cap/format")
    j = strict_json(data[20:20+n])
    size, bin_kind = struct.unpack_from("<2I", data, 20+n)
    require(bin_kind == 0x004e4942 and 28+n+size == len(data) and size % 4 == 0, "Invalid embedded BIN")
    blob = data[28+n:]
    require(len(j.get("buffers", [])) == 1, "Only one self-contained BIN allowed")
    buf = j["buffers"][0]
    require("uri" not in buf and 0 <= size-strict_int(buf["byteLength"],"buffer length") <= 3, "External or malformed source buffer")
    require(not j.get("skins") and not j.get("animations") and not j.get("cameras"), "First canary must be static; rigged assets need separate validation")
    all_ext = set(j.get("extensionsUsed", [])) | set(j.get("extensionsRequired", []))
    require(all_ext <= SAFE_EXTENSIONS, "Unsupported compression/extension")
    def audit_nested(v):
        if isinstance(v,dict):
            require("uri" not in v,"External URI in source JSON")
            if "extensions" in v:
                require(isinstance(v["extensions"],dict) and set(v["extensions"])<=all_ext,"Undeclared or unsupported nested extension")
            for child in v.values():audit_nested(child)
        elif isinstance(v,list):
            for child in v:audit_nested(child)
    audit_nested(j)
    views = j.get("bufferViews", [])
    require(0 < len(views) <= 2000, "Buffer view count cap")
    for view in views:
        start = strict_int(view.get("byteOffset",0),"buffer view offset")
        length = strict_int(view["byteLength"],"buffer view length")
        require(view["buffer"] == 0 and not view.get("extensions") and 0 <= start <= start+length <= buf["byteLength"], "Invalid bufferView range/extension")
    images = j.get("images", [])
    require(len(images) <= 32, "Image count cap")
    max_px = 0
    decoded_pixels = 0
    image_rows = []
    for image in images:
        require("uri" not in image and "bufferView" in image and image.get("mimeType") in ("image/png", "image/jpeg"), "External/unsupported image")
        i = strict_int(image["bufferView"],"image view");require(0 <= i < len(views), "Invalid image view")
        v = views[i];start = strict_int(v.get("byteOffset",0),"view offset");length=strict_int(v["byteLength"],"view length")
        with Image.open(io.BytesIO(blob[start:start+length])) as im:
            w,h=im.size
            require(0 < w <= 2048 and 0 < h <= 2048, "Texture cap 2K exceeded; hold for separate format conversion")
            require(im.format == ("PNG" if image["mimeType"]=="image/png" else "JPEG"),"Image MIME does not match actual content")
            decoded_pixels += w*h
            require(decoded_pixels<=16_777_216,"Total decoded texture budget exceeded")
            im.verify()
        max_px=max(max_px,w,h)
        image_rows.append({"width":w,"height":h})
    accessors = j.get("accessors", [])
    require(0 < len(accessors) <= 5000, "Accessor count cap")
    total_elements=0
    for ac in accessors:
        require("sparse" not in ac and "bufferView" in ac, "Sparse/unbound accessor requires separate review")
        v=strict_int(ac["bufferView"],"accessor view");require(0 <= v < len(views), "Invalid accessor bufferView")
        c=strict_int(ac["count"],"accessor count");require(0 < c <= 250000, "Accessor count cap")
        total_elements+=c
        require(total_elements<=2_000_000,"Total accessor count cap")
        typ=ac["type"];comp=strict_int(ac["componentType"],"component type")
        sizes={5120:1,5121:1,5122:2,5123:2,5125:4,5126:4};counts={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
        require(comp in sizes and typ in counts, "Unsupported static accessor type")
        elem=sizes[comp]*counts[typ];stride=strict_int(views[v].get("byteStride",elem),"accessor stride");start=strict_int(ac.get("byteOffset",0),"accessor offset")
        require(elem<=stride<=252 and 0<=start<=start+(c-1)*stride+elem<=strict_int(views[v]["byteLength"],"accessor view length"), "Accessor data range outside bufferView")
        if comp==5126:
            base=int(views[v].get("byteOffset",0))+start;fmt="<"+"f"*counts[typ]
            require(all(math.isfinite(f) for q in range(c) for f in struct.unpack_from(fmt,blob,base+q*stride)),"Non-finite accessor float")
    nodes=j.get("nodes",[]);meshes=j.get("meshes",[])
    require(0<len(nodes)<=2000 and 0<len(meshes)<=1000, "Static scene count limit")
    parents={}
    for i,node in enumerate(nodes):
        require(not node.get("extensions") and "skin" not in node and "camera" not in node, "Nonstatic scene node")
        require(not ("matrix" in node and any(x in node for x in ("translation","rotation","scale"))),"Conflicting node transforms")
        for key,length in (("matrix",16),("translation",3),("rotation",4),("scale",3)):
            if key in node:
                val=node[key];require(isinstance(val,list) and len(val)==length and all(type(num) in (int,float) for num in val),"Malformed node transform")
        for child in node.get("children",[]):
            require(isinstance(child,int) and 0<=child<len(nodes) and child not in parents and child!=i, "Invalid or multiply-parented child")
            parents[child]=i
    for i in range(len(nodes)):
        seen=set()
        while i in parents:
            require(i not in seen,"Cyclic node hierarchy");seen.add(i);i=parents[i]
    scenes=j.get("scenes",[])
    require(len(scenes)==1 and j.get("scene",0)==0,"Exactly one static scene required")
    roots=scenes[0].get("nodes",[])
    require(roots and all(isinstance(i,int) and 0<=i<len(nodes) and i not in parents for i in roots),"Invalid scene root")
    reachable=set();queue=list(roots)
    while queue:
        i=queue.pop()
        require(i not in reachable,"Repeated scene node")
        reachable.add(i);queue.extend(nodes[i].get("children",[]))
    require(len(reachable)==len(nodes),"Unreferenced scene nodes require separate review")
    tris=0
    for node in nodes:
        if "mesh" not in node:continue
        ind=node["mesh"];require(isinstance(ind,int) and 0<=ind<len(meshes),"Invalid mesh index")
        for primitive in meshes[ind]["primitives"]:
            require(primitive.get("mode",4)==4 and "POSITION" in primitive["attributes"] and not primitive.get("targets"),"Static triangle meshes only; morph targets HOLD")
            refs=list(primitive["attributes"].values())+[primitive["indices"]] if "indices" in primitive else list(primitive["attributes"].values())
            require(all(isinstance(v,int) and 0<=v<len(accessors) for v in refs),"Invalid primitive accessor")
            pos=accessors[primitive["attributes"]["POSITION"]]
            require(pos["type"]=="VEC3" and pos["componentType"]==5126,"Invalid position accessor")
            require(all(accessors[i]["count"]==pos["count"] for i in primitive["attributes"].values()),"Vertex attribute count mismatch")
            if "material" in primitive:
                mi=strict_int(primitive["material"],"material index");require(0<=mi<len(j.get("materials",[])),"Invalid material index")
            if "indices" in primitive:
                idx=accessors[primitive["indices"]];require(idx["type"]=="SCALAR" and idx["componentType"] in (5121,5123,5125),"Invalid index accessor")
                view=views[idx["bufferView"]];start=int(view.get("byteOffset",0))+int(idx.get("byteOffset",0))
                fmt={5121:"B",5123:"H",5125:"I"}[idx["componentType"]];stride=int(view.get("byteStride",struct.calcsize("<"+fmt)))
                require(all(struct.unpack_from("<"+fmt,blob,start+q*stride)[0]<pos["count"] for q in range(idx["count"])), "Index references nonexistent vertex")
                count=idx["count"]
            else:count=pos["count"]
            require(count % 3 == 0,"Not a triangle list");tris+=count//3
    require(0<tris<=50000,"Static canary triangle cap 50K")
    return {"status":"PASS_LOCAL_STATIC_GLB_FORMAT_ONLY","sha256":sha,"bytes":len(data),"source_instance_triangles":tris,"mesh_count":len(meshes),"image_count":len(images),"max_texture_px":max_px,"images":image_rows,"native_import":False}

def verify_receipt(receipt, original, converted, input_root=None):
    require(all(isinstance(receipt.get(k),str) and receipt[k].strip() for k in REQUIRED_RECEIPT), "Missing exact source/provenance receipt field")
    require(receipt.get("permission_scope")==EXPECTED_SCOPE and receipt.get("permission_human_reviewed") is True,"Explicit applicable rights review required")
    require(receipt["game_title"] in ("Fallout 3","Fallout: New Vegas","Fallout 4","Fallout 76"),"Main-game title required")
    require(pathlib.PureWindowsPath(receipt["archive_member"]).suffix.lower()==".nif","Original archive member hint must be NIF")
    require(receipt["master_file"].lower().endswith((".esm",".esp",".esl")), "Exact game record master required")
    require(receipt.get("dependency_closure_human_reviewed") is True,"Operator must review referenced source material dependency closure")
    deps=receipt.get("source_dependencies")
    require(isinstance(deps,list) and len(deps)<=32,"Bounded exact source dependency list required")
    require(deps or receipt.get("no_external_dependencies_reason"),"No source dependencies: explicit reviewed reason required")
    require(input_root is not None,"Approved private input root required")
    dependency_rows=[];seen=set();total=0
    for dep in deps:
        require(isinstance(dep,dict) and isinstance(dep.get("relative_path"),str),"Invalid dependency receipt")
        rel=pathlib.PurePosixPath(dep["relative_path"])
        require(not rel.is_absolute() and ".." not in rel.parts and "\\" not in str(rel),"Invalid dependency relative path")
        require(rel.suffix.lower() in (".bgsm",".bgem",".dds",".png",".tga",".jpg",".jpeg"),"Unexpected source dependency type")
        require(str(rel) not in seen,"Duplicate dependency");seen.add(str(rel))
        f=safe_path(pathlib.Path(input_root).resolve().joinpath(*rel.parts),input_root)
        require(isinstance(dep.get("sha256"),str) and HASH.fullmatch(dep["sha256"]) and isinstance(dep.get("bytes"),int) and dep["bytes"]>0,"Missing exact dependency hash/bytes")
        data,sha=digest(f,dep["sha256"]);require(len(data)==dep["bytes"],"Source dependency byte count mismatch")
        total+=len(data);require(total<=128*1024*1024,"Source dependency total cap")
        dependency_rows.append({"relative_path":str(rel),"sha256":sha,"bytes":len(data)})
    require(pathlib.Path(original).suffix.lower()==".nif","First original sample must be user-supplied NIF (no archive extraction)")
    src,source_sha=digest(original,receipt["original_sha256"])
    require(src.startswith((b"Gamebryo File Format", b"NetImmerse File Format")),"NIF header not recognized")
    proof=inspect_glb(converted,receipt["converted_sha256"])
    return {"status":"LOCAL_ORIGINAL_CLAIM_PREFLIGHT_PASS","original_sha256":source_sha,"verified_format":proof,"grade":"A-HOLD","rights_status":"Documented operator assertion only, required provenance/rights still independently reviewed","verified_dependency_files":dependency_rows,"native_import":False,"distribution":False}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--input-root",type=pathlib.Path,required=True,help="Private, operator-approved local directory containing exact input files")
    p.add_argument("--receipt",type=pathlib.Path,required=True)
    p.add_argument("--original",type=pathlib.Path,required=True)
    p.add_argument("--converted",type=pathlib.Path,required=True)
    args=p.parse_args()
    try:
        receipt_path=safe_path(args.receipt,args.input_root);require(receipt_path.is_file() and 0<receipt_path.stat().st_size<=64*1024,"Receipt is not bounded regular file")
        receipt=strict_json(receipt_path.read_text())
        original=safe_path(args.original,args.input_root);converted=safe_path(args.converted,args.input_root)
        print(json.dumps(verify_receipt(receipt,original,converted,args.input_root),indent=2))
    except (ValueError,KeyError,TypeError,IndexError,OSError,struct.error,RecursionError) as exc:
        print("HOLD:",exc,file=sys.stderr);return 1
    return 0
if __name__=="__main__":
    raise SystemExit(main())
