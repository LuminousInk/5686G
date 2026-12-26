import concurrent.futures as cf,hashlib,json,pathlib,struct,urllib.request,urllib.parse
from PIL import Image
parser=__import__('argparse').ArgumentParser(description='Recreate pinned CC0 V0 assets directly on a network-enabled GitHub runner; no binary Git commits.')
parser.add_argument('--out',type=pathlib.Path,required=True,help='Gitignored cache directory, preferably outside checkout.')
root=parser.parse_args().out.resolve()
root.mkdir(parents=True,exist_ok=True)
# Pinned to provider bytes independently verified in Godot 4.6; no credentials required.
receipt=json.loads("{\"materials\":[{\"asset\":\"corrugated_iron\",\"credit\":\"Dimitrios Savva; Jenelle van Heerden\",\"physical_width_m\":1.1,\"catalog_grade\":\"C\",\"license\":\"CC0-1.0\",\"license_url\":\"https://polyhaven.com/license\",\"source_page\":\"https://polyhaven.com/a/corrugated_iron\",\"maps\":[{\"role\":\"Diffuse\",\"source_url\":\"https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/corrugated_iron/corrugated_iron_diff_2k.jpg\",\"file\":\"corrugated_iron/corrugated_iron_diff_2k.jpg\",\"source_md5\":\"fb7cfe9f978589b8e3d1155a859fed46\",\"sha256\":\"d904c2f294c0c8f0f198e115517fcdd6fc3a314d28c10e69881eac2890f028df\",\"bytes\":2605861,\"width\":2048,\"height\":2048,\"clamped_copy\":{\"file\":\"corrugated_iron/albedo_srgb_clamped_40_240.webp\",\"sha256\":\"133dd094567c7380dea6bda6b736ea4adfdca7aca12b220d2a72f349d99a5278\",\"extrema\":[[87,238],[92,240],[88,240]],\"bytes\":3600224}},{\"role\":\"nor_gl\",\"source_url\":\"https://dl.polyhaven.org/file/ph-assets/Textures/png/2k/corrugated_iron/corrugated_iron_nor_gl_2k.png\",\"file\":\"corrugated_iron/corrugated_iron_nor_gl_2k.png\",\"source_md5\":\"c59cda425ee2fa541551d39e9d878d5a\",\"sha256\":\"d9f1caa646736112ae7815e4b7fbb9252e0737922663b552bc7d069d5cafcd9c\",\"bytes\":22420067,\"width\":2048,\"height\":2048},{\"role\":\"arm\",\"source_url\":\"https://dl.polyhaven.org/file/ph-assets/Textures/png/2k/corrugated_iron/corrugated_iron_arm_2k.png\",\"file\":\"corrugated_iron/corrugated_iron_arm_2k.png\",\"source_md5\":\"2ef13b6fade2418cc775063ea588d3ad\",\"sha256\":\"4118a19694e379bf50be8989bda398301edd4ad8ce2733b56f2fa9ab6ca49080\",\"bytes\":3340804,\"width\":2048,\"height\":2048},{\"role\":\"Displacement\",\"source_url\":\"https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/corrugated_iron/corrugated_iron_disp_2k.jpg\",\"file\":\"corrugated_iron/corrugated_iron_disp_2k.jpg\",\"source_md5\":\"6e7383c2a3512cc12fce8e98cfc197d4\",\"sha256\":\"de66994f5c93e4c58f6904b318157a58edfc15488b5903d41dfc8aad853cfaca\",\"bytes\":781870,\"width\":2048,\"height\":2048}]},{\"asset\":\"dry_ground_01\",\"credit\":\"Rob Tuytel\",\"physical_width_m\":4,\"catalog_grade\":\"C\",\"license\":\"CC0-1.0\",\"license_url\":\"https://polyhaven.com/license\",\"source_page\":\"https://polyhaven.com/a/dry_ground_01\",\"maps\":[{\"role\":\"Diffuse\",\"source_url\":\"https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/dry_ground_01/dry_ground_01_diff_2k.jpg\",\"file\":\"dry_ground_01/dry_ground_01_diff_2k.jpg\",\"source_md5\":\"53e674dc3212a1313eea8a7254e23650\",\"sha256\":\"b6b601e75ba68d91ea1b09af87e95f186d15d8210e4f14692f9b20d2e21d437b\",\"bytes\":2541635,\"width\":2048,\"height\":2048,\"clamped_copy\":{\"file\":\"dry_ground_01/albedo_srgb_clamped_40_240.webp\",\"sha256\":\"6409100fa338b41cbe2991d141ed9f8ed5c69e09e76c303f20f7b09a4dbc526d\",\"extrema\":[[40,240],[40,237],[40,217]],\"bytes\":5636236}},{\"role\":\"nor_gl\",\"source_url\":\"https://dl.polyhaven.org/file/ph-assets/Textures/png/2k/dry_ground_01/dry_ground_01_nor_gl_2k.png\",\"file\":\"dry_ground_01/dry_ground_01_nor_gl_2k.png\",\"source_md5\":\"31b81b7f876f1b49b2e0d56ccdb6227d\",\"sha256\":\"763a8785f9d1d333491587fcc180ec6618b5ef123daa86b540e7f8dd75d487f2\",\"bytes\":25971966,\"width\":2048,\"height\":2048},{\"role\":\"arm\",\"source_url\":\"https://dl.polyhaven.org/file/ph-assets/Textures/png/2k/dry_ground_01/dry_ground_01_arm_2k.png\",\"file\":\"dry_ground_01/dry_ground_01_arm_2k.png\",\"source_md5\":\"4e2cb89c5e001a93952294d3a49d4ea8\",\"sha256\":\"69e5b781f6b517d82bd67e8ae15261654b8faf1d302ac841b78704e59c0d00ed\",\"bytes\":18518521,\"width\":2048,\"height\":2048},{\"role\":\"Displacement\",\"source_url\":\"https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/dry_ground_01/dry_ground_01_disp_2k.jpg\",\"file\":\"dry_ground_01/dry_ground_01_disp_2k.jpg\",\"source_md5\":\"971229bda47dfd37c8098385f5f61690\",\"sha256\":\"5f2d0b4cdd24962ce75dfd30ff0645c3ad55f92a2e99a0c9511d95da9d2c0652\",\"bytes\":475729,\"width\":2048,\"height\":2048}]},{\"asset\":\"road_damaged_clean\",\"credit\":\"Dimitrios Savva\",\"physical_width_m\":2.2,\"catalog_grade\":\"C\",\"license\":\"CC0-1.0\",\"license_url\":\"https://polyhaven.com/license\",\"source_page\":\"https://polyhaven.com/a/road_damaged_clean\",\"maps\":[{\"role\":\"Diffuse\",\"source_url\":\"https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/road_damaged_clean/road_damaged_clean_diff_2k.jpg\",\"file\":\"road_damaged_clean/road_damaged_clean_diff_2k.jpg\",\"source_md5\":\"aead7857a55a61ee00a9588fdc143b6d\",\"sha256\":\"752e227a57359a86f4499f70bc4685e7e8fd453170c95f1c012c5e1210bca739\",\"bytes\":3421266,\"width\":2048,\"height\":2048,\"clamped_copy\":{\"file\":\"road_damaged_clean/albedo_srgb_clamped_40_240.webp\",\"sha256\":\"88346745595ae5640d8a860bb3f48c496921ff274511efc5863b17a01c30f0ed\",\"extrema\":[[40,194],[40,176],[40,156]],\"bytes\":5542708}},{\"role\":\"nor_gl\",\"source_url\":\"https://dl.polyhaven.org/file/ph-assets/Textures/png/2k/road_damaged_clean/road_damaged_clean_nor_gl_2k.png\",\"file\":\"road_damaged_clean/road_damaged_clean_nor_gl_2k.png\",\"source_md5\":\"a18cb2364b945ea2083fc570f0efa9f9\",\"sha256\":\"bc3a40dd9c0c807dcd6af666ceff58165500ce1653358dcaff244a05cc97a6da\",\"bytes\":22586297,\"width\":2048,\"height\":2048},{\"role\":\"arm\",\"source_url\":\"https://dl.polyhaven.org/file/ph-assets/Textures/png/2k/road_damaged_clean/road_damaged_clean_arm_2k.png\",\"file\":\"road_damaged_clean/road_damaged_clean_arm_2k.png\",\"source_md5\":\"25901203783cbbadc3e621c3714b54e3\",\"sha256\":\"a2e24b61ccb48734f2e3a799ed69ad867d57893b6dabd2ef40261be67a719e15\",\"bytes\":17625566,\"width\":2048,\"height\":2048},{\"role\":\"Displacement\",\"source_url\":\"https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/road_damaged_clean/road_damaged_clean_disp_2k.jpg\",\"file\":\"road_damaged_clean/road_damaged_clean_disp_2k.jpg\",\"source_md5\":\"5ad48f2f0d16e72b0b62513a4cbc0789\",\"sha256\":\"a4e63aaf9228bac15837483c1b86f3e06ad30d8a217c86ea1bee273669fbeb1d\",\"bytes\":979530,\"width\":2048,\"height\":2048}]}],\"bench\":{\"asset\":\"painted_wooden_bench\",\"source\":\"https://polyhaven.com/a/painted_wooden_bench\",\"credit\":\"Kirill Sannikov\",\"license\":\"CC0-1.0\",\"source_files\":[{\"path\":\"textures/painted_wooden_bench_diff_1k.jpg\",\"size\":545216,\"url\":\"https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/painted_wooden_bench/painted_wooden_bench_diff_1k.jpg\",\"md5\":\"60c7d0f34f52b1003345d318e35f468d\",\"sha256\":\"9bc533313091ee71eaca5fa6334b71d27935d9d75311f64df6a53c28a67c435c\"},{\"path\":\"textures/painted_wooden_bench_nor_gl_1k.jpg\",\"size\":830104,\"url\":\"https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/painted_wooden_bench/painted_wooden_bench_nor_gl_1k.jpg\",\"md5\":\"08b74bebcff262c14beae35a4f7b3405\",\"sha256\":\"a0f53740d77fc61aac01de0b7e1ae6109445d1756839f739ae31fdf10c9911f2\"},{\"path\":\"textures/painted_wooden_bench_arm_1k.jpg\",\"size\":586040,\"url\":\"https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/painted_wooden_bench/painted_wooden_bench_arm_1k.jpg\",\"md5\":\"754ecc7f47b1e5d032e45e22334954f1\",\"sha256\":\"878785565eeff706b8f1e4db7e3d794a544e9cf0e56cee424d9a271ab4ead47e\"},{\"path\":\"painted_wooden_bench.bin\",\"size\":25444,\"url\":\"https://dl.polyhaven.org/file/ph-assets/Models/gltf/4k/painted_wooden_bench/painted_wooden_bench.bin\",\"md5\":\"ed331b50f955852f007313c1a75c2e2d\",\"sha256\":\"5799bcb20924105cccd6424de8cdb8e67eb57fddc19c395befeac634a7b2e013\"},{\"path\":\"painted_wooden_bench_1k.gltf\",\"size\":2835,\"url\":\"https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/painted_wooden_bench/painted_wooden_bench_1k.gltf\",\"md5\":\"784a49250144aa5299a93c1f3b6968d7\",\"sha256\":\"2289ab82f3fe3045bf18f7b9541743d2c65b9f071cb34bbe424d2bc998f3e507\"}],\"glb\":\"painted_wooden_bench.glb\",\"sha256\":\"01366dba8fbdea38c2945ba6eaf91486f268785d6e849913d1df579651df05ef\",\"bytes\":1988600,\"actual_index_triangles\":630,\"mesh_count\":1,\"material_count\":1,\"texture_limit\":1024,\"native_godot46_import_tested\":true,\"note\":\"Source geometry and glTF node transforms preserved; images embedded without re-encoding; no axis/origin/collision/UV2 or shader appearance guarantee. Source textures unmodified; clamp derivative not applied to this mesh.\",\"native_godot_version\":\"4.6.stable.official.89cea1439\",\"native_triangle_count\":630,\"native_texture_count\":3,\"native_mesh_count\":1,\"native_surfaces\":1,\"native_bounds_m\":{\"position\":[-0.576061,-0.000499,-0.253699],\"size\":[1.164944,0.889291,0.496543]},\"visual_render_tested\":false}}")
ua="FalloutLoneStarPipeline/1.0 (https://github.com/LuminousInk/5686G; texture-fetcher)"
def fetch(entry):
    path,url,size,md5,sha=entry
    path.parent.mkdir(parents=True,exist_ok=True)
    assert urllib.parse.urlparse(url).hostname=="dl.polyhaven.org"
    if path.exists():
        data=path.read_bytes()
    else:
        req=urllib.request.Request(url,headers={"User-Agent":ua})
        with urllib.request.urlopen(req,timeout=45) as r:
            assert urllib.parse.urlparse(r.geturl()).hostname=="dl.polyhaven.org"
            data=r.read(size+1)
    assert len(data)==size and hashlib.md5(data).hexdigest()==md5 and hashlib.sha256(data).hexdigest()==sha, path
    path.write_bytes(data)
    print("source PASS",path,flush=True)
