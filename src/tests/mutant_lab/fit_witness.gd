extends SceneTree
## Opt-in lab check. Compare the accelerated ray to a full triangle scan.
## On a graphical renderer also compare every vertex to Godot's native bake.

const Query = preload("res://tests/mutant_lab/skin_query.gd")
const RANGE = preload("res://tests/mutant_lab/range.tscn")


class RaySession extends "res://gameplay/session.gd":
	# Use the project's collision query without loading a campaign.
	func _ready() -> void:
		set_physics_process(false)
		# Session creates these detached nodes before its usual startup.
		sounds.free()
		shake.free()


var game := RaySession.new()
var lab
var query := Query.new()
var indices := PackedInt32Array()
var origin := Vector3.ZERO
var counts := [0, 0, 0] # surface hits, capsule misses and empty capsule hits
var rays := 0
var max_error := 0.0
var graphical := false
var test_end := Vector3.ZERO


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	graphical = DisplayServer.get_name() != "headless"
	lab = RANGE.instantiate()
	root.add_child(lab)
	lab.add_child(game)
	lab.frozen = true
	if not lab.animator or not query.setup(lab.visual, lab.cast.skeleton, lab.cast.meshes):
		_fail("Supply an indexed, four- or eight-weight rig supported by the lab.")
		return
	if not _check_indices():
		_fail("Triangle duplication or loss during partitioning.")
		return
	await physics_frame
	await physics_frame
	origin = lab.player.camera.global_position
	if query.segment(origin, lab.body.global_position):
		_fail("Returned a hit before sampling.")
		return
	for clip in lab.clips.size():
		lab.play(clip)
		for t in [0.0, 0.25, 0.75]:
			lab.sample(t * lab.animator.current_animation_length)
			lab.cast.skeleton.force_update_all_bone_transforms()
			for yaw in [0.0, 0.85]:
				lab.body.rotation.y = PI + yaw
				await physics_frame
				await physics_frame
				if graphical:
					await RenderingServer.frame_post_draw
				if not query.refresh() or not _check_pose() or not _check_grid():
					_fail("Failed pose, bounds or ray comparison.")
					return
	if not await _check_cover():
		_fail("Failed nearest cover, inactive or hidden mesh check.")
		return
	print("PRIVATE rays=", rays, " surface=", counts[0], " capsule missed=", counts[1],
		" capsule extra=", counts[2], " baked=", graphical)
	if graphical:
		print("PRIVATE peak bake error mm=", max_error * 1000.0)
	print("PASS animated surface | full scan, movement body, occlusion and inactive target")
	lab.free()
	await process_frame
	quit()


func _faces(data: PackedInt32Array) -> Dictionary:
	var found := {}
	for i in range(0, data.size(), 3):
		var key := Vector3i(data[i], data[i + 1], data[i + 2])
		found[key] = found.get(key, 0) + 1
	return found


func _check_indices() -> bool:
	var start := 0
	for item: MeshInstance3D in lab.cast.meshes:
		for surface in item.mesh.get_surface_count():
			var data := item.mesh.surface_get_arrays(surface)
			for j: int in data[Mesh.ARRAY_INDEX]:
				indices.append(j + start)
			start += data[Mesh.ARRAY_VERTEX].size()
	return start == query.original.size() and _faces(indices) == _faces(query.corners)


func _check_pose() -> bool:
	for box in query.batches:
		var bounds := query.bounds_for(box)
		for i in range(box.first, box.end):
			if not bounds.has_point(query.point(query.corners[i])):
				return false
	if not graphical:
		return true
	var inv: Transform3D = lab.visual.global_transform.affine_inverse()
	var j := 0
	for item: MeshInstance3D in lab.cast.meshes:
		var mesh := item.bake_mesh_from_current_skeleton_pose()
		if not mesh:
			return false
		for surface in mesh.get_surface_count():
			var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for p in (inv * item.global_transform) * vertices:
				if j >= query.points.size():
					return false
				max_error = maxf(max_error, p.distance_to(query.point(j)))
				j += 1
	return j == query.points.size() and max_error < 0.0004


