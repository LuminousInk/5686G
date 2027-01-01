extends RefCounted

# Verify the two fitted architectural exports before loading their existing
# Godot imports. Never search archive aliases or import a source collection.
const Houses = preload("res://world/south/suburbs/houses.gd")


static func ready() -> bool:
	for path: String in Houses.PATHS.values():
		if not current_import(path):
			return false
	return true


# Match the North provider's import check locally. Godot's MD5 pair
# detects stale cache files. The fitted GLB still needs its pinned SHA-256.
static func current_import(path: String) -> bool:
	if not FileAccess.file_exists(path) or not FileAccess.file_exists(path+".import"):
		return false
	var side := ConfigFile.new()
	if side.load(path+".import")!=OK or not ResourceLoader.exists(path,"PackedScene"):
		return false
	if side.get_value("remap","type","")!="PackedScene" or side.get_value("remap","importer","")!="scene":
		return false
	var dest: String = side.get_value("remap","path","")
	if dest.get_base_dir()!="res://.godot/imported" or not dest.ends_with(".scn"):
		return false
	if side.get_value("deps","source_file","")!=path or side.get_value("deps","dest_files",[])!=[dest]:
		return false
	var record := dest.get_basename()+".md5"
	if not FileAccess.file_exists(dest) or not FileAccess.file_exists(record):
		return false
	var receipt := FileAccess.get_file_as_string(record).replace("\r","").split("\n",false)
	var source_md5 := FileAccess.get_md5(path)
	var dest_md5 := FileAccess.get_md5(dest)
	return receipt.size()==2 and source_md5.length()==32 and dest_md5.length()==32 and \
		'source_md5="%s"'%source_md5 in receipt and 'dest_md5="%s"'%dest_md5 in receipt


static func authentic(tag: String,path: String,bytes: PackedByteArray) -> bool:
	if not Houses.PATHS.has(tag) or path!=Houses.PATHS[tag] or bytes.size()!=Houses.BYTES[tag]:
		return false
	var hash := HashingContext.new()
	if hash.start(HashingContext.HASH_SHA256)!=OK or hash.update(bytes)!=OK:
		return false
	return hash.finish().hex_encode()==Houses.DIGESTS[tag]


static func read(tag: String) -> Dictionary:
	if not Houses.PATHS.has(tag):
		return {}
	var path: String = Houses.PATHS[tag]
	if not current_import(path):
		return {}
	var bytes := FileAccess.get_file_as_bytes(path)
	if not authentic(tag,path,bytes):
		return {}
	# A previously cached PackedScene may predate the verified disk receipt.
	var packed := ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	if not packed or not packed.can_instantiate():
		return {}
	var state := packed.get_state()
	for i in state.get_node_count():
		if state.get_node_type(i) not in [&"Node3D",&"MeshInstance3D"]:
			return {}
		for j in state.get_node_property_count(i):
			if state.get_node_property_name(i,j)==&"script":
				return {}
	var scene := packed.instantiate()
	if not scene:
		return {}
	var record := _extract(scene,tag)
	scene.free()
	return record


static func _extract(scene: Node,tag: String) -> Dictionary:
	var nodes := scene.find_children("*","MeshInstance3D",true,false)
	if scene is MeshInstance3D:
		nodes.append(scene)
	if nodes.size()!=Houses.FITS[tag][2]:
		return {}
	var parts := []
	var names := []
	for node: MeshInstance3D in nodes:
		if not node.mesh is ArrayMesh or node.skin or node.material_override or not node.visible:
			return {}
		for i in node.mesh.get_surface_count():
			if node.get_surface_override_material(i):
				return {}
		var pose := node.transform
		var parent := node.get_parent()
		while parent is Node3D:
			pose = parent.transform*pose
			parent = parent.get_parent()
		parts.append([node.mesh,pose])
		names.append(String(scene.get_path_to(node)))
	return {"ls_tag":tag,"provider_id":Houses.REFERENCES[tag],"source_nodes":names,
		"condition":"ruined" if tag==Houses.Blocks.EMPTY else "partial",
		"source_sha256":Houses.DIGESTS[tag],"resolved_path":Houses.PATHS[tag],"parts":parts}
