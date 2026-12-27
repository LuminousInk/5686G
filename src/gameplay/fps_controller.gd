class_name FPSController
extends CharacterBody3D

const WALK := 4.5
const SPRINT := 7.0
const JUMP := 4.5
const STEP := 0.35
const HOME_STEP := 0.62
const PITCH_LIMIT := deg_to_rad(88)
var camera := Camera3D.new()
var direction := Vector2.ZERO
var sprinting := false
var jump_requested := false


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


func move(axis: Vector2, sprint: bool = false) -> void:
	direction = axis.limit_length()
	sprinting = sprint


func look(radians: Vector2) -> void:
	rotate_y(-radians.x)
	camera.rotation.x = clampf(camera.rotation.x - radians.y, -PITCH_LIMIT, PITCH_LIMIT)


func jump() -> void:
	jump_requested = is_on_floor()


func set_paused(value: bool) -> void:
	move(Vector2.ZERO)
	jump_requested = false
	get_tree().paused = value


func _physics_process(delta: float) -> void:
	var motion := basis * Vector3(direction.x, 0, direction.y) * (SPRINT if sprinting else WALK)
	velocity.x = motion.x
	velocity.z = motion.z
	if jump_requested:
		velocity.y = JUMP
	elif is_on_floor():
		velocity.y = 0
		try_step(motion * delta)
	else:
		velocity += get_gravity() * delta
	jump_requested = false
	move_and_slide()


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
