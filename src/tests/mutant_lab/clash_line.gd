extends "res://tests/mutant_lab/terminal_line.gd"
## One chosen opponent on the original lineup. Both the player and wearer
## keep the same controllers from first step to final shot or interruption.

const Arcs = preload("res://tests/mutant_lab/sweep_set.gd")
const Foot = preload("res://tests/mutant_lab/clash_foot.gd")
const PLAN := "mutant-lab-encounter-1"
var arcs := Arcs.new()
var foot := Foot.new()
var opponent := -1
var phase := &"ready"


static func paired(data: Dictionary) -> bool:
	return data.size() == 3 and data.get("format") is String and data.format == PLAN and \
			Source._reference(data.get("landing")) and Source._reference(data.get("sweeps"))


func open(parent: Node3D, path: String, pin: String) -> bool:
	if is_instance_valid(stage):
		return false
	var data := Take.read(path, pin)
	if not paired(data):
		issue = "Check the private encounter references."
		return false
	if not super.open(parent, data.landing.path, data.landing.sha256):
		return false
	var plan := Take.read(data.sweeps.path, data.sweeps.sha256)
	if not stops.ready or not surface.ready or not arcs.mount(arsenal, course.arsenal.sha256, plan):
		issue = "Check the interruption, surface and swing sets."
		close()
		return false
	for i in guns.size():
		if not focus(i):
			issue = "The close station does not support both approaches."
			close()
			return false
	return focus((guns.size() - 1) / 2)


func reset() -> bool:
	phase = &"ready"
	if not super.reset():
		return false
	return not arcs.ready or focus(opponent)


func focus(index: int) -> bool:
	if not active or not arcs.ready or phase != &"ready" or index < 0 or index >= guns.size():
		return false
	if not foot.place(player, arcs.tracks[index], walks[index].forward[-1], runs[index].forward[-1]):
		return false
	opponent = index
	return true


func start(action: StringName, index := -1) -> bool:
	if phase != &"ready" or index != opponent or index < 0 or not arcs.ready:
		return false
	if not super.start(action, index):
		return false
	foot.begin(lanes[index].length)
	phase = &"advance"
	return true


func _move_player(axis: float) -> void:
	if phase != &"ready" and phase != &"down":
		foot.move(clampf(axis, -1, 1))


func _in_strip(i: int) -> bool:
	return i == opponent and phase != &"ranged" and not foot.arrived() and foot.held()


func _path_clear(check_floor: bool) -> bool:
	# The lane-wide box contains the player in a measured strip alongside
	# the swing. Keep all other RIDs, including a wall inside that strip.
	if not _in_strip(opponent):
		return false
	lanes[opponent].query.exclude = [shooters[opponent].get_rid(), player.get_rid()]
	return super._path_clear(check_floor)


func _reserve(i: int, turn := 0.0, distance := 0.0) -> Area:
	var area := super._reserve(i, turn, distance)
	if area and is_zero_approx(turn) and _in_strip(i):
		area.query.exclude = [shooters[i].get_rid(), player.get_rid()]
	return area


func _target(index: int) -> float:
	if active and (index != opponent or phase != &"ranged"):
		return guns[index].gear.wearer.body.rotation.y
	return super._target(index)


func _on_arrival() -> bool:
	if receivers[opponent].stopped:
		return true
	phase = &"close"
	# A queued hit consumes the opening. HealthLine starts its reaction on
	# this same step, before another order can be issued.
	if receivers[opponent].waiting:
		return true
	return guns[opponent].swing(arcs.tracks[opponent])


func accepts_pointer() -> bool:
	return phase not in [&"ready", &"down"] and super.accepts_pointer()


func trace(origin: Vector3, end: Vector3) -> Dictionary:
	if not accepts_pointer():
		return {}
	var hit := super.trace(origin, end)
	return hit if hit.get("index", -1) == opponent else {}


func can_order(index := -1) -> bool:
	if phase != &"ranged" or index != opponent or not super.can_order(index):
		return false
	# A neighboring footprint can limit a turn. The clipped turn target
	# may already be reached while the gun is still pointing past the player.
	var wearer := guns[index].gear.wearer
	var aim := player.global_position - wearer.body.global_position
	aim.y = 0
	return wearer.visual.global_basis.z.normalized().distance_to(aim.normalized()) < 0.001


func _next() -> bool:
	var gun := guns[opponent]
	if receivers[opponent].stopped:
		phase = &"down"
	elif phase == &"close" and gun.state == &"idle":
		phase = &"retreat"
		foot.withdraw = true
	elif phase == &"retreat" and foot.arrived():
		phase = &"ranged"
	elif can_order(opponent):
		return order(opponent)
	return true


func step(axis := 0.0) -> bool:
	if not active or not arcs.ready or not is_finite(axis):
		return false
	if not game.modal.is_empty() or game.hp <= 0:
		return super.step(axis)
	if not arcs.tracks[opponent].intact():
		return _lost(opponent)
	if phase == &"close":
		var area := _reserve(opponent)
		blocked = not _in_strip(opponent) or not area or not area.clear_path()
		if blocked:
			return true
	if not super.step(axis):
		return false
	return blocked or game.hp <= 0 or _next()


func close() -> void:
	opponent = -1
	phase = &"ready"
	foot = Foot.new()
	arcs.close()
	super.close()
