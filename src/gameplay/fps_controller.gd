class_name FPSController
extends CharacterBody3D

signal step_contact(point: Vector3, strength: float, side: int)

const WALK := 4.5
const SPRINT := 7.0
const JUMP := 4.5
const STEP := 0.35
const HOME_STEP := 0.62
const PITCH_LIMIT := deg_to_rad(88)
const AIR_CONTROL := 5.1
const EDGE_WINDOW := .082
const PRESS_WINDOW := .094
var camera := Camera3D.new()
var direction := Vector2.ZERO
var sprinting := false
var jump_requested := false
# Phase is distance on the ground expressed in radians. Left plant at 0, right at PI.
var step_phase := PI*1.56
var motion_weight := 0.
var landing_weight := 0.
var stair_offset := 0.
var lateral_weight := 0.
var _last := Vector3.INF
var _press := 0.
var _grace := 0.
var _fall := 0.
var _flight := 0.
var _impact := 0.
var _impact_age := 0.
var _still := 0.
var _rise_rate := 0.
var _responsive := false
var _stepping_down := false


func _ready() -> void:
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.8
	collider.shape = capsule
	collider.position.y = capsule.height / 2
	add_child(collider)
	camera.name = "Eyes"
	camera.position.y = 1.65
	camera.current = true
	camera.fov = 78
	add_child(camera)
	floor_snap_length = 0.12


# Scripted travel supplies a resolved stick. Raw keys and touch ask the
# controller to accelerate that stick in world space, including when turning.
func move(axis: Vector2, sprint: bool = false, raw_input := false) -> void:
	direction = axis.limit_length()
	sprinting = sprint
	_responsive = raw_input


func look(radians: Vector2) -> void:
	rotate_y(-radians.x)
	camera.rotation.x = clampf(camera.rotation.x - radians.y, -PITCH_LIMIT, PITCH_LIMIT)


func jump() -> void:
	jump_requested = is_on_floor() or _grace>0
	_press = PRESS_WINDOW


func set_paused(value: bool) -> void:
	move(Vector2.ZERO)
	jump_requested = false
	_press = 0
	get_tree().paused = value


func _physics_process(delta: float) -> void:
	var start := global_position
	if start.distance_squared_to(_last)>.36:
		_reset_stride()
	var grounded := is_on_floor()
	_grace = EDGE_WINDOW if grounded else maxf(0,_grace-delta)
	var takeoff := jump_requested or (_press>0 and _grace>0)
	_press = maxf(0,_press-delta)
	var motion := basis * Vector3(direction.x, 0, direction.y) * (SPRINT if sprinting else WALK)
	var prior := Vector3(velocity.x,0,velocity.z)
	if not grounded:
		# A change of mind in flight can trim a landing. Momentum survives it.
		var control := .75 if motion.is_zero_approx() else AIR_CONTROL
		# The rear shoe still bears weight when the capsule rolls over a kerb.
		# Let a released stick brake during that last part of the stride.
		if _stepping_down and _responsive and not takeoff and _flight<.16 and motion.is_zero_approx():
			control = 44.
		motion = prior.move_toward(motion,control*delta)
	elif _responsive:
		var braking := prior.dot(motion)<0 or motion.is_zero_approx()
		var force := 44. if braking else (26. if prior.length_squared()>19 else 36.)
		motion = prior.move_toward(motion,force*delta)
	velocity.x = motion.x
	velocity.z = motion.z
	if takeoff:
		_stepping_down = false
		velocity.y = JUMP
		_press = 0
		_grace = 0
	elif grounded:
		velocity.y = 0
		try_step(motion * delta)
	else:
		velocity += get_gravity() * delta
		_fall = maxf(_fall,-velocity.y)
	jump_requested = false
	move_and_slide()
	_stride(global_position-start,grounded,delta)
	_last = global_position


func _reset_stride() -> void:
	step_phase = PI*1.56
	motion_weight = 0
	landing_weight = 0
	stair_offset = 0
	_rise_rate = 0
	lateral_weight = 0
	_grace = 0
	_fall = 0
	_flight = 0
	_impact = 0
	_still = 0
	_stepping_down = false


