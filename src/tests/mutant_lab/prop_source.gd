extends RefCounted
## Static, local GLBs for held equipment. Never instantiate a scene from a path.
## A digest confirms input identity. Distribution rights require separate review.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const Source = preload("res://tests/mutant_lab/wearable_source.gd")
const Yard = preload("res://tests/mutant_lab/rail_yard.gd")
const FIELDS := ["path", "sha256", "triangles", "offset", "rotation", "scale"]
const EXT := "KHR_materials_pbrSpecularGlossiness"
const MAX_TRIANGLES := 65000
var originals := {}
var rotor_meshes := {}
var reused := 0


static func valid(entry: Variant) -> bool:
	if not entry is Dictionary or entry.size() != FIELDS.size() or not entry.has_all(FIELDS):
		return false
	if not entry.path is String or entry.path.get_extension().to_lower() != "glb" or \
			not Paths.external(entry.path) or not Take._digest(entry.sha256):
		return false
	if not Take._integer(entry.triangles, MAX_TRIANGLES + 1) or entry.triangles < 1 or \
			not Take._scalar(entry.scale) or entry.scale <= 0.0 or entry.scale > 1000.0:
		return false
	if not Take._vector(entry.offset, 3) or not Take._vector(entry.rotation, 4):
		return false
	var q: Array = entry.rotation
	return absf(Quaternion(q[0], q[1], q[2], q[3]).length_squared() - 1.0) < 0.0001


static func _local(value: Variant, depth := 0) -> bool:
	if depth > 24:
		return false
	if value is Dictionary:
		for key in value:
			if key in ["uri", "sparse", "targets"] or not _local(value[key], depth + 1):
				return false
			if key == "extensions":
				if not value[key] is Dictionary or value[key].keys() != [EXT]:
					return false
	elif value is Array:
		for child in value:
			if not _local(child, depth + 1):
				return false
	return true


static func _layout(data: Dictionary, length: int, triangles: int) -> bool:
	if not _local(data) or data.has("skins") or data.has("animations") or data.has("cameras"):
		return false
	for key in ["extensionsUsed", "extensionsRequired"]:
		if data.has(key) and data[key] != [EXT]:
			return false
	for key in ["meshes", "nodes", "buffers", "bufferViews", "accessors", "scenes"]:
		if not data.get(key) is Array or data[key].is_empty() or data[key].size() > 1024:
			return false
	if data.scenes.size() != 1 or data.buffers.size() != 1 or not data.buffers[0] is Dictionary:
		return false
	if not Take._integer(data.buffers[0].get("byteLength"), length + 1):
		return false
	var limit := int(data.buffers[0].byteLength)
	for view in data.bufferViews:
		if not view is Dictionary or view.get("buffer") != 0 or \
				not Take._integer(view.get("byteLength"), limit + 1) or view.byteLength == 0 or \
				not Take._integer(view.get("byteOffset", 0), limit) or view.get("byteOffset", 0) + view.byteLength > limit:
			return false
	for item in data.accessors:
		if not item is Dictionary or not Take._integer(item.get("count"), 3 * MAX_TRIANGLES + 1) or \
				not Take._integer(item.get("bufferView"), data.bufferViews.size()):
			return false
	var indices := 0
	for mesh in data.meshes:
		if not mesh is Dictionary or not mesh.get("primitives") is Array:
			return false
		for part in mesh.primitives:
			if not part is Dictionary or part.get("mode", 4) != 4 or not part.get("attributes") is Dictionary:
				return false
			if not part.attributes.has_all(["POSITION", "NORMAL"]) or \
					not Take._integer(part.get("indices"), data.accessors.size()):
				return false
			var count := int(data.accessors[int(part.indices)].count)
			if count < 3 or count % 3:
				return false
			indices += count
	return indices == triangles * 3


static func check(raw: PackedByteArray, triangles: int) -> bool:
	if raw.size() < 32 or raw.size() > Source.MAX_BYTES or raw.decode_u32(0) != 0x46546c67:
		return false
	if raw.decode_u32(4) != 2 or raw.decode_u32(8) != raw.size() or raw.decode_u32(16) != 0x4e4f534a:
		return false
	var end := 20 + raw.decode_u32(12)
	if end > 2097152 or end % 4 or end + 8 > raw.size() or raw.decode_u32(end + 4) != 0x004e4942:
		return false
	if raw.decode_u32(end) != raw.size() - end - 8:
		return false
	var json := JSON.new()
	if json.parse(raw.slice(20, end).get_string_from_utf8()) != OK or not json.data is Dictionary:
		return false
	var data: Dictionary = json.data
	if not _layout(data, raw.size() - end - 8, triangles):
		return false
	var images = data.get("images", [])
	if not images is Array or images.size() > 32:
		return false
	for image in images:
		if not Source._image(raw, end + 8, data.bufferViews, image):
			return false
	return true


static func _inspect(node: Node) -> int:
	if node.get_script() or node.get_class() not in ["MeshInstance3D", "Node3D"]:
		return -1
	var count := 0
	if node is MeshInstance3D:
		var mesh := (node as MeshInstance3D).mesh
		if not mesh is ArrayMesh or node.skin or mesh.get_surface_count() == 0:
			return -1
		node.layers = Yard.SUBJECT_LAYER
		for i in mesh.get_surface_count():
			if mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
				return -1
			var length: int = (mesh as ArrayMesh).surface_get_array_index_len(i)
			if length < 3 or length % 3:
				return -1
			count += length
	for child in node.get_children():
		var below := _inspect(child)
		if below < 0:
			return -1
		count += below
	return count


static func open(entry: Dictionary) -> Node3D:
	if not valid(entry):
		return null
	var file := FileAccess.open(entry.path, FileAccess.READ)
	if not file or file.get_length() > Source.MAX_BYTES:
		return null
	var bytes := file.get_buffer(file.get_length())
	file.close()
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	if hash.finish().hex_encode() != entry.sha256 or not check(bytes, int(entry.triangles)):
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(bytes, "", state) != OK:
		return null
	for texture in state.get_images():
		if not texture or maxi(texture.get_width(), texture.get_height()) > Source.MAX_EDGE:
			return null
	var scene := doc.generate_scene(state) as Node3D
	if not scene:
		return null
	if _inspect(scene) != int(entry.triangles) * 3:
		scene.free()
		return null
	var pivot := Node3D.new()
	var q: Array = entry.rotation
	var p: Array = entry.offset
	pivot.quaternion = Quaternion(q[0], q[1], q[2], q[3]).normalized()
	pivot.scale = Vector3.ONE * float(entry.scale)
	pivot.position = Vector3(p[0], p[1], p[2])
	pivot.add_child(scene)
	return pivot


func instance(entry: Dictionary) -> Node3D:
	# One assembly pass only. Entirely identical entries can share immutable
	# mesh and texture resources while the transformed nodes remain separate.
	if not valid(entry):
		return null
	if originals.has(entry.path):
		var prior: Dictionary = originals[entry.path]
		if prior.entry == entry and is_instance_valid(prior.pivot):
			var copy := (prior.pivot as Node3D).duplicate(0) as Node3D
			if copy and _inspect(copy) == int(entry.triangles) * 3:
				# A rotating display hides only the first mount's original pivot.
				copy.show()
				reused += 1
				return copy
			if copy:
				copy.free()
			return null
	var pivot := open(entry)
	if pivot:
		originals[entry.path] = {"entry": entry.duplicate(true), "pivot": pivot}
	return pivot
