class_name DriveFeel
extends RefCounted

# Handling, camera and knocks for the truck. Everything tunable about the drive lives here,
# so the chassis can be swapped without touching it.
const TOP := 29.0
# Front grip, rear grip, spin damping and rolling drag. A light tail on caliche is what drifts.
const GROUND := {"pavement":[3.5,3.4,2.9,3.0],"yard":[2.7,2.35,2.3,5.0],"dirt":[2.15,1.6,1.7,7.0],"metal":[2.6,2.4,2.6,3.0]}
const PIVOT := Vector3(0,1.75,0)
const SEAT := Vector3(0,1.27,.86)
var car
var game
var wheels: Array[VehicleWheel3D] = []
var surface := "yard"
# How hard the tail is sliding, 0 to 1.
var slip := 0.0
var gaze := Vector2.ZERO
var idle := 0.0
var heading := 0.0
var reach := 6.9
var speed_before := 0.0
var airborne := 0.0


func _init(vehicle) -> void:
	car = vehicle
	game = car.game
	for node in car.get_children():
		if node is VehicleWheel3D:
			wheels.append(node)
			node.suspension_stiffness = 34
			node.suspension_travel = .2
			node.damping_compression = 3.2
			node.damping_relaxation = 4.8
			node.wheel_roll_influence = .06
	for shot in car.cameras:
		shot.top_level = true
		shot.fov = 72


func pace() -> float:
	return car.linear_velocity.dot(car.global_basis.z)


static func ground(body: Object) -> String:
	if body==null:
		return ""
	var kind := String(body.name) if body is Node else ""
	if kind.ends_with("Pavement"):
		return "pavement"
	if body.is_class("Terrain3D") or kind.ends_with("Ground") or kind=="Escarpments":
		return "dirt"
	return "yard" if kind=="DepotYard" else "metal"


func drive(enabled: bool, delta: float) -> void:
	var speed := pace()
	var share := clampf(absf(speed)/TOP,0,1)
	var touching := 0
	for wheel in wheels:
		if wheel.is_in_contact():
			touching += 1
	# One ray, not the wheel's own contact: that can name a body which streaming has already freed.
	var under: Dictionary = game.ray(car.global_position,car.global_position-car.global_basis.y*2,[car.get_rid(),game.player.get_rid()])
	if under:
		surface = ground(under.collider)
	var grip: Array = GROUND[surface]
	var side: float = absf(car.linear_velocity.dot(car.global_basis.x))
	slip = clampf((side-1.1)/5.5,0,1) if touching else 0.0
	if car.handbrake and absf(speed)>3 and touching:
		slip = maxf(slip,.55)
	for wheel in wheels:
		wheel.wheel_friction_slip = grip[0] if wheel.use_as_steering else grip[1]*(.42 if car.handbrake else 1.0)
	car.angular_damp = grip[2]
	var push: float = car.drive_axis.y if enabled else 0.0
	# The pedal against the direction of travel is a brake first and reverse second.
	var against := push*speed<0 and absf(speed)>1.5
	var boost: bool = enabled and game.story.has("hijack") and Input.is_physical_key_pressed(KEY_SHIFT)
	var most := (42. if boost else TOP) if push>0 else 9.0
	car.engine_force = 0.0 if against or absf(speed)>most else push*(3150 if boost else 1700)*(1-share*share*.4)
	car.brake = 0.0
	if not enabled:
		car.brake = 32
	elif against:
		car.brake = 38
	elif is_zero_approx(push):
		car.brake = 16 if absf(speed)<9 else grip[3]
	if car.handbrake:
		car.brake = maxf(car.brake,14)
	# Full lock to park, a few degrees at speed.
	var lock := lerpf(.5,.15,sqrt(share))
	car.steering = move_toward(car.steering,car.drive_axis.x*lock if enabled else 0.0,delta*(2.6 if car.drive_axis.x else 3.4))
	if touching:
		car.apply_central_force(-car.global_basis.y*speed*speed*1.4)
		if airborne>.35:
			land(airborne)
		airborne = 0
	else:
		airborne += delta
	speed_before = car.linear_velocity.length()


func land(time: float) -> void:
	if car.driving:
		game.shake.add(clampf(time*.5,.15,.6))
		game.sounds.at("dirt",car.global_position,4,.6)


func crash(body: Node) -> void:
	var hard := maxf(speed_before,car.linear_velocity.length())
	var nose: Vector3 = car.global_position+car.global_basis.z*(2.0 if pace()>=0 else -2.0)+Vector3.UP*.4
	if body.name==&"DepotYard" or body.is_class("Terrain3D"):
		return
	game.shake.blast(nose,clampf(hard*.07,.25,1),40)
	game.sounds.at("crunch",nose,clampf(hard*.5-5,-6,5))
	game.armory.vfx.burst(Feel.surface(body),nose,-car.global_basis.z)
	game.armory.vfx.burst("metal",nose,-car.global_basis.z)


func start() -> void:
	heading = car.global_rotation.y
	gaze = Vector2.ZERO
	view(0)


func look(radians: Vector2) -> void:
	gaze.x = wrapf(gaze.x-radians.x,-PI,PI)
	gaze.y = clampf(gaze.y-radians.y,-.45,.6)
	idle = 0


# Chase and hood views. The world stays level in the chase view while the truck pitches under it.
func view(delta: float) -> void:
	if not car.driving:
		return
	idle += delta
	var speed := pace()
	if idle>1.8 and absf(speed)>4 and car.gunner.rest<=0:
		gaze = gaze.lerp(Vector2.ZERO,1-exp(-delta*2.2))
	var drift := clampf(atan2(car.linear_velocity.dot(car.global_basis.x),maxf(absf(speed),1)),-.5,.5) if speed>4 else 0.0
	heading = lerp_angle(heading,car.global_rotation.y+drift*.45,1-exp(-delta*(4.5+absf(speed)*.08)))
	var share := clampf(absf(speed)/TOP,0,1)
	var rough: float = share*.0022*(2.4 if surface=="dirt" else 1.0)
	var clock: float = game.shake.clock
	var jolt: Vector3 = game.shake.turn*.09+Vector3(sin(clock*2.3),sin(clock*1.7+1),sin(clock*1.3+2))*rough
	var chase := Basis.from_euler(Vector3(-.2+gaze.y,heading+PI+gaze.x,0))
	var pivot: Vector3 = car.global_position+PIVOT
	var want := 6.7+share*1.1
	var wall: Dictionary = game.ray(pivot,pivot+chase.z*(want+.3),[car.get_rid(),game.player.get_rid()])
	if wall and not game.targets.has(wall.collider):
		want = maxf(1.4,pivot.distance_to(wall.position)-.3)
	reach = minf(want,lerpf(reach,want,1-exp(-delta*3)))
	var far: Node3D = car.cameras[0]
	far.global_transform = Transform3D(chase*Basis.from_euler(jolt),pivot+chase.z*reach)
	var near: Node3D = car.cameras[1]
	near.global_transform = Transform3D(car.global_basis*Basis.from_euler(Vector3(-.05+gaze.y,PI+gaze.x,0))*Basis.from_euler(jolt),car.global_transform*SEAT)
	for shot in car.cameras:
		shot.fov = 72+9*pow(share,1.3)


# Where the driver is looking.
func line() -> Array:
	var shot: Node3D = car.cameras[int(car.hood)]
	return [shot.global_position,-shot.global_basis.z]
