extends SceneTree

# Public source checkout, fresh XDG_DATA_HOME. This negative test deliberately
# triggers the real publisher's "Unable to publish the San Antonio district"
# error. It never selects V2 for the world or mounts an owner companion.
const Dispatch = preload("res://world/south/antone/dispatch.gd")
const Publisher = preload("res://world/south/antone/v2/publisher.gd")
var driver := preload("res://beta/check.gd").new()
var host
var fault := Publisher.new()
var injected := false
var errors := FaultLog.new()


class FaultLog extends Logger:
	const MISSING := "Unable to publish the San Antonio district"
	var expected := 0
	var unexpected := 0

	func _log_error(_function: String, _file: String, _line: int, code: String,
			reason: String, _editor_notify: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
		if kind==Logger.ERROR_TYPE_WARNING: return
		if reason==MISSING or code==MISSING:
			expected += 1
		else:
			unexpected += 1


func _initialize() -> void:
	OS.add_logger(errors)
	run.call_deferred()


func visit(index: int, cancel := false) -> bool:
	if host.game:
		driver.press(host,KEY_F1)
	for i in host.IDS.size():
		if host.menu.selected==index: break
		driver.press(host,KEY_DOWN)
	if host.menu.selected!=index: return false
	driver.press(host,KEY_ENTER)
	if not host.menu.loading: return false
	var until := Time.get_ticks_msec()+90000
	var sent := false
	while host.menu.loading and Time.get_ticks_msec()<until:
		await process_frame
		if cancel and not sent and host.menu.loading and not host.game.corridor.sectors.loaded.has(Publisher.ZONE):
			driver.press(host,KEY_ESCAPE)
			sent = true
	return sent==cancel and not host.menu.loading and host.game!=null


func missing_plan(id: String, _entries: Array) -> void:
	if id!=Publisher.ZONE or injected:
		return
	var world = host.game.corridor
	if not world.budget.travel or world.relief.antone_generation!=Dispatch.Gate.FALLBACK:
		return
	var sectors = world.sectors
	if sectors.failed or not sectors.loaded.has(id) or not sectors.building.has(id):
		return
	# This isolated publisher finished decoding without its companion. The
	# actual public sector has already started, so its root alone looks valid.
	var status := fault.publish(sectors)
	injected = status=="district error" and sectors.failed and not fault.finished
	print("ARRIVAL fault=",status," failed=",sectors.failed," generation=",world.relief.antone_generation)


func exercise() -> bool:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		return false
	await scene_changed
	host = current_scene
	for i in 5: await process_frame
	if not host.startup or not host.startup.title.visible or host.startup.title.cursor!="new":
		return false
	driver.press(host,KEY_DOWN)
	driver.press(host,KEY_ENTER)
	if not host.menu.exploring or not await visit(0) or host.current!=0 or paused:
		return false
	for i in 5: await physics_frame
	var game = host.game
	var world = game.corridor
	var sectors = world.sectors
	var river: int = host.IDS.find(Publisher.ZONE)
	var anchor: Vector3 = game.player.position
	if river<1 or world.relief.antone_generation!=Dispatch.Gate.FALLBACK or sectors.failed \
			or Publisher.ZONE in game.progress.beacons or sectors.loaded.has(Publisher.ZONE):
		return false
	fault.request(true,world.relief)
	fault.join()
	if not fault.result.is_empty(): return false
	sectors.sector_started.connect(missing_plan)
	var done := await visit(river)
	sectors.sector_started.disconnect(missing_plan)
	var beacon: bool = Publisher.ZONE in game.progress.beacons
	print("ARRIVAL after failure current=",host.current," beacon=",beacon," paused=",paused,
		" failed=",sectors.failed," anchor_gap=",game.player.position.distance_to(anchor))
	if not done or not injected or not sectors.failed or host.current!=0 or beacon or paused or not host.menu.running \
			or game.player.position.distance_to(anchor)>.5 or not sectors.loaded.has("boneyard") \
			or sectors.loaded.has(Publisher.ZONE) or world.budget.travel or host.loading_world(world):
		return false
	print("ARRIVAL PASS restored Boneyard without awarding River Walk")
	if not await visit(river): return false
	var ok: bool = not paused and host.current==river and Publisher.ZONE in game.progress.beacons \
		and sectors.loaded.has(Publisher.ZONE) and not sectors.loaded[Publisher.ZONE].has_node("SanAntonio") \
		and world.relief.antone_generation==Dispatch.Gate.FALLBACK and not host.loading_world(world)
	if not ok: return false
	print("ARRIVAL PASS subsequent public travel awarded River Walk")

	# A second failure, now during recovery, must keep play suspended.
	# The earlier diagnostic remains latched until the desk stages a new leg.
	if not sectors.failed or "capitol" in game.progress.beacons: return false
	injected = false
	fault.request(true,world.relief)
	fault.join()
	if not fault.result.is_empty(): return false
	sectors.sector_started.connect(missing_plan)
	done = await visit(host.IDS.find("capitol"),true)
	sectors.sector_started.disconnect(missing_plan)
	if not done or not injected or not sectors.failed or not paused or host.menu.running \
			or not host.menu.opened or host.current!=river or "capitol" in game.progress.beacons:
		return false
	print("ARRIVAL PASS failed recovery kept the desk open and play paused")
	return true


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") \
			or FileAccess.file_exists(ConvoyState.SLOT) or not OS.has_feature("editor") \
			or not Dispatch.folder().is_empty() or Dispatch.ReviewGate.requested():
		print("ARRIVAL requires an empty public source profile")
		quit(2)
		return
	OS.set_environment("LONESTAR_FIRST_WATCH","1")
	OS.set_environment("LONESTAR_FRONT","1")
	var passed := await exercise()
	fault.close()
	passed = passed and errors.expected==2 and errors.unexpected==0
	print("ARRIVAL RESULT passed=",passed," expected_errors=",errors.expected," unexpected_errors=",errors.unexpected)
	if passed: await host.shutdown()
	else: quit(1)
