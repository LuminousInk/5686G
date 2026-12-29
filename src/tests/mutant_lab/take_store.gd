extends RefCounted
## One native roster has one rest layout and one immutable set of pose clips.
## Players, rigs and playback state always belong to individual wearers.

class Clip:
	var reference: StringName
	var tick: int
	var calibration: String
	var animation: Animation
	var action: StringName
	var original: Animation
	var length: float
	var clean := true

	func invalidate() -> void:
		clean = false

	func valid(player: AnimationPlayer) -> bool:
		return clean and player.has_animation(reference) and player.get_animation(reference) == original and \
				original.length == length


var records: Dictionary[String, Clip] = {}
var hits := 0
var digest := ""
var relative: NodePath
var names: Array[StringName] = []
var parents := PackedInt32Array()
var rests: Array[Transform3D] = []
var joints := PackedInt32Array()
var poses: Array[Transform3D] = []


func _capture(path: NodePath, rig: Skeleton3D, skin: Skin, source: String) -> void:
	relative = path
	digest = source
	for i in rig.get_bone_count():
		names.append(rig.get_bone_name(i))
		parents.append(rig.get_bone_parent(i))
		rests.append(rig.get_bone_rest(i))
	for i in skin.get_bind_count():
		joints.append(skin.get_bind_bone(i))
		poses.append(skin.get_bind_pose(i))


func accepts(root: Node3D, rig: Skeleton3D, skin: Skin, source: String) -> bool:
	if source.is_empty() or source != OS.get_environment("MUTANT_LAB_SHA256").strip_edges().to_lower():
		return false
	var path := root.get_path_to(rig)
	if digest.is_empty():
		_capture(path, rig, skin, source)
		return true
	if relative != path or source != digest or rig.get_bone_count() != names.size() or skin.get_bind_count() != poses.size():
		return false
	for i in names.size():
		if rig.get_bone_name(i) != names[i] or rig.get_bone_parent(i) != parents[i] or rig.get_bone_rest(i) != rests[i]:
			return false
	for i in poses.size():
		if skin.get_bind_bone(i) != joints[i] or skin.get_bind_pose(i) != poses[i]:
			return false
	return true


func keep(pin: String, item: Clip, source: AnimationPlayer) -> void:
	item.original = source.get_animation(item.reference)
	item.length = item.original.length
	# An edited clip must never be handed out as another verified copy.
	item.animation.changed.connect(item.invalidate, CONNECT_ONE_SHOT)
	item.original.changed.connect(item.invalidate, CONNECT_ONE_SHOT)
	records[pin] = item
