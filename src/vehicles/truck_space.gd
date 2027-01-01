class_name TruckSpace
extends RefCounted

# Parked truck placement and the driver's transition between the road and seat.
const SLACK := .05
const FOOT_LIFT := .03
const ROOF_LIFT := .05
var car
var game
var standing := CapsuleShape3D.new()
var torso := CapsuleShape3D.new()


func _init(vehicle) -> void:
	car = vehicle
	game = car.game
	standing.radius = game.player.capsule.radius
	standing.height = FPSController.TALL
	torso.radius = standing.radius
	torso.height = standing.height-FPSController.HOME_STEP


func others() -> Array[RID]:
	var list: Array[RID] = [car.get_rid(),game.player.get_rid()]
	for body in game.targets:
		if is_instance_valid(body):
			list.append(body.get_rid())
	return list


# Touching by a few centimetres is only a tight fit.
func open(at: Transform3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	query.shape = box
	query.exclude = others()
	for row in car.spec.body.boxes:
		box.size = TruckChassis.vector(row.size)-Vector3.ONE*SLACK*2
		query.transform = at*Transform3D(Basis.IDENTITY,TruckChassis.vector(row.at))
		if not car.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			return false
	return true


# The pose of four wheels on the ground here, or null when the ground is missing, steep or broken.
func footing(at: Vector3, yaw: float):
	var turn := Basis(Vector3.UP,yaw)
	var feet := []
	for wheel: TruckWheel in car.wheels:
		var foot := at+turn*Vector3(wheel.hub.x,0,wheel.hub.z)
		var hit: Dictionary = game.ray(foot+Vector3.UP*1.4,foot-Vector3.UP*2.4,others())
		if hit.is_empty() or hit.normal.y<.86:
			return null
		feet.append(hit.position)
	if not car.measured_fit.is_empty():
		return measured_footing(feet)
	var high: float = maxf(maxf(feet[0].y,feet[1].y),maxf(feet[2].y,feet[3].y))
	var low: float = minf(minf(feet[0].y,feet[1].y),minf(feet[2].y,feet[3].y))
	if high-low>.8:
		return null
	var ahead: Vector3 = (feet[0]+feet[1]-feet[2]-feet[3]).normalized()
	var left: Vector3 = (feet[0]+feet[2]-feet[1]-feet[3]).normalized()
	var up := ahead.cross(left).normalized()
	var base := Basis(up.cross(ahead).normalized(),up,ahead).orthonormalized()
	var mid: Vector3 = (feet[0]+feet[1]+feet[2]+feet[3])*.25
	var along: float = (car.wheels[0].hub.z+car.wheels[2].hub.z)*.5
	return Transform3D(base,mid-ahead*along)


# Same live ray floor samples as stock. Multi-axle source uses actual
# front/rear extreme pairs and all wheel support; single-track still HOLD
# until its separate stability/ground-plane behavior is actually accepted.
func measured_footing(feet: Array):
	if feet.size()!=car.wheels.size() or feet.size()<4:
		return null
	var high: float=-INF
	var low: float=INF
	var front:=Vector3.ZERO
	var rear:=Vector3.ZERO
	var right:=Vector3.ZERO
	var left:=Vector3.ZERO
	var nf:=0
	var nr:=0
	var nl:=0
	var nx:=0
	for i in feet.size():
		var foot: Vector3=feet[i]
		var hub: Vector3=car.wheels[i].hub
		high=maxf(high,foot.y)
		low=minf(low,foot.y)
		if absf(hub.z-float(car.spec.axles.front))<.025:
			front+=foot
			nf+=1
		if absf(hub.z-float(car.spec.axles.rear))<.025:
			rear+=foot
			nr+=1
		if hub.x>0:
			right+=foot
			nx+=1
		elif hub.x<0:
			left+=foot
			nl+=1
	if high-low>.8 or mini(nf,nr)<2 or mini(nx,nl)<2:
		return null
	var ahead: Vector3=(front/float(nf)-rear/float(nr)).normalized()
	var across: Vector3=(right/float(nx)-left/float(nl)).normalized()
	var up:=ahead.cross(across).normalized()
	if up.y<.86:
		return null
	var base:=Basis(up.cross(ahead).normalized(),up,ahead).orthonormalized()
	var origin:=Vector3.ZERO
	for i in feet.size():
		var hub: Vector3=car.wheels[i].hub
		origin+=feet[i]-base*Vector3(hub.x,0,hub.z)
	return Transform3D(base,origin/float(feet.size()))


func board_near() -> bool:
	if car.measured_fit.is_empty():
		# At either bumper the stock Drive prompt can reach the hull while
		# the truck's centre is still outside the usual boarding radius.
		return game.player.position.distance_to(car.position)<=4.6 or game.aim(3.5)==car
	if car.measured_fit.scope!="full":
		return false
	for row in car.measured_fit.door_exits:
		var point: Vector3=car.global_transform*TruckChassis.vector(row)
		if game.player.global_position.distance_to(point)<=1.6:
			return true
	return false


func can_board() -> bool:
	if car.driving or game.hp<=0 or game.modal or not board_near():
		return false
	if game.watch!=null and (not game.convoy.active() or "truck" not in game.convoy.fixed):
		game.notify("The convoy truck needs repair first.")
		return false
	return true


func seat_driver() -> void:
	var driver: FPSController = game.player
	# A last step or queued jump must not resume on the first exit tick.
	driver.move(Vector2.ZERO)
	driver.velocity = Vector3.ZERO
	driver.jump_requested = false
	driver.jump_wait = 0
	driver.set_physics_process(false)
	driver.collision_layer = 0
	car.add_collision_exception_with(driver)
	car.parting = 0
	driver.hide()
	game.yard.select(-1)
	game.conversation.camera.make_current()


func release_driver(at: Vector3) -> void:
	var driver: FPSController = game.player
	driver.position = at
	driver.velocity = Vector3.ZERO
	driver.collision_layer = 1
	# Keep the collision exception while the driver sweeps out of the seat.
	car.parting = 4
	driver.show()
	driver.set_physics_process(true)
	driver.rotation.y = car.rotation.y+PI
	driver.camera.make_current()


# Nearest clear pose, trying the same heading first. Null when the neighbourhood is full.
func clear(at: Vector3, yaw: float):
	for ring in 13:
		var steps := maxi(1,ring*6)
		for i in steps:
			var off := Vector3(0,0,ring*1.1).rotated(Vector3.UP,yaw+TAU*i/steps)
			for turn: float in ([0.0,PI*.5] if ring else [0.0]):
				var pose = footing(at+off,yaw+turn)
				if pose!=null and open(pose):
					return pose
	return null


# A standing place beside the truck, or INF. Doors first, then the tail and nose, then the roof.
func step_out() -> Vector3:
	if not car.measured_fit.is_empty():
		return measured_step_out()
	var middle: Vector3 = car.global_transform*Vector3(0,1.2,0)
	var turned := Basis(Vector3.UP,car.global_rotation.y)
	var exclude := others()
	for spot: Vector3 in [Vector3(1.6,0,.3),Vector3(-1.6,0,.3),Vector3(1.75,0,-1.5),Vector3(-1.75,0,-1.5),Vector3(1.75,0,2),Vector3(-1.75,0,2),
		Vector3(0,0,-3.3),Vector3(0,0,3.4),Vector3(2.6,0,0),Vector3(-2.6,0,0),Vector3(0,0,-4.4),Vector3(0,0,4.6)]:
		var landing := door_landing(middle,car.global_position+turned*spot,exclude)
		if landing.is_finite():
			return landing
	var roof: Vector3 = car.global_transform*Vector3(0,2.08,0)
	return roof+Vector3.UP*ROOF_LIFT if car.global_basis.y.y>.9 and room(roof,ROOF_LIFT) else Vector3.INF


func measured_step_out() -> Vector3:
	if car.measured_fit.scope!="full":
		return Vector3.INF
	var middle: Vector3=car.global_transform*car.measured_fit.seat
	var exclude := others()
	for row in car.measured_fit.door_exits:
		var landing := door_landing(middle,car.global_transform*TruckChassis.vector(row),exclude)
		if landing.is_finite():
			return landing
	# No stock roof fallback on a different original shape.
	return Vector3.INF


func door_landing(middle: Vector3, point: Vector3, exclude: Array[RID]) -> Vector3:
	var beside := Vector3(point.x,middle.y,point.z)
	if game.ray(middle,beside,exclude):
		return Vector3.INF
	var top := beside+Vector3.UP*.6
	var hit: Dictionary = game.ray(top,top-Vector3.UP*4.2,exclude)
	if hit.is_empty() or hit.normal.y<=.75:
		return Vector3.INF
	# A post can have a flat top too. Only stock exit points use ground level.
	if car.measured_fit.is_empty() and hit.position.y-point.y>FPSController.HOME_STEP+SLACK:
		return Vector3.INF
	if not room(hit.position):
		return Vector3.INF
	# A clear centre ray can pass over a guardrail or beside a narrow post.
	# Sweep the driver's width above step height toward the actual landing.
	var feet: Vector3 = hit.position+Vector3.UP*FOOT_LIFT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = torso
	query.transform = Transform3D(Basis.IDENTITY,middle)
	query.motion = feet+Vector3.UP*(standing.height-torso.height*.5)-middle
	query.exclude = exclude
	query.collision_mask = 1
	var span: PackedFloat32Array = car.get_world_3d().direct_space_state.cast_motion(query)
	return feet if span[0]>=1 else Vector3.INF


func room(feet: Vector3, lift := FOOT_LIFT) -> bool:
	# Saves restore a standing player. Check that full volume at the actual
	# spawn height even when the live driver boarded crouched.
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = standing
	query.transform = Transform3D(Basis.IDENTITY,feet+Vector3.UP*(lift+standing.height*.5))
	query.exclude = [game.player.get_rid()]
	return car.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
