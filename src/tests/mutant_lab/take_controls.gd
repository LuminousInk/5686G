extends SceneTree
## Opt-in controls for the validated private pose stream. No altered file is saved.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Cast = preload("res://tests/mutant_lab/cast.gd")
var cast := Cast.new()
var visual: Node3D
var sample := Take.new()
var rejected := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	visual = cast.load_actor()
	if args.size() != 2 or not visual:
		if visual:
			visual.free()
		push_error("Supply one private take path and the corresponding digest.")
		quit(1)
		return
	root.add_child(visual)
	var ok := _check(args[0], args[1])
	visual.free()
	if ok:
		print("PASS take controls | ", rejected, " rejections and repeatable out-of-order seeks")
	else:
		push_error("Unexpected response to the private playback controls")
	await process_frame
	quit(0 if ok else 1)


func _reject(data: Dictionary, name: String) -> bool:
	var candidate := Take.new()
	candidate.source = cast.animator
	candidate.skin = cast.meshes[0].skin
	candidate.rig = cast.skeleton
	if candidate._header(data) and candidate._build(visual, data):
		push_error("Accepted invalid " + name)
		return false
	rejected += 1
	return true


func _check(path: String, expected: String) -> bool:
	var fields := Take.read(path, expected)
	if fields.is_empty() or not sample.attach(visual, cast, path, expected):
		return false
	if not Take.read(path, "0".repeat(64)).is_empty():
		return false
	rejected += 1
	var changes := {
		"format": "", "source": "0".repeat(64), "motion": 1, "calibration": "unknown",
		"reference": "", "tick": 0.5, "action": "invalid", "rate": 0, "pelvis": -1,
		"translation": [], "rotations": {}, "method": "play"
	}
	for name in changes:
		var changed := fields.duplicate(true)
		changed[name] = changes[name]
		if not _reject(changed, name):
			return false
	var key: String = fields.rotations.keys()[0]
	for value in [[0, 0, 0, 0], [NAN, 1, 1, 0], [1, 0, 0], [0, false, 1, 0]]:
		var changed := fields.duplicate(true)
		changed.rotations[key][0] = value
		if not _reject(changed, "rotation"):
			return false
	var bad := fields.duplicate(true)
	bad.rotations[key].pop_back()
	if not _reject(bad, "short channel"):
		return false
	bad = fields.duplicate(true)
	bad.rotations["0" + key] = bad.rotations[key]
	if not _reject(bad, "duplicate binding"):
		return false
	bad = fields.duplicate(true)
	bad.translation[0][2] = INF
	if not _reject(bad, "translation"):
		return false
	for fraction in [0.0, 0.74, 0.12, 1.0, 0.5]:
		var t: float = fraction * sample.animation.length
		sample.seek(t)
		var before: Array[Transform3D] = []
		for i in cast.skeleton.get_bone_count():
			before.append(cast.skeleton.get_bone_global_pose(i))
		sample.seek(sample.animation.length - t)
		sample.begin()
		sample.seek(t)
		for i in before.size():
			if not before[i].is_equal_approx(cast.skeleton.get_bone_global_pose(i)):
				return false
	return true
