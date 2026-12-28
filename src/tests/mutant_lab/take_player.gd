extends RefCounted
## External, pinned, pose-only data. A dedicated player leaves the original
## libraries and their tracks intact. No imported scripts or method tracks.

const Cast = preload("res://tests/mutant_lab/cast.gd")
const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const FORMAT := "mutant-lab-take-1"
const RATE := 120
const LIMIT := 16 * 1024 * 1024

var player: AnimationPlayer
var source: AnimationPlayer
var rig: Skeleton3D
var skin: Skin
var reference: StringName
var tick: int
var calibration: String
var animation: Animation
var action: StringName
var prepared_for: Node3D


static func _digest(value: Variant) -> bool:
	return value is String and value.length() == 64 and value.is_valid_hex_number(false)


static func _scalar(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


static func _integer(value: Variant, high: int) -> bool:
	return _scalar(value) and value >= 0 and value < high and float(value) == floorf(value)


static func _vector(v: Variant, width: int) -> bool:
	if not v is Array or v.size() != width:
		return false
	for entry in v:
		if not _scalar(entry) or absf(entry) > 1.0e6:
			return false
	return true


static func _verified(path: String, expected: String) -> PackedByteArray:
	if not Paths.external(path) or not _digest(expected):
		return []
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > LIMIT or file.get_length() < 2:
		return []
	var bytes := file.get_buffer(file.get_length())
	file.close()
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	if hash.finish().hex_encode() != expected:
		return []
	return bytes


static func _parse(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty():
		return {}
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return {}
	return json.data


static func read(path: String, expected: String) -> Dictionary:
	return _parse(_verified(path, expected))


func _header(data: Dictionary) -> bool:
	var keys := ["format", "action", "rate", "source", "calibration", "motion", "reference",
			"tick", "pelvis", "translation", "rotations"]
	if not data.has_all(keys) or data.size() != keys.size():
		return false
	if not _digest(data.source) or data.source != OS.get_environment("MUTANT_LAB_SHA256").strip_edges().to_lower():
		return false
	if not _digest(data.motion) or not _digest(data.calibration):
		return false
	if not data.format is String or data.format != FORMAT or not _integer(data.rate, RATE + 1) or data.rate != RATE:
		return false
	if not data.reference is String or not source.has_animation(data.reference) or not data.action is String:
		return false
	if data.action not in ["idle", "hurt", "strike", "hold", "reload", "patrol", "rush",
			"flinch", "stagger", "defeat", "brake", "sweep"]:
		return false
	if not _integer(data.pelvis, skin.get_bind_count()):
		return false
	var original := source.get_animation(data.reference)
	if not _integer(data.tick, ceili(original.length * Cast.RATE)) or data.tick / Cast.RATE >= original.length:
		return false
	if not data.translation is Array or data.translation.size() < 2 or data.translation.size() > 10 * RATE + 1:
		return false
	if not data.rotations is Dictionary or data.rotations.is_empty() or data.rotations.size() > skin.get_bind_count():
		return false
	reference = data.reference
	action = data.action
	tick = int(data.tick)
	calibration = data.calibration
	return true


func _path(root: Node3D, bind: int) -> NodePath:
	var joint := skin.get_bind_bone(bind)
	return NodePath(str(root.get_path_to(rig)) + ":" + rig.get_bone_name(joint))


func _rotations(path: NodePath, samples: Array) -> bool:
	var index := animation.add_track(Animation.TYPE_ROTATION_3D)
	animation.track_set_path(index, path)
	var previous := Quaternion.IDENTITY
	for i in samples.size():
		var v = samples[i]
		if not _vector(v, 4):
			return false
		var q := Quaternion(v[0], v[1], v[2], v[3])
		if absf(q.length_squared() - 1.0) > 0.0001 or (i > 0 and previous.dot(q) < 0.7):
			return false
		previous = q.normalized()
		if animation.rotation_track_insert_key(index, float(i) / RATE, previous) != i:
			return false
	return true


func _build(root: Node3D, data: Dictionary) -> bool:
	var count: int = data.translation.size()
	animation = Animation.new()
	animation.length = float(count - 1) / RATE
	animation.step = 1.0 / RATE
	for label in data.rotations:
		if not label is String or not label.is_valid_int() or str(label.to_int()) != label:
			return false
		if not _integer(label.to_int(), skin.get_bind_count()):
			return false
		var samples = data.rotations[label]
		if not samples is Array or samples.size() != count:
			return false
		if not _rotations(_path(root, label.to_int()), samples):
			return false
	var index := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(index, _path(root, int(data.pelvis)))
	for i in count:
		var v = data.translation[i]
		if not _vector(v, 3):
			return false
		if animation.position_track_insert_key(index, float(i) / RATE, Vector3(v[0], v[1], v[2])) != i:
			return false
	return true


func _share(pool: Cast.Clips, pin: String) -> void:
	var clip := Cast.Clips.Clip.new()
	clip.reference = reference
	clip.tick = tick
	clip.calibration = calibration
	clip.animation = animation
	clip.action = action
	pool.keep(pin, clip, source)


func _reuse(pool: Cast.Clips, pin: String) -> bool:
	var clip := pool.records[pin]
	if not clip.valid(source):
		return false
	reference = clip.reference
	tick = clip.tick
	calibration = clip.calibration
	animation = clip.animation
	action = clip.action
	pool.hits += 1
	return true


func prepare(visual: Node3D, cast: Cast, path: String, expected: String) -> bool:
	if player or prepared_for or not visual or not cast.skeleton or not visual.is_ancestor_of(cast.skeleton):
		return false
	rig = cast.skeleton
	source = cast.animator
	skin = cast.meshes[0].skin
	# Every reference must still resolve to the supplied bytes, including
	# a second path that claims the same digest as a loaded take.
	var bytes := _verified(path, expected)
	var pool := cast.clips
	if bytes.is_empty() or (pool and not pool.accepts(visual, rig, skin, cast.source_digest)):
		return false
	if pool and pool.records.has(expected):
		if not _reuse(pool, expected):
			return false
	else:
		var data := _parse(bytes)
		if not _header(data) or not _build(visual, data):
			return false
		if pool:
			_share(pool, expected)
	prepared_for = visual
	return true


func mount(visual: Node3D) -> bool:
	if player or not visual or visual != prepared_for or not animation or not visual.is_ancestor_of(rig):
		return false
	var library := AnimationLibrary.new()
	if library.add_animation(action, animation) != OK:
		return false
	player = AnimationPlayer.new()
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if player.add_animation_library(&"", library) != OK:
		player.free()
		player = null
		return false
	visual.add_child(player)
	return true


func attach(visual: Node3D, cast: Cast, path: String, expected: String) -> bool:
	# This convenience method is only for a disposable preview instance.
	if not prepare(visual, cast, path, expected) or not mount(visual):
		return false
	begin()
	return true


func reset_reference() -> void:
	source.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	rig.reset_bone_poses()
	source.play(reference, 0.0)
	source.seek(tick / Cast.RATE, true)
	rig.force_update_all_bone_transforms()


func begin() -> void:
	reset_reference()
	player.play(action, 0.0)
	seek(0.0)


func seek(seconds: float) -> void:
	player.seek(clampf(seconds, 0.0, animation.length), true)
	rig.force_update_all_bone_transforms()
