extends "res://tests/mutant_lab/shadow_witness.gd"
## Inspect the triangles in the actual distant shadow caster. A group made
## entirely of moving barrel assemblies must have no combined equipment.

const Pack = preload("res://tests/mutant_lab/equipment_shadow.gd")
const Contacts = preload("res://tests/mutant_lab/equipped_surface.gd")
var packed_rows := PackedInt32Array()
var surfaces := 0
var corners := 0
var peak := 0.0
var aim_error := 0.0


func _shape(pack: Pack) -> bool:
	var combined := pack.geometry.surface_get_arrays(0)
	var world := pack.caster.global_transform
	var points: PackedVector3Array = world * combined[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = combined[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = combined[Mesh.ARRAY_INDEX]
	var outward := world.basis.inverse().transposed()
	var offset := 0
	var cursor := 0
	for piece in pack.pieces:
		var part := piece.node
		if not part.is_visible_in_tree() or part.mesh != piece.surface or part.get_active_material(0) != piece.material:
			return false
		var original := piece.surface.surface_get_arrays(0)
		var expected: PackedVector3Array = part.global_transform * original[Mesh.ARRAY_VERTEX]
		var surface_normals: PackedVector3Array = original[Mesh.ARRAY_NORMAL]
		var basis := part.global_basis.inverse().transposed()
		if offset + expected.size() > points.size():
			return false
		for i in expected.size():
			var a := (basis * surface_normals[i]).normalized()
			var b := (outward * normals[i + offset]).normalized()
			peak = maxf(peak, expected[i].distance_to(points[offset + i]))
			aim_error = maxf(aim_error, a.distance_to(b))
		for face in original[Mesh.ARRAY_INDEX]:
			if cursor >= indices.size() or indices[cursor] != offset + face:
				return false
			cursor += 1
		offset += expected.size()
	corners += cursor
	return cursor == indices.size() and points.size() == offset and peak < 0.00002 and aim_error < 0.0005


func _eligible() -> bool:
	var shades := line.shadows
	if not shades or not shades.step(null):
		return false
	for i in team.guns.size():
		var gear := team.guns[i].gear
		var targets: Array[MeshInstance3D] = []
		var pack := shades.rows[i].equipment
		if not gear.rotor:
			for mesh: MeshInstance3D in gear.item.find_children("*", "MeshInstance3D", true, false):
				if Pack._opaque(mesh):
					targets.append(mesh)
		if targets.size() < 2:
			if pack:
				return false
			continue
		if not pack or pack.active or pack.pieces.size() != targets.size() or pack.origin != gear.item:
			return false
		for k in targets.size():
			if pack.pieces[k].node != targets[k]:
				return false
		surfaces += targets.size()
		packed_rows.append(i)
	return shades.step(line.get_viewport().get_camera_3d())


func _draw(label: String) -> bool:
	if label == "warm" and not _check(_eligible(), "rigid opaque set"):
		return false
	var camera := line.get_viewport().get_camera_3d()
	for i in packed_rows:
		var row := line.shadows.rows[i]
		var pack := row.equipment
		var on := row.distant and camera.is_position_in_frustum(team.guns[i].gear.emitter.global_position)
		if not _check(pack and pack.active == on and pack.caster.is_visible_in_tree() == on and
				pack.caster.cast_shadow == Pack.ONLY and pack.caster not in team.surface.parts[i] and
				pack._intact() and _shape(pack), label + " shadow and visible prop"):
			return false
	return await super._draw(label)


func _restored(nodes: Array[MeshInstance3D]) -> bool:
	for item in nodes:
		if not is_instance_valid(item) or item.cast_shadow != Pack.NORMAL:
			return false
	return true


func _break_pack(i: int, camera: Camera3D, fault: String) -> bool:
	var shades := line.shadows
	var row := shades.rows[i]
	var pack := row.equipment
	if not pack or not pack.active:
		return false
	var original: Array[MeshInstance3D] = []
	for piece in pack.pieces:
		original.append(piece.node)
	var node := original[0]
	var pose := node.transform
	var previous := node.material_override
	var reference: WeakRef = weakref(pack.caster)
	match fault:
		"removed":
			pack.caster.free()
		"joint":
			node.position.x += 0.1
		"surface":
			node.material_override = StandardMaterial3D.new()
		"proxy":
			pack.caster.position.y += 0.2
		_:
			return false
	var ok: bool = shades.step(camera) and not row.equipment and not reference.get_ref() and _restored(original)
	node.transform = pose
	node.material_override = previous
	if not ok or not _links() or not row.distant:
		return false
	shades.close()
	return shades.attach(team.arsenal) and shades.step(camera) and shades.rows[i].equipment and shades.rows[i].equipment.active


func _cuts_and_loss(i: int) -> bool:
	var shades := line.shadows
	var camera := line.view.camera
	var gear := team.guns[i].gear
	var point := gear.emitter.global_position
	camera.global_position = point + Vector3.BACK * 24
	camera.look_at(point)
	var pack := shades.rows[i].equipment
	if not _check(shades.step(camera) and pack.active, "wide with emitter"):
		return false
	var contacts := Contacts.new()
	var ok := contacts._bind(gear) and pack.caster not in contacts.parts[0] and contacts.parts[0] == team.surface.parts[i]
	contacts.close()
	if not _check(ok, "late contact setup excludes caster"):
		return false
	camera.look_at(camera.global_position + Vector3.RIGHT * 10.0)
	if not _check(shades.step(camera) and shades.rows[i].distant and not pack.active, "outside camera"):
		return false
	camera.look_at(point)
	camera.fov = 7.0
	if not _check(shades.step(camera) and not shades.rows[i].distant and not pack.active, "zoom keeps separate casters"):
		return false
	camera.fov = 90.0
	if not _check(shades.step(camera) and pack.active and _shape(pack), "wide again"):
		return false
	for fault in ["removed", "joint", "surface", "proxy"]:
		if not _check(_break_pack(i, camera, fault), "restore on " + fault):
			return false
	return true


func _release(i: int) -> bool:
	team.shot.disconnect(_shot)
	line.act("reset")
	await physics_frame
	await physics_frame
	var camera := line.view.camera
	var body := team.shooters[i]
	var pivot := body.global_position + Vector3.UP * 1.5
	camera.global_position = pivot + Vector3.BACK * 22.0
	camera.look_at(pivot)
	camera.fov = 90.0
	if not line.shadows.step(camera):
		return false
	var pack := line.shadows.rows[i].equipment
	if not pack or not pack.active:
		return false
	team.game.hurt(body, team.game.opponent.max_hp)
	var entry := team.entries[i]
	if not entry:
		return false
	var sampled := 0
	for k in 180:
		if not team.step() or not line.shadows.step(camera) or not pack.active:
			return false
		if entry.track.parts.separated and (not sampled or entry.settled):
			if not _shape(pack):
				return false
			sampled += 1
			if entry.settled:
				break
	if not entry.settled or sampled != 2 or team.game.progress.xp != 20:
		return false
	line.act("reset")
	return not team.entries[i] and line.shadows.rows[i].equipment == pack and _shape(pack)


func _exercise() -> bool:
	if not await super._exercise():
		return false
	if not packed_rows.is_empty():
		var index := packed_rows[0]
		if not _cuts_and_loss(index) or not _check(await _release(index), "release, landing and reset"):
			return false
	else:
		if not _check(team.guns.all(func(gun): return gun.gear.rotor != null), "use at least one rigid set or all rotors"):
			return false
	print("EQUIPMENT packs=", packed_rows.size(), " surfaces=", surfaces, " corners=", corners,
			" max_mm=", peak * 1000.0, " normal_delta=", aim_error)
	return true
