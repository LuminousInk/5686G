extends "res://tests/mutant_lab/volley.gd"
## One coordinated approach per reset. Movement owns the same hands and clock
## as the drill. Only the existing ranged action can discharge a round.

const Lane = preload("res://tests/mutant_lab/approach_lane.gd")
const Stride = preload("res://tests/mutant_lab/stride.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const STAGGER_TICKS := 3

signal footfall(index: int, side: String, at: Vector3)

var course := {}
var walks: Array[Stride] = []
var runs: Array[Stride] = []
var lanes: Array[Lane] = []
var mode := &"ready"
var blocked := false
var selected := -1
var elapsed := 0
var duration := 0
var ends := 0
var cue_index := PackedInt32Array()


func _mount(row: Dictionary, group: Array[Stride], action: StringName) -> bool:
	for item in arsenal.items:
		for role in ["l_foot", "r_foot"]:
			var slot: Variant = item.wearer.fit.bindings.get(role)
			if not Take._integer(slot, item.stance.skin.get_bind_count()) or item.stance.skin.get_bind_bone(int(slot)) < 0:
				return false
		var stride := Stride.new()
		if not stride.attach(item, row.track.path, row.track.sha256):
			return false
		group.append(stride)
		if stride.motion.action != action or row.footfalls[-1].tick > (stride.forward.size() - 1) * 4:
			return false
	return Lane.separate(course, group.size(), group[0].forward[-1])


func open(parent: Node3D, path: String, pin: String) -> bool:
	if is_instance_valid(stage):
		return false
	var data := Take.read(path, pin)
	if not Lane.valid(data):
		issue = "Check the private course and its digest."
		return false
	if not super.open(parent, data.arsenal.path, data.arsenal.sha256):
		return false
	course = data
	if not _mount(data.patrol, walks, &"patrol") or not _mount(data.rush, runs, &"rush") or not reset():
		issue = "Check stance, motion, equipment and lane spacing."
		close()
		return false
	return true


func reset() -> bool:
	if not is_instance_valid(stage):
		return false
	for gear in arsenal.items:
		if not gear.intact():
			return false
	lanes.clear()
	mode = &"ready"
	elapsed = 0
	blocked = false
	selected = -1
	cue_index.clear()
	if not course.is_empty():
		for i in shooters.size():
			var gear := arsenal.items[i]
			gear.wearer.body.position = Lane.station(course, Vector3(0, 0, LANE), i, shooters.size())
			gear.stance.begin()
			cue_index.append(0)
	return super.reset()


func _chosen(i: int) -> bool:
	return _listed(i, selected)


func _delay(i: int) -> int:
	if selected >= 0:
		return 0
	# Move the front pair first. The outer pair steps off last.
	return (absi(2 * i - (guns.size() - 1)) >> 1) * STAGGER_TICKS


func _moving() -> bool:
	return mode == &"patrol" or mode == &"rush"


func can_order(index := -1) -> bool:
	return mode == &"arrived" and super.can_order(index)


func _path_clear(check_floor: bool) -> bool:
	for i in lanes.size():
		if _chosen(i) and (not lanes[i].clear_path() or (check_floor and not lanes[i].level())):
			return false
	return true


func start(action: StringName, index := -1) -> bool:
	if mode != &"ready" or course.is_empty() or not super.can_order(index) or action not in [&"patrol", &"rush"]:
		return false
	var group := walks if action == &"patrol" else runs
	lanes.clear()
	selected = index
	duration = ceili((group[0].forward.size() - 1) * float(Fire.HZ) / Take.RATE)
	ends = duration + _delay(0)
	for i in guns.size():
		var lane := Lane.new()
		var gear := guns[i].gear
		if not gear.intact() or not is_instance_valid(shooters[i]) or not is_instance_valid(group[i].motion.player):
			return _lost(i)
		var axis := gear.wearer.visual.global_basis.z.normalized()
		var centre := Vector3(0, 0, LANE)
		var expected := Lane.station(course, centre, i, guns.size())
		if gear.wearer.body.position.distance_to(expected) > 0.001 or \
				axis.distance_to(stage.global_basis * expected.direction_to(centre)) > 0.001:
			return _lost(i)
		if not lane.prepare(shooters[i], axis, group[i].forward[-1], course.envelope):
			return _lost(i)
		lanes.append(lane)
	blocked = not _path_clear(true)
	if blocked:
		return false
	for i in guns.size():
		if _chosen(i):
			group[i].motion.begin()
	mode = action
	return true


func _landing(i: int, stride: Stride, time: int) -> void:
	var events: Array = course[mode].footfalls
	while cue_index[i] < events.size():
		var event: Dictionary = events[cue_index[i]]
		if int(event.tick) > time * 8:
			break
		var fit := stride.gear.wearer.fit
		var rig := stride.motion.rig
		var id := stride.motion.skin.get_bind_bone(int(fit.bindings[event.foot + "_foot"]))
		var at := rig.global_transform * rig.get_bone_global_pose(id).origin
		footfall.emit(i, event.foot, at)
		cue_index[i] += 1


func _walk(i: int) -> bool:
	var gun := guns[i]
	var stride := walks[i] if mode == &"patrol" else runs[i]
	var time := clampi(elapsed - _delay(i), 0, duration)
	var seconds := minf(time * STEP, stride.motion.animation.length)
	var offset := stride.offset(seconds)
	if not is_finite(offset) or gun.state != &"idle":
		return false
	var body := gun.gear.wearer.body
	body.global_position = lanes[i].start + lanes[i].axis * offset
	gun.tick += 1
	gun.elapsed += 1
	var distance := player.global_position.distance_to(body.global_position)
	if not stride.sample(seconds, gun.tick * STEP, distance):
		return false
	_landing(i, stride, time)
	return true


func _advance(i: int) -> bool:
	if mode == &"ready" or (_moving() and not _chosen(i)):
		return guns[i].advance(false)
	if _moving():
		return _walk(i)
	return super._advance(i)


func _aimed() -> bool:
	for i in guns.size():
		if _chosen(i) and absf(angle_difference(guns[i].gear.wearer.body.rotation.y, _target(i))) > 0.001:
			return false
	return true


func _on_arrival() -> bool:
	return order(selected)


func step(axis := 0.0) -> bool:
	if not active or not is_finite(axis):
		return false
	if not game.modal.is_empty() or game.hp <= 0:
		return super.step(axis)
	if _moving():
		for i in guns.size():
			if not is_instance_valid(shooters[i]) or not guns[i].gear.intact():
				return _lost(i)
		blocked = not _path_clear(false)
		if blocked:
			return true
		elapsed += 1
	if not super.step(axis):
		return false
	if _moving() and elapsed == ends:
		for i in guns.size():
			var stride := walks[i] if mode == &"patrol" else runs[i]
			var distance := player.global_position.distance_to(shooters[i].global_position)
			if _chosen(i) and not stride.restore(guns[i].tick * STEP, distance):
				return _lost(i)
		mode = &"aim"
	if mode == &"aim" and _aimed():
		mode = &"arrived"
		return _on_arrival()
	return true


func close() -> void:
	for group in [walks, runs]:
		for stride in group:
			stride.detach()
		group.clear()
	lanes.clear()
	course = {}
	cue_index.clear()
	super.close()
