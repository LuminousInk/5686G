extends SceneTree
## Check the actual lineup with external inputs. A graphical run also checks
## the rendered view and pointer areas. A headless run exercises rollback.

const Sight = preload("res://tests/mutant_lab/lineup_sight.gd")
const Scene = preload("res://tests/mutant_lab/lineup.tscn")
const Controls = preload("res://tests/mutant_lab/lineup_controls.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")

var lab
var checks := 0
var failed := ""
var sight := Sight.new()


func _initialize() -> void:
	call_deferred("_run")


func _require(ok: bool, label: String) -> bool:
	if not ok:
		if not failed:
			failed = label
		return false
	checks += 1
	return true


func _roster(data: Dictionary) -> bool:
	var roster = lab.roster
	if not _require(roster.members.size() == data.wearers.size(), "roster size"):
		return false
	var seen := {}
	var shapes := {}
	var first = roster.members[0]
	for i in roster.members.size():
		var row: Dictionary = data.wearers[i]
		var wearer = roster.members[i]
		var cast = wearer.actor
		var display = wearer.display
		if not _require(wearer.active and wearer.label == row.name and wearer.fit.settings_pin == row.kit.sha256
				and not shapes.has(wearer.shape), "distinct garment"):
			return false
		shapes[wearer.shape] = true
		if not _require(cast.source_digest == data.source and display.active and display.digest == data.display.sha256
				and display.meshes.size() == cast.meshes.size() and roster.body_triangles > cast.triangles, "one display"):
			return false
		for part in [cast.skeleton, cast.animator, wearer.fit.pair.idle.player, wearer.fit.pair.hurt.player,
				wearer.fit.garment.item, wearer.heat.holder]:
			if not _require(is_instance_valid(part) and not seen.has(part), "independent state"):
				return false
			seen[part] = true
		for k in display.meshes.size():
			var item: MeshInstance3D = display.meshes[k]
			var shared: MeshInstance3D = first.display.meshes[k]
			var source: MeshInstance3D = cast.meshes[k]
			if not _require(item.visible and not source.visible and item.mesh == shared.mesh
					and item.material_override == shared.material_override and item.skin == source.skin
					and (i == 0 or item.skin != shared.skin) and item.get_node(item.skeleton) == cast.skeleton,
					"shared surfaces and local skin"):
				return false
	return true


func _poses() -> Array:
	var poses := []
	for wearer in lab.roster.members:
		var pose := []
		var rig: Skeleton3D = wearer.actor.skeleton
		for i in rig.get_bone_count():
			pose.append(rig.get_bone_pose(i))
		poses.append(pose)
	return poses


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	lab._unhandled_input(event)


func _playback() -> bool:
	lab.choose(0, false)
	_key(KEY_ENTER)
	var start := _poses()
	_key(KEY_P)
	lab._process(0.7)
	if not _require(lab.paused and lab.clock == 0.0 and start == _poses(), "pause"):
		return false
	_key(KEY_PERIOD)
	if not _require(is_equal_approx(lab.clock, 1.0 / 120.0), "step"):
		return false
	_key(KEY_COMMA)
	if not _require(lab.clock == 0.0 and start == _poses(), "rewind"):
		return false
	_key(KEY_P)
	lab._process(0.24)
	var idle := _poses()
	if not _require(start != idle, "moving source"):
		return false
	for i in lab.roster.members.size():
		lab.choose(i, false)
		_key(KEY_ENTER)
		_key(KEY_SPACE)
		lab._process(0.24)
		var hit := _poses()
		if not _require(hit[i] != idle[i] and not lab.roster.members[i].react(lab.clock), "selected hit"):
			return false
		for j in hit.size():
			if j != i and not _require(hit[j] == idle[j], "neighbor unaffected"):
				return false
		_key(KEY_ENTER)
		_key(KEY_SPACE)
		lab._process(0.24)
		if not _require(hit == _poses(), "deterministic playback"):
			return false
	_key(KEY_ENTER)
	return _require(start == _poses(), "all restarted")


