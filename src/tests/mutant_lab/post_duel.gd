extends "res://tests/mutant_lab/post_motion.gd"
## A disposable return-fire exercise. Shoot through GameSession.shoot().
## Only this disposable session can gain XP or spend ammunition.

const Roster = preload("res://tests/mutant_lab/post_targets.gd")
const Surfaces = preload("res://tests/mutant_lab/post_contact.gd")
var roster := Roster.new()
var facets := Surfaces.new()
var plates := {}

signal received(index: int, hp: int, terminal: bool, tick: int)


func _load(encounter: Dictionary) -> bool:
	var doc := Take.read(encounter.path, encounter.sha256)
	if doc.size() != 3 or not doc.get("format") is String or doc.format != "mutant-lab-post-duel-1":
		return false
	if not Source._reference(doc.get("motion")) or not Source._reference(doc.get("plates")):
		return false
	plates = Take.read(doc.plates.path, doc.plates.sha256)
	return not plates.is_empty() and super._load(doc.motion)


func _contact(i: int, at: Vector3, normal: Vector3, _surface: StringName, metal: bool) -> void:
	if metal:
		pool.burst("metal", at, normal)
	if sound:
		sound.offer(i, "kit.contact", "plate" if metal else "knock", at)


func _pose(eye: Camera3D) -> bool:
	if not roster.game:
		if not facets.query.open(cast.items, plates):
			return false
		if not roster.register(game, bodies, cast.items, reservation[1], facets.query.body):
			return false
		if not facets.attach(game, roster):
			return false
		facets.contact.connect(_contact)
	return super._pose(eye)


func order(i: int) -> bool:
	if not roster.intact(i) or roster.rows[i].hit or roster.rows[i].lethal:
		return false
	return super.order(i)


func _stop(i: int) -> void:
	if active == i:
		trigger = false
		active = -1
	bodies[i].set_meta("state", "dead")
	guns[i].interrupt(true)
	roster.rows[i].stopped = true


func _finish(i: int, _eye: Camera3D) -> bool:
	var rotor := guns[i].gear.rotor
	if rotor and rotor.drive > 0.0:
		rotor.step(false)
	return true


func _live(i: int, eye: Camera3D) -> bool:
	return super._perform(i, eye)


func _perform(i: int, eye: Camera3D) -> bool:
	if not roster.intact(i):
		return false
	var row := roster.rows[i]
	if row.hit:
		if row.lethal:
			_stop(i)
		elif not respond(i, row.hit > 1):
			return false
		row.hit = 0
		received.emit(i, int(row.body.get_meta("hp")), row.lethal, ticks)
		if not ready or not roster.intact(i):
			return false
	if row.stopped:
		return _finish(i, eye)
	return _live(i, eye)


func close() -> void:
	if facets.contact.is_connected(_contact):
		facets.contact.disconnect(_contact)
	facets.close()
	plates = {}
	roster.close()
	super.close()
