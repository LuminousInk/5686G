extends RefCounted
## Offline witness only. Match each imported triangle corner and its
## material against the compacted parts, preserving winding and UVs.

const Parts = preload("res://tests/mutant_lab/release_parts.gd")


static func _same(a: Array, b: Array, left: int, right: int) -> bool:
	for slot in Parts.SUPPORTED:
		if a[slot] == null:
			if b[slot] != null:
				return false
			continue
		if b[slot] == null:
			return false
		if slot == Mesh.ARRAY_TANGENT:
			for j in 4:
				if absf(a[slot][4 * left + j] - b[slot][4 * right + j]) > 0.0005:
					return false
		elif slot == Mesh.ARRAY_NORMAL:
			if a[slot][left].distance_to(b[slot][right]) > 0.0005:
				return false
		elif a[slot][left] != b[slot][right]:
			return false
	return true


static func corners(parts: Parts, groups: Array) -> int:
	var mesh := parts.original.mesh
	var source := mesh.surface_get_arrays(0)
	var faces: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	if faces.size() != groups.size() * 3 or parts.pieces.size() != Parts.COUNT:
		return 0
	var marks := PackedInt32Array()
	var arrays: Array[Array] = []
	var total := 0
	for piece in parts.pieces:
		if piece.mesh.get_surface_count() != 1 or piece.mesh.surface_get_material(0) != mesh.surface_get_material(0):
			return 0
		var fields := piece.mesh.surface_get_arrays(0)
		arrays.append(fields)
		marks.append(0)
		total += fields[Mesh.ARRAY_VERTEX].size()
	if source[Mesh.ARRAY_VERTEX].size() != total:
		return 0
	for i in faces.size():
		var slot := int(groups[i / 3])
		var part := arrays[slot]
		if marks[slot] >= part[Mesh.ARRAY_INDEX].size():
			return 0
		var original := faces[i]
		var remapped: int = part[Mesh.ARRAY_INDEX][marks[slot]]
		if not _same(source, part, original, remapped):
			return 0
		marks[slot] += 1
	for k in arrays.size():
		if marks[k] != arrays[k][Mesh.ARRAY_INDEX].size():
			return 0
	return faces.size()
