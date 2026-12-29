extends RefCounted
## Private, single-source intake. Never scan the project or choose a substitute.
## Read once, check the exact bytes, and give those same bytes to GLTFDocument.

const Clips = preload("res://tests/mutant_lab/take_store.gd")
const PrivatePaths = preload("res://tests/mutant_lab/private_paths.gd")
const RATE := 60.0
const MAX_EDGE := 2048

var problem := ""
var source_digest := ""
var clips: Clips
var display_instance := 0
var document: Dictionary
var skeleton: Skeleton3D
var animator: AnimationPlayer
var meshes: Array[MeshInstance3D] = []
var texture_count := 0
var triangles := 0
var vertices := 0
var binds := 0


func _source() -> PackedByteArray:
	var path := OS.get_environment("MUTANT_LAB_SOURCE").simplify_path()
	var expected := OS.get_environment("MUTANT_LAB_SHA256").strip_edges().to_lower()
	var bytes := verify_file(path, expected)
	if not bytes.is_empty():
		if not source_digest.is_empty() and expected != source_digest:
			problem = "Source changed after intake."
			return []
		source_digest = expected
	return bytes


func verify_file(path: String, expected: String) -> PackedByteArray:
	if not PrivatePaths.external(path) or path.get_extension().to_lower() != "glb":
		problem = "Set MUTANT_LAB_SOURCE to a verified GLB outside the checkout."
		return []
	if expected.length() != 64 or not expected.is_valid_hex_number(false):
		problem = "Set MUTANT_LAB_SHA256 to the expected source digest."
		return []
	if not FileAccess.file_exists(path):
		problem = "Missing external source file."
		return []
	var bytes := FileAccess.get_file_as_bytes(path)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	if hash.finish().hex_encode() != expected:
		problem = "Source digest mismatch. Check the private handoff."
		return []
	if bytes.size() < 20 or bytes.decode_u32(0) != 0x46546c67 or bytes.decode_u32(4) != 2 \
			or bytes.decode_u32(8) != bytes.size() or bytes.decode_u32(16) != 0x4e4f534a:
		problem = "Expected a glTF 2.0 binary."
		return []
	var end := 20 + bytes.decode_u32(12)
	if end > bytes.size():
		problem = "Truncated JSON chunk."
		return []
	var parsed = JSON.parse_string(bytes.slice(20, end).get_string_from_utf8())
	if not parsed is Dictionary or parsed.get("skins", []).size() != 1 or parsed.get("animations", []).is_empty():
		problem = "Expected one skin and embedded motion."
		return []
	for item in parsed.get("buffers", []) + parsed.get("images", []):
		if item.has("uri"):
			problem = "Only self-contained files are accepted."
			return []
	document = parsed
	return bytes


func load_actor(review: RefCounted = null) -> Node3D:
	var bytes := _source()
	if bytes.is_empty():
		return null
	var doc := GLTFDocument.new()
	var data := GLTFState.new()
	var status := doc.append_from_buffer(bytes, "", data)
	if status != OK:
		problem = "Godot glTF import failed (%s)." % error_string(status)
		return null
	texture_count = data.get_images().size()
	for tex in data.get_images():
		if not tex or maxi(tex.get_width(), tex.get_height()) > MAX_EDGE:
			problem = "Missing texture or image exceeds the 2K limit."
			return null
	var model := doc.generate_scene(data, RATE, false, false) as Node3D
	if not model or not _validate(model):
		if model:
			model.free()
		problem = "Skin, animation or triangle coverage did not match the handoff."
		return null
	if review:
		review.prepare(document, data, meshes)
	var visual := Node3D.new()
	visual.name = "VisualRoot"
	visual.rotation.y = PI
	visual.add_child(model)
	return visual


func _validate(model: Node3D) -> bool:
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if rigs.size() != 1 or players.size() != 1:
		return false
	skeleton = rigs[0]
	animator = players[0]
	binds = document.skins[0].joints.size()
	if animator.get_animation_list().size() != document.animations.size() or binds < 1:
		return false
	var expected := 0
	for mesh in document.meshes:
		for part in mesh.primitives:
			if part.get("mode", 4) != 4 or not part.has("indices"):
				return false
			expected += int(document.accessors[int(part.indices)].count) / 3
	for item: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not item.skin or item.get_node_or_null(item.skeleton) != skeleton or not item.mesh:
			return false
		if item.skin.get_bind_count() != binds:
			return false
		for bind in binds:
			var joint := item.skin.get_bind_bone(bind)
			if joint < 0 or joint >= skeleton.get_bone_count():
				return false
		for i in item.mesh.get_surface_count():
			var arrays := item.mesh.surface_get_arrays(i)
			vertices += arrays[Mesh.ARRAY_VERTEX].size()
			triangles += arrays[Mesh.ARRAY_INDEX].size() / 3
		meshes.append(item)
	return triangles == expected and triangles > 0 and meshes.size() == document.meshes.size()
