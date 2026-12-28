extends RefCounted

# Import only the reviewed, optional Godot sidecar. Neither source meshes nor
# this pack are part of the repository. Public runs keep the original town.
const Collection = preload("res://world/south/collection.gd")
const PACK := "LoneStarModels.pck"
const DIGEST := "4dda72d8095c60f0b5d5f0c2a12bfa695ca69d43ae4b99d06ed8eae68e13ab3a"
static var checked := false
static var loaded := false
static var stock := {}
var batches := {}


static func mount() -> bool:
	if checked:
		return loaded
	checked = true
	var folder := OS.get_environment("LONESTAR_MODELS")
	if folder.is_empty():
		if OS.has_feature("editor"):
			return false
		folder = OS.get_executable_path().get_base_dir()
	var path := folder.path_join(PACK)
	if not FileAccess.file_exists(path):
		return false
	if FileAccess.get_sha256(path)!=DIGEST or not ProjectSettings.load_resource_pack(path,false):
		push_warning("Skipped an unrecognized Lone Star model library")
		return false
	# Secondary packs do not replace project UID tables. Bind only missing texture UIDs.
	var dirs := {}
	for row: Array in Collection.PIECES.values():
		var dir := "res://"+String(row[0]).get_base_dir()+"/"
		if dirs.has(dir):
			continue
		dirs[dir] = true
		for file: String in DirAccess.get_files_at(dir):
			if not file.ends_with(".import") or file.ends_with(".glb.import"):
				continue
			var cfg := ConfigFile.new()
			if cfg.load(dir+file)!=OK:
				continue
			var id := ResourceUID.text_to_id(cfg.get_value("remap","uid",""))
			var texture := dir+file.trim_suffix(".import")
			if id!=ResourceUID.INVALID_ID and not ResourceUID.has_id(id) and ResourceLoader.exists(texture):
				ResourceUID.add_id(id,texture)
	loaded = true
	return true


static func read(key: String) -> Dictionary:
	if not mount() or not Collection.PIECES.has(key):
		return {}
	if stock.has(key):
		return stock[key]
	var row: Array = Collection.PIECES[key]
	var path := "res://"+String(row[0])+".glb"
	var scene := ResourceLoader.load(path,"PackedScene") as PackedScene
	if not scene:
		return {}
	var local := scene.instantiate()
	var nodes := local.find_children("*","MeshInstance3D",true,false)
	if local is MeshInstance3D:
		nodes.append(local)
	var pieces := []
	var bounds := AABB()
	for node: MeshInstance3D in nodes:
		if not node.mesh or (row.size()>2 and String(node.name) not in row[2]):
			continue
		var pose := node.transform
		var parent := node.get_parent()
		while parent is Node3D:
			pose = parent.transform*pose
			parent = parent.get_parent()
		var box := pose*node.get_aabb()
		bounds = box if pieces.is_empty() else bounds.merge(box)
		pieces.append([node.mesh,pose])
	local.free()
	if pieces.is_empty() or bounds.size.length()<.0001:
		return {}
	var foot := bounds.get_center()
	foot.y = bounds.position.y
	for piece: Array in pieces:
		piece[1].origin -= foot
	stock[key] = {"parts":pieces,"size":bounds.size,"uid":row[1],"path":path}
	return stock[key]


# Longest dimension in metres. Keep the original scale ratios, UVs, tangents,
# normals, automatic importer LODs and shared mesh resources. Y is the support.
func place(key: String, role: String, foot: Vector3, length: float, yaw: float, reach := 110., normal := Vector3.UP) -> Vector3:
	var data := read(key)
	if data.is_empty():
		return Vector3.ZERO
	var size: Vector3 = data.size
	var scale := length/size[size.max_axis_index()]
	var basis := Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,deg_to_rad(yaw)).scaled(Vector3.ONE*scale)
	if not batches.has(key):
		batches[key] = {"poses":[],"roles":[],"reach":reach}
	batches[key].poses.append(Transform3D(basis,foot))
	batches[key].roles.append(role)
	batches[key].reach = maxf(reach,batches[key].reach)
	return size*scale


func publish(parent: Node3D) -> void:
	for key: String in batches:
		var data: Dictionary = stock[key]
		var batch: Dictionary = batches[key]
		var group := Node3D.new()
		group.name = "Source_"+key
		group.set_meta("source_uid",data.uid)
		group.set_meta("roles",batch.roles)
		group.set_meta("placements",batch.poses)
		group.set_meta("resolved_path",data.path)
		parent.add_child(group)
		for piece: Array in data.parts:
			var instance: GeometryInstance3D
			if batch.poses.size()==1:
				var single := MeshInstance3D.new()
				single.mesh = piece[0]
				single.transform = batch.poses[0]*piece[1]
				instance = single
			else:
				var multi := MultiMesh.new()
				multi.transform_format = MultiMesh.TRANSFORM_3D
				multi.mesh = piece[0]
				multi.instance_count = batch.poses.size()
				for i in batch.poses.size():
					multi.set_instance_transform(i,batch.poses[i]*piece[1])
				var repeated := MultiMeshInstance3D.new()
				repeated.multimesh = multi
				instance = repeated
			instance.layers |= Visuals.BOUNCED
			instance.visibility_range_end = batch.reach
			instance.visibility_range_end_margin = batch.reach*.1
			group.add_child(instance)
	batches.clear()
