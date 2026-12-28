extends RefCounted
## Lab-only intersection against the current animated surface. No physics-body
## edits, damage classification, persistent meshes or per-frame GPU readback.

const Order = preload("res://tests/mutant_lab/face_order.gd")
const BATCH := 32
const GROUP := 14
const EPSILON := 0.0001

class Batch:
	var stamp := 0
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
var groups: Array[Batch] = []
var points := PackedVector3Array()
var updated := PackedInt32Array()
var initialized := false
var current := false
var influences := 0
var version := 0
var checked := 0
var skinned := 0
var contact_vertex := -1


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
		if not is_instance_valid(item) or not root.is_ancestor_of(item) or item.skin != skin:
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
	_groups()
	initialized = not groups.is_empty()
	return initialized


# A lineup shares immutable display geometry. Reuse the index only when
# both the actual meshes and ordered binding tables match. Pose caches
# cannot be shared and refresh() is required after every switch.
func reuse(root: Node3D, skeleton: Skeleton3D, parts: Array[MeshInstance3D]) -> bool:
	current = false
	if not initialized or not is_instance_valid(root) or not is_instance_valid(skeleton) or not root.is_ancestor_of(skeleton):
		return false
	if parts.size() != meshes.size() or not is_instance_valid(parts[0]) or not parts[0].skin:
		return false
	var next := parts[0].skin
	if next.get_bind_count() != transforms.size():
		return false
	for i in parts.size():
		var item := parts[i]
		if not is_instance_valid(item) or not is_instance_valid(meshes[i]) or not root.is_ancestor_of(item) or item.skin != next:
			return false
		if item.mesh != meshes[i].mesh or item.get_node_or_null(item.skeleton) != skeleton:
			return false
	for i in transforms.size():
		var joint := next.get_bind_bone(i)
		if joint >= skeleton.get_bone_count() or joint != skin.get_bind_bone(i) or next.get_bind_pose(i) != skin.get_bind_pose(i):
			return false
	visual = root
	rig = skeleton
	skin = next
	meshes.assign(parts)
	return true


func _append(arrays: Array) -> bool:
	for field in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
		if arrays[field] == null or arrays[field].is_empty():
			return false
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var links: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if influences == 0:
		influences = w.size() / vertices.size()
	if influences not in [4, 8] or w.size() != influences * vertices.size():
		return false
	if links.size() != w.size() or indices.size() % 3:
		return false
	for j in vertices.size():
		var total := 0.0
		for k in range(influences * j, influences * (j + 1)):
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
	Order.arrange(original, corners, first, corners.size())
	_partition(first, corners.size())
	return true


func _partition(first: int, end: int) -> void:
	for offset in range(first, end, 3 * BATCH):
		var box := Batch.new()
		box.first = offset
		box.end = mini(end, offset + 3 * BATCH)
		var supports := {}
		for i in range(box.first, box.end):
			var j := corners[i]
			for link in range(influences * j, influences * (j + 1)):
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


func _groups() -> void:
	# Merge each joint's unposed bounds over adjacent Morton batches.
	for j in range(0, batches.size(), GROUP):
		var group := Batch.new()
		group.first = j
		group.end = mini(j + GROUP, batches.size())
		var merged := {}
		for k in range(group.first, group.end):
			var batch := batches[k]
			for i in batch.joints.size():
				var index := batch.joints[i]
				var box := batch.boxes[i]
				merged[index] = box if not merged.has(index) else merged[index].merge(box)
		for joint: int in merged:
			group.joints.append(joint)
			group.boxes.append(merged[joint])
		groups.append(group)


# Refit a coarse group first, then only the candidate triangle batches.
func bounds_for(box: Batch) -> AABB:
	if box.stamp != version:
		var bounds := transforms[box.joints[0]] * box.boxes[0]
		for i in range(1, box.joints.size()):
			bounds = bounds.merge(transforms[box.joints[i]] * box.boxes[i])
		var padding := EPSILON * (1.0 + maxf(bounds.position.length(), bounds.end.length()))
		box.bounds = bounds.grow(padding)
		box.stamp = version
	return box.bounds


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
	version += 1
	skinned = 0
	current = true
	return true


# Precondition for batched calls to point() and segment() is a successful
# refresh() on the same pose. Use shot() for an individual camera ray.
func point(j: int) -> Vector3:
	if updated[j] != version:
		var xyz := Vector3.ZERO
		for k in range(influences * j, influences * (j + 1)):
			if weights[k] > 0.0:
				xyz += (transforms[bones[k]] * original[j]) * weights[k]
		updated[j] = version
		points[j] = xyz
		skinned += 1
	return points[j]


func segment(origin: Vector3, end: Vector3) -> Dictionary:
	contact_vertex = -1
	checked = 0
	if not current or not origin.is_finite() or not end.is_finite() or end == origin:
		return {}
	var inv := visual.global_transform.affine_inverse()
	var a := inv * origin
	var b := inv * end
	var nearest := INF
	var face := -1
	var hit := Vector3.ZERO
	for group in groups:
		if bounds_for(group).intersects_segment(a, b) == null:
			continue
		for index in range(group.first, group.end):
			var box := batches[index]
			if bounds_for(box).intersects_segment(a, b) == null:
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
	contact_vertex = corners[face]
	var v := points[contact_vertex]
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
