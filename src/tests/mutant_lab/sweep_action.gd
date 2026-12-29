extends RefCounted
## A single equipped attack. The firing controller owns its clock and cues.
## This component never orders a burst or changes the weapon's ammunition.

const Track = preload("res://tests/mutant_lab/sweep_track.gd")
const Probe = preload("res://tests/mutant_lab/sweep_contact.gd")
const Session = preload("res://gameplay/session.gd")
const COOLDOWN := 60

var track: Track
var phase := 0.0
var origin := 0.0
var returning := false
var resolved := false
var frames := 0
var warning := 0
var finish := 0


func begin(arc: Track, game: Session, actor: CharacterBody3D, clock: float) -> bool:
	if track or not arc or not arc.can_begin() or game.hp <= 0 or not game.modal.is_empty():
		return false
	var body := arc.gear.wearer.body
	if actor.get_parent() != body or not (actor.collision_layer & 1) or not actor.is_visible_in_tree():
		return false
	var hero: Vector3 = game.player.global_position
	var distance := body.global_position.distance_to(hero)
	if distance >= Track.REACH or distance <= Track.RADIUS:
		return false
	var ray := game.ray(body.global_position + Vector3.UP, hero + Vector3.UP, [actor.get_rid()])
	if ray.get("collider") != game.player or not arc.sample(0, clock, distance):
		return false
	track = arc
	warning = arc.impact / Track.STEP
	finish = maxi(arc.duration / Track.STEP, warning + COOLDOWN)
	return true


func cancel() -> int:
	if not track or returning:
		return frames
	if phase <= 0.0 or phase >= 1.0:
		clear()
		return 0
	origin = phase
	frames = track.path.duration(origin)
	returning = true
	return frames


func pose(elapsed: int, clock: float, distance: float) -> bool:
	if not track or not track.can_begin():
		return false
	if returning:
		phase = track.path.retract(origin, clampf(float(elapsed) / frames, 0, 1))
		var gear := track.gear
		var motion := track.motion
		if not gear._sample(motion, motion.animation.length * phase, clock, distance):
			return false
		if elapsed >= frames:
			clear()
		return true
	var tick := mini(elapsed * Track.STEP, track.duration)
	phase = float(tick) / track.duration
	return track.sample(tick, clock, distance)


func resolve(game: Session, actor: CharacterBody3D, damage: int, elapsed: int) -> StringName:
	if not track or returning or elapsed != warning or resolved:
		return &""
	resolved = true
	if Probe.probe(game, actor, track).is_empty():
		return &"sweep_miss"
	game.damage(damage)
	return &"sweep_hit"


func clear() -> void:
	track = null
	phase = 0.0
	origin = 0.0
	frames = 0
	returning = false
	resolved = false
	warning = 0
	finish = 0
