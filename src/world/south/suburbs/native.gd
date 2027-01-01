extends RefCounted

# Verify the two fitted architectural exports before loading their existing
# Godot imports. Never search archive aliases or import a source collection.
const Houses = preload("res://world/south/suburbs/houses.gd")


static func ready() -> bool:
	for path: String in Houses.PATHS.values():
		if not FileAccess.file_exists(path) or not ResourceLoader.exists(path,"PackedScene"):
			return false
	return true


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
	if not FileAccess.file_exists(path) or not ResourceLoader.exists(path,"PackedScene"):
		return {}
	var bytes := FileAccess.get_file_as_bytes(path)
	if not authentic(tag,path,bytes):
		return {}
	var packed := ResourceLoader.load(path,"PackedScene") as PackedScene
	if not packed:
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