func _stride(travel: Vector3, was_grounded: bool, dt: float) -> void:
	var flat := Vector3(travel.x,0,travel.z)
	var distance := flat.length()
	var floor_now := is_on_floor()
	var speed := minf(distance/dt,SPRINT) if floor_now and distance<.3 else 0.
	var effort := minf(1.,speed/WALK)+maxf(0.,speed-WALK)*.10
	motion_weight = lerpf(motion_weight,effort,1.-exp(-dt*14.))
	var side_speed := flat.dot(global_basis.x)/(dt*SPRINT) if floor_now else 0.
	lateral_weight = lerpf(lateral_weight,clampf(side_speed,-1.,1.),1.-exp(-dt*10.))
	# A step clears collision at once. Retain the previous eye elevation and let
	# the legs extend under the body over the following tenth of a second.
	var restoring := _rise_rate+stair_offset*19.
	var damping := exp(-dt*19.)
	stair_offset = (stair_offset+restoring*dt)*damping
	_rise_rate = (_rise_rate-restoring*19.*dt)*damping
	# The heel can leave the floor for a few ticks before the capsule reaches
	# the tread. Moving up without jump velocity identifies this step.
	if was_grounded and (floor_now or velocity.y<=0) and absf(travel.y)>.048 and distance>.001:
		stair_offset = clampf(stair_offset-travel.y,-HOME_STEP,.18)
	if was_grounded and not floor_now and velocity.y<=0 and _responsive:
		# The rounded collider can lose floor contact even when the tread
		# is only a handspan lower. Probe once, without extending floor snap
		# across a real fall or changing the time to touchdown.
		var at := global_position
		var probe := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.024,
			at+Vector3.DOWN*.19,collision_mask,[get_rid()])
		var tread := get_world_3d().direct_space_state.intersect_ray(probe)
		_stepping_down = not tread.is_empty() and tread.normal.y>=cos(floor_max_angle)
	if not floor_now:
		_flight += dt
	elif not was_grounded:
		_stepping_down = false
		if _flight>.08 and _fall>1.65:
			_impact = minf(1.,_fall*.204)
			_impact_age = 0
			step_phase = 0. if step_phase>=PI else PI
			_contact(1.55+minf(1.1,(_fall-1.65)*.14),flat)
		_flight = 0
		_fall = 0
	_impact_age += dt
	var decay := _impact_age/.052
	landing_weight = _impact*decay*exp(1.-decay)
	if speed<.18 or not was_grounded:
		_still += dt
		return
	if _still>.22:
		step_phase = (1.56 if step_phase>=PI else .56)*PI
	_still = 0
	var before := step_phase
	var length := clampf(.44+.245*speed,.54,2.11)
	step_phase = fposmod(step_phase+PI*distance/length,TAU)
	if (before>=PI)!=(step_phase>=PI):
		_contact(clampf(.59+.095*speed,.7,1.25),flat)


func _contact(strength: float, travel: Vector3) -> void:
	var side := 1 if step_phase>=PI else -1
	var reach := global_basis.x*side*.104+travel.normalized()*.115
	var normal := get_floor_normal()
	if normal.y>.5:
		reach.y = -normal.dot(reach)/normal.y
	step_contact.emit(global_position+reach,strength,side)


func try_step(travel: Vector3) -> void:
	var bump := KinematicCollision3D.new()
	if travel.is_zero_approx() or not test_move(global_transform, travel, bump):
		return
	# A house foundation is a tall step, but nobody should have to jump into their own home.
	var most := HOME_STEP if bump.get_collider() and bump.get_collider().get_meta("piece", "") == "foundation" else STEP
	# Require headroom, a clear forward sweep and a walkable landing.
	var lift := Vector3.UP * (most + safe_margin)
	if test_move(global_transform, lift):
		return
	var raised := global_transform.translated(lift)
	if test_move(raised, travel):
		return
	var hit := KinematicCollision3D.new()
	var probe := travel.normalized() * 0.34
	if test_move(raised, probe) or not test_move(raised.translated(probe), -lift, hit):
		return
	var rise := lift.y + hit.get_travel().y
	if rise > safe_margin and rise <= most + safe_margin and hit.get_normal().y >= cos(floor_max_angle):
		global_position.y += rise
