extends RefCounted
## Reversible display animation for an already separated group of triangles.
## The unmodified import stays hidden. Both display surfaces keep its material.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const FIELDS := ["first", "count", "pivot", "indices"]
const RATE := TAU * 1.55 / 60.0
var original: Node3D
var display: Node3D
var fixed: MeshInstance3D
var moving: MeshInstance3D
var neutral: Transform3D
var about: Vector3
var angle := 0.0
var drive := 0.0
var phase := 0.0


static func valid(data: Variant, faces: int) -> bool:
	if not data is Dictionary or data.size() != FIELDS.size() or not data.has_all(FIELDS):
		return false
	if not Take._integer(data.first, faces) or not Take._integer(data.count, faces) or \
			data.count == 0 or data.first + data.count > faces:
		return false
	return Take._vector(data.pivot, 3) and Take._digest(data.indices)


static func checksum(indices: PackedInt32Array) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(indices.to_byte_array())
	return hash.finish().hex_encode()


static func _slice(arrays: Array, indices: PackedInt32Array, first: int, end: int,
		moving_part: bool, material: Material) -> ArrayMesh:
	var result := ArrayMesh.new()
	var part := arrays.duplicate(false)
	for slot in Mesh.ARRAY_INDEX:
		var channel = arrays[slot]
		if channel == null:
			continue
		if slot not in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT,
				Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			return null
		var step := 4 if slot == Mesh.ARRAY_TANGENT else 1
		if moving_part:
			part[slot] = channel.slice(first * step, end * step)
		else:
			part[slot] = channel.slice(0, first * step) + channel.slice(end * step)
	part[Mesh.ARRAY_INDEX] = indices
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
	if result.get_surface_count() != 1:
		return null
	result.surface_set_material(0, material)
	return result


static func separate(source: ArrayMesh, data: Dictionary) -> Array:
	if not source or source.get_surface_count() != 1 or source.get_blend_shape_count():
		return []
	var arrays := source.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if not valid(data, indices.size() / 3) or checksum(indices) != data.indices:
		return []
	var start := int(data.first) * 3
	var stop := start + int(data.count) * 3
	var turn := indices.slice(start, stop)
	var stay := indices.slice(0, start) + indices.slice(stop)
	var low := source.surface_get_array_len(0)
	var high := 0
	var distinct := {}
	for vertex in turn:
		low = mini(low, vertex)
		high = maxi(high, vertex + 1)
		distinct[vertex] = true
	# Require a complete, disjoint vertex interval. No stretching shared edges.
	if high - low != distinct.size() or low < 0 or high > source.surface_get_array_len(0):
		return []
	for i in stay.size():
		if stay[i] >= high:
			stay[i] -= high - low
		elif stay[i] >= low:
			return []
	for i in turn.size():
		turn[i] -= low
	var material := source.surface_get_material(0)
	var a := _slice(arrays, stay, low, high, false, material)
	var b := _slice(arrays, turn, low, high, true, material)
	return [a, b] if a and b else []


func _piece(mesh: ArrayMesh, template: MeshInstance3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.layers = template.layers
	node.mesh = mesh
	node.transform = neutral
	display.add_child(node)
	return node


func mount(root: Node3D, data: Dictionary, cache: Dictionary, tip: Vector3) -> bool:
	if not root or not root.get_parent() or original:
		return false
	var nodes := root.find_children("*", "MeshInstance3D", true, false)
	if nodes.size() != 1:
		return false
	var node: MeshInstance3D = nodes[0]
	var mesh := node.mesh as ArrayMesh
	if not mesh or mesh.get_surface_count() != 1 or not valid(data, mesh.surface_get_array_index_len(0) / 3):
		return false
	about = Vector3(data.pivot[0], data.pivot[1], data.pivot[2])
	if tip.distance_to(about) > 0.05:
		return false
	var pair: Array
	if cache.has(mesh):
		if cache[mesh].plan != data:
			return false
		pair = cache[mesh].pair
	else:
		pair = separate(mesh, data)
		if pair.is_empty():
			return false
		cache[mesh] = {"plan": data.duplicate(true), "pair": pair}
	neutral = Transform3D.IDENTITY
	var cursor: Node3D = node
	while cursor != root.get_parent():
		neutral = cursor.transform * neutral
		cursor = cursor.get_parent()
	if not neutral.is_finite() or neutral.basis.determinant() <= 0.0:
		return false
	original = root
	original.hide()
	display = Node3D.new()
	original.get_parent().add_child(display)
	fixed = _piece(pair[0], node)
	moving = _piece(pair[1], node)
	return true


func intact() -> bool:
	return is_instance_valid(original) and not original.visible and is_instance_valid(display) and \
			original.get_parent() == display.get_parent() and is_instance_valid(fixed) and \
			is_instance_valid(moving) and fixed.get_parent() == display and moving.get_parent() == display and \
			fixed.visible and moving.visible and fixed.mesh != null and moving.mesh != null


func reset() -> void:
	angle = 0.0
	phase = 0.0
	drive = 0.0
	moving.transform = neutral


func step(active: bool) -> void:
	var before := drive
	phase = move_toward(phase, 1.0 if active else 0.0, 1.0 / (31.0 if active else 27.0))
	drive = smoothstep(0.0, 1.0, phase)
	if before + drive == 0.0:
		return
	angle = fposmod(angle + RATE * 0.5 * (before + drive), TAU)
	var rotation := Basis(Vector3.BACK, angle)
	moving.transform = Transform3D(rotation, about - rotation * about) * neutral