func _nearest(a: Vector3, b: Vector3) -> Variant:
	var vertices: PackedVector3Array = query.points
	var first := INF
	var closest = null
	for i in range(0, indices.size(), 3):
		var contact = Geometry3D.segment_intersects_triangle(a, b,
			vertices[indices[i]], vertices[indices[i + 1]], vertices[indices[i + 2]])
		if contact != null and a.distance_squared_to(contact) < first:
			closest = contact
			first = a.distance_squared_to(contact)
	return closest


func _trace(end: Vector3, exclude_body: bool) -> Dictionary:
	var ids: Array[RID] = [lab.player.get_rid()]
	if exclude_body:
		ids.append(lab.body.get_rid())
	return game.ray(origin, end, ids)


func _check_grid() -> bool:
	var camera: Camera3D = lab.player.camera
	var inv: Transform3D = lab.visual.global_transform.affine_inverse()
	test_end = Vector3.ZERO
	var nearest := INF
	for y in 25:
		for x in range(11, 34):
			var uv := (Vector2(x, y) + Vector2(0.5, 0.5)) * root.get_visible_rect().size / Vector2(45, 25)
			var d := camera.project_ray_normal(uv)
			var end := origin + 8 * d
			rays += 1
			var live: Dictionary = query.segment(origin, end)
			var full = _nearest(inv * origin, inv * end)
			if live.is_empty() != (full == null):
				return false
			var capsule: bool = _trace(end, false).get("collider") == lab.body
			if not live:
				counts[2] += int(capsule)
				continue
			var n: Vector3 = live.normal
			if not n.is_normalized() or n.dot(d) > 1e-6:
				return false
			if lab.visual.to_global(full).distance_to(live.position) > 0.00001:
				return false
			counts[0] += 1
			counts[1] += int(not capsule)
			var offset := Vector2(x - 22, y - 12).length_squared()
			if offset >= nearest:
				continue
			if query.shot(lab.body, origin, end, _trace(end, true)).get("collider") == lab.body:
				test_end = end
				nearest = offset
	return test_end != Vector3.ZERO


func _check_cover() -> bool:
	var world := _trace(test_end, true)
	var live: Dictionary = query.shot(lab.body, origin, test_end, world)
	if live.get("collider") != lab.body:
		return false
	var point: Vector3 = live.position
	if query.segment(origin, origin.lerp(point, 0.9)) or query.segment(origin, origin):
		return false
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.1
	collider.shape = box
	wall.add_child(collider)
	lab.add_child(wall)
	wall.global_position = origin.lerp(point, 0.6)
	await physics_frame
	await physics_frame
	var front := _trace(test_end, true)
	if front.get("collider") != wall or query.shot(lab.body, origin, test_end, front).get("collider") != wall:
		return false
	wall.global_position = point + point.direction_to(test_end) * 0.3
	await physics_frame
	await physics_frame
	var back := _trace(test_end, true)
	if back.get("collider") != wall or query.shot(lab.body, origin, test_end, back).get("collider") != lab.body:
		return false
	var tie := {"position": point, "collider": wall}
	if query.shot(lab.body, origin, test_end, tie).get("collider") != wall:
		return false
	lab.visual.hide()
	if query.shot(lab.body, origin, test_end, back) != back or query.segment(origin, test_end):
		return false
	lab.visual.show()
	for item: MeshInstance3D in lab.cast.meshes:
		if item.get_blend_shape_count() > 0:
			item.set_blend_shape_value(0, 0.5)
			if query.refresh() or query.segment(origin, test_end):
				return false
			item.set_blend_shape_value(0, 0.0)
			break
	if query.shot(lab.body, origin, test_end, back).get("collider") != lab.body:
		return false
	lab.body.collision_layer = 2
	if query.shot(lab.body, origin, test_end, back) != back:
		return false
	lab.body.collision_layer = 0
	return query.shot(lab.body, origin, test_end, back) == back


func _fail(reason: String) -> void:
	push_error(reason)
	lab.free()
	quit(1)
