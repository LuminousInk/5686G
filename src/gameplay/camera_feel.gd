class_name CameraFeel
extends Node

# Squared trauma shake, laid over the walking body's own head motion. Shake turns and shifts the view but never
# moves the eye node, so aim, saves and the floating-origin checks keep their exact values.
var game
var trauma := 0.0
var clock := 0.0
var noise := FastNoiseLite.new()
var moved := false
var body: BodyFeel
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
	turn = Vector3.ZERO if power<=0.0001 else Vector3(noise.get_noise_2d(clock,3),noise.get_noise_2d(clock,41),noise.get_noise_2d(clock,83))*power
	if game.car and game.car.driving:
		return
	var eye: Camera3D = game.player.camera
	if not body:
		body = BodyFeel.new()
		body.watch(game.player)
	body.step(delta,game.armory.view.aim if game.armory and game.armory.view else 0.0)
	if power>0.0001:
		moved = true
		eye.rotation.y = turn.y*.055
	elif moved:
		moved = false
		eye.rotation.y = 0
	eye.rotation.z = turn.z*.1+body.roll
	eye.h_offset = body.shift.x+(noise.get_noise_2d(clock,127)*power*.09 if moved else 0.0)
	eye.v_offset = body.shift.y+turn.x*.16


# What the held weapon must move with to stay in the hands while the head bobs.
func carried() -> Vector3:
	return Vector3(body.shift.x,body.shift.y,0) if body else Vector3.ZERO
