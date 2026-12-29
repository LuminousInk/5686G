extends RefCounted
## A local-space query on an approved rigid mesh. Use the actual surface
## arrays to preserve narrow gaps and seams on small articulated pieces.

const Order = preload("res://tests/mutant_lab/face_order.gd")
const BLOCK := 32 * 3
const MARGIN := 0.00001

var source: Mesh
var vertices := PackedVector3Array()
var indices := PackedInt32Array()
var boxes: Array[AABB] = []
var bounds: AABB


func _box(first: int, end: int) -> AABB:
	var box := AABB(vertices[indices[first]], Vector3.ZERO)
	for j in range(first + 1, end):
		box = box.expand(vertices[indices[j]])
	return box.grow(MARGIN)


func setup(mesh: Mesh) -> bool:
	if source or not mesh is ArrayMesh or mesh.get_surface_count() < 1:
		return false
	if mesh.get_blend_shape_count() != 0:
		return false
	for surface in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		var data := mesh.surface_get_arrays(surface)
		if data[Mesh.ARRAY_BONES] != null or data[Mesh.ARRAY_WEIGHTS] != null:
			return false
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		if points.is_empty():
			return false
		for p in points:
			if not p.is_finite():
				return false
		if data[Mesh.ARRAY_INDEX] == null:
			if points.size() % 3:
				return false
			for i in points.size():
				indices.append(vertices.size() + i)
		else:
			var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			if faces.is_empty() or faces.size() % 3:
				return false
			for i in faces:
				if i < 0 or i >= points.size():
					return false
				indices.append(vertices.size() + i)
		vertices.append_array(points)
	Order.arrange(vertices, indices, 0, indices.size())
	bounds = _box(0, indices.size())
	for offset in range(0, indices.size(), BLOCK):
		boxes.append(_box(offset, mini(offset + BLOCK, indices.size())))
	source = mesh
	return true


func segment(item: MeshInstance3D, origin: Vector3, end: Vector3) -> Dictionary:
	if not source or not is_instance_valid(item) or not item.is_visible_in_tree() or item.mesh != source:
		return {}
	if not origin.is_finite() or not end.is_finite() or origin == end:
		return {}
	var frame := item.global_transform
	if not frame.is_finite() or frame.basis.determinant() == 0.0:
		return {}
	var inverse := frame.affine_inverse()
	var a := inverse * origin
	var b := inverse * end
	if not inverse.is_finite() or bounds.intersects_segment(a, b) == null:
		return {}
	var nearest := INF
	var at := Vector3.ZERO
	var face := -1
	for k in boxes.size():
		if boxes[k].intersects_segment(a, b) == null:
			continue
		for i in range(k * BLOCK, mini((k + 1) * BLOCK, indices.size()), 3):
			var p = Geometry3D.segment_intersects_triangle(a, b,
					vertices[indices[i]], vertices[indices[i + 1]], vertices[indices[i + 2]])
			if p != null and a.distance_squared_to(p) < nearest:
				at = p
				face = i
				nearest = a.distance_squared_to(p)
	if face < 0:
		return {}
	var start := vertices[indices[face]]
	var n := (vertices[indices[face + 1]] - start).cross(vertices[indices[face + 2]] - start)
	var normal := (inverse.basis.transposed() * n).normalized()
	if normal.dot(end - origin) > 0:
		normal = -normal
	return {"position": frame * at, "normal": normal}
