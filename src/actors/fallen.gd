class_name Fallen
extends RefCounted

# The dead stay where they dropped for as long as anyone is likely to look, then go when nobody does.
const MOST := 14
const LEAST := 8.0
const LONGEST := 45.0
# Ragdolls cost more to keep than a body lying still.
const LOOSE := 12.0
static var rows: Array[Node3D] = []


static func lay(brain) -> void:
	var body: CharacterBody3D = brain.actor
	ground(brain)
	rows = rows.filter(is_instance_valid)
	rows.append(body)
	while rows.size()>MOST:
		var old: Node3D = rows.pop_front()
		old.queue_free()
	var age := [0.0]
	var watch := body.create_tween().set_loops()
	watch.tween_interval(1.0)
	watch.tween_callback(func():
		age[0] += 1.0
		if age[0]>=(LOOSE if body.has_meta("rag") else LONGEST) or age[0]>=LEAST and not seen(brain):
			body.queue_free())


# Shot out of the air, it still comes down.
static func ground(brain) -> void:
	var body: CharacterBody3D = brain.actor
	var hit: Dictionary = brain.game.ray(body.position+Vector3.UP*.7,body.position+Vector3.DOWN*9,brain.legs.others())
	if hit.is_empty():
		return
	var drop: float = body.position.y-hit.position.y
	if absf(drop)>.02:
		body.create_tween().tween_property(body,"position:y",hit.position.y,clampf(sqrt(absf(drop)/4.9),.05,.9)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


static func seen(brain) -> bool:
	var camera: Camera3D = brain.game.get_viewport().get_camera_3d()
	return camera!=null and camera.is_position_in_frustum(brain.actor.global_position+Vector3.UP*.5)
