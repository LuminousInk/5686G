extends RefCounted
## A neutral-fit wearable and two externally verified takes on a lab actor.
## A fresh sampled pose always precedes the optional clearance rotations.

const Cast = preload("res://tests/mutant_lab/cast.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Pair = preload("res://tests/mutant_lab/planted_player.gd")
const Garment = preload("res://tests/mutant_lab/wearable.gd")
const FORMAT := "mutant-lab-wardrobe-1"

var garment := Garment.new()
var pair := Pair.new()
var visual: Node3D
var initial: Transform3D
var lift := 0.0
var corrections := {}
var axes: Basis
var ready := false
var dressed := true
var settings_pin := ""
var bindings := {}


func _header(settings: Dictionary) -> bool:
	var keys := ["format", "source", "calibration", "bindings", "clearance", "lift", "file", "sha256", "pair"]
	if settings.size() != keys.size() or not settings.has_all(keys):
		return false
	if not settings.format is String or settings.format != FORMAT or not settings.source is String:
		return false
	if settings.source != OS.get_environment("MUTANT_LAB_SHA256").strip_edges().to_lower():
		return false
	if not Take._digest(settings.calibration) or not settings.bindings is Dictionary:
		return false
	if not settings.clearance is Array or not Take._scalar(settings.lift):
		return false
	if settings.lift < 0 or settings.lift > 0.15 or not settings.pair is Dictionary:
		return false
	return settings.pair.get("path") is String and Take._digest(settings.pair.get("sha256"))


func _adjustments(settings: Dictionary, bindings: Dictionary) -> bool:
	for role in settings.bindings:
		var slot = settings.bindings[role]
		if not Take._integer(slot, pair.idle.skin.get_bind_count()) or bindings.get(role) != slot:
			return false
	for row in settings.clearance:
		if not row is Dictionary or not row.get("role") is String or not settings.bindings.has(row.role):
			return false
		if not Take._vector(row.get("degrees"), 3):
			return false
		var bone := pair.idle.skin.get_bind_bone(int(settings.bindings[row.role]))
		if not pair.rotations.has(bone) or corrections.has(bone) or pair.rig.get_bone_parent(bone) < 0:
			return false
		var angles := Vector3(row.degrees[0], row.degrees[1], row.degrees[2])
		if angles.length() > 30.0:
			return false
		corrections[bone] = Basis.from_euler(angles * (PI / 180.0), EULER_ORDER_ZYX)
	return true


func attach(root: Node3D, cast: Cast, path: String, pin: String) -> bool:
	if visual or not root or not root.is_inside_tree() or not cast or not cast.animator:
		return false
	if cast.animator.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		return false
	var settings := Take.read(path, pin)
	if not _header(settings):
		return false
	var entry: Dictionary = settings.pair
	var other := Take.read(entry.path, entry.sha256)
	if not other.get("bindings") is Dictionary or other.get("calibration") != settings.calibration:
		return false
	visual = root
	initial = visual.transform
	if not pair.attach(root, cast, entry.path, entry.sha256) or not _adjustments(settings, other.bindings):
		return false
	pair.idle.reset_reference()
	if not garment.mount(visual, cast, settings):
		return false
	axes = (root.global_transform.affine_inverse() * pair.rig.global_transform).basis.orthonormalized()
	lift = settings.lift
	settings_pin = pin
	bindings = settings.bindings.duplicate()
	ready = true
	return sample(0.0, -1.0)


func _pose() -> void:
	for index: int in corrections:
		var parent := pair.rig.get_bone_global_pose(pair.rig.get_bone_parent(index))
		var base := axes * parent.basis.orthonormalized()
		var delta: Basis = base.inverse() * corrections[index] * base
		var current := pair.rig.get_bone_pose_rotation(index)
		var value := delta.get_rotation_quaternion() * current
		# Setting the entire global transform can drift the source scale over
		# repeated samples. Only write the joint's local orientation.
		pair.rig.set_bone_pose_rotation(index, value.normalized())
	pair.rig.force_update_all_bone_transforms()


func _show() -> bool:
	if not is_instance_valid(garment.item):
		return false
	garment.item.visible = dressed
	visual.transform = initial
	if dressed:
		visual.position += Vector3.UP * lift
	return true


func sample(clock: float, response: float) -> bool:
	if not ready or not pair.sample(clock, response) or not _show():
		return false
	_pose()
	return true


func advance(delta: float) -> bool:
	if not ready or not pair.advance(delta) or not _show():
		return false
	_pose()
	return true


func compare() -> bool:
	if not ready:
		return false
	dressed = not dressed
	return _show()


func detach() -> void:
	if not ready:
		return
	ready = false
	settings_pin = ""
	bindings.clear()
	garment.detach()
	visual.transform = initial
	pair.idle.reset_reference()
	for take in [pair.idle, pair.hurt]:
		if is_instance_valid(take.player):
			take.player.free()
	pair.enabled = false
