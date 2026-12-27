class_name CameraFeel
extends Node

# Squared trauma shake. It turns and shifts the view but never moves the eye node, so aim,
# saves and the floating-origin checks keep their exact values.
var game
var trauma := 0.0
var clock := 0.0
var noise := FastNoiseLite.new()
var moved := false
# Last sample, reused by the vehicle camera: pitch, yaw, roll.
var turn := Vector3.ZERO


func _init(session) -> void:
	game = session
	name = "CameraFeel"
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 1


func add(amount: float) -> void:
	trauma = clampf(trauma+amount*Feel.live.trauma,0,1)


# Fades with distance from the blast.
func blast(at: Vector3, amount: float, reach := 30.0) -> void:
	var eye: Vector3 = get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else game.player.global_position
	add(amount*clampf(1-eye.distance_to(at)/reach,0,1))


func _process(delta: float) -> void:
	trauma = maxf(0,trauma-delta*1.35)
	clock += delta*17
	var power := trauma*trauma
	var eye: Camera3D = game.player.camera
	if power<=0.0001:
		turn = Vector3.ZERO
		if moved:
			moved = false
			eye.rotation.y = 0
			eye.rotation.z = 0
			eye.h_offset = 0
			eye.v_offset = 0
		return
	turn = Vector3(noise.get_noise_2d(clock,3),noise.get_noise_2d(clock,41),noise.get_noise_2d(clock,83))*power
	if game.car.driving:
		return
	moved = true
	eye.rotation.y = turn.y*.055
	eye.rotation.z = turn.z*.1
	eye.h_offset = noise.get_noise_2d(clock,127)*power*.09
	eye.v_offset = turn.x*.16
