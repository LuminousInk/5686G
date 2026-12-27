#!/usr/bin/env python3
"""Prepare only exact owner-stock Repair Kit screenshot in disposable checkout.
No retries, no external packages, no owner repo writes, no binary commits."""
import argparse, hashlib, json, shutil, subprocess, urllib.request
from urllib.parse import urlparse
from pathlib import Path
OWNER="83362f4fa230506856f134257d9965100212a708"
STOCK={
"src/gameplay/field_pad.gd":"0563b384078e198bd69dd7c9843b2ea546c7f6f2",
"src/gameplay/visuals.gd":"c6f10f7fac106f7f69f9af2f772eb33ffe955136",
"content/items/consumables_loot.json":"674e79e63c6cd25592ae121ad6ce120a51ba75ec",
"content/assets/archive_manifest.json":"b43772f99a7e604db5c81c6c8b3494a87f20f99b",
"content/zones/roundhouse_greybox.json":"af2be7ecf41383d746006c2420f0c1a6b402f548",
"src/architecture/depot.glb":"ffafe430d1e083b244fdbfa5fa9d00319813dbaa",
"src/main.tscn":"66093bf42050519c7eeda30ebfeb20f3c9af2a95",
"src/project.godot":"f806e1c2c8e23c36a5768c18162e1137c98bc43c",
"src/gameplay/session.gd":"fb6a9fed49c58b73a29c08b44d723995e3cf74d7",
"src/runtime_loader.gd":"d34cdfa48adc4ea31d4960dbac0e5131b6801bb",
"src/rendering/lighting.gd":"bdf054306614951a7d4ec3daabbf71e80a87e289"}
FILES=[
("metal_toolbox_1k.gltf","https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/metal_toolbox/metal_toolbox_1k.gltf",10717,"9b8d240f1e41e83119771a063e4f4b4bb9ddfefd47f9f5baeda998107aa135c5"),
("metal_toolbox.bin","https://dl.polyhaven.org/file/ph-assets/Models/gltf/4k/metal_toolbox/metal_toolbox.bin",468892,"fe5551028e5b398c78c86911abf549010f83831c30b01593ca3eb3d8ba7ceae7"),
("textures/metal_toolbox_arm_1k.jpg","https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/metal_toolbox/metal_toolbox_arm_1k.jpg",1033149,"97676b2324b105b710904b20bfdeb32bfce3c6b4ccaaf215827b37961fc22763"),
("textures/metal_toolbox_diff_1k.jpg","https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/metal_toolbox/metal_toolbox_diff_1k.jpg",661804,"21e1d21880e49db3fde0457d53b78a70db61234a201da9f0181dd0880b110473"),
("textures/metal_toolbox_nor_gl_1k.jpg","https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/metal_toolbox/metal_toolbox_nor_gl_1k.jpg",572273,"7ba19a233bcfff9c3d95b62c3a992c8e19cb2d6355c98d6e12bdc756a8af44cf")]
def sha(b): return hashlib.sha256(b).hexdigest()
def git(root,*args): return subprocess.check_output(["git","-C",str(root),*args],text=True).strip()
def pin_stock(stock):
    assert stock.name=="owner-stock" and stock.is_dir()
    assert git(stock,"rev-parse","HEAD")==OWNER
    for f,h in STOCK.items():
        assert git(stock,"hash-object",f)==h, f"stock source mismatch: {f}"
    assert sha((stock/"src/architecture/depot.glb").read_bytes())=="d3825083e9266b1a6ec50f2e2a138d25b47f9c5804d652bec8eb8d0f5449152e"
    assert sha((stock/"content/zones/roundhouse_greybox.json").read_bytes())=="2490890cdd022dfd91fa707f60654d4076b0c4a8af04370d35a4bcb5857a84f4"
    assert not (stock/"src/archive/prop/junk.glb").exists()
    assert not (stock/"src/archive/prop/repair_kit_source.tscn").exists()
    assert not (stock/"src/private_repairkit").exists()
    assert json.loads((stock/"content/assets/archive_manifest.json").read_text())["slots"]["junk"]["mesh_path"]=="res://archive/prop/junk.glb"
    pickups=json.loads((stock/"content/items/consumables_loot.json").read_text())["pickups"]
    by={x["id"]:x for x in pickups}
    assert by["toolbox"]["position"]==[-4,13] and by["toolbox"]["name"]=="Repair kit" and by["supply_crate"]["position"]==[6,15]
    assert by["toolbox"]["yields"]=={"metal_scrap":18,"wood_scrap":6,"food":2,"water":2,"circuitry":6,"rubber":5}
old="\t\tif not Visuals.mount(body,spec):"
new="""		var art: Node3D = null
		if row.id=="toolbox":
			art = Visuals.mount(body,{"mesh_path":"res://archive/prop/repair_kit_source.tscn"})
			if art!=null and not repair_kit_visual_ok(body,art):
				body.remove_child(art)
				art.free()
				art = null
		if art==null:
			art = Visuals.mount(body,spec)
		if art==null:"""
