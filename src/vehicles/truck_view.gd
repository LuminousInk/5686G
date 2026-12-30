class_name TruckView
extends RefCounted

# Chase and hood views share one phantom camera and the gun's sight line.
const HOOD := Vector3(0,1.74,1.06)
# Keep the resting sight aligned with the mounted weapons.
const TILT := -.155
const ABOVE_SIDING := .44+TILT
var car
var game
var shot := PhantomCamera3D.new()
var boarding := 1.0
var shoulder := 0.0
var approach := Transform3D.IDENTITY
var entrance_lens := 72.0
var hood := false
var mix := 0.0
var heading := 0.0
var slope := 0.0
var gaze := Vector2.ZERO
var idle := 0.0
var reach := 6.9
var crane := 0.0
var drag := Vector3.ZERO
var lag := Vector3.ZERO
var swift := 0.0
var surge := 0.0
var recoil := 0.0
var recoil_speed := 0.0
var tilt := Vector3.ZERO
var last := Vector3.INF
var ball := SphereShape3D.new()
var query := PhysicsShapeQueryParameters3D.new()


func _init(vehicle) -> void:
	car = vehicle
	game = car.game
	shot.top_level = true
	shot.tween_resource = PhantomCameraTween.new()
	shot.tween_resource.duration = .45
	shot.tween_resource.transition = PhantomCameraTween.TransitionType.SINE
	shot.fov = 72
	car.add_child(shot)
	ball.radius = .28
	query.shape = ball


func start() -> void:
	gaze = Vector2.ZERO
	idle = 0
	mix = float(hood)
	last = Vector3.INF
	boarding = 1.
	shoulder = 0.
	tick(0)
	var frame: Transform3D = car.body.global_transform
	approach = frame.affine_inverse()*game.player.camera.global_transform
	var end := frame.affine_inverse()*shot.global_position
	# A direct blend can cross the cab when the last view was the hood.
	var cab := AABB(Vector3(-1.1,.5,-1.28),Vector3(2.2,2.56,2.32))
	if cab.intersects_segment(approach.origin,end)!=null:
		entrance_lens = game.player.camera.fov
		boarding = 0.
		shot.tween_resource.duration = 0.
		tick(0)
	else:
		shot.tween_resource.duration = .45
	shot.priority = 30


func settle(frame: Transform3D) -> void:
	heading = atan2(frame.basis.z.x,frame.basis.z.z)
	drag = car.linear_velocity
	lag = Vector3.ZERO
	tilt = Vector3.ZERO
	swift = absf(car.pace())
	slope = asin(clampf(frame.basis.z.y,-.7,.7))
	reach = 6.9
	crane = 0
	recoil = 0
	recoil_speed = 0
	surge = 0


func stop() -> void:
	shot.priority = 0


func look(radians: Vector2) -> void:
	gaze.x = clampf(gaze.x-radians.x,-PI,PI) if hood else wrapf(gaze.x-radians.x,-PI,PI)
	gaze.y = clampf(gaze.y-radians.y,-.55,.6)
	idle = 0


# An impact gives the mount an initial velocity. Its return is integrated
# analytically below, so a slow frame never throws the lens past the seat.
func jolt(amount: float) -> void:
	recoil_speed = maxf(recoil_speed,clampf(amount,0,1)*1.65)


func line() -> Array:
	return [shot.global_position,-shot.global_basis.z]


func suspension(delta: float, frame: Basis) -> void:
	var decay := exp(-12*delta)
	var velocity := recoil_speed+12*recoil
	recoil = (recoil+velocity*delta)*decay
	recoil_speed = (recoil_speed-12*velocity*delta)*decay
	# A slow copy of world velocity gives a bounded estimate of cornering
	# and brake loads. The camera keeps moving as the tyres bite.
	var pull: Vector3 = (car.linear_velocity-drag).limit_length(9)
	drag = drag.lerp(car.linear_velocity,1-exp(-delta*3.4))
	lag = lag.lerp(pull*Vector3(.066,.027,.066),1-exp(-delta*7))
	var load := (pull*frame*3.4).limit_length(12)
	var left: TruckWheel = car.wheels[0]
	var right: TruckWheel = car.wheels[1]
	var bump := clampf(left.speed_up+right.speed_up,-3,3)
	var roll := clampf(left.speed_up-right.speed_up,-3,3)
	var reaction := Vector3(load.z*.0014+bump*.0025,-load.x*.00045,-load.x*.00165+roll*.0022)
	tilt = tilt.lerp(reaction,1-exp(-delta*13))


