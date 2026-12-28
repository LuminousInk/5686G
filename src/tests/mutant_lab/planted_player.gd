extends RefCounted
## A continuously running idle with a single non-reentrant visual response.
## Actor movement, damage, decisions and persistence remain with the caller.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Cast = preload("res://tests/mutant_lab/cast.gd")
const Leg = preload("res://tests/mutant_lab/planted_leg.gd")
const FORMAT := "mutant-lab-planted-1"
const FADE_IN := 0.10
const FADE_OUT := 0.22

var idle := Take.new()
var hurt := Take.new()
var rig: Skeleton3D
var hips := -1
var legs: Array[Leg] = []
var rotations := {}
var translations := PackedInt32Array()
var time := 0.0
var response := -1.0
var enabled := false


func _take(root: Node3D, cast: Cast, sample: Take, name: String, settings: Dictionary) -> bool:
	var item = settings.get(name)
	if not item is Dictionary or not item.get("path") is String or not Take._digest(item.get("sha256")):
		return false
	return sample.attach(root, cast, item.path, item.sha256) and sample.action == name \
			and sample.calibration == settings.calibration


func _bind(skin: Skin, role: String, bindings: Dictionary) -> int:
	var index = bindings.get(role)
	if not Take._integer(index, skin.get_bind_count()):
		return -1
	return skin.get_bind_bone(int(index))


func _stance(skin: Skin, bindings: Dictionary) -> bool:
	hips = _bind(skin, "hips", bindings)
	if hips < 0:
		return false
	var used := [hips]
	for side in ["l", "r"]:
		var indices := []
		for part in ["thigh", "calf", "foot"]:
			var bone := _bind(skin, side + "_" + part, bindings)
			if bone < 0 or bone in used:
				return false
			indices.append(bone)
			used.append(bone)
		var leg := Leg.new()
		if not Leg.descendant(rig, indices[0], hips) or not leg.setup(rig, indices):
			return false
		legs.append(leg)
	return true


func _index(clip: Animation, slot: int) -> bool:
	for i in clip.get_track_count():
		var index := rig.find_bone(clip.track_get_path(i).get_subname(0))
		if index < 0:
			return false
		if clip.track_get_type(i) == Animation.TYPE_POSITION_3D:
			if index != hips or translations.size() != slot:
				return false
			translations.append(i)
		else:
			if not rotations.has(index):
				rotations[index] = [-1, -1, rig.get_bone_pose_rotation(index)]
			if rotations[index][slot] >= 0:
				return false
			rotations[index][slot] = i
	return translations.size() == slot + 1


func attach(root: Node3D, cast: Cast, path: String, expected: String) -> bool:
	if rig or not cast.skeleton:
		return false
	var settings := Take.read(path, expected)
	if not settings.get("format") is String or settings.format != FORMAT:
		return false
	if settings.get("source") != OS.get_environment("MUTANT_LAB_SHA256").strip_edges().to_lower():
		return false
	if not Take._digest(settings.get("calibration")) or not settings.get("bindings") is Dictionary:
		return false
	rig = cast.skeleton
	if not _take(root, cast, idle, "idle", settings) or not _take(root, cast, hurt, "hurt", settings):
		return false
	if idle.reference != hurt.reference or idle.tick != hurt.tick or hurt.animation.length <= FADE_IN + FADE_OUT:
		return false
	idle.reset_reference()
	if not _stance(cast.meshes[0].skin, settings.bindings):
		return false
	if not _index(idle.animation, 0) or not _index(hurt.animation, 1):
		return false
	enabled = true
	return sample(0.0, -1.0)


func request_hurt() -> bool:
	if not enabled or response >= 0:
		return false
	response = 0.0
	return true


func advance(delta: float) -> bool:
	if not enabled or delta < 0.0 or not is_finite(delta):
		return false
	time = fposmod(time + delta, idle.animation.length)
	if response >= 0.0:
		response += delta
		if response >= hurt.animation.length:
			response = -1.0
	enabled = sample(time, response)
	return enabled


func _rotation(clip: Animation, index: int, at: float, anchor: Quaternion) -> Quaternion:
	return anchor if index < 0 else clip.rotation_track_interpolate(index, at)


func sample(clock: float, moment: float) -> bool:
	if not enabled or not is_finite(clock) or not is_finite(moment):
		return false
	var phase := fposmod(clock, idle.animation.length)
	var active := moment > 0 and moment < hurt.animation.length
	var mix := 0.0
	if active:
		mix = smoothstep(0.0, FADE_IN, moment) * smoothstep(0.0, FADE_OUT, hurt.animation.length - moment)
	var shift := idle.animation.position_track_interpolate(translations[0], phase)
	if active:
		shift = shift.lerp(hurt.animation.position_track_interpolate(translations[1], moment), mix)
	rig.set_bone_pose_position(hips, shift)
	for bone: int in rotations:
		var row: Array = rotations[bone]
		var value := _rotation(idle.animation, row[0], phase, row[2])
		if active:
			var other := _rotation(hurt.animation, row[1], moment, row[2])
			value = value.slerp(other, mix)
		rig.set_bone_pose_rotation(bone, value.normalized())
	# Local-space blends can shorten the path of the feet between solved keys.
	if active:
		for leg in legs:
			if not leg.apply():
				idle.reset_reference()
				return false
	rig.force_update_all_bone_transforms()
	return true
