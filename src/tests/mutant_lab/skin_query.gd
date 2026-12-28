extends RefCounted
## Lab-only intersection against the current animated surface. No physics-body
## edits, damage classification, persistent meshes or per-frame GPU readback.

const BATCH := 48
const EPSILON := 0.0001

class Batch:
	var first: int
	var end: int
	var joints := PackedInt32Array()
	var boxes: Array[AABB] = []
	var bounds: AABB

var meshes: Array[MeshInstance3D] = []
var visual: Node3D
var rig: Skeleton3D
var skin: Skin
var original := PackedVector3Array()
var corners := PackedInt32Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var transforms: Array[Transform3D] = []
var batches: Array[Batch] = []
var points := PackedVector3Array()
var updated := PackedInt32Array()
var initialized := false
var current := false
var version := 0
var checked := 0
var skinned := 0


func setup(root: Node3D, skeleton: Skeleton3D, parts: Array[MeshInstance3D]) -> bool:
	if parts.is_empty() or rig or not root or not skeleton or not parts[0] or not parts[0].skin:
		return false
	if not root.is_ancestor_of(skeleton):
		return false
	visual = root
	rig = skeleton
	skin = parts[0].skin
	transforms.resize(skin.get_bind_count())
	for j in transforms.size():
		var joint := skin.get_bind_bone(j)
		if joint < 0 or joint >= rig.get_bone_count() or not skin.get_bind_pose(j).is_finite():
			return false
	for item in parts:
		if not item or not root.is_ancestor_of(item) or item.skin != skin:
			return false
		if item.get_node_or_null(item.skeleton) != rig:
			return false
		if not item.mesh is ArrayMesh or item.mesh.get_surface_count() == 0:
			return false
		for i in item.mesh.get_surface_count():
			if item.mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
				return false
			if not _append(item.mesh.surface_get_arrays(i)):
				return false
		meshes.append(item)
	points.resize(original.size())
	updated.resize(original.size())
	initialized = not batches.is_empty()
	return initialized


func _append(arrays: Array) -> bool:
	for field in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
		if arrays[field] == null or arrays[field].is_empty():
			return false
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var links: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if w.size() != 4 * vertices.size() or links.size() != w.size() or indices.size() % 3:
		return false
	for j in vertices.size():
		var total := 0.0
		for k in range(4 * j, 4 * j + 4):
			if w[k] < 0.0 or not is_finite(w[k]) or links[k] < 0 or links[k] >= transforms.size():
				return false
			total += w[k]
		if absf(total - 1.0) > EPSILON or not vertices[j].is_finite():
			return false
	var first := corners.size()
	for j in indices:
		if j < 0 or j >= vertices.size():
			return false
		corners.append(original.size() + j)
	original.append_array(vertices)
	weights.append_array(w)
	bones.append_array(links)
	_cluster(first, corners.size())
	_partition(first, corners.size())
	return true


# Sort triangle centres into a single Morton order once. Vertex and skin
# arrays remain in native order. Nearby faces are more likely to share bounds.
static func _spread(n: int) -> int:
	n = (n | n << 16) & 0x030000ff
	n = (n | n << 8) & 0x0300f00f
	n = (n | n << 4) & 0x030c30c3
	return (n | n << 2) & 0x09249249


func _cluster(first: int, end: int) -> void:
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


func _partition(first: int, end: int) -> void:
	for offset in range(first, end, 3 * BATCH):
		var box := Batch.new()
		box.first = offset
		box.end = mini(end, offset + 3 * BATCH)
		var supports := {}
		for i in range(box.first, box.end):
			var j := corners[i]
			for link in range(4 * j, 4 * j + 4):
				if weights[link] <= 0:
					continue
				var bind := bones[link]
				if not supports.has(bind):
					supports[bind] = AABB(original[j], Vector3.ZERO)
				else:
					supports[bind] = supports[bind].expand(original[j])
		for bind: int in supports:
			box.joints.append(bind)
			box.boxes.append(supports[bind])
		batches.append(box)


func refresh() -> bool:
	current = false
	if not initialized or not is_instance_valid(visual) or not is_instance_valid(rig):
		return false
	for part in meshes:
		if not is_instance_valid(part) or not part.is_visible_in_tree():
			return false
		for i in part.get_blend_shape_count():
			if part.get_blend_shape_value(i) != 0.0:
				return false
	if not visual.global_transform.is_finite() or is_zero_approx(visual.global_basis.determinant()):
		return false
	# A skinned vertex lies within the union's bounding box by convexity.
	# Pad for non-unit weight sums caused by the renderer's packing.
	var root := visual.global_transform.affine_inverse() * rig.global_transform
	for j in transforms.size():
		transforms[j] = root * rig.get_bone_global_pose(skin.get_bind_bone(j)) * skin.get_bind_pose(j)
		if not transforms[j].is_finite():
			return false
	for box in batches:
		var bounds := transforms[box.joints[0]] * box.boxes[0]
		for i in range(1, box.joints.size()):
			bounds = bounds.merge(transforms[box.joints[i]] * box.boxes[i])
		box.bounds = bounds.grow(EPSILON * (1.0 + maxf(bounds.position.length(), bounds.end.length())))
	version += 1
	skinned = 0
	current = true
	return true


# Precondition for batched calls to point() and segment() is a successful
# refresh() on the same pose. Use shot() for an individual camera ray.
func point(j: int) -> Vector3:
	if updated[j] != version:
		var xyz := Vector3.ZERO
		for k in range(4 * j, 4 * j + 4):
			if weights[k] > 0.0:
				xyz += (transforms[bones[k]] * original[j]) * weights[k]
		updated[j] = version
		points[j] = xyz
		skinned += 1
	return points[j]


func segment(origin: Vector3, end: Vector3) -> Dictionary:
	checked = 0
	if not current or not origin.is_finite() or not end.is_finite() or end == origin:
		return {}
	var inv := visual.global_transform.affine_inverse()
	var a := inv * origin
	var b := inv * end
	var nearest := INF
	var face := -1
	var hit := Vector3.ZERO
	for box in batches:
		if box.bounds.intersects_segment(a, b) == null:
			continue
		checked += (box.end - box.first) / 3
		for i in range(box.first, box.end, 3):
			var contact = Geometry3D.segment_intersects_triangle(a, b,
				point(corners[i]), point(corners[i + 1]), point(corners[i + 2]))
			if contact != null and a.distance_squared_to(contact) < nearest:
				nearest = a.distance_squared_to(contact)
				face = i
				hit = contact
	if face == -1:
		return {}
	var v := points[corners[face]]
	var n := (points[corners[face + 1]] - v).cross(points[corners[face + 2]] - v)
	var normal := (inv.basis.transposed() * n).normalized()
	if normal.dot(end - origin) > 0.0:
		normal = -normal
	return {"position": visual.to_global(hit), "normal": normal}


# The caller obtains the nearest world hit with the actor's movement body
# excluded. Cover wins a tie. Only a live target can receive this ray.
func shot(body: CharacterBody3D, origin: Vector3, end: Vector3, world: Dictionary) -> Dictionary:
	if not is_instance_valid(body) or (body.collision_layer & 1) == 0 or not refresh():
		return world
	if not body.is_ancestor_of(visual):
		return world
	var result := segment(origin, end)
	if result.is_empty():
		return world
	if world and origin.distance_squared_to(world.position) <= origin.distance_squared_to(result.position):
		return world
	result.collider = body
	return result
