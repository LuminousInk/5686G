class_name TruckView
extends RefCounted

# Chase and hood views on one phantom camera, so a switch glides with the moving truck.
const HOOD := Vector3(0,1.74,1.06)
const TILT := -.155
var car
var game
var shot := PhantomCamera3D.new()
var hood := false
var mix := 0.0
var heading := 0.0
var slope := 0.0
var gaze := Vector2.ZERO
var idle := 0.0
var reach := 6.9
var lowered := 0.0
var flatten := 0.0
var under_roof := false
var canopy := CapsuleShape3D.new()
var drag := Vector3.ZERO
var lag := Vector3.ZERO
var swift := 0.0
var shake := 0.0
var clock := 0.0
var surge := 0.0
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
	canopy.radius = ball.radius
	query.shape = ball


func start() -> void:
	heading = car.global_rotation.y
	gaze = Vector2.ZERO
	mix = float(hood)
	drag = Vector3.ZERO
	lag = Vector3.ZERO
	swift = absf(car.pace())
	slope = 0
	shake = 0
	surge = 0
	tick(0)
	shot.priority = 30


func stop() -> void:
	shot.priority = 0


func look(radians: Vector2) -> void:
	gaze.x = clampf(gaze.x-radians.x,-PI,PI) if hood else wrapf(gaze.x-radians.x,-PI,PI)
	gaze.y = clampf(gaze.y-radians.y,-.55,.6)
	idle = 0


func jolt(amount: float) -> void:
	shake = minf(1,maxf(shake,amount))


# Where the driver is looking, for the guns.
func line() -> Array:
	return [shot.global_position,-shot.global_basis.z]


func tick(delta: float) -> void:
	var frame: Transform3D = car.body.global_transform
	var speed: float = car.pace()
	clock += delta
	idle += delta
	# Look back down the road once the thumb has rested and nothing is being shot at.
	if idle>1.6 and speed>4 and not car.guns.busy():
		gaze = gaze.lerp(Vector2.ZERO,1-exp(-delta*2.2))
	var hood_available: bool=car.measured_fit.is_empty() or car.measured_fit.camera.hood!=null
	mix = move_toward(mix,float(hood and hood_available),delta*3.2)
	shake = maxf(0,shake-delta*2.6)
	var ahead := frame.basis.z
	var yaw := atan2(ahead.x,ahead.z)
	# In a slide, lean the view toward where the truck is really going.
	var drift: float = clampf(atan2(car.linear_velocity.dot(car.global_basis.x),maxf(speed,1)),-.6,.6) if speed>4 else 0.0
	heading = lerp_angle(heading,yaw+drift*.45,1-exp(-delta*(4.2+absf(speed)*.07)))
	if absf(angle_difference(heading,yaw))>1.2:
		heading = yaw-signf(angle_difference(heading,yaw))*1.2
	slope = lerpf(slope,asin(clampf(ahead.y,-.7,.7)),1-exp(-delta*2.6))
	var push: Vector3 = (car.linear_velocity-car.linear_velocity.dot(Vector3.UP)*Vector3.UP)
	drag = drag.lerp(push,1-exp(-delta*3.4)) if delta>0 else push
	# A crash stops the truck in one tick. The camera must take longer, so nothing here follows raw speed.
	lag = lag.lerp((push-drag).limit_length(9)*.075,1-exp(-delta*7))
	swift = lerpf(swift,absf(speed),1-exp(-delta*5))
	var turn := Basis(Vector3.UP,heading+gaze.x+PI)*Basis(Vector3.RIGHT,TILT+gaze.y+slope*.6)
	var measured: bool=not car.measured_fit.is_empty() and car.measured_fit.scope=="full"
	var height: float=float(car.measured_fit.camera.chase_height) if measured else 2.95
	var anchor_height := minf(height,float(car.measured_fit.seat.y) if measured else HOOD.y)
	var anchor := frame.origin+Vector3.UP*anchor_height-lag
	surge = move_toward(surge,float(car.boost.on),delta*(4.5 if car.boost.on else 1.8))
	var distance: float=float(car.measured_fit.camera.chase_distance) if measured else 6.7
	var want := distance+clampf(swift,0,30)*.045+surge*.9
	# start() samples with zero delta. Don't inherit the last parking spot's wall.
	var near := want if delta==0 else lerpf(reach,want,1-exp(-delta*2.2))
	var eye := chase_eye(anchor,height-anchor_height,turn.z,near,delta)
	var chase := Transform3D(turn,eye)
	var seat := chase
	if hood_available:
		seat=Transform3D(frame.basis*Basis(Vector3.UP,PI+gaze.x)*Basis(Vector3.RIGHT,-.05+gaze.y),frame*(TruckChassis.vector(car.measured_fit.camera.hood) if measured else HOOD))
	var blend := smoothstep(0,1,mix)
	var pose := chase.interpolate_with(seat,blend) if blend>0 and blend<1 else seat if blend>=1 else chase
	var rough: float = shake*shake*.035+surge*.0022+clampf(swift/30,0,1)*.0016*(1+2*car.roughness())
	pose.basis = pose.basis*Basis.from_euler(Vector3(sin(clock*41)*rough,sin(clock*33+1)*rough*.7,sin(clock*27+2)*rough*.6))
	shot.global_transform = pose.orthonormalized()
	shot.fov = lerpf(70,84,pow(clampf(swift/29,0,1),1.4))+blend*4+smoothstep(0,1,surge)*12


