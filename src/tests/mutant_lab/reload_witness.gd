extends SceneTree
## Check the actual service gesture, both palms, interruptions and ammo timing.
## These checks require a fully equipped group with the optional reload takes.

const Volley = preload("res://tests/mutant_lab/volley.gd")
const View = preload("res://tests/mutant_lab/lineup_view.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const Join = preload("res://tests/mutant_lab/take_join.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Fire = preload("res://tests/mutant_lab/held_fire.gd")
const STEPS := Fire.RELOAD * 8
var team := Volley.new()
var world := Node3D.new()
var parent := Node3D.new()
var checks := 0
var poses := 0
var shots := 0
var expected := 0
var cues := 0
var origins := PackedVector3Array()
var shortest := INF
var drift := 0.0
var twist := 0.0
var worst_step := 0.0
var interruptions := 0
var meters := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> bool:
	if not ok:
		push_error("Failed reload check " + note)
		return false
	checks += 1
	return true


func _setup(args: PackedStringArray) -> bool:
	root.add_child(world)
	world.add_child(parent)
	parent.position = View.MARK
	if args.size() != 2 or not team.open(parent, args[0], args[1]):
		return false
	View.new().prepare(world)
	team.shot.connect(func(_i, _a, _b, _kind, _hit): shots += 1)
	team.cue.connect(func(_i, name, _at):
		if name == &"combat.reload":
			cues += 1)
	team.game.invincible = true
	for gun in team.guns:
		if not gun.gear.reload_take or gun.gear.reload_take.action != &"reload":
			return false
		expected += gun.capacity
		origins.append(gun.gear.emitter.global_position)
	return true


func _bad_input(args: PackedStringArray) -> bool:
	var row: Dictionary = Take.read(args[0], args[1]).loadouts[0].ref
	var data := Take.read(row.path, row.sha256)
	var gear := team.arsenal.items[0]
	var count := gear.wearer.actor.binds
	if not _check(Held.valid(data, data.source, data.kit, count), "reference"):
		return false
	for wrong in [null, {}, 4, data.stance, {"path": "", "sha256": data.reload.sha256}]:
		var copy := data.duplicate(true)
		copy.reload = wrong
		if not _check(not Held.valid(copy, data.source, data.kit, count), "bad reload"):
			return false
	for prop in [data.support, data.item, {}, null]:
		var wrong_meter := data.duplicate(true)
		wrong_meter.meter = prop
		if not _check(not Held.valid(wrong_meter, data.source, data.kit, count), "bad indicator"):
			return false
	var a := gear.stance.animation
	var b := gear.reload_take.animation
	if not _check(Join.aligned(a, b), "matching endpoints"):
		return false
	var broken := b.duplicate() as Animation
	broken.remove_track(0)
	if not _check(not Join.aligned(a, broken), "missing channel"):
		return false
	var index := b.get_track_count() - 1
	for key in [0, b.track_get_key_count(index) - 1]:
		broken = b.duplicate() as Animation
		broken.track_set_key_value(index, key, broken.track_get_key_value(index, key) + Vector3.UP * 0.01)
		if not _check(not Join.aligned(a, broken), "offset seam"):
			return false
	return _check(Join._same(Quaternion.IDENTITY, -Quaternion.IDENTITY), "quaternion sign")


func _sweep(i: int) -> bool:
	var gear := team.guns[i].gear
	var start := origins[i]
	if not _check(not gear.refill(NAN, 0.0, 1.0) and not gear.carrier.visible, "reject NaN"):
		return false
	var peak := 0.0
	for n in STEPS + 1:
		var u := float(n) / STEPS
		if not gear.refill(u, u * Fire.RELOAD / Fire.HZ, Volley.LANE):
			return false
		if not gear.emitter.is_visible_in_tree() or not gear.wearer.display.visible_on_rig():
			return false
		poses += 1
		drift = maxf(drift, gear.drift)
		twist = maxf(twist, gear.twist)
		peak = maxf(peak, start.distance_to(gear.emitter.global_position))
	shortest = minf(peak, shortest)
	if not _check(peak > 0.05 and start.distance_to(gear.emitter.global_position) < 0.001, "sweep"):
		return false
	return _check(gear.sample(0.0, 2.0, Volley.LANE) and \
			start.distance_to(gear.emitter.global_position) < 0.001, "return to stance")


func _ticks(count: int) -> bool:
	for i in count:
		if not team.step():
			return false
		for gun in team.guns:
			if gun.gear.meter:
				var ratio := float(gun.rounds) / gun.capacity
				if not is_equal_approx(gun.gear.meter.reading, ratio):
					return false
	return true


func _empty() -> bool:
	if not team.order():
		return false
	for i in 250:
		if not _ticks(1):
			return false
		if team.can_order():
			break
	if not team.order():
		return false
	for i in 250:
		if not _ticks(1):
			return false
		if team.guns.all(func(g): return g.state == &"reload"):
			return true
	return false


func _cancel() -> bool:
	if not _check(_empty() and shots == expected and cues == team.guns.size(), "fire until empty"):
		return false
	if not _ticks(31):
		return false
	var previous := PackedVector3Array()
	for i in team.guns.size():
		var gun := team.guns[i]
		var current := gun.gear.emitter.global_position
		if gun.reload_phase <= 0.2 or gun.rounds != 0 or origins[i].distance_to(current) < 0.05:
			return false
		previous.append(current)
		gun.interrupt(false, 21)
	for n in 21:
		if not team.step() or team.can_order():
			return false
		for i in team.guns.size():
			var gun := team.guns[i]
			if gun.rounds != 0 or gun.reload_phase < 0.0 or gun.reload_phase > 1.0 or shots != expected:
				return false
			var position := gun.gear.emitter.global_position
			worst_step = maxf(worst_step, position.distance_to(previous[i]))
			previous[i] = position
			if n == 2:
				gun.interrupt(false, 1)
	if not _check(worst_step < 0.061, "interrupt discontinuity"):
		return false
	for i in team.guns.size():
		if origins[i].distance_to(previous[i]) > 0.001:
			return false
	return _check(team.guns.all(func(g): return g.rounds == 0 and g.state == &"idle"), "cancelled")


func _finish() -> bool:
	if not _check(_ticks(1) and cues == team.guns.size() * 2, "resume reload"):
		return false
	for i in Fire.RELOAD - 1:
		if not team.step() or team.order() or shots != expected:
			return false
		for gun in team.guns:
			if gun.rounds or gun.state != &"reload" or absf(gun.reload_phase - (i + 1.0) / Fire.RELOAD) > 0.0001:
				return false
	team.game.modal = "pause"
	if not _check(_ticks(9) and team.guns[0].rounds == 0 and not team.order(), "modal at last tick"):
		return false
	team.game.modal = ""
	if not _check(team.step() and team.can_order() and shots == expected, "completed"):
		return false
	for i in team.guns.size():
		var gun := team.guns[i]
		if gun.rounds != gun.capacity or origins[i].distance_to(gun.gear.emitter.global_position) > 0.001:
			return false
		if gun.gear.meter:
			var meter := gun.gear.meter
			if not _check(gun.cycles == 1 and is_equal_approx(meter.reading, 1.0) and \
					is_equal_approx(meter.angle, Held.Meter.STEP), "indexed once"):
				return false
			meters += 1
	return _check(team.order(0) and _ticks(team.guns[0].windup + 1) and shots == expected + 1, "fire again")


func _interruptions(i: int) -> bool:
	# Each fixture starts empty. Let the actual state machine initiate,
	# interrupt and leave the motion at every interior physics tick.
	var gun := team.guns[i]
	var gear := gun.gear
	for cut in range(1, Fire.RELOAD):
		gun.rounds = 0
		if not gun.advance(false) or gun.state != &"reload":
			return false
		for n in cut:
			if not gun.advance(false):
				return false
		gun.interrupt(false)
		var previous := gear.emitter.global_position
		for n in gun.cooldown:
			if not gun.advance(false) or gun.rounds or gun.cycles:
				return false
			if gear.meter and (gear.meter.reading > 0.0 or \
					float(gear.meter.material.get_shader_parameter("reserve")) > 0.0):
				return false
			var current := gear.emitter.global_position
			worst_step = maxf(worst_step, previous.distance_to(current))
			previous = current
		if gun.state != &"idle" or previous.distance_to(origins[i]) > 0.001:
			return false
		if gear.meter and absf(gear.meter.angle) > 0.0001:
			return false
		interruptions += 1
	return _check(worst_step < 0.061 and shots == expected + 1, "each interruption")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var ok := _setup(args)
	await physics_frame
	await physics_frame
	if ok:
		ok = _bad_input(args)
	for i in team.guns.size():
		if ok:
			ok = _sweep(i)
	if ok:
		ok = _cancel() and _finish() and team.reset()
	for i in team.guns.size():
		if ok:
			ok = _interruptions(i)
	team.close()
	world.free()
	await process_frame
	if ok:
		print("PRIVATE smallest excursion=", shortest, " palm=", drift, " twist=", twist, " cancel=", worst_step)
		print("PASS reload | checks=%d poses=%d shots=%d cuts=%d meters=%d | join, palms, retry, resume" % [
			checks, poses, shots, interruptions, meters])
	else:
		push_error("Reload witness stopped after %d checks, %d poses, %d shots" % [checks, poses, shots])
	quit(0 if ok else 1)
