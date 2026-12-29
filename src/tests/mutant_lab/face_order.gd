extends RefCounted
# Sort triangle centres into a single Morton order once. Vertex and skin
# arrays remain in native order. Nearby faces are more likely to share bounds.
static func _spread(n: int) -> int:
	n = (n | n << 16) & 0x030000ff
	n = (n | n << 8) & 0x0300f00f
	n = (n | n << 4) & 0x030c30c3
	return (n | n << 2) & 0x09249249


static func arrange(original: PackedVector3Array, corners: PackedInt32Array, first: int, end: int) -> void:
	var bounds := AABB(original[corners[first]], Vector3.ZERO)
	for i in range(first, end):
		bounds = bounds.expand(original[corners[i]])
	var scale := 1022.0 / maxf(bounds.get_longest_axis_size(), 0.000001)
	var keys := PackedInt64Array()
	for i in range(first, end, 3):
		var centre := (original[corners[i]] + original[corners[i + 1]] +
			original[corners[i + 2]]) / 3.0
		var q := Vector3i((centre - bounds.position) * scale)
		var key := _spread(q.x) | (_spread(q.y) << 1) | (_spread(q.z) << 2)
		keys.append((key << 32) | i)
	keys.sort()
	var source := corners.slice(first, end)
	for j in keys.size():
		var i := (keys[j] & 0xffffffff) - first
		for k in 3:
			corners[first + j * 3 + k] = source[i + k]