jobs=[]
for mat in receipt["materials"]:
    for r in mat["maps"]:
        jobs.append((root/r["file"],r["source_url"],r["bytes"],r["source_md5"],r["sha256"]))
bench=root/"painted_wooden_bench"
for r in receipt["bench"]["source_files"]:
    jobs.append((bench/r["path"],r["url"],r["size"],r["md5"],r["sha256"]))
with cf.ThreadPoolExecutor(max_workers=3) as p:
    list(p.map(fetch,jobs))
count=0
for mat in receipt["materials"]:
    for r in mat["maps"]:
        with Image.open(root/r["file"]) as im:
            im.load();assert im.size==(r["width"],r["height"]) and max(im.size)<=2048
            if r["role"]=="arm": assert im.convert("RGB").getextrema()[1][0]!=im.convert("RGB").getextrema()[1][1]
            if r["role"]=="Diffuse":
                dst=root/r["clamped_copy"]["file"]
                im.convert("RGB").point(lambda v:max(40,min(v,240))).save(dst,lossless=True,method=3)
                with Image.open(dst) as c:
                    c.load();assert all(lo>=40 and hi<=240 for lo,hi in c.getextrema())
                r["clamped_copy"]["sha256"]=hashlib.sha256(dst.read_bytes()).hexdigest()
                r["clamped_copy"]["bytes"]=dst.stat().st_size
                count+=1
            count+=1
