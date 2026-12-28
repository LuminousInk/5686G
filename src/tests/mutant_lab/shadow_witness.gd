extends "res://tests/mutant_lab/formation_profile.gd"
## Reuse the same guarded group order, fixed clock and shot measurements.
## Check the visible detail and shadow-only geometry against each other.

const Shade = preload("res://tests/mutant_lab/shadow_set.gd")
var checks := 0
var parts := 0
var low := 0
var high := 0
var savings := 0


func _check(ok: bool, note: String) -> bool:
	if ok:
		checks += 1
	else:
		printerr("FAIL shadow | ", note)
	return ok


func _links() -> bool:
	var shadows := line.shadows
	if not shadows or shadows.rows.size() != team.guns.size():
		return false
	parts = 0
	low = 0
	high = 0
	savings = 0
	for k in shadows.rows.size():
		var row := shadows.rows[k]
		var w := row.wearer
		var gear := team.guns[k].gear
		if w != gear.wearer or not w.display.visible_on_rig() or not w._showing_detail() or \
				not gear.intact() or row.casters.size() != w.display.meshes.size():
			return false
		for i in row.casters.size():
			var mesh := w.display.meshes[i]
			var base: MeshInstance3D = w.actor.meshes[i]
			var shadow := row.casters[i]
			if shadow == mesh or shadow == base or shadow.mesh != base.mesh or shadow.skin != mesh.skin or \
					shadow.get_node_or_null(shadow.skeleton) != w.actor.skeleton or shadow.layers != mesh.layers or \
					shadow.material_override != mesh.get_active_material(0) or shadow.global_transform != mesh.global_transform:
				return false
			if shadow.cast_shadow != Shade.ONLY or shadow.gi_mode != GeometryInstance3D.GI_MODE_DISABLED or \
					shadow.is_visible_in_tree() != row.distant or mesh.cast_shadow != (Shade.OFF if row.distant else Shade.NORMAL):
				return false
			var before: int = mesh.mesh.surface_get_array_index_len(0) / 3
			var after: int = shadow.mesh.surface_get_array_index_len(0) / 3
			high += before
			low += after
			if row.distant:
				savings += before - after
			parts += 1
	return high > low and low > 0


func _draw(label: String) -> bool:
	if not _check(_links(), label + " bindings"):
		return false
	print("SHADOW ", label, " parts=", parts, " visible=", high, " source=", low, " saved_per_pass=", savings)
	if label == "waiting" and not _check(savings > 0, "lighter in formation"):
		return false
	return await super._draw(label)


func _snapshot() -> Array:
	var state := [team.clock, team.game.hp, line.panel.shots, line.panel.hits_taken]
	for gun in team.guns:
		var w := gun.gear.wearer
		state.append([gun.rounds, gun.state, gun.gear.emitter.global_transform, w.body.global_transform])
		for m in w.display.meshes:
			state.append([m.mesh, m.skin, m.get_active_material(0), m.visible])
		for i in w.actor.skeleton.get_bone_count():
			state.append(w.actor.skeleton.get_bone_global_pose(i))
	return state


func _cuts() -> bool:
	var shades := line.shadows
	var target := shades.rows[0]
	var aim := target.wearer.body.global_position + Shade.Schedule.CHEST
	var camera := line.view.camera
	camera.make_current()
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.set_perspective(90, 0.05, 160)
	if not _check(shades.step(null) and _links() and savings == 0, "no camera"):
		return false
	for mark in [[8.5, false], [9.1, true], [8.5, true], [7.1, true], [6.9, false], [7.9, false], [28, true]]:
		camera.global_position = aim + Vector3.BACK * mark[0]
		camera.look_at(aim)
		if not _check(shades.step(camera) and target.distant == mark[1] and _links(), "hysteresis"):
			return false
	camera.fov = 8.0
	if not _check(shades.step(camera) and _links() and savings == 0, "telephoto"):
		return false
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 2.0
	if not _check(shades.step(camera) and _links() and savings == 0, "horizontal zoom"):
		return false
	camera.set_orthogonal(3.0, 0.05, 160)
	if not _check(shades.step(camera) and _links() and savings == 0, "orthographic"):
		return false
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.set_perspective(90, 0.05, 160)
	return _check(shades.step(camera) and _links() and savings == high - low, "all shadows at distance")


func _full() -> bool:
	for gun in team.guns:
		if not gun.gear.wearer._showing_detail():
			return false
		for m in gun.gear.wearer.display.meshes:
			if m.cast_shadow != Shade.NORMAL:
				return false
	return line.shadows.rows.is_empty()


func _recovery() -> bool:
	var shades := line.shadows
	if not _check(not shades.attach(team.arsenal) and _links(), "no second attach"):
		return false
	var registered: Array[WeakRef] = []
	for row in shades.rows:
		for caster in row.casters:
			registered.append(weakref(caster))
	shades.rows[-1].casters[-1].free()
	if not _check(not shades.step(null) and _full() and registered.all(
			func(ref: WeakRef): return not ref.get_ref()), "loss restores full shadows"):
		return false
	var last: MeshInstance3D = team.guns[-1].gear.wearer.display.meshes[-1]
	last.cast_shadow = Shade.OFF
	var accepted := shades.attach(team.arsenal)
	var kept := last.cast_shadow == Shade.OFF
	last.cast_shadow = Shade.NORMAL
	if not _check(not accepted and kept and _full(), "rollback without changing the conflicting surface"):
		return false
	if not _check(shades.attach(team.arsenal) and shades.step(line.view.camera) and _links(), "re-attach"):
		return false
	shades.rows[0].casters[0].cast_shadow = Shade.NORMAL
	if not _check(not shades.step(line.view.camera) and _full(), "no visible proxy"):
		return false
	if not _check(shades.attach(team.arsenal) and shades.step(line.view.camera), "restore before binding loss"):
		return false
	shades.rows[0].casters[0].skin = shades.rows[1].casters[0].skin
	if not _check(not shades.step(line.view.camera) and _full(), "reject another wearer's skin"):
		return false
	return _check(shades.attach(team.arsenal) and shades.step(line.view.camera) and _links(), "clean exit")


func _exercise() -> bool:
	for bad in [NAN, INF, -INF, -1.0]:
		if not _check(not Shade.far_enough(bad, true), "invalid range"):
			return false
	if not await super._exercise():
		return false
	var before := _snapshot()
	return _cuts() and _recovery() and _check(before == _snapshot(), "unchanged actors and gameplay")


func _run() -> void:
	graphical = DisplayServer.get_name() != "headless"
	if graphical:
		RenderingServer.render_loop_enabled = false
		root.disable_3d = true
	var ok := await _exercise()
	var shades := line.shadows if line else null
	if line:
		line.free()
	await process_frame
	ok = _check(shades and shades.rows.is_empty(), "shutdown") and ok
	if ok:
		print("PASS distant shadows | checks=", checks, " parts=", parts, " first=", first, " shots=", seen.size())
	else:
		push_error("Use the guarded formation with MUTANT_LAB_PROFILE=mobile.")
	quit(0 if ok else 1)
