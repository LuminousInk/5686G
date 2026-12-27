import hashlib,json,pathlib,struct,sys
p=pathlib.Path(sys.argv[1]); expected=sys.argv[2]
assert p.is_file() and not p.is_symlink() and p.stat().st_size<=64*1024*1024
d=p.read_bytes();assert hashlib.sha256(d).hexdigest()==expected
magic,v,total,n,kind=struct.unpack_from("<5I",d)
assert (magic,v,total,kind)==(0x46546c67,2,len(d),0x4e4f534a)
assert n%4==0 and n+28<=len(d)
j=json.loads(d[20:20+n]); bn,bkind=struct.unpack_from("<2I",d,20+n)
assert bkind==0x004e4942 and 28+n+bn==len(d) and bn%4==0
assert len(j["buffers"])==1 and "uri" not in j["buffers"][0]
assert 0<=bn-j["buffers"][0]["byteLength"]<=3
assert not j.get("skins") and not j.get("animations") and not j.get("cameras"),"non-static visual content"
safe={"KHR_texture_transform","KHR_materials_specular","KHR_materials_ior","KHR_materials_emissive_strength","KHR_materials_transmission","KHR_materials_volume","KHR_materials_clearcoat","KHR_materials_unlit"}
assert set(j.get("extensionsUsed",[])+j.get("extensionsRequired",[]))<=safe,"unsupported compression/extensions"
for i in j.get("images",[]):
    assert "bufferView" in i and "uri" not in i and i.get("mimeType") in ("image/png","image/jpeg"),"external/unsupported image"
for b in j["bufferViews"]:
    assert b["buffer"]==0 and not b.get("extensions")
    assert 0<=b.get("byteOffset",0)<=b.get("byteOffset",0)+b["byteLength"]<=j["buffers"][0]["byteLength"]
for x in j.get("nodes",[]):
    assert not x.get("extensions"),"nonstandard scene node"
assert j.get("meshes") and j.get("nodes")
tris=0
for node in j["nodes"]:
    if "mesh" not in node:continue
    for pr in j["meshes"][node["mesh"]]["primitives"]:
        assert pr.get("mode",4)==4 and "POSITION" in pr["attributes"]
        cnt=j["accessors"][pr.get("indices",pr["attributes"]["POSITION"])]["count"]
        assert cnt%3==0;tris+=cnt//3
assert 0<tris<=50000,"isolated prop source triangle cap"
print(json.dumps({"status":"PASS_RAW_GLTF2_ONLY","sha256":expected,"bytes":len(d),"source_instance_triangles":tris,"meshes":len(j["meshes"]),"images":len(j.get("images",[])),"native_import":False}))