doc=json.loads((bench/"painted_wooden_bench_1k.gltf").read_text())
buf=doc["buffers"][0]
data=bytearray((bench/buf.pop("uri")).read_bytes())
for item in doc["images"]:
    src=bench/item.pop("uri")
    with Image.open(src) as im:
        im.load();assert max(im.size)<=1024
    while len(data)%4:data.append(0)
    offset=len(data);payload=src.read_bytes();data.extend(payload)
    item["bufferView"]=len(doc["bufferViews"]);item["mimeType"]="image/jpeg"
    doc["bufferViews"].append({"buffer":0,"byteOffset":offset,"byteLength":len(payload)})
buf["byteLength"]=len(data)
raw=json.dumps(doc,separators=(",",":")).encode()
raw+=b" "*((-len(raw))%4);data+=b"\0"*((-len(data))%4)
glb=struct.pack("<4sII",b"glTF",2,12+8+len(raw)+8+len(data))+struct.pack("<I4s",len(raw),b"JSON")+raw+struct.pack("<I4s",len(data),b"BIN\0")+data
assert hashlib.sha256(glb).hexdigest()==receipt["bench"]["sha256"]
(bench/"painted_wooden_bench.glb").write_bytes(glb)
tris=sum(doc["accessors"][p["indices"]]["count"]//3 for mesh in doc["meshes"] for p in mesh["primitives"])
assert count==15 and tris==630
receipt["artifact_source_checks"]={"maps_decoded":count,"model_triangles":tris,"native_render_tested":False,"note":"Exact source SHA256 and exact reconstructed GLB SHA256 match Dot's independently verified intake. Native game V0 render acceptance outstanding."}
(root/"manifest.json").write_text(json.dumps(receipt,indent=2)+"\n")
(root/"README.md").write_text("V0 source-only offline relay. CC0: https://polyhaven.com/license . Original maps/bench source SHA256 and GLB verified; 2K map max. Extract to gitignored cache, leave game branch untouched, run Godot 4.6 and V0 render QA. No binaries in Git. Asset credits and exact provenance in manifest.json.\n")
print("PASS",count,"maps,",tris,"bench triangles")
