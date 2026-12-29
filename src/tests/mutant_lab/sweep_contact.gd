extends RefCounted
## This query only returns an observed contact. The caller owns cadence,
## cancellation and the existing damage verb. Never spawn a second hitbox.

const Track = preload("res://tests/mutant_lab/sweep_track.gd")
const Session = preload("res://gameplay/session.gd")
const TOLERANCE := 0.003


static func probe(game: Session, shooter: CharacterBody3D, track: Track) -> Dictionary:
	if not is_instance_valid(game) or not is_instance_valid(shooter) or not track or not track.can_begin():
		return {}
	if game.hp <= 0 or not game.modal.is_empty() or not shooter.is_visible_in_tree():
		return {}
	if not is_instance_valid(game.player) or not game.player.is_inside_tree() or not (shooter.collision_layer & 1):
		return {}
	var actor := track.gear.wearer.body
	if shooter.get_parent() != actor or not track.gear.carrier.is_visible_in_tree():
		return {}
	var start := actor.global_position
	var hero: Vector3 = game.player.global_position
	if start.distance_to(hero) >= Track.REACH:
		return {}
	var eye := start + Vector3.UP
	if game.ray(eye, hero + Vector3.UP, [shooter.get_rid()]).get("collider") != game.player:
		return {}
	var point := track.point()
	var height := point.y - hero.y
	if height < Track.RADIUS or height > Track.HEIGHT - Track.RADIUS:
		return {}
	var axis := hero + height * Vector3.UP
	if absf(point.distance_to(axis) - Track.RADIUS) > TOLERANCE:
		return {}
	# A barrier between the shooter and the edge can leave the edge itself
	# exposed. Check both sides even when direct sight is unobstructed.
	if not game.ray(eye, point, [shooter.get_rid()]).is_empty():
		return {}
	var contact := game.ray(point, axis, [shooter.get_rid()])
	if contact.get("collider") != game.player or point.distance_to(contact.position) > TOLERANCE:
		return {}
	return contact