# Lower the rising camera arm under a low roof without changing aim.
func chase_eye(anchor: Vector3, height: float, boom: Vector3, near: float, delta: float) -> Vector3:
	query.exclude = car.space.others()
	# A roof can clear the pivot by centimetres but block the rising arm.
	var top := height+maxf(0,boom.y*near)
	var room := headroom(anchor,top,boom*near,delta)
	var blocked := maxf(0,height-room)
	lowered = blocked if delta==0 else maxf(blocked,lowered*exp(-delta*5))
	under_roof = room<top
	flatten = float(under_roof) if delta==0 else move_toward(flatten,float(under_roof),delta*6)
	var pivot := anchor+Vector3.UP*maxf(0,height-lowered)
	if boom.y>0 and flatten>0:
		boom.y *= 1-flatten
		boom = boom.normalized()
	reach = clear(pivot,boom,near)
	# A low roof may force a quicker descent than the normal glide.
	if boom.y>0 and under_roof and reach<near:
		var flat := boom.slide(Vector3.UP).normalized()
		var span := clear(pivot,flat,near)
		if span>reach:
			reach = span
			boom = flat
			flatten = 1
	return pivot+boom*reach


# A sweep ignores obstacles already touching its starting sphere. Sweep up
# from inside the cab first, then run the chase arm from that clear pivot.
func headroom(anchor: Vector3, top: float, boom: Vector3, delta: float) -> float:
	var room := clear(anchor,Vector3.UP,top) if top>0 else 0.0
	# Under a bridge, keep the arm low until the camera has also cleared it.
	if room<top or (delta>0 and under_roof and top>0):
		var way := boom.slide(Vector3.UP).normalized()
		canopy.height = boom.length()+ball.radius*2
		query.shape = canopy
		query.transform = Transform3D(Basis(Quaternion(Vector3.UP,way)),anchor+way*boom.length()*.5)
		query.motion = Vector3.UP*top
		var span: PackedFloat32Array = car.get_world_3d().direct_space_state.cast_motion(query)
		query.shape = ball
		if span[0]<1:
			room = minf(room,top*span[0]-.06)
	return room


# Pull in front of walls before they cut the view.
func clear(from: Vector3, way: Vector3, want: float) -> float:
	query.transform = Transform3D(Basis.IDENTITY,from)
	query.motion = way*want
	var far: PackedFloat32Array = car.get_world_3d().direct_space_state.cast_motion(query)
	# Even a beam within the first half metre must stay behind the camera.
	return want if far[0]>=1 else maxf(0,want*far[0]-.06)
