extends SceneTree
## Sample two armed motions on one actor. This empty lab has no navigation.
## Test forward displacement, both hands, planted ankles and return to firing.

const Arsenal = preload("res://tests/mutant_lab/arsenal.gd")
const Stride = preload("res://tests/mutant_lab/stride.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const SUBSTEPS := 4
const CONTACT := 0.012
var squad := Arsenal.new()
var stage := Node3D.new()
var gear: Held
var checks := 0
var samples := 0
var worst_slide := 0.0
var worst_grip := 0.0
var feet := PackedInt32Array()
var origin := Transform3D.IDENTITY
var axis := Vector3.BACK


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, context: String) -> bool:
	if ok:
		checks += 1
	else:
		push_error("Stride check failed " + context)
	return ok


func _controls(data: Dictionary) -> bool:
	if not _check(Stride.valid(data, gear.stance_pin) and not Stride.valid(data, ""), "stance binding"):
		return false
	for pair in [["action", "idle"], ["take", {}], ["forward", [0, 0, 0]], ["format", 2],
			["stance", 1], ["forward", [0, 0.02, 0.01]], ["forward", [0, NAN, 0.05]],
			["forward", [0, 2, 3]], ["forward", [1, 1, 1]], ["forward", null], ["extra", false]]:
		var bad := data.duplicate(true)
		bad[pair[0]] = pair[1]
		if not _check(not Stride.valid(bad, gear.stance_pin), "bad " + str(pair[0])):
			return false
	return true


func _joint(id: int) -> Vector3:
	var rig := gear.stance.rig
	return rig.global_transform * rig.get_bone_global_pose(id).origin


func _setup(args: PackedStringArray) -> bool:
	root.add_child(stage)
	if args.size() != 7 or not args[2].is_valid_int() or not squad.open(stage, args[0], args[1]):
		return false
	var index := args[2].to_int()
	if index < 0 or index >= squad.items.size():
		return false
	gear = squad.items[index]
	var roles := gear.wearer.fit.bindings
	for key in ["l_foot", "r_foot"]:
		if not roles.has(key):
			return false
		var joint := gear.stance.skin.get_bind_bone(int(roles[key]))
		if joint < 0:
			return false
		feet.append(joint)
	origin = gear.wearer.body.global_transform
	axis = gear.wearer.visual.global_basis.z.normalized()
	return _check(absf(axis.y) < 0.0001 and gear.intact(), "horizontal forward")


func _cycle(move: Stride) -> bool:
	var end := move.motion.animation.length
	var count := (move.forward.size() - 1) * SUBSTEPS
	var body := gear.wearer.body
	var start := [_joint(feet[0]), _joint(feet[1])]
	var plant := start.duplicate()
	var grounded := [true, true]
	var steps := [0, 0]
	var last := 0.0
	for i in count + 1:
		var seconds := minf(i / float(Take.RATE * SUBSTEPS), end)
		var travel := move.offset(seconds)
		if not is_finite(travel) or travel < last:
			return false
		last = travel
		body.global_position = origin.origin + axis * travel
		if not move.sample(seconds, seconds, 4.0) or not gear.wearer._showing_detail():
			return false
		samples += 1
		worst_grip = maxf(worst_grip, gear.drift)
		for side in 2:
			var point := _joint(feet[side])
			var height: float = point.y - start[side].y
			if height < -0.001:
				return false
			if height > CONTACT:
				grounded[side] = false
			elif not grounded[side]:
				steps[side] += 1
				grounded[side] = true
				plant[side] = point
			else:
				var delta: Vector3 = point - plant[side]
				delta.y = 0.0
				worst_slide = maxf(worst_slide, delta.length())
		if not grounded[0] and not grounded[1]:
			return false
	if not _check(worst_slide < 0.001 and worst_grip < 0.001 and steps.min() > 0, "plant and grip"):
		return false
	if not _check(is_equal_approx(last, move.forward[-1]) and grounded[0] and grounded[1], "finish"):
		return false
	for side in 2:
		var expected: Vector3 = start[side] + axis * last
		if expected.distance_to(_joint(feet[side])) > 0.001:
			return false
	print("PRIVATE ", move.motion.action, " distance=", last, " steps=", steps)
	return true


func _test(move: Stride, path: String, pin: String, action: StringName) -> bool:
	if not _controls(Take.read(path, pin)):
		return false
	if not _check(not move.attach(gear, path, "") and move.attach(gear, path, pin), "pin and seams"):
		return false
	if not _check(move.motion.action == action and not move.attach(gear, path, pin), "exclusive"):
		return false
	var end := move.motion.animation.length
	if not _check(not move.sample(NAN, 0.0, 4.0) and is_nan(move.offset(end + 0.1)), "invalid seek"):
		return false
	if not _cycle(move):
		return false
	gear.wearer.body.global_transform = origin
	if not move.sample(end * 0.37, end, 4.0) or not move.restore(end, 4.0):
		return false
	var at := gear.emitter.global_position
	move.detach()
	if not _check(not move.ready and is_nan(move.offset(0.0)) and gear.intact(), "release"):
		return false
	if not gear.sample(gear.stance.animation.length * 0.25, end, 4.0) or not gear.sample(0.0, end, 4.0):
		return false
	return _check(at.distance_to(gear.emitter.global_position) < 0.001, "return to grip")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var move := Stride.new()
	var ok := _setup(args)
	if ok:
		ok = _test(move, args[3], args[4], &"patrol") and _test(move, args[5], args[6], &"rush")
	move.detach()
	squad.close()
	stage.free()
	await process_frame
	if ok:
		print("PRIVATE slide mm=", worst_slide * 1000.0, " grip mm=", worst_grip * 1000.0)
		print("PASS stride | checks=%d poses=%d | grip, contact, +Z, stance" % [checks, samples])
	else:
		push_error("Stride stopped after %d checks and %d poses" % [checks, samples])
	quit(0 if ok else 1)
