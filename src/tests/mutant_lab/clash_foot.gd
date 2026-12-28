extends RefCounted
## Keep the player's ordinary movement controller inside one rehearsed lane.
## Initial placement is allowed at reset or when selecting an opponent.

const Track = preload("res://tests/mutant_lab/sweep_track.gd")
const STEP := 1.0 / 60.0
const EDGE := 0.48
const BACK := 6.8
const SPREAD := 2.55
const TOLERANCE := 0.002

var hero: FPSController
var frame := Transform3D.IDENTITY
var station := Vector3.ZERO
var withdraw := false
var speed := 0.0


func place(player: FPSController, track: Track, walk: float, rush: float) -> bool:
	if not track or not track.can_begin() or not is_instance_valid(player):
		return false
	station = track.station
	if (station + Vector3.RIGHT * EDGE).length() >= Track.REACH or minf(walk, rush) <= 0:
		return false
	var wearer := track.gear.wearer
	var basis := wearer.visual.global_basis.orthonormalized()
	frame = Transform3D(basis, wearer.body.global_position)
	if basis.y.distance_to(Vector3.UP) > 0.0001 or absf(walk - rush) > 0.5:
		return false
	hero = player
	hero.global_basis = frame.basis
	hero.global_position = frame * (station + Vector3.BACK * maxf(walk, rush))
	hero.move(Vector2.ZERO)
	hero.velocity = Vector3.ZERO
	speed = 0.0
	withdraw = false
	return true


func begin(length: float) -> void:
	frame.origin += frame.basis.z * length


func local() -> Vector3:
	return frame.inverse() * hero.global_position


func held() -> bool:
	if not is_instance_valid(hero) or not hero.is_inside_tree():
		return false
	var offset := local() - station
	return offset.is_finite() and absf(offset.y) <= TOLERANCE and offset.z >= -TOLERANCE and \
			offset.x >= -0.00002 and offset.x <= EDGE + TOLERANCE


func arrived() -> bool:
	return withdraw and absf(local().z - BACK) <= TOLERANCE


func move(axis: float) -> void:
	var point := local()
	var free := arrived()
	var left := -SPREAD if free else station.x
	var right := SPREAD if free else station.x + EDGE
	var target := BACK if withdraw else station.z
	var walk := hero.WALK * STEP
	# Blend into the retreat. Preserve the movement speed cap for diagonal
	# input and stop at the verified side of the contact patch.
	var delta := target - point.z
	var cap := minf(1.0, sqrt(absf(delta) / (5.0 * walk)))
	speed = move_toward(speed, signf(delta) * cap, 0.12)
	var z := clampf(speed, minf(0.0, delta / walk), maxf(0.0, delta / walk))
	var x := clampf(point.x + axis * walk, left, right) - point.x
	hero.move(Vector2(x / walk, z))
	hero._physics_process(STEP)
