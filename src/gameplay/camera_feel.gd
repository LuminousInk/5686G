class_name CameraFeel
extends Node

# The head follows the measured gait. Impact shake is a separate, squared response.
# Preserve mouse pitch and body yaw. The held rig rides the same eye transform.
var game
var trauma := 0.0
var clock := 0.0
var noise := FastNoiseLite.new()
var moved := false
var exertion := 0.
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
	var gait := _head(delta)
	if power<=0.0001:
		turn = Vector3.ZERO
		power = 0
	else:
		turn = Vector3(noise.get_noise_2d(clock,3),noise.get_noise_2d(clock,41),noise.get_noise_2d(clock,83))*power
	if game.car.driving:
		if moved:
			_clear(eye)
		return
	if not power and gait.is_zero_approx():
		if moved:
			_clear(eye)
		return
	moved = true
	eye.rotation.y = turn.y*.055
	eye.rotation.z = turn.z*.1+gait.z
	eye.position = Vector3(gait.x,1.65+gait.y,0)
	eye.h_offset = noise.get_noise_2d(clock,127)*power*.09
	eye.v_offset = turn.x*.16


func _clear(eye: Camera3D) -> void:
	moved = false
	eye.rotation.y = 0
	eye.rotation.z = 0
	eye.position = Vector3.UP*1.65
	eye.h_offset = 0
	eye.v_offset = 0


# Pelvis rises over the supporting leg. The eyes follow only part of that travel.
# The lateral transfer spans one stride, the vertical impulse one footfall.
func _head(dt: float) -> Vector3:
	if game.car.driving or Feel.live.bob<=0:
		exertion = 0
		return Vector3.ZERO
	var player: FPSController = game.player
	var aim: float = game.armory.view.aim if game.armory and game.armory.view else 0.
	var phase := player.step_phase
	var effort := player.motion_weight
	var weight := effort*lerpf(1.,.18,aim)*minf(1.6,Feel.live.bob)
	exertion = move_toward(exertion,maxf(0.,effort-.62),dt*(.38 if effort>.65 else .22))
	var breath := sin(clock*.138)*exertion*.002
	var swing := sin(phase-.19)*weight
	var push := -cos(phase*2.-.31)*weight
	var roll := (swing*.0028-player.lateral_weight*.006*weight)*Feel.live.roll
	var shift := player.stair_offset+breath-player.landing_weight*.042
	return Vector3(-swing*.007,push*.009+shift*minf(1.,Feel.live.bob),roll)
