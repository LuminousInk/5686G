extends RefCounted
## Present an already confirmed host hit on the first visible triangle.
## The capsule ray, damage and hit-confirm sound remain session owned.

const Shell = preload("res://tests/mutant_lab/equipped_surface.gd")
const Session = preload("res://gameplay/session.gd")
const Roster = preload("res://tests/mutant_lab/post_targets.gd")

signal contact(index: int, point: Vector3, normal: Vector3, category: StringName, metal: bool)
var query := Shell.new()
var game: Session
var roster: Roster
var origin := Vector3.ZERO
var end := Vector3.ZERO
var pending := false
var stamp := -1
var touched := -1


func attach(host: Session, targets: Roster) -> bool:
	if game or not host or not host.armory or targets.game != host:
		return false
	if not query.ready or query.actors.size() != targets.rows.size():
		return false
	game = host
	roster = targets
	game.armory.fired.connect(_ray)
	game.armory.struck.connect(_confirm)
	for i in roster.rows.size():
		roster.rows[i].brain.injured.connect(_target.bind(i))
	return true


func _ray(point: Vector3, kind: String) -> void:
	pending = false
	touched = -1
	if kind != "ichor" or not is_instance_valid(game.player) or not point.is_finite():
		return
	origin = game.player.camera.global_position
	if origin.distance_to(point) < 0.001:
		return
	end = point + origin.direction_to(point) * 2.0
	stamp = Engine.get_physics_frames()
	pending = true


func _target(_hp: int, i: int) -> void:
	if pending and stamp == Engine.get_physics_frames():
		touched = i


func _confirm(_mark: String) -> void:
	if not pending:
		return
	pending = false
	if touched < 0 or stamp != Engine.get_physics_frames():
		return
	var hit := query.contact(touched, origin, end)
	if not hit.is_empty():
		contact.emit(touched, hit.position, hit.normal, hit.surface, hit.metal)


func close() -> void:
	if is_instance_valid(game) and is_instance_valid(game.armory):
		game.armory.fired.disconnect(_ray)
		game.armory.struck.disconnect(_confirm)
	if roster:
		for i in roster.rows.size():
			var brain := roster.rows[i].brain
			if is_instance_valid(brain):
				brain.injured.disconnect(_target.bind(i))
	query.close()
	pending = false
	stamp = -1
	touched = -1
	roster = null
	game = null
