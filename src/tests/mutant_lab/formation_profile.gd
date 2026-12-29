extends SceneTree
## Timings are diagnostics, never pass criteria. No captures or user files.
## Exercise the actual guarded group scene with the same fixed-step input.

const Formation = preload("res://tests/mutant_lab/formation_line.gd")
const Stage = preload("res://tests/mutant_lab/terminal_range.gd")
const Scene = preload("res://tests/mutant_lab/terminal_range.tscn")
const STEP := 1.0 / 60.0
const GUARD := 360
var line: Stage
var team: Formation
var graphical := false
var first := -1
var seen := {}
var consistent := true
var samples := PackedInt64Array()


func _initialize() -> void:
	call_deferred("_run")


func _shot(i: int, at: Vector3, end: Vector3, _kind: String, _hit: bool) -> void:
	if first < 0:
		first = team.clock
	var marker := team.guns[i].gear.emitter
	consistent = consistent and first == team.clock and not seen.has(i) and end.is_finite() and \
			at.distance_to(marker.global_position) < 0.0001
	seen[i] = true


func _measure(label: String) -> void:
	samples.sort()
	var n := samples.size()
	var middle := (samples[(n - 1) / 2] + samples[n / 2]) * 0.5
	print("PROFILE ", label, " calls=", n, " median_us=", middle, " p95_us=",
			samples[ceili(0.95 * n) - 1], " max_us=", samples[-1])
	samples.clear()


func _draw(label: String) -> bool:
	if not graphical:
		return true
	root.disable_3d = false
	await process_frame
	var start := Time.get_ticks_usec()
	RenderingServer.force_draw(true, STEP)
	var frame := root.get_texture().get_image()
	var spent := Time.get_ticks_usec() - start
	root.disable_3d = true
	if not frame or frame.is_empty():
		return false
	print("PROFILE ", label, " tick=", team.clock, " size=", frame.get_size(),
			" draw_readback_us=", spent,
			" draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" primitives=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			" textures=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
			" buffers=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED))
	return true


func _update() -> bool:
	await physics_frame
	var tick := team.clock
	var start := Time.get_ticks_usec()
	line._physics_process(STEP)
	samples.append(Time.get_ticks_usec() - start)
	return line.available and not team.blocked and team.clock == tick + 1 and is_zero_approx(line.shift)


func _counts() -> Vector2i:
	var totals := Vector2i.ZERO
	for track in team.guards.tracks:
		if track.schedule:
			totals += Vector2i(track.schedule.sampled, track.schedule.held)
		else:
			totals.x += team.clock
	return totals


func _exercise() -> bool:
	var start := Time.get_ticks_usec()
	line = Scene.instantiate()
	root.add_child(line)
	line.set_physics_process(false)
	line.set_process_unhandled_input(false)
	var opened := Time.get_ticks_usec() - start
	team = line.live as Formation
	if not line.available or not team or not team.guards.ready or line.selected != -1:
		return false
	team.shot.connect(_shot)
	var bytes := 0
	var mobile := 0
	for gun in team.guns:
		var wearer := gun.gear.wearer
		if not wearer._showing_detail():
			return false
		var garment := wearer.fit.garment
		mobile += int(garment.mobile != null)
		bytes += garment.mobile.retained if garment.mobile else garment.image_bytes
	if mobile != 0 and mobile != team.guns.size():
		return false
	print("PROFILE renderer=", RenderingServer.get_current_rendering_method() if graphical else "headless",
			" profile=", "mobile" if mobile else "full", " rows=", team.guns.size(),
			" open_us=", opened, " garment_bytes=", bytes)
	await physics_frame
	await physics_frame
	for i in 30:
		if not await _update():
			return false
	samples.clear()
	if not await _draw("warm"):
		return false
	var initial := _counts()
	for i in GUARD:
		if not await _update():
			return false
	_measure("guard")
	var delta := _counts() - initial
	print("PROFILE guard_poses=", delta.x, " held=", delta.y)
	if delta.x <= 0 or delta.y < 0 or delta.x + delta.y != GUARD * team.guns.size():
		return false
	if first >= 0 or not await _draw("waiting"):
		return false
	line.act("rush")
	if team.mode != &"rush":
		return false
	var middle := team.lead + team.duration / 2
	for i in 600:
		if not await _update():
			return false
		if i == middle and not await _draw("moving"):
			return false
		if first >= 0:
			break
	if first < 0 or not consistent or seen.size() != team.guns.size() or line.panel.shots != seen.size():
		return false
	_measure("approach_to_shot")
	if not await _draw("firing"):
		return false
	print("PROFILE static=", int(Performance.get_monitor(Performance.MEMORY_STATIC)),
			" high_water=", int(Performance.get_monitor(Performance.MEMORY_STATIC_MAX)))
	return true


func _run() -> void:
	graphical = DisplayServer.get_name() != "headless"
	if graphical:
		RenderingServer.render_loop_enabled = false
		root.disable_3d = true
	var ok := await _exercise()
	line.free()
	await process_frame
	if ok:
		print("PASS formation profile | idle_updates=", GUARD, " first_tick=", first, " shots=", seen.size())
	else:
		push_error("Expected the guarded group encounter and an unobstructed synchronized burst.")
	quit(0 if ok else 1)
