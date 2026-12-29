class_name GunMotion
extends RefCounted

# Weight in the hands, shared by both held-weapon rigs: the gun trails the body, answers each step and landing,
# settles at the pace its mass allows, and comes up out of the way when a wall is closer than the barrel.
const REACH := .98
var game
var mass := 1.0
var trail := Vector2.ZERO
var heave := Vector2.ZERO
var surge := Vector2.ZERO
var speed := Vector3.ZERO
var tuck := 0.0
var room := REACH
var beat := 0
var clock := 0.0
# Read by the rig after each step.
var at := Vector3.ZERO
var turn := Vector3.ZERO


func _init(session) -> void:
	game = session
	session.player.landed.connect(func(fall: float): heave.y -= minf(1.5,fall*.17)*Feel.live.bob)
	session.player.jumped.connect(func(): heave.y -= .35*Feel.live.bob)
	session.player.lifted.connect(func(rise: float): heave.y -= clampf(rise*1.6,-.3,.3)*Feel.live.bob)


func carry(spec: Dictionary) -> void:
	mass = float(spec.get("mass",1.0))
	reset()


func reset() -> void:
	trail = Vector2.ZERO
	heave = Vector2.ZERO
	surge = Vector2.ZERO
	speed = Vector3.ZERO
	tuck = 0
	room = REACH


# How fast the aim comes up, and how fast a look-lag dies away.
func pace() -> float:
	return 1/sqrt(mass)


func step(delta: float, aim: float) -> void:
	var body: FPSController = game.player
	var local := body.global_basis.inverse()*Vector3(body.velocity.x,0,body.velocity.z)
	var push := (local-speed).limit_length(8)
	speed = local
	var hold := lerpf(1.0,.25,aim)*Feel.live.sway
	# A shove of the body leaves the gun behind for a moment.
	trail.y -= push.x*.055*mass*hold
	surge.y -= push.z*.05*mass*hold
	trail = Feel.spring(trail,150/mass,17/sqrt(mass),delta)
	surge = Feel.spring(surge,150/mass,17/sqrt(mass),delta)
	heave = Feel.spring(heave,190/mass,19/sqrt(mass),delta)
	clock += delta*lerpf(1.6,4.6,body.effort)
	var heavy := smoothstep(.25,1.0,body.effort)*lerpf(1.0,.35,aim)
	at = Vector3(trail.x,heave.x+sin(clock)*.006*heavy,surge.x)+game.shake.carried()*.85
	turn = Vector3(heave.x*1.2+sin(clock+.6)*.008*heavy-surge.x*.35,trail.x*.7,-trail.x*1.6)
	# One short feeler every fourth frame is plenty to notice a wall.
	beat += 1
	if beat%4==0 and body.is_inside_tree():
		var eye: Camera3D = body.camera
		var from := eye.global_position
		var hit: Dictionary = game.ray(from,from-eye.global_basis.z*REACH,[body.get_rid()])
		room = from.distance_to(hit.position) if hit else REACH
	tuck = lerpf(tuck,smoothstep(.0,1.0,clampf((REACH-.06-room)/.5,0,1)),1-exp(-9*delta))
	if tuck>.001:
		at += Vector3(.015,-.045,.13)*tuck
		turn += Vector3(.42,.16,.1)*tuck


func gait() -> float:
	return minf(1.4,game.shake.body.gait) if game.shake.body else 0.0
