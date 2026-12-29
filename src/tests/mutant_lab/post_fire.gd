extends "res://tests/mutant_lab/outdoor_watch.gd"
## Explicit, stationary outdoor fire rehearsal on a disposable session.
## A host order starts one tell. After commitment the muzzle stays planted.
## No auto-aim, teleport, second target list or session reset.

const Source = preload("res://tests/mutant_lab/lineup_source.gd")
const Mix = preload("res://tests/mutant_lab/range_mixer.gd")
const Bank = preload("res://tests/mutant_lab/armor_sounds.gd")
const FORMAT := "mutant-lab-post-fire-1"
const FIELDS := ["format", "arsenal", "bounds", "brace_sha256"]
const STEP := 1.0 / Weapon.HZ
var reservation: Array = []
var schedules: Array[Schedule] = []
var braced := PackedInt32Array()
var active := -1
var trigger := false
var sound: Mix


static func valid(data: Dictionary) -> bool:
	if data.size() != FIELDS.size() or not data.has_all(FIELDS):
		return false
	if not data.format is String or data.format != FORMAT or not Source._reference(data.arsenal):
		return false
	if not Take._digest(data.brace_sha256) or not Take._vector(data.bounds, 4):
		return false
	for size in data.bounds:
		if size <= Course.FLOOR_GAP or size > 10.0:
			return false
	return true


static func braced_grips(points: PackedVector3Array, muzzle: Vector3) -> bool:
	# Right (rear), left (support), in unrotated glTF visual space.
	if points.size() != 2 or not points[0].is_finite() or not points[1].is_finite() or not muzzle.is_finite():
		return false
	var rear := points[0]
	var front := points[1]
	return rear.x < front.x and rear.y > front.y and rear.z < front.z and \
			front.y > muzzle.y and front.z < muzzle.z


func _bounds() -> Array:
	return reservation


func _load(encounter: Dictionary) -> bool:
	var doc := Take.read(encounter.path, encounter.sha256)
	if not valid(doc) or not cast.open(stage, doc.arsenal.path, doc.arsenal.sha256):
		return false
	if cast.items.size() != layout.entries.size():
		return false
	reservation = doc.bounds.duplicate()
	for i in cast.items.size():
		var held := cast.items[i]
		var row: Dictionary = layout.entries[i]
		if held.loadout_pin != row.loadout or held.wearer.label != row.role:
			return false
		# Keep the other weapon families on their own takes. Only a checked
		# rotating assembly can use this plan's explicitly pinned heavy hold.
		var stream := cast.patterns[i] == "stream"
		if stream != is_instance_valid(held.rotor) or stream != (held.stance_pin == doc.brace_sha256):
			return false
		if stream:
			if not braced_grips(held.positions, held.emitter.position):
				return false
			braced.append(i)
		var schedule := Schedule.new()
		schedule.row = i
		schedules.append(schedule)
	return not braced.is_empty()


func _stand() -> bool:
	if not super._stand():
		return false
	if OS.get_environment("MUTANT_LAB_SOUND") == "procedural":
		sound = Mix.new()
		stage.add_child(sound)
		if not sound.open(Bank.build(cast.patterns), game.data("audio/sfx_manifest")):
			return false
		for i in guns.size():
			guns[i].cue.connect(_cue.bind(i))
			guns[i].fired.connect(_shot.bind(i))
	return true


func _cue(event: StringName, at: Vector3, i: int) -> void:
	sound.weapon_cue(i, cast.patterns[i], event, at)


func _shot(_from: Vector3, to: Vector3, kind: String, hit: bool, i: int) -> void:
	sound.weapon_impact(i, to, kind, hit)


func _audible(event: Mix.Call) -> bool:
	return game.hp > 0 and guns[event.actor].state == event.state


func _origin(i: int) -> Vector3:
	return layout.roots[i]


func _planted(i: int) -> bool:
	var body := bodies[i]
	if not is_instance_valid(body) or not body.is_inside_tree() or body.is_queued_for_deletion():
		return false
	var gear := guns[i].gear
	var expected := _origin(i)
	if not gear.intact() or not expected.is_finite() or body.global_position.distance_to(expected) > Layout.TOLERANCE:
		return false
	var visual := gear.wearer.visual
	if visual.global_basis.z.normalized().dot(layout.axes[i]) < 0.99999:
		return false
	var area := ground.areas[i]
	var box := area.query.shape as BoxShape3D
	var point := area.query.transform.affine_inverse() * gear.emitter.global_position
	return point.is_finite() and AABB(-box.size * 0.5, box.size).has_point(point)


func _sight(i: int) -> Transform3D:
	return guns[i].gear.emitter.global_transform


func order(i: int) -> bool:
	# Only call on the physics clock. A clear line must exist before the tell.
	# The player may leave that line at any time, including during spin-up.
	if not ready or active >= 0 or i < 0 or i >= guns.size() or not layout.current():
		return false
	if not is_instance_valid(game.player) or not game.player.is_inside_tree() or game.get_tree().paused:
		return false
	if game.hp <= 0 or not game.modal.is_empty() or (game.car and game.car.driving):
		return false
	if not _planted(i) or not game.player.is_on_floor() or not ground.areas[i].clear_path():
		return false
	var gun := guns[i]
	if gun.state != &"idle" or gun.rounds <= 0 or not gun._can_start():
		return false
	var tip := _sight(i)
	var end := tip.origin + tip.basis.z.normalized() * gun.reach
	var hit := game.ray(tip.origin, end, [bodies[i].get_rid()])
	if hit.get("collider") != game.player:
		return false
	active = i
	trigger = true
	return true


func _advance(i: int) -> bool:
	var gun := guns[i]
	# Never continue a burst into a vehicle transition or through a new obstacle.
	if (game.car and game.car.driving) or not ground.areas[i].clear_path():
		trigger = false
	if not gun.advance(trigger):
		return false
	if gun.state not in [&"windup", &"burst"]:
		trigger = false
	if gun.state == &"idle" and gun.rounds > 0 and (not gun.gear.rotor or gun.gear.rotor.drive == 0.0):
		active = -1
	return _planted(i)


func step() -> bool:
	if ready and is_instance_valid(game) and is_instance_valid(sound):
		sound.freeze(game.get_tree().paused or not game.modal.is_empty() or game.hp <= 0)
	return super.step()


func _perform(i: int, eye: Camera3D) -> bool:
	if active == i:
		return _advance(i)
	var body := bodies[i]
	var distance := body.global_position.distance_to(game.player.global_position)
	if schedules[i].due(ticks, 0, distance, body, false):
		return guns[i].gear.sample(0.0, ticks * STEP, _distance(i, eye))
	return true


func _pose(eye: Camera3D) -> bool:
	if not is_instance_valid(pool) or not pool.is_inside_tree():
		return false
	pool._process(STEP)
	for i in guns.size():
		if not _planted(i) or not _perform(i, eye):
			return false
	pool.align_flashes()
	if sound:
		var ear := eye.get_camera_transform().origin if eye else game.player.global_position
		sound.flush(ticks, ear, _audible)
	return shade.step(eye)


func close() -> void:
	if is_instance_valid(sound):
		sound.reset()
	sound = null
	active = -1
	trigger = false
	braced.clear()
	schedules.clear()
	reservation.clear()
	super.close()
