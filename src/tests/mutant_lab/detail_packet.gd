extends RefCounted
## One external display packet per source. The manifest pins every payload.
## A failed check leaves the original actor as it was.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const FORMAT := "mutant-lab-detail-1"
const BUDGET := 32 * 1024 * 1024

var digest := ""
var source := ""
var anchors := {}
var triangles := 0
var vertices := 0


static func _hash(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()


static func _anchor(data: Array, count: int) -> String:
	var p: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	return _hash(p.slice(0, count).to_byte_array() + uv.slice(0, count).to_byte_array())


static func _entry(item: Variant) -> bool:
	var fields := ["anchor", "sha256", "count", "original", "indices", "level", "limit"]
	if not item is Dictionary or item.size() != fields.size() or not item.has_all(fields):
		return false
	return Take._digest(item.anchor) and Take._digest(item.sha256) and \
			Take._integer(item.count, 160001) and Take._integer(item.indices, 600001) and \
			Take._integer(item.original, int(item.count) + 1) and item.original > 0 and \
			item.indices > 0 and int(item.indices) % 3 == 0 and Take._integer(item.level, 4) and \
			Take._scalar(item.limit) and item.limit >= 0


static func _arrays(raw: PackedByteArray, n: int) -> Array:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = raw.slice(0, n * 12).to_vector3_array()
	data[Mesh.ARRAY_NORMAL] = raw.slice(n * 12, n * 24).to_vector3_array()
	data[Mesh.ARRAY_TANGENT] = raw.slice(n * 24, n * 40).to_float32_array()
	data[Mesh.ARRAY_TEX_UV] = raw.slice(n * 40, n * 48).to_vector2_array()
	data[Mesh.ARRAY_TEX_UV2] = raw.slice(n * 48, n * 56).to_vector2_array()
	data[Mesh.ARRAY_BONES] = raw.slice(n * 56, n * 88).to_int32_array()
	data[Mesh.ARRAY_WEIGHTS] = raw.slice(n * 88, n * 120).to_float32_array()
	data[Mesh.ARRAY_INDEX] = raw.slice(n * 120).to_int32_array()
	# A rest-space coordinate for optional local material tests.
	data[Mesh.ARRAY_CUSTOM0] = raw.slice(0, n * 12).to_float32_array()
	return data


static func _valid(data: Array, count: int, binds: int) -> bool:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = data[Mesh.ARRAY_TANGENT]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var joints: PackedInt32Array = data[Mesh.ARRAY_BONES]
	for i in count:
		if not points[i].is_finite() or not normals[i].is_finite() or \
				absf(normals[i].length_squared() - 1.0) > 0.0003 or \
				not data[Mesh.ARRAY_TEX_UV][i].is_finite() or not data[Mesh.ARRAY_TEX_UV2][i].is_finite():
			return false
		var t := Vector3(tangents[4*i], tangents[4*i+1], tangents[4*i+2])
		if not t.is_finite() or absf(t.length_squared() - 1.0) > 0.0003 or \
				absf(t.dot(normals[i])) > 0.0002 or absf(tangents[4*i+3]) != 1.0:
			return false
		var sum := 0.0
		for k in 8:
			var slot := 8 * i + k
			if not is_finite(weights[slot]) or weights[slot] < 0 or weights[slot] > 1.0 or \
					joints[slot] < 0 or joints[slot] >= binds:
				return false
			sum += weights[slot]
		if absf(sum - 1.0) > 0.000002:
			return false
	var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for face in faces:
		if face < 0 or face >= count:
			return false
	for i in range(0, faces.size(), 3):
		var a := points[faces[i]]
		var area := (points[faces[i+1]] - a).cross(points[faces[i+2]] - a)
		if not area.is_finite() or area.length_squared() == 0.0:
			return false
	return true


static func _geometry(path: String, item: Dictionary, size: int, binds: int) -> ArrayMesh:
	if not Paths.external(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() != size:
		return null
	var raw := file.get_buffer(size)
	file.close()
	if raw.size() != size or _hash(raw) != item.sha256:
		return null
	var data := _arrays(raw, int(item.count))
	if not _valid(data, int(item.count), binds) or _anchor(data, int(item.original)) != item.anchor:
		return null
	var mesh := ArrayMesh.new()
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | \
			(Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, flags)
	if mesh.get_surface_count() != 1:
		return null
	return mesh


func load_packet(actor, path: String, expected: String) -> bool:
	if not digest.is_empty() or not actor:
		return false
	var packet := Take.read(path, expected)
	if packet.size() != 3 or packet.get("format") != FORMAT or not Take._digest(packet.get("source")) \
			or packet.source != actor.source_digest or not packet.get("surfaces") is Array or \
			packet.surfaces.size() != actor.meshes.size() or packet.surfaces.size() not in range(1, 17):
		return false
	var loaded := {}
	var remaining := BUDGET
	var total := Vector2i.ZERO
	for i in packet.surfaces.size():
		var item = packet.surfaces[i]
		if not _entry(item) or loaded.has(item.anchor):
			return false
		var size := 120 * int(item.count) + 4 * int(item.indices)
		remaining -= size
		if remaining < 0:
			return false
		var file := path.get_base_dir().path_join("%d.bin" % i)
		var mesh := _geometry(file, item, size, actor.binds)
		if not mesh:
			return false
		loaded[item.anchor] = {"mesh": mesh, "original": int(item.original), "level": int(item.level)}
		total += Vector2i(int(item.count), int(item.indices) / 3)
	anchors = loaded
	vertices = total.x
	triangles = total.y
	digest = expected
	source = packet.source
	return true


static func _skinning(a: Array, b: Array, count: int) -> bool:
	if a[Mesh.ARRAY_BONES].size() != 4 * count or \
			b[Mesh.ARRAY_BONES].size() != 8 * b[Mesh.ARRAY_VERTEX].size():
		return false
	for i in count:
		for k in 4:
			if a[Mesh.ARRAY_BONES][4*i+k] != b[Mesh.ARRAY_BONES][8*i+k] or \
					absf(a[Mesh.ARRAY_WEIGHTS][4*i+k] - b[Mesh.ARRAY_WEIGHTS][8*i+k]) > 0.00002 or \
					b[Mesh.ARRAY_WEIGHTS][8*i+k+4] != 0.0:
				return false
	return true


func resolve(actor) -> Array[ArrayMesh]:
	if digest.is_empty() or not actor or actor.source_digest != source or actor.meshes.size() != anchors.size():
		return []
	var used := {}
	var result: Array[ArrayMesh] = []
	for item: MeshInstance3D in actor.meshes:
		if not is_instance_valid(item) or not item.mesh or item.mesh.get_surface_count() != 1:
			return []
		var base := item.mesh.surface_get_arrays(0)
		var count: int = base[Mesh.ARRAY_VERTEX].size()
		if base[Mesh.ARRAY_TEX_UV] == null or base[Mesh.ARRAY_TEX_UV2] == null:
			return []
		var key := _anchor(base, count)
		if not anchors.has(key) or used.has(key):
			return []
		used[key] = true
		var record: Dictionary = anchors[key]
		var mesh: ArrayMesh = record.mesh
		var expected: int = base[Mesh.ARRAY_INDEX].size() * (1 << (2 * int(record.level)))
		if record.original != count or mesh.surface_get_array_index_len(0) != expected:
			return []
		var high := mesh.surface_get_arrays(0)
		if base[Mesh.ARRAY_TEX_UV2] != high[Mesh.ARRAY_TEX_UV2].slice(0, count) or \
				not _skinning(base, high, count):
			return []
		result.append(mesh)
	return result
