class_name CameraFeel
extends Node

# Squared trauma shake, laid over the walking body's own head motion. Shake turns and shifts the view but never
# moves the eye node, so aim, saves and the floating-origin checks keep their exact values.
var game
var trauma := 0.0
var clock := 0.0
var noise := FastNoiseLite.new()
var body: BodyFeel
# Last sample, reused by the vehicle camera: pitch, yaw, roll.
var turn := Vector3.ZERO
# A blow throws the head away from where it came: x is the sideways spring, y the forward one, each value and speed.
var blow_side := Vector2.ZERO
var blow_front := Vector2.ZERO
# Bearings of recent attackers in the world, and how long each stays on the glass.
var wounds: Array[Dictionary] = []
var gasp := 0.0


func _init(session) -> void:
	game = session
	name = "CameraFeel"
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 1


func add(amount: float) -> void:
	trauma = clampf(trauma+amount*Feel.live.trauma,0,1)


func hurt(amount: int, from: Variant) -> void:
	# Sickness and hunger nibble. Only a blow is felt.
	if amount<3:
		return
	var hard := clampf(amount/35.0,.2,1.0)
	add(.1+.26*hard)
	if from is Vector3:
		var way: Vector3 = from-game.player.global_position
		var local: Vector3 = game.player.global_basis.inverse()*Vector3(way.x,0,way.z).normalized()
		blow_side.y -= local.x*3.2*hard
		blow_front.y -= local.z*2.6*hard
		wounds.append({"way":atan2(way.x,-way.z),"left":1.4})
		if wounds.size()>4:
			wounds.pop_front()
	game.score.pained(hard,gasp<=0)
	if gasp<=0:
		gasp = .55


# Fades with distance from the blast.
func blast(at: Vector3, amount: float, reach := 30.0) -> void:
	var eye: Vector3 = get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else game.player.global_position
	add(amount*clampf(1-eye.distance_to(at)/reach,0,1))


func _process(delta: float) -> void:
	trauma = maxf(0,trauma-delta*1.35)
	clock += delta*17
	gasp = maxf(0,gasp-delta)
	for wound in wounds:
		wound.left -= delta
	while wounds and wounds[0].left<=0:
		wounds.pop_front()
	blow_side = Feel.spring(blow_side,190,17,delta)
	blow_front = Feel.spring(blow_front,190,17,delta)
	var power := trauma*trauma
	turn = Vector3.ZERO if power<=0.0001 else Vector3(noise.get_noise_2d(clock,3),noise.get_noise_2d(clock,41),noise.get_noise_2d(clock,83))*power
	if game.car and game.car.driving:
		return
	var eye: Camera3D = game.player.camera
	if not body:
		body = BodyFeel.new()
		body.watch(game.player)
	body.step(delta,game.armory.view.aim if game.armory and game.armory.view else 0.0)
	# Shake slides and rolls the picture. It never turns the eye, so a blow or a kick cannot spoil a held aim.
	var much: float = body.level()
	eye.rotation.z = turn.z*.1+body.roll-blow_side.x*.35*much
	eye.h_offset = body.shift.x+blow_side.x*.4*much+turn.y*.16
	eye.v_offset = body.shift.y+turn.x*.16+blow_front.x*.3*much


# What the held weapon must move with to stay in the hands while the head bobs.
func carried() -> Vector3:
	return Vector3(body.shift.x,body.shift.y,0) if body else Vector3.ZERO