helper="""
func repair_kit_visual_ok(body: StaticBody3D, art: Node3D) -> bool:
	var work: Array[Node] = [art]
	var bounds := AABB()
	var first := true
	var count := 0
	var tris := 0
	var surfaces := 0
	var slots := 0
	while not work.is_empty():
		var node: Node = work.pop_back()
		if not node is Node3D or node is CollisionObject3D or node is CollisionShape3D or node is Light3D or node.get_script()!=null:
			return false
		for child in node.get_children():
			work.append(child)
		if not node is MeshInstance3D:
			continue
		var mi := node as MeshInstance3D
		if mi.mesh==null:
			return false
		var aabb := (body.global_transform.affine_inverse()*mi.global_transform)*mi.get_aabb()
		bounds = aabb if first else bounds.merge(aabb)
		first = false
		count += 1
		tris += mi.mesh.get_faces().size()/3
		for index in range(mi.mesh.get_surface_count()):
			surfaces += 1
			var material := mi.mesh.surface_get_material(index) as StandardMaterial3D
			if material==null:
				return false
			for slot in [BaseMaterial3D.TEXTURE_ALBEDO,BaseMaterial3D.TEXTURE_METALLIC,BaseMaterial3D.TEXTURE_ROUGHNESS,BaseMaterial3D.TEXTURE_NORMAL,BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION,BaseMaterial3D.TEXTURE_EMISSION]:
				var tex := material.get_texture(slot)
				if tex!=null:
					slots += 1
					if tex.get_width()!=1024 or tex.get_height()!=1024:
						return false
	var expected_min := Vector3(-.264006534,0,-.192936991)
	var expected_size := Vector3(.528013068,.458179736,.385873983)
	return count==6 and tris==14228 and surfaces==6 and slots==24 and bounds.position.distance_to(expected_min)<.00003 and bounds.size.distance_to(expected_size)<.00003 and bounds.position.x>=-.34 and bounds.end.x<=.34 and bounds.position.z>=-.22 and bounds.end.z<=.22 and absf(bounds.position.y)<.00003 and bounds.end.y<=.46
"""

valid="""[gd_scene load_steps=2 format=3]

[ext_resource type="PackedScene" path="res://private_repairkit/metal_toolbox_1k.gltf" id="1_toolbox"]

[node name="RepairKitSource" type="Node3D"]

[node name="MetalToolbox" parent="." instance=ExtResource("1_toolbox")]
transform = Transform3D(1.32, 0, 0, 0, 1.32, 0, 0, 0, 1.32, 0.000006431937, 0, 0.042715714574)
"""

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--stock",type=Path,required=True)
    p.add_argument("--capture",type=Path,required=True)
    p.add_argument("--out",type=Path,required=True)
    p.add_argument("--stock-only",action="store_true")
    a=p.parse_args()
    stock=a.stock.resolve()
    pin_stock(stock)
    if a.stock_only:
        assert not git(stock,"status","--porcelain","--untracked-files=normal"),"stock checkout not clean"
        print("STOCK_SOURCE_PIN_PASS",OWNER,len(STOCK))
        return
    capture=a.capture.read_bytes()
    assert sha(capture)=="edaa9af083f6a6b83680806d34609d99fc9ddd06c40b80d5cd25e0e64fa396b4", "capture script pin mismatch"
    owner=stock/"src/gameplay/field_pad.gd"
    b=owner.read_bytes()
    assert sha(b)=="08c9146935c5628df9c06ab5cf5234d2865520dbd7ebba3b7227d714a6049f1d"
    s=b.decode()
    assert s.count(old)==1 and "func repair_kit_visual_ok" not in s
    patched=s.replace(old,new).rstrip()+"\n\n"+helper.lstrip()
    assert sha(patched.encode())=="b63a3402eb0f29ee6de4d556c180c0d975dd29f124fb50d7a28657918ea2b37b"
    assert sha(valid.encode())=="70b70851acec4972bd563e74f9eeb718a96984b19b12d4aa6b76d43df4a2a7d0"
    # Normal single request per exact publisher URL. No retries/mirrors.
    payload={}
    for f,url,size,expected in FILES:
        req=urllib.request.Request(url,headers={"User-Agent":"LoneStarSourceArtReview/1.0 (CC0 source review)"})
        with urllib.request.urlopen(req,timeout=30) as response:
            end=urlparse(response.geturl())
            assert end.scheme=="https" and end.hostname in {"dl.polyhaven.org","cdn.polyhaven.com"},"non-provider redirect"
            data=response.read(size+1)
        assert len(data)==size and sha(data)==expected,f"official source hash/size mismatch: {f}"
        payload[f]=data
    g=json.loads(payload["metal_toolbox_1k.gltf"])
    assert {x["uri"] for x in g["images"]}=={f for f in payload if f.endswith(".jpg")}
    assert {x["uri"] for x in g["buffers"]}=={"metal_toolbox.bin"}
    assert not g.get("skins") and not g.get("animations")
    d=stock/"src/private_repairkit"; w=stock/"src/archive/prop/repair_kit_source.tscn"; c=stock/"src/repairkit_stock_capture.gd"
    assert not d.exists() and not w.exists() and not c.exists()
    for f,data in payload.items():
        out=d/f
        out.parent.mkdir(parents=True,exist_ok=True)
        out.write_bytes(data)
        assert sha(out.read_bytes())==sha(data)
    owner.write_text(patched)
    w.parent.mkdir(parents=True,exist_ok=True)
    w.write_text(valid)
    c.write_bytes(capture)
    a.out.mkdir(parents=True,exist_ok=True)
    receipt={"status":"PASS","stock_commit":OWNER,"stock_source_blobs":STOCK,"patched_field_pad_sha256":sha(owner.read_bytes()),"wrapper_sha256":sha(w.read_bytes()),"capture_script_sha256":sha(c.read_bytes()),"creator":"Mateusz Sadek / Poly Haven","license":"CC0","source_url":"https://polyhaven.com/a/metal_toolbox","files":[{"path":f,"url":url,"bytes":size,"sha256":expected} for f,url,size,expected in FILES],"scope":"public stock plus exact public CC0 source; no private package or source assets in artifact"}
    (a.out/"preparation.json").write_text(json.dumps(receipt,indent=2)+"\n")
    print("STOCK_SOURCE_PREPARATION_PASS",json.dumps(receipt))
if __name__=="__main__": main()
