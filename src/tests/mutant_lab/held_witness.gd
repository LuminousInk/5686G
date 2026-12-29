extends SceneTree
## Native prop review. Sample both palm frames even between adjacent pose keys.
## Fail if a prop can be installed on another costume or its emitter points back.

const Held = preload("res://tests/mutant_lab/held.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Source = preload("res://tests/mutant_lab/prop_source.gd")
const Roster = preload("res://tests/mutant_lab/lineup_roster.gd")
const View = preload("res://tests/mutant_lab/lineup_view.gd")
const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const RATE := Take.RATE * 4

var stage := Node3D.new()
var group := Node3D.new()
var view := View.new()
var roster := Roster.new()
var held := Held.new()
var subframes := 0
var rejected := 0
var phase := "input"


func _initialize() -> void:
	call_deferred("_run")


func _controls(data: Dictionary, count: int) -> bool:
	var cases := []
	for key in Held.FIELDS:
		var missing := data.duplicate(true)
		missing.erase(key)
		cases.append(missing)
	for field in ["item", "support"]:
		for key in Source.FIELDS:
			var missing := data.duplicate(true)
			missing[field].erase(key)
			cases.append(missing)
	for key in Held.PALM:
		var missing := data.duplicate(true)
		missing.palms[1].erase(key)
		cases.append(missing)
	for value in [0.0, -1.0, INF, NAN, true, "1.0"]:
		var bad := data.duplicate(true)
		bad.item.scale = value
		cases.append(bad)
	for value in [-1, count, 0.5, "0", data.palms[0].bind]:
		var bad := data.duplicate(true)
		bad.palms[1].bind = value
		cases.append(bad)
	var broken := data.duplicate(true)
	broken.palms[1].point[2] += 0.1
	cases.append(broken)
	broken = data.duplicate(true)
	broken.support.sha256 = data.item.sha256
	cases.append(broken)
	broken = data.duplicate(true)
	broken.item.rotation = [0, 0, 0, 0]
	cases.append(broken)
	for candidate: Dictionary in cases:
		if Held.valid(candidate, data.source, data.kit, count):
			return false
		rejected += 1
	return true


func _pose(rig: Skeleton3D) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	for i in rig.get_bone_count():
		poses.append(rig.get_bone_pose(i))
	return poses


func _sweep() -> bool:
	var wearer := held.wearer
	var rest := held.emitter.global_transform
	var forward := wearer.visual.global_basis.orthonormalized().z
	if rest.basis.z.dot(forward) < 0.999 or not held.carrier.is_visible_in_tree():
		return false
	var frames := roundi(held.stance.animation.length * RATE)
	var travel := 0.0
	for i in frames + 1:
		var seconds := minf(i / float(RATE), held.stance.animation.length)
		if not held.sample(seconds, seconds, 2.5) or not held.emitter.is_visible_in_tree():
			return false
		if held.drift > Held.MAX_DRIFT or held.twist > Held.MAX_TWIST or not wearer.display.visible_on_rig():
			return false
		var current := held.emitter.global_transform
		if not current.is_finite() or current.basis.z.dot(forward) < 0.5:
			return false
		travel = maxf(travel, current.origin.distance_to(rest.origin))
		subframes += 1
	return travel > 0.001 and held.emitter.global_transform.is_equal_approx(rest)


func _loss() -> bool:
	if held.sample(NAN, 0.0, 1.0) or held.carrier.visible or not held.sample(0.0, 0.0, 3.0):
		return false
	var hand := held.positions[1]
	held.positions[1] += Vector3.UP * Held.MAX_DRIFT * 3
	if held.sample(0.0, 0.0, 3.0) or held.carrier.visible:
		return false
	held.positions[1] = hand
	return held.sample(0.0, 0.0, 3.0) and held.carrier.visible


func _frames(folder: String) -> bool:
	if DisplayServer.get_name() == "headless" or not Paths.folder(folder):
		return false
	var planned := {
		"hold": [Vector3(-2.4, 1.6, 3.9), Vector3(0, 1.64, 0.52), 48.0, 0.0],
		"response": [Vector3(-2.4, 1.6, 3.9), Vector3(0, 1.64, 0.52), 48.0, 0.22],
		"hands": [Vector3(1.1, 2.25, 1.95), Vector3(0.15, 1.63, 0.8), 38.0, 0.0],
	}
	for key in planned:
		var path := folder.path_join(key + ".png")
		if not Paths.unused(path):
			return false
		var row: Array = planned[key]
		view.camera.global_position = View.MARK + row[0]
		view.camera.look_at(View.MARK + row[1])
		view.camera.fov = row[2]
		if not held.sample(held.stance.animation.length * row[3], 0.05, 2.0):
			return false
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if not image or image.is_empty() or image.save_png(path) != OK:
			return false
	return true


func _test(args: PackedStringArray) -> bool:
	if args.size() not in [5, 6] or not args[2].is_valid_int():
		return false
	if not roster.attach(group, args[0], args[1]) or not roster.arrange(int(args[2]), true):
		return false
	var actor := roster.members[roster.selected]
	var other := roster.members[(roster.selected + 1) % roster.members.size()]
	if not actor.sample(0.174, 3.0):
		return false
	var data := Take.read(args[3], args[4])
	phase = "loadout"
	if not Held.valid(data, actor.actor.source_digest, actor.fit.settings_pin, actor.actor.binds):
		return false
	var previous := _pose(actor.actor.skeleton)
	var before := actor.visual.get_child_count()
	var clips := actor.actor.animator.get_animation_list()
	phase = "rejections"
	if not _controls(data, actor.actor.binds) or held.attach(other, args[3], args[4]) or other.holding:
		return false
	if held.attach(actor, args[3], "0".repeat(64)) or actor.holding:
		return false
	phase = "mount"
	if not held.attach(actor, args[3], args[4]) or not actor.holding or actor.sample(0.0, 1.0):
		return false
	if Held.new().attach(actor, args[3], args[4]) or actor.react(0.2):
		return false
	phase = "sweep"
	if not _sweep() or not _loss():
		return false
	phase = "capture"
	if args.size() == 6 and not await _frames(args[5]):
		return false
	phase = "detach"
	var node := held.carrier
	var player := held.stance.player
	held.detach()
	held.detach()
	if is_instance_valid(node) or is_instance_valid(player) or actor.holding or actor.visual.get_child_count() != before:
		return false
	for i in previous.size():
		if not actor.actor.skeleton.get_bone_pose(i).is_equal_approx(previous[i]):
			return false
	return actor.actor.animator.get_animation_list() == clips and actor.sample(1.0, 3.0)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.add_child(stage)
	stage.add_child(group)
	group.position = View.MARK
	if args.size() == 6:
		view.prepare(stage)
	var ok := await _test(args)
	held.detach()
	roster.close()
	stage.free()
	await process_frame
	if ok:
		print("PASS held | poses=%d malformed=%d | mount, both palms, motion, release" % [subframes, rejected])
	else:
		push_error("Failed held equipment review at " + phase)
	quit(0 if ok else 1)
