extends RefCounted
## Optional one-shot handoff in the lab. Preparation certifies the neutral
## pose on a separate import. Acquisition never seeks the original player.

const Cast = preload("res://tests/mutant_lab/cast.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const MANUAL := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
const PHASE_EPS := 0.000001

var take := Take.new()
var visual: Node3D
var owner: AnimationPlayer
var cast: Cast
var rig: Skeleton3D
var certified: Array[Transform3D] = []
var saved := {}
var origin: Dictionary
var elapsed := 0.0
var held := false
var ready := false


func _compare(skeleton: Skeleton3D) -> bool:
	if certified.size() != skeleton.get_bone_count():
		return false
	for bone in certified.size():
		if not certified[bone].is_equal_approx(skeleton.get_bone_pose(bone)):
			return false
	return true


func _certify(root: Node3D, copy: Cast, path: String, expected: String) -> bool:
	var sample := Take.new()
	if not sample.attach(root, copy, path, expected):
		return false
	var other := copy.skeleton
	if other.get_bone_count() != rig.get_bone_count() or copy.binds != cast.binds:
		return false
	for i in copy.binds:
		if sample.skin.get_bind_bone(i) != take.skin.get_bind_bone(i) or not 				sample.skin.get_bind_pose(i).is_equal_approx(take.skin.get_bind_pose(i)):
			return false
	sample.reset_reference()
	for i in other.get_bone_count():
		if other.get_bone_name(i) != rig.get_bone_name(i) or 				other.get_bone_parent(i) != rig.get_bone_parent(i):
			return false
		certified.append(other.get_bone_pose(i))
	sample.seek(0)
	if not _compare(other):
		return false
	sample.seek(sample.animation.length)
	return _compare(other)


func prepare(root: Node3D, actor: Cast, path: String, expected: String) -> bool:
	if visual or not root or not root.is_inside_tree() or not actor or not actor.animator:
		return false
	visual = root
	cast = actor
	owner = cast.animator
	rig = cast.skeleton
	if not take.prepare(root, cast, path, expected) or take.action != &"hurt":
		return false
	# Build the snapshot once, with no live render frame or gameplay callbacks.
	var copy := Cast.new()
	var temporary := copy.load_actor()
	if not temporary:
		return false
	temporary.visible = false
	visual.get_tree().root.add_child(temporary)
	ready = _certify(temporary, copy, path, expected)
	temporary.free()
	return ready


func _policy() -> Dictionary:
	return {"clip": owner.assigned_animation, "phase": owner.current_animation_position,
		"mode": owner.callback_mode_process, "speed": owner.speed_scale,
		"effective": owner.get_playing_speed(), "playing": owner.is_playing(),
		"queue": owner.get_queue(), "current": owner.current_animation}


func eligible() -> bool:
	if not ready or held or not is_instance_valid(visual) or not visual.is_inside_tree():
		return false
	if not is_instance_valid(owner) or not is_instance_valid(rig) or not owner.active:
		return false
	if visual.find_children("*", "AnimationPlayer", true, false) != [owner]:
		return false
	if owner.callback_mode_process == MANUAL or owner.assigned_animation != take.reference:
		return false
	if absf(owner.current_animation_position - take.tick / Cast.RATE) > PHASE_EPS:
		return false
	if not owner.get_queue().is_empty() or not _compare(rig):
		return false
	for item in cast.meshes:
		if not is_instance_valid(item) or item.skin != take.skin or item.get_node_or_null(item.skeleton) != rig:
			return false
		for i in item.get_blend_shape_count():
			if not is_zero_approx(item.get_blend_shape_value(i)):
				return false
	return true


func acquire() -> bool:
	if not eligible() or not take.mount(visual):
		return false
	saved.clear()
	for i in take.animation.get_track_count():
		var name := take.animation.track_get_path(i).get_subname(0)
		var bone := rig.find_bone(name)
		saved[bone] = [rig.get_bone_pose_position(bone), rig.get_bone_pose_rotation(bone)]
	origin = _policy()
	held = true
	elapsed = 0.0
	# Suspend evaluation. Keep the transport, custom speed, position, automatic
	# mode and pause state intact, including reverse playback.
	owner.active = false
	take.player.play(take.action, 0.0)
	take.seek(0)
	if not _compare(rig):
		release()
		return false
	return true


func advance(delta: float) -> bool:
	if not held or not is_finite(delta) or delta < 0.0:
		return false
	if not is_instance_valid(take.player) or not is_instance_valid(rig) or not is_instance_valid(owner):
		release()
		return false
	if owner.active or owner.assigned_animation != take.reference:
		release()
		return false
	elapsed = minf(elapsed + delta, take.animation.length)
	take.seek(elapsed)
	if elapsed >= take.animation.length:
		return release()
	return true


func release() -> bool:
	if not held:
		return false
	held = false
	if is_instance_valid(take.player):
		take.player.free()
	take.player = null
	if not is_instance_valid(owner):
		return false
	var unchanged := not owner.active and is_instance_valid(rig) and owner.assigned_animation == take.reference
	if unchanged:
		for index: int in saved:
			rig.set_bone_pose_position(index, saved[index][0])
			rig.set_bone_pose_rotation(index, saved[index][1])
		rig.force_update_all_bone_transforms()
	saved.clear()
	owner.active = true
	return unchanged and _policy() == origin and _compare(rig)
