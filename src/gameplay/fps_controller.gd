class_name FPSController
extends CharacterBody3D

# The body: a push is answered in the same tick, a stop takes a step to bleed off, and a jump keeps its momentum.
# BodyFeel turns the signals below into head motion and FootSounds into footsteps. Neither feeds back.
signal footfall(pace: float)
signal landed(speed: float)
signal lifted(rise: float)
signal jumped
const WALK := 4.5
const SPRINT := 7.0
const WINDED := 6.3
const CROUCH := 2.2
const JUMP := 4.5
const STEP := 0.35
const HOME_STEP := 0.62
const TALL := 1.8
const LOW := 1.2
const EYE := 1.65
const EYE_LOW := 1.08
# Metres per second squared: letting go on foot, letting go in the air, and steering in the air.
const BRAKE := 42.0
const DRIFT := 2.5
const STEER := 17.0
const EARLY_JUMP := 6
const LATE_JUMP := 5
const PITCH_LIMIT := deg_to_rad(88)
var camera := Camera3D.new()
var capsule := CapsuleShape3D.new()
var collider := CollisionShape3D.new()
var direction := Vector2.ZERO
var sprinting := false
var crouched := false
var wants_low := false
var jump_requested := false
var jump_wait := 0
var since_floor := 0
# How winded the player is, nought to one. Sprinting fills it in about eleven seconds.
var effort := 0.0
# Steps taken so far. Each whole number is a boot landing.
var stride := .5


func _ready() -> void:
	capsule.radius = 0.32
	capsule.height = TALL
	collider.shape = capsule
	collider.position.y = capsule.height / 2
	add_child(collider)
	camera.name = "Eyes"
	camera.position.y = EYE
	camera.current = true
	camera.fov = 78
	add_child(camera)
	floor_snap_length = 0.12


func move(axis: Vector2, sprint: bool = false) -> void:
	direction = axis.limit_length()
	sprinting = sprint


func look(radians: Vector2) -> void:
	rotate_y(-radians.x)
	camera.rotation.x = clampf(camera.rotation.x - radians.y, -PITCH_LIMIT, PITCH_LIMIT)


# A press just before touching down still counts, and so does one just after running off an edge.
func jump() -> void:
	jump_requested = is_on_floor() or since_floor<=LATE_JUMP
	jump_wait = 0 if jump_requested else EARLY_JUMP


func crouch(low: bool) -> void:
	wants_low = low


func set_paused(value: bool) -> void:
	move(Vector2.ZERO)
	jump_requested = false
	jump_wait = 0
	get_tree().paused = value


func top_speed() -> float:
	if crouched:
		return CROUCH
	return lerpf(SPRINT,WINDED,smoothstep(.75,1.0,effort)) if sprinting else WALK


func _physics_process(delta: float) -> void:
	if wants_low!=crouched:
		stoop(wants_low)
	var grounded := is_on_floor()
	var from := position
	var motion := basis * Vector3(direction.x, 0, direction.y) * top_speed()
	var flat := Vector3(velocity.x,0,velocity.z)
	if grounded:
		flat = flat.move_toward(motion,BRAKE*delta) if direction==Vector2.ZERO else motion
	else:
		flat = flat.move_toward(motion,(DRIFT if direction==Vector2.ZERO else STEER)*delta)
	velocity.x = flat.x
	velocity.z = flat.z
	jump_wait = maxi(0,jump_wait-1)
	if jump_wait>0 and grounded:
		jump_requested = true
	if jump_requested:
		velocity.y = JUMP
		jump_wait = 0
		since_floor = LATE_JUMP
		jumped.emit()
	elif grounded:
		velocity.y = 0
		try_step(flat * delta)
		from.y = position.y
	else:
		velocity += get_gravity() * delta
	jump_requested = false
	var fall := velocity.y
	move_and_slide()
	settle(grounded,from,fall,delta)


# Tell the head and the boots what the ground just did.
func settle(grounded: bool, from: Vector3, fall: float, delta: float) -> void:
	var gone := position-from
	var on_floor := is_on_floor()
	since_floor = 0 if on_floor else since_floor+1
	var pace := Vector2(gone.x,gone.z).length()/delta
	var running := sprinting and on_floor and pace>WALK+.4 and not crouched
	effort = clampf(effort+(delta/11 if running else -delta/8),0,1)
	if not on_floor or pace>20:
		return
	if not grounded:
		landed.emit(-fall)
		stride = floorf(stride)+.4
		return
	var ground := get_floor_normal()
	var rise := gone.y+(ground.x*gone.x+ground.z*gone.z)/maxf(.2,ground.y)
	if absf(rise)>.012:
		lifted.emit(rise)
	if pace<.4:
		# Bring the other boot down beside the first.
		if fposmod(stride,1.0)>.62:
			footfall.emit(0.0)
		stride = floorf(stride)+.5
		return
	var before := floorf(stride)
	stride += pace*delta/step_length(pace)
	if floorf(stride)>before:
		footfall.emit(pace)


static func step_length(pace: float) -> float:
	return remap(clampf(pace,1.5,SPRINT),1.5,SPRINT,.95,2.25)


# Shrink from the top. Standing again needs the headroom.
func stoop(low: bool) -> void:
	if not low and test_move(global_transform,Vector3.UP*(TALL-LOW)):
		return
	crouched = low
	capsule.height = LOW if low else TALL
	collider.position.y = capsule.height/2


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
		lifted.emit(rise)
