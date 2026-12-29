extends RefCounted
## Unify rigid item surfaces in carrier coordinates without rewriting the mesh.
## Only a stationary rotor at its checked neutral transform is supported here.

const Held = preload("res://tests/mutant_lab/held.gd")
const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const MAX_POINTS := 250000
const MAX_TRIANGLES := 200000

var vertices := PackedVector3Array()
var indices := PackedInt32Array()


static func neutral(gear: Held) -> bool:
	if not gear.intact():
		return false
	var rotor := gear.rotor
	return not rotor or (rotor.phase == 0 and rotor.angle == 0 and rotor.drive == 0 and
			rotor.moving.transform.is_equal_approx(rotor.neutral) and
			rotor.fixed.transform.is_equal_approx(rotor.neutral))


func _add(node: MeshInstance3D, owner: Node3D) -> bool:
	if not node.mesh or node.skin or node.mesh.get_blend_shape_count() != 0:
		return false
	var cursor := node as Node3D
	var local := Transform3D.IDENTITY
	while cursor and cursor != owner:
		local = cursor.transform * local
		cursor = cursor.get_parent() as Node3D
	if not cursor or not local.is_finite() or local.basis.determinant() <= 0:
		return false
	for k in node.mesh.get_surface_count():
		var arrays := node.mesh.surface_get_arrays(k)
		if not arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array or not arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
			return false
		var points: PackedVector3Array = local * arrays[Mesh.ARRAY_VERTEX]
		var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if points.is_empty() or vertices.size() + points.size() > MAX_POINTS:
			return false
		if faces.is_empty() or faces.size() % 3 or indices.size() + faces.size() > MAX_TRIANGLES * 3:
			return false
		for v in points:
			if not v.is_finite() or v.length() > 12:
				return false
		for j in faces.size():
			if faces[j] < 0 or faces[j] >= points.size():
				return false
			faces[j] += vertices.size()
		indices.append_array(faces)
		vertices.append_array(points)
	return true


func collect(gear: Held) -> bool:
	if not vertices.is_empty() or not neutral(gear):
		return false
	var prop := gear.rotor.original if gear.rotor else gear.item
	var nodes := prop.find_children("*", "MeshInstance3D", true, false)
	if prop is MeshInstance3D:
		nodes.push_front(prop)
	for node in nodes:
		if not _add(node, gear.carrier):
			return false
	return not indices.is_empty()


func write(path: String, gear: Held) -> bool:
	if not Paths.unused(path) or not collect(gear):
		return false
	var stream := FileAccess.open(path, FileAccess.WRITE)
	if not stream:
		return false
	stream.store_buffer("MLS1".to_ascii_buffer())
	stream.store_buffer(gear.loadout_pin.hex_decode())
	stream.store_buffer(gear.stance_pin.hex_decode())
	stream.store_32(vertices.size())
	stream.store_32(indices.size())
	stream.store_buffer(vertices.to_byte_array())
	stream.store_buffer(indices.to_byte_array())
	var ok := stream.get_error() == OK and stream.get_position() == 76 + 12 * vertices.size() + 4 * indices.size()
	stream.close()
	return ok


func digest() -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(vertices.to_byte_array())
	hash.update(indices.to_byte_array())
	return hash.finish().hex_encode()


func edge(a: int, b: int) -> bool:
	if a == b or a < 0 or b < 0 or a >= vertices.size() or b >= vertices.size():
		return false
	for k in range(0, indices.size(), 3):
		if indices[k] == a or indices[k + 1] == a or indices[k + 2] == a:
			if indices[k] == b or indices[k + 1] == b or indices[k + 2] == b:
				return true
	return false
