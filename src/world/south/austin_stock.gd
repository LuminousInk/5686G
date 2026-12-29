extends RefCounted

# Optional companion to LoneStarModels. Mount once, then only read the GLB
# groups requested by the Austin scene. Leave public builds self-contained.
const PACK := "LoneStarCities.pck"
const DIGEST := "a7b3ae753eb64253d8e02fe5ee49a51a73f9cc46375a077d14fedfe6e9c0f065"
const ROOT := "res://texas_ruins/"
static var checked := false
static var records := {}
static var meshes := {}
static var shapes := {}


static func ready() -> bool:
	if checked:
		return not records.is_empty()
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
		push_warning("Skipped an unrecognized Lone Star city library")
		return false
	var index = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"index.json"))
	if not index is Dictionary or index.get("version")!=1 or not index.get("models") is Dictionary:
		return false
	# A secondary pack doesn't replace the main game's UID table.
	for token: String in index.textures:
		var id := ResourceUID.text_to_id(token)
		var file: String = ROOT+index.textures[token]
		if id!=ResourceUID.INVALID_ID and not ResourceUID.has_id(id) and ResourceLoader.exists(file):
			ResourceUID.add_id(id,file)
	for key: String in index.models:
		var row: Dictionary = index.models[key]
		var source: String = index.sources[row.group].source
		row.uid = source.right(32)
		records[key] = row
	return not records.is_empty()


static func uid(key: String) -> String:
	return records[key].uid if ready() and records.has(key) else ""


static func size(key: String) -> Vector3:
	if not ready() or not records.has(key):
		return Vector3.ZERO
	var dims: Array = records[key].dims
	return Vector3(dims[0],dims[1],dims[2])


static func pose(key: String, foot: Vector3, scale: float, yaw: float) -> Transform3D:
	var basis := Basis(Vector3.UP,deg_to_rad(yaw)).scaled(Vector3.ONE*scale)
	var at := Transform3D(basis,foot)
	if not ready() or not records.has(key):
		return at
	# The pack measures a local offset after simplification. Some pivots
	# (the hauler and exchange in particular) are no longer at the foot.
	var offset: Array = records[key].origin
	return at.translated_local(Vector3(offset[0],offset[1],offset[2]))


static func acquire(key: String) -> Mesh:
	if not ready() or not records.has(key):
		return null
	if meshes.has(key):
		return meshes[key]
	var group: String = records[key].group
	var scene := ResourceLoader.load(ROOT+group+"/model.glb","PackedScene") as PackedScene
	if not scene:
		return null
	var root := scene.instantiate()
	var nodes := root.find_children("*","MeshInstance3D",true,false)
	if root is MeshInstance3D:
		nodes.append(root)
	for piece: MeshInstance3D in nodes:
		if not piece.mesh:
			continue
		var name := String(piece.name)
		if not records.has(name):
			name = piece.mesh.resource_name
		if records.has(name) and records[name].group==group:
			meshes[name] = piece.mesh
	root.free()
	return meshes.get(key)


static func shape(key: String) -> ConcavePolygonShape3D:
	if not shapes.has(key):
		var mesh := acquire(key)
		if not mesh:
			return null
		var collision := mesh.create_trimesh_shape()
		if not collision:
			return null
		collision.backface_collision = true
		shapes[key] = collision
	return shapes[key]
