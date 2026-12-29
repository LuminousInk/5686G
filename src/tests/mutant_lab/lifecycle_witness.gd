extends SceneTree
## Standalone automatic-player control. Simulate an interrupt and a full
## response without starting a world, invoking combat or editing the library.

const Cast = preload("res://tests/mutant_lab/cast.gd")
const Lease = preload("res://tests/mutant_lab/reaction_lease.gd")
const IDLE := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
const PHYSICS := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS

var cast := Cast.new()
var lease := Lease.new()
var visual: Node3D
var owner: AnimationPlayer
var reference: StringName
var anchor: float
var baseline: Array
var started := 0
var edits := 0
var stage := "intake"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	visual = cast.load_actor()
	var ok := false
	if visual and args.size() == 2:
		root.add_child(visual)
		owner = cast.animator
		baseline = _resources()
		for key in owner.get_animation_library_list():
			owner.get_animation_library(key).changed.connect(_edited)
		for key in owner.get_animation_list():
			owner.get_animation(key).changed.connect(_edited)
		cast.meshes[0].skin.changed.connect(_edited)
		stage = "preparation"
		if lease.prepare(visual, cast, args[0], args[1]):
			reference = lease.take.reference
			anchor = lease.take.tick / Cast.RATE
			owner.animation_started.connect(func(_clip): started += 1)
			ok = await _exercise()
	if visual:
		visual.free()
	await process_frame
	if not ok:
		push_error("Lifecycle failed during " + stage)
	else:
		print("PASS lifecycle | off-phase, altered pose, interrupt, finish, reverse, pause and automatic resume")
	quit(0 if ok else 1)


func _edited() -> void:
	edits += 1


func _resources() -> Array:
	var result := [owner, owner.get_animation_list(), owner.get_animation_library_list()]
	for key in owner.get_animation_library_list():
		result.append(owner.get_animation_library(key))
	for key in owner.get_animation_list():
		var clip := owner.get_animation(key)
		result.append([clip, clip.length, clip.loop_mode, clip.get_track_count()])
		for i in clip.get_track_count():
			result.append([clip.track_get_type(i), clip.track_get_path(i), clip.track_get_key_count(i)])
	for item in cast.meshes:
		result.append([item, item.mesh, item.skeleton, item.skin])
		for i in item.skin.get_bind_count():
			result.append([item.skin.get_bind_bone(i), item.skin.get_bind_pose(i)])
	return result


func _set_original(mode: int, speed: float, paused: bool) -> void:
	owner.stop()
	owner.callback_mode_process = mode
	owner.speed_scale = 0.8
	owner.play(reference, 0.0, speed)
	owner.seek(anchor, true)
	if paused:
		owner.pause()


func _players() -> Array:
	return visual.find_children("*", "AnimationPlayer", true, false)


func _reject() -> bool:
	var initial := lease._policy()
	var saved := []
	for bone in cast.skeleton.get_bone_count():
		saved.append(cast.skeleton.get_bone_pose(bone))
	if lease.acquire() or not owner.active or initial != lease._policy() or _players() != [owner]:
		return false
	for bone in saved.size():
		if saved[bone] != cast.skeleton.get_bone_pose(bone):
			return false
	return true


func _exercise() -> bool:
	stage = "rejection"
	if anchor <= 0.02 or _resources() != baseline or _players() != [owner]:
		return false
	_set_original(IDLE, 1.0, false)
	owner.seek(anchor - 0.02, true)
	if not _reject():
		return false
	owner.seek(anchor, true)
	var joint := lease.take.skin.get_bind_bone(0)
	var position := cast.skeleton.get_bone_pose_position(joint)
	cast.skeleton.set_bone_pose_position(joint, position + Vector3.UP)
	if not _reject():
		return false
	cast.skeleton.set_bone_pose_position(joint, position)
	owner.callback_mode_process = Lease.MANUAL
	if not _reject():
		return false
	owner.callback_mode_process = IDLE
	var second := AnimationPlayer.new()
	visual.add_child(second)
	var blocked := not lease.acquire()
	second.free()
	if not blocked or not owner.active or _resources() != baseline:
		return false
	for row in [[IDLE, 1.25, false, true], [PHYSICS, -0.75, false, false], [IDLE, 0.5, true, true]]:
		if not await _case(row[0], row[1], row[2], row[3]):
			return false
	return true


func _case(mode: int, speed: float, paused: bool, interrupt: bool) -> bool:
	var context := " mode=%d speed=%s paused=%s" % [mode, speed, paused]
	stage = "reference" + context
	_set_original(mode, speed, paused)
	var before := lease._policy()
	var starts := started
	if not lease.eligible() or not lease.acquire() or lease.acquire():
		return false
	stage = "active" + context
	if owner.active or _players().size() != 2 or lease.advance(-1.0) or lease.advance(NAN):
		return false
	if not lease.advance(lease.take.animation.length * 0.31) or lease._compare(cast.skeleton):
		return false
	var private_id := lease.take.player.get_instance_id()
	await process_frame
	await physics_frame
	if owner.current_animation_position != before.phase or owner.active or _resources() != baseline:
		return false
	stage = "release" + context
	if interrupt:
		if not lease.release():
			return false
	elif not lease.advance(lease.take.animation.length):
		return false
	if not owner.active or lease.held or lease.release() or lease.advance(0.1) or is_instance_id_valid(private_id):
		return false
	if _players() != [owner] or lease._policy() != before or not lease._compare(cast.skeleton):
		return false
	stage = "automatic resume" + context
	if mode == IDLE:
		await process_frame
		var start := owner.current_animation_position
		await process_frame
		if not _advance_matches(start, before.effective, owner.get_process_delta_time()):
			return false
	else:
		await physics_frame
		var start := owner.current_animation_position
		await physics_frame
		if not _advance_matches(start, before.effective, owner.get_physics_process_delta_time()):
			return false
	return edits == 0 and started == starts and _players() == [owner] and _resources() == baseline


func _advance_matches(start: float, speed: float, delta: float) -> bool:
	var expected := start + speed * delta
	return absf(owner.current_animation_position - expected) < 0.00001