func _touch(id: int, where: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = where
	event.pressed = pressed
	lab._unhandled_input(event)


func _drag(id: int, where: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.position = where
	lab._unhandled_input(event)


func _navigation() -> bool:
	var roster = lab.roster
	lab.choose(0, false)
	for i in roster.members.size():
		var wearer = roster.members[i]
		if not _require(sight.inspect(wearer.body, lab.view.camera.global_position), "group clearance"):
			return false
		var point: Vector3 = wearer.body.global_position + Vector3.UP * 1.76
		var pixel: Vector2 = lab.view.camera.unproject_position(point)
		_touch(0, pixel, true)
		_touch(0, pixel, false)
		if not _require(roster.solo and roster.selected == i, "tap selects wearer"):
			return false
		if not _require(sight.inspect(wearer.body, lab.view.camera.global_position), "solo clearance"):
			return false
		for j in roster.members.size():
			if not _require(roster.members[j].body.is_visible_in_tree() == (i == j), "solo visibility"):
				return false
		_key(KEY_G)
		if not _require(not wearer.fit.garment.item.visible and not wearer.heat.holder.visible
				and wearer.display.active, "compare body"):
			return false
		_key(KEY_G)
		for mode in [1, 0, 2]:
			_key(KEY_F)
			if not _require(wearer.heat.quality == mode and wearer.heat.holder.visible == (mode != 0), "heat mode"):
				return false
		_key(KEY_TAB)
	_key(KEY_RIGHT)
	if not _require(roster.solo and roster.selected == 0, "wrap selection"):
		return false
	_key(KEY_LEFT)
	if not _require(roster.selected == roster.members.size() - 1, "reverse selection"):
		return false
	_key(KEY_1)
	var center: Vector2 = lab.panel.size * 0.5
	_touch(5, center, true)
	_drag(5, center + Vector2(-60, 20))
	_touch(6, center + Vector2(80, 0), true)
	_drag(6, center + Vector2(150, 0))
	if not _require(lab.view.turn < 0 and lab.view.height > 0 and lab.view.zoom > 0, "drag and pinch"):
		return false
	lab._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	if not _require(lab.touches.is_empty() and not lab.held, "cancel gesture"):
		return false
	_key(KEY_R)
	_key(KEY_H)
	_touch(0, center, true)
	if not _require(lab.panel.visible and lab.view.zoom == 0 and lab.view.turn == 0, "recover controls"):
		return false
	lab.choose(0, false)
	return _require(lab.available and not roster.arrange(-1, true)
			and not roster.arrange(roster.members.size(), false), "reject invalid index")


func _picture() -> PackedByteArray:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not image:
		return PackedByteArray()
	# Exclude the overlay, including the light button whose label changes.
	var middle := Rect2i(image.get_size() / 4, image.get_size() / 2)
	return image.get_region(middle).get_data()


func _graphics() -> bool:
	root.use_taa = false
	var first := await _picture()
	var panel = lab.panel
	if not _require(not first.is_empty() and panel.hits.size() == 9, "visible controls"):
		return false
	var area := Rect2(Vector2.ZERO, panel.size)
	for command in panel.hits:
		var box: Rect2 = panel.hits[command]
		if not _require(area.encloses(box) and panel.hit(box.get_center()) == command, "panel bounds"):
			return false
		for other in panel.hits:
			if other != command and not _require(not box.intersects(panel.hits[other]), "non-overlapping controls"):
				return false
	for wearer in lab.roster.members:
		for y in [0.0, 3.7]:
			var point: Vector3 = wearer.body.global_position + Vector3.UP * y
			if not _require(lab.view.camera.is_position_in_frustum(point), "lineup in frame"):
				return false
	var at: Vector2 = panel.hits.light.get_center()
	_touch(0, at, true)
	_touch(0, at, false)
	var day := await _picture()
	return _require(not lab.view.dusk and not day.is_empty() and first != day, "render lighting change")


func _run() -> void:
	lab = Scene.instantiate()
	root.add_child(lab)
	lab.set_process(false)
	var args := OS.get_cmdline_user_args()
	var ok := _require(lab.available and lab.stage.visible, "external lineup")
	var invalid := Controls.new()
	if ok:
		ok = _require(sight.prepare(lab), "review geometry") and _roster(Take.read(args[0], args[1])) and _playback() and _navigation()
	if ok and DisplayServer.get_name() == "headless":
		ok = _require(invalid.check(lab.stage, args[0], args[1]), "invalid input rollback")
	elif ok:
		ok = await _graphics()
	if ok:
		lab.roster.members[-1].display.meshes[0].hide()
		lab._frame()
		ok = _require(not lab.available and not lab.stage.visible and lab.panel.problem != "", "lost detail")
	var ids := []
	for wearer in lab.roster.members:
		ids.append(wearer.body.get_instance_id())
	lab.roster.close()
	ok = _require(lab.stage.get_child_count() == 0, "stage cleared") and ok
	for id in ids:
		ok = _require(not is_instance_id_valid(id), "wearer released") and ok
	lab.free()
	await process_frame
	if ok:
		print("PASS lineup | checks=", checks, " rejected=", invalid.rejected)
	else:
		print("FAIL lineup | ", failed, " after ", checks, " checks")
	quit(0 if ok else 1)