func tick(delta: float) -> void:
	var frame: Transform3D = car.body.global_transform
	var speed: float = car.pace()
	if not last.is_finite() or last.distance_to(frame.origin)>6+absf(speed)*delta:
		settle(frame)
	last = frame.origin
	idle += delta
	# Only lead a bend when the driver has let go of the sight.
	var free: bool = idle>1.6 and speed>4 and not car.guns.busy()
	if free:
		gaze = gaze.lerp(Vector2.ZERO,1-exp(-delta*2.2))
	mix = move_toward(mix,float(hood),delta*2.55)
	var ahead := frame.basis.z
	var yaw := atan2(ahead.x,ahead.z)
	var drift: float = clampf(atan2(car.linear_velocity.dot(car.global_basis.x),maxf(speed,1)),-.6,.6) if speed>4 else 0.0
	var bend := clampf(car.angular_velocity.y*.16,-.14,.14)*smoothstep(1.6,2.15,idle) if free else 0.0
	heading = lerp_angle(heading,yaw+drift*.45+bend,1-exp(-delta*(4.2+absf(speed)*.07)))
	if absf(angle_difference(heading,yaw))>1.2:
		heading = yaw-signf(angle_difference(heading,yaw))*1.2
	slope = lerpf(slope,asin(clampf(ahead.y,-.7,.7)),1-exp(-delta*2.6))
	suspension(delta,frame.basis)
	swift = lerpf(swift,absf(speed),1-exp(-delta*5))
	surge = move_toward(surge,float(car.boost.on),delta*(4.5 if car.boost.on else 1.8))
	var blend := smoothstep(0,1,mix)
	var around := smoothstep(.92,2.4,absf(gaze.x)) if hood or mix>0 else 0.
	shoulder = move_toward(shoulder,around,delta*5.8)
	var seat := bonnet(frame,shoulder)
	var pose := seat if blend==1 else chase_pose(delta,frame,seat,blend)
	pose.origin += Vector3.UP*recoil
	pose.basis *= Basis.from_euler(tilt*lerpf(.86,1.18,blend)-Vector3.RIGHT*recoil*.3)
	var lens := 68+9*smoothstep(2,30,swift)+blend*4+smoothstep(0,1,surge)*6
	if boarding<1:
		boarding = minf(1.,boarding+delta/.49)
		pose = board(frame,pose)
		lens = lerpf(entrance_lens,lens,smoothstep(0,1,boarding))
	shot.global_transform = pose.orthonormalized()
	shot.fov = lens


func board(frame: Transform3D, goal: Transform3D) -> Transform3D:
	# Rise on the approach side, cross above the rack, settle into the seat.
	var from := frame*approach
	var pose := from.interpolate_with(goal,smoothstep(0,1,boarding))
	pose.origin = from.origin.lerp(goal.origin,smoothstep(.16,.84,boarding))
	var lift := smoothstep(0,.35,boarding)*(1.-smoothstep(.65,1.,boarding))
	var at := frame.affine_inverse()*pose.origin
	at.y = lerpf(at.y,maxf(at.y,3.48),lift)
	pose.origin = frame*at
	return pose


func bonnet(frame: Transform3D, around: float) -> Transform3D:
	# A shoulder check otherwise looks straight into the windscreen slats.
	# Rise over the rack during a large turn, retaining the full gun arc.
	var perch := HOOD
	if car.mounts.hood_mount:
		perch.y += .16
	perch = perch.lerp(Vector3(0,3.54,1.25),around)
	var turn := frame.basis*Basis(Vector3.UP,PI+gaze.x)*Basis(Vector3.RIGHT,-.05+gaze.y-around*.125)
	return Transform3D(turn,frame*perch-lag.limit_length(.08)*.5)


func rack_clearance() -> float:
	return .24 if car.body.fittings else 0.


func chase_pose(delta: float, frame: Transform3D, seat: Transform3D, blend: float) -> Transform3D:
	var turn := Basis(Vector3.UP,heading+gaze.x+PI)*Basis(Vector3.RIGHT,TILT+gaze.y+slope*.6)
	var pivot := frame.origin+Vector3.UP*(2.95+rack_clearance())-lag
	var want := 7.25+clampf(swift,0,30)*.036+surge*.65
	var available := clear(pivot,turn.z,want)
	var lift := 0.
	# The siding backs onto the parking spot. If the boom can clear it
	# overhead, frame the tailgate from above without cutting through steel.
	if available<5.9 and gaze.length()<.1 and not car.guns.busy():
		var over := turn*Basis(Vector3.RIGHT,-ABOVE_SIDING)
		if clear(pivot,over.z,want)>available+1:
			lift = ABOVE_SIDING
	crane = lerpf(crane,lift,1-exp(-delta*6)) if delta>0 else lift
	if crane>.001:
		turn *= Basis(Vector3.RIGHT,-crane)
		available = clear(pivot,turn.z,want)
	var near := lerpf(reach,want,1-exp(-delta*2.8))
	reach = minf(available,near)
	var chase := Transform3D(turn,pivot+turn.z*reach)
	if blend==0:
		return chase
	# Arc above the gun and descend in front of the windscreen. A straight
	# crossfade passes through the tailgate, turret and cab in both directions.
	var pose := chase.interpolate_with(seat,blend)
	pose.origin = chase.origin.bezier_interpolate(frame*Vector3(0,3.8,-.25),frame*Vector3(0,3.8,3.25),seat.origin,blend)
	var ray := pose.origin-pivot
	var distance := ray.length()
	if distance>.6:
		pose.origin = pivot+ray.limit_length(clear(pivot,ray/distance,distance))
	return pose


# Pull in front of walls before they cut the view.
func clear(from: Vector3, way: Vector3, want: float) -> float:
	var out: Array[RID] = [car.get_rid(),game.player.get_rid()]
	for body in game.targets:
		if is_instance_valid(body):
			out.append(body.get_rid())
	query.exclude = out
	query.transform = Transform3D(Basis.IDENTITY,from)
	query.motion = way*want
	var far: PackedFloat32Array = car.get_world_3d().direct_space_state.cast_motion(query)
	return want if far[0]>=1 else maxf(.6,want*far[0]-.06)
