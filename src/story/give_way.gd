extends RefCounted

# A person crossing a charge lane sees the animal set its feet and gets clear.
# Keep the scheduled destination. The return trip retraces the checked path.
const MARGIN := 1.72
var refuge := Vector3.ZERO
var origin := Vector3.ZERO
var wait := 0.
var turn_back := false
var settled := false


static func warn(brain, direction: Vector3) -> void:
	if not brain.game.people or brain.clock%6!=1:
		return
	var way := (direction*Vector3(1,0,1)).normalized()
	var side := way.cross(Vector3.UP)
	var beast: CharacterBody3D = brain.actor
	for person in brain.game.people.here.values():
		if not is_instance_valid(person) or person.busy or not person.visible:
			continue
		var offset: Vector3 = person.global_position-beast.global_position
		var ahead := offset.dot(way)
		var across := side.dot(offset)
		if ahead<0 or ahead>19 or absf(offset.y)>1.5 or absf(across)>MARGIN:
			continue
		# Stone walls block the cue. Other people in the path can move too.
		var eye := beast.global_position+Vector3.UP*1.55
		var target: Vector3 = person.global_position+Vector3.UP*1.25
		var hit: Dictionary = brain.game.ray(eye,target,[beast.get_rid(),person.get_rid()])
		if hit and hit.collider is StaticBody3D and not hit.collider is AnimatableBody3D:
			continue
		person.dodge(side,across)


func plan(person, side: Vector3, across: float) -> bool:
	origin = person.global_position
	var first := 1. if across>=0 else -1.
	for sign_side: float in [first,-first]:
		var place := origin+side*(sign_side*(MARGIN+.13)-across)
		if _clear(person,place):
			wait = 2.42
			person.play("run")
			return true
	return false


func _clear(person, at: Vector3) -> bool:
	var skip := [person.get_rid()]
	var shoulder := (at-origin).normalized().cross(Vector3.UP)*.293
	for shift in [shoulder,-shoulder,Vector3.ZERO]:
		for height in [.33,1.42]:
			var ray: Vector3 = shift+Vector3.UP*height
			if person.game.ray(origin+ray,at+ray,skip):
				return false
	var floor_hit: Dictionary = person.game.ray(at+Vector3.UP*.32,at+Vector3.DOWN*.36,skip)
	if not floor_hit or floor_hit.normal.y<.86:
		return false
	refuge = floor_hit.position
	return true


func advance(person, dt: float) -> bool:
	wait = maxf(0.,wait-dt)
	if wait==0 and not turn_back:
		turn_back = true
		person.play("walk")
	var to := origin if turn_back else refuge
	var offset: Vector3 = to-person.global_position
	if offset.length_squared()<.003:
		if turn_back:
			person.clip = ""
			if person.walking:
				person.play("run" if person.hiding else "walk")
			else:
				person.settle()
			return false
		if not settled:
			person.play("cower")
			settled = true
		return true
	var heading := atan2(offset.x,offset.z)
	person.figure.rotation.y = lerp_angle(person.figure.rotation.y,heading,1.-exp(-dt*14.))
	person.global_position = person.global_position.move_toward(to,dt*(1.4 if turn_back else 3.7))
	return true
