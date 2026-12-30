extends RefCounted

# Optional owner Drive GLBs prepared by tools/south/prepare_crossing.py.
# Roadway centres are separated by the source asphalt width, not the rail AABB.
# Lap adjacent sections by one millimetre to close float32 seams in Jolt.
const STEP := 14.26019608 - .001
const FILES := {
	"9535850099":"741e0376a49984e68ac425b8e02745667baa1a5b4efdefba43486bea21b83d57",
	"9528430690":"0777f4775bf546323a28ff39fbe9e41a657cee4441227243ff331a7d8fe2f5e6"
}
static var checked := false
static var models := {}
static var shapes := {}


static func ready() -> bool:
	if checked:
		return not models.is_empty()
	checked = true
	var folder := OS.get_environment("LONESTAR_MODELS")
	if folder.is_empty():
		if OS.has_feature("editor"):
			return false
		folder = OS.get_executable_path().get_base_dir()
	var pending := {}
	for id: String in FILES:
		var path := folder.path_join("LoneStarCrossing").path_join(id+".glb")
		if not FileAccess.file_exists(path):
			return false
		var bytes := FileAccess.get_file_as_bytes(path)
		var check := HashingContext.new()
		check.start(HashingContext.HASH_SHA256)
		check.update(bytes)
		if check.finish().hex_encode()!=FILES[id]:
			push_warning("Unrecognized private crossing module "+id)
			return false
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_buffer(bytes,"",state)!=OK:
			return false
		var scene := doc.generate_scene(state)
		if not scene:
			return false
		for node: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
			pending[String(node.name)] = {"mesh":node.mesh,"uid":id}
		scene.free()
	models = pending
	return not models.is_empty()


static func size(key: String) -> Vector3:
	if not ready() or not models.has(key):
		return Vector3.ZERO
	return models[key].mesh.get_aabb().size


# Deck datum for bridges, bottom centre for street furniture. Yaw in degrees.
static func place(parent: Node3D, key: String, at: Vector3, yaw := 0., scale := 1.) -> Node3D:
	if not ready() or not models.has(key) or scale<=0.:
		return null
	var mesh: Mesh = models[key].mesh
	var index := [key,scale]
	if not shapes.has(index):
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale),Vector3.ZERO)*mesh.get_faces())
		shapes[index] = shape
	var body := StaticBody3D.new()
	body.name = key.to_pascal_case()
	if models[key].uid=="9535850099":
		body.name = "%s%dPavement"%[body.name,parent.get_child_count()]
	body.position = at
	body.rotation_degrees.y = yaw
	body.set_meta("source_uid",models[key].uid)
	body.set_meta("module",key)
	var visible := MeshInstance3D.new()
	visible.mesh = mesh
	visible.scale = Vector3.ONE*scale
	visible.layers |= Visuals.BOUNCED
	visible.visibility_range_end = 580. if models[key].uid=="9535850099" else 140.
	body.add_child(visible)
	var hit := CollisionShape3D.new()
	hit.shape = shapes[index]
	body.add_child(hit)
	parent.add_child(body)
	return body
