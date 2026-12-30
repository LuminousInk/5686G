class_name BodyFeel
extends RefCounted

# Turns what the body does into small motions of the head: steps, landings, kerbs, leaning into a turn, heavy breath.
# Height and render-rate smoothing move the eye node. Everything else only shifts the picture, so aim never wanders.
const LEVELS := [0.0,.45,1.0]
const DIP := .0095
const SIDE := .0065
const LEAN := .0125
var player: FPSController
var lag := Vector2.ZERO
var knees := Vector2.ZERO
# Eye height above or below where it is heading, and its speed.
var bend := Vector2.ZERO
var low := false
var lean := 0.0
var turn_rate := 0.0
var gait := 0.0
var clock := 0.0
var last_yaw := 0.0
# Sideways and upward shift of the picture in metres, and roll in radians.
var shift := Vector2.ZERO
var roll := 0.0


func watch(body: FPSController) -> void:
	player = body
	last_yaw = body.rotation.y
	body.lifted.connect(func(rise: float): lag.x = clampf(lag.x-rise,-.45,.3))
	body.landed.connect(land)


# The head keeps falling after the boots stop, and the knees catch it. A long drop is felt, never thrown.
func land(speed: float) -> void:
	knees.y -= minf(6.5,speed)


func level() -> float:
	return LEVELS[clampi(int(GameSettings.value("motion")),0,2)]


func step(delta: float, aim: float) -> void:
	var amount := level()
	var hold := lerpf(1.0,.3,aim)
	var flat := Vector3(player.velocity.x,0,player.velocity.z)
	var pace := flat.length()
	var grounded := player.is_on_floor()
	lag = Feel.spring(lag,190,27.6,delta)
	if absf(lag.x)<.0004 and absf(lag.y)<.002:
		lag = Vector2.ZERO
	knees = Feel.spring(knees,520,43,delta)
	if low!=player.crouched:
		low = player.crouched
		bend.x += (FPSController.EYE-FPSController.EYE_LOW)*(1 if low else -1)
	bend = Feel.spring(bend,150,24.6,delta)
	if absf(bend.x)<.0004 and absf(bend.y)<.002:
		bend = Vector2.ZERO
	var tall := (FPSController.EYE_LOW if low else FPSController.EYE)+bend.x
	# Between physics ticks the eye runs ahead at the body's own speed, so walking is smooth at any refresh rate.
	var ahead := Vector3.ZERO
	if pace>.05 or not grounded:
		ahead = player.global_basis.inverse()*player.velocity*(Engine.get_physics_interpolation_fraction()/Engine.physics_ticks_per_second)
	player.camera.position = Vector3(ahead.x,tall+lag.x+ahead.y,ahead.z)
	# Steps. Feet land on whole numbers of `stride`, where the head is lowest.
	gait = Viewmodel.ease_to(gait,clampf(pace/FPSController.WALK,0,1.6) if grounded else 0.0,9,delta)
	var phase := player.stride+(Engine.get_physics_interpolation_fraction()*pace/Engine.physics_ticks_per_second/FPSController.step_length(pace) if pace>.4 else 0.0)
	var drop := -cos(phase*TAU)*DIP*gait
	var side := cos(phase*PI)*SIDE*gait
	# Heavy breath lifts the view a little. At rest and rested there is none, so the picture can settle.
	clock += delta*lerpf(1.6,4.6,player.effort)
	var breath := sin(clock)*.0055*smoothstep(.3,1.0,player.effort)
	shift = Vector2(side,drop+breath)*amount*hold+Vector2(0,knees.x*minf(1,amount*1.6))
	# Lean into a strafe and into a running turn.
	var yaw := player.rotation.y
	turn_rate = lerpf(turn_rate,angle_difference(last_yaw,yaw)/maxf(delta,.001),1-exp(-10*delta))
	last_yaw = yaw
	var across := (player.global_basis.inverse()*flat).x/FPSController.WALK
	var into := clampf(turn_rate*.35,-1,1)*clampf(pace/FPSController.SPRINT,0,1)*1.2
	lean = lerpf(lean,(-across+into)*LEAN if grounded else 0.0,1-exp(-8*delta))
	if absf(lean)<.00004:
		lean = 0.0
	roll = (lean-cos(phase*PI)*.0028*gait)*amount*hold
