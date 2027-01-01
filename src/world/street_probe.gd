extends "res://world/room_probe.gd"

# A stretch of street that reflects its own fronts instead of open sky. Like the
# rooms it is drawn once, on the way in. The sun moves, so it is drawn again
# after a good part of an hour, and only while somebody is there to see it.
const TURN := .12
const DIM := .2
const WAIT := 2.0
var sun: DirectionalLight3D
var drawn_from := Vector3.ZERO
var drawn_at := 0.0
var clock := 0.0


func _process(delta: float) -> void:
	var was := visible
	super(delta)
	if not visible or not is_instance_valid(sun):
		return
	clock += delta
	if not was:
		note()
	elif clock>=WAIT:
		clock = 0
		if stale(sun.global_basis.z,light()):
			note()
			redraw()


func light() -> float:
	return sun.light_energy if sun.visible else 0.0


func note() -> void:
	drawn_from = sun.global_basis.z
	drawn_at = light()


func stale(from: Vector3, energy: float) -> bool:
	return from.angle_to(drawn_from)>TURN or absf(energy-drawn_at)>DIM*maxf(drawn_at,.25)


# Any change to its reach makes the renderer draw a once-only probe afresh.
func redraw() -> void:
	max_distance = 60.0 if max_distance>60 else 60.5
