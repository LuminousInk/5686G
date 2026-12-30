class_name TruckChassis
extends RigidBody3D

# The physical truck: body boxes, four wheels, drive line and the aids that keep it easy to hold with a thumb.
# It knows nothing of the game. Front is +Z and the origin rests on the ground between the axles.
signal crashed(severity: float, way: Vector3, body: Node)
signal stranded

const FLIP_WAIT := .7
const FLIP_TIME := 3.2
var spec: Dictionary
var wheels: Array[TruckWheel] = []
var engine: TruckEngine
var axis := Vector2.ZERO
var hand := false
var running := false
var steer := 0.0
var braking := false
var tipped := 0.0
var righting := 0.0
var airborne := 0.0
var landing := 0.0
var last_velocity := Vector3.ZERO
var last_position := Vector3.INF
var still := 0.0
var sleep := TruckSleep.new(self)
var touching: Node
var query := PhysicsRayQueryParameters3D.new()
# Empty is the existing stock truck. Only explicit, reviewed owner setup can fill this.
var measured_fit: Dictionary = {}
var measured_hand_share := 0.0


# Explicit owner-only construction seam for a separately reviewed variant.
# No current Session/First Watch/Bay caller in this candidate. The caller may
# choose an ID only in the owner-private context before this body is built.
# It must pass reviewed GAME tuning and actual measured art fit, not infer
# old lost controller values. No default stock or save behavior change.
func build_measured(config: Dictionary, variant_id: String, profile: Dictionary, chassis_only: bool=false) -> bool:
	if engine!=null or not wheels.is_empty() or not measured_fit.is_empty() or variant_id.is_empty():
		return false
	if OS.get_environment("LONESTAR_OWNER_FLEET")!="1" or (chassis_only and OS.get_environment("LONESTAR_OWNER_FLEET_CHASSIS_TEST")!="1"):
		return false
	var assets = load("res://vehicles/owner_fleet_assets.gd")
	var fitter = load("res://vehicles/owner_fleet_fit.gd")
	if assets==null or fitter==null or not assets.enabled():
		return false
	var art: Dictionary = assets.load_variant(variant_id)
	if art.is_empty():
		return false
	var fit: Dictionary = fitter.validate(art,profile,chassis_only)
	if fit.is_empty():
		art.model.free()
		return false
	# Actual reviewed load/drive/brake shares and wheel count, measured fit
	# supplies the body. Virtual engine/spring/brake tuning is separately
	# supplied, not guessed from the original source mesh.
	if not measured_config_matches(config,fit):
		art.model.free()
		return false
	measured_fit=fit
	measured_hand_share=0.0
	for row in measured_fit.wheels:
		if not row.steer:
			measured_hand_share+=row.brake_share
	var use := config.duplicate(true)
	for key in ["mass","center","inertia","boxes"]:
		use.body[key]=fit.body[key]
	build(use)
	return true


func measured_config_matches(config: Dictionary,fit: Dictionary) -> bool:
	# The existing chassis tuning contract is still required. The profile
	# must explicitly match measured geometry; no hidden truck-sized fit.
	for key in ["body","axles","engine","suspension","tyre","surfaces","brakes","steering"]:
		if not config.get(key,null) is Dictionary or config[key].is_empty():
			return false
	# Validate the existing simulation config shape before any body is
	# constructed. This does not tune a variant or reproduce old values.
	if not scalar_fields(config.body,["drag"],false) or not scalar_fields(config.suspension,["stiffness","bump","rebound","up","down","stop","sway_front","sway_rear"],true):
		return false
	if not scalar_fields(config.tyre,["stiffness","relaxation","load_loss","slide_loss","inertia"],true) or not scalar_fields(config.brakes,["force","bias","hand","anti_lock"],true):
		return false
	if not scalar_fields(config.steering,["lock","rate","return","counter"],true) or not scalar_fields(config.engine,["idle","redline","drag","inertia","reverse","efficiency","shift","front_share","limit"],true):
		return false
	if config.engine.redline<=config.engine.idle or config.tyre.relaxation<=0 or config.tyre.inertia<=0 or config.tyre.stiffness<=0 or config.suspension.down<=0:
		return false
	if config.brakes.bias>1 or config.brakes.anti_lock>1 or config.tyre.load_loss>1 or config.tyre.slide_loss>1 or config.engine.efficiency>1 or config.engine.front_share>1:
		return false
	for key in ["pavement","yard","dirt","metal"]:
		if not config.surfaces.get(key,null) is Dictionary or not scalar_fields(config.surfaces[key],["grip","rolling","loose"],true) or config.surfaces[key].grip<=0:
			return false
	var gears=config.engine.get("gears",null)
	var torque=config.engine.get("torque",null)
	if not gears is Array or gears.is_empty() or gears.size()>12 or not torque is Array or torque.size()<2:
		return false
	for gear in gears:
		if not (gear is int or gear is float) or not is_finite(float(gear)) or float(gear)<=0:
			return false
	var last_rpm: float=-1
	for point in torque:
		if not point is Array or point.size()!=2:
			return false
		for v in point:
			if not (v is float or v is int) or not is_finite(float(v)) or float(v)<0:
				return false
		if float(point[0])<=last_rpm:
			return false
		last_rpm=float(point[0])
	var a: Dictionary=config.axles
	for key in ["front","rear","radius","track","width"]:
		if not a.has(key) or not (a[key] is int or a[key] is float) or not is_finite(float(a[key])):
			return false
	var front: float=-INF
	var rear: float=INF
	var left: float=INF
	var right: float=-INF
	var radius: float=0.0
	for row in fit.wheels:
		var hub: Vector3=row.hub
		front=maxf(front,hub.z)
		rear=minf(rear,hub.z)
		left=minf(left,hub.x)
		right=maxf(right,hub.x)
		radius+=float(row.radius)*float(row.drive_share)
	# Single-track motorcycle has no fabricated width; track is measured
	# as zero and separate stability proof is needed before game activation.
	if front-rear<.5 or float(a.width)<=0:
		return false
	for row in fit.wheels:
		if row.steer and row.hub.z<=rear+.05:
			return false
	return absf(float(a.front)-front)<.002 and absf(float(a.rear)-rear)<.002 and absf(float(a.radius)-radius)<.002 and absf(float(a.track)-(right-left))<.002


static func scalar_fields(row: Dictionary,keys: Array,allow_zero: bool) -> bool:
	for key in keys:
		if not row.has(key) or not (row[key] is int or row[key] is float) or not is_finite(float(row[key])):
			return false
		if float(row[key])<0 or (not allow_zero and float(row[key])==0):
			return false
	return true


func _exit_tree() -> void:
	# Detached, verified owner model is owned by this profile until a later
	# reviewed visual adapter mounts it. Stock has no detached model.
	if not measured_fit.is_empty():
		var art = measured_fit.get("model")
		if is_instance_valid(art) and art.get_parent()==null:
			art.free()


func build(config: Dictionary) -> void:
	spec = config
	mass = spec.body.mass
	inertia = vector(spec.body.inertia)
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = vector(spec.body.center)
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	angular_damp = .25
	continuous_cd = true
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 6
	freeze_mode = FREEZE_MODE_STATIC
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = .16
	body_entered.connect(func(body): touching = body)
	for box in spec.body.boxes:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = vector(box.size)
		shape.position = vector(box.at)
		add_child(shape)
	engine = TruckEngine.new(spec.engine)
	var a: Dictionary = spec.axles
	var base: float = a.front-a.rear
	if measured_fit.is_empty():
		for z: float in [a.front,a.rear]:
			var share: float = absf(center_of_mass.z-(a.rear if z>0 else a.front))/base
			for x: float in [a.track*.5,-a.track*.5]:
				wheels.append(TruckWheel.new(spec,Vector3(x,a.radius,z),spec.body.mass*9.8*share*.5))
	else:
		for row in measured_fit.wheels:
			wheels.append(TruckWheel.new(spec,row.hub,spec.body.mass*9.8*row.load_share,row))
	query.exclude = [get_rid()]


static func vector(row: Array) -> Vector3:
	return Vector3(row[0],row[1],row[2])


# X steers left, Y is throttle forward and brake or reverse backward.
func drive(control: Vector2, handbrake := false) -> void:
	axis = control.clamp(-Vector2.ONE,Vector2.ONE)
	hand = handbrake


func pace() -> float:
	return linear_velocity.dot(global_basis.z)


func settle() -> void:
	freeze = false
	still = 0
	sleep.stand.clear()
	tipped = 0
	righting = 0
	airborne = 0
	steer = 0
	last_velocity = linear_velocity
	last_position = position
	engine.reset()
	for wheel in wheels:
		wheel.reset()


func _physics_process(delta: float) -> void:
	if not last_position.is_finite() or position.distance_to(last_position)>2.5+linear_velocity.length()*delta*2:
		settle()
	last_position = position
	if freeze:
		if not running and not sleep.undercut():
			return
		settle()
	feel(delta)
	var space := get_world_3d().direct_space_state
	var frame := global_transform
	for wheel in wheels:
		wheel.sense(space,query,frame,delta)
	recover(delta)
	if righting<=0:
		roll(delta,frame)
	rest(delta)
	last_velocity = linear_velocity


# Compare against the last tick to find knocks, and take the spite out of them.
func feel(delta: float) -> void:
	var jolt := linear_velocity-last_velocity
	var flat := jolt-global_basis.y*jolt.dot(global_basis.y)
	if get_contact_count()>0:
		var hard := flat.length()
		if hard>1.1:
			crashed.emit(hard,flat/hard,touching)
			# A glancing blow turns the truck. It must not also take its speed.
			var course := (last_velocity*Vector3(1,0,1)).normalized()
			var lost := -flat.dot(course)
			if lost>0 and lost<hard*.75:
				linear_velocity += course*lost*.6
		# Clipping a kerb or a beam must not throw two tonnes into the air.
		var rise := jolt.dot(Vector3.UP)
		if linear_velocity.y>1.2 and rise>1:
			linear_velocity.y = maxf(1.2,last_velocity.y+1)
		var turn := global_basis.inverse()*angular_velocity
		turn.x = clampf(turn.x,-1.6,1.6)
		turn.z = clampf(turn.z,-1.6,1.6)
		turn.y = clampf(turn.y,-2.6,2.6)
		angular_velocity = global_basis*turn
	var ground := 0
	for wheel in wheels:
		ground += int(wheel.grounded)
	landing = 0
	if ground==0:
		airborne += delta
	elif airborne>0:
		landing = maxf(0,-last_velocity.y)*clampf(airborne*4,0,1)
		airborne = 0


func roll(delta: float, frame: Transform3D) -> void:
	var speed := pace()
	var up := frame.basis.y
	var pedal := axis.y if running else 0.0
	var gas := 0.0
	var brake := 0.0
	# One lever both brakes and reverses: it brakes until the truck has nearly stopped.
	if pedal>0:
		if speed<-.8:
			brake = pedal
		else:
			gas = pedal
			if engine.gear<1:
				engine.change(1)
	elif pedal<0:
		if speed>.8:
			brake = -pedal
		else:
			gas = -pedal
			if engine.gear>-1:
				engine.change(-1)
	elif absf(speed)<3 or not running:
		# Lifting off at walking pace brings it to a stop and holds it on any slope.
		brake = clampf(.15+(3-absf(speed))*.2,.15,1)
	else:
		brake = .04
	braking = brake>.05 and running
	turn_wheels(delta,speed)
	var tread := 0.0
	var measured := not measured_fit.is_empty()
	if measured:
		for i in wheels.size():
			tread += wheels[i].roll*float(measured_fit.wheels[i].drive_share)
	else:
		for wheel in wheels:
			tread += wheel.roll*.25
	var force := engine.turn(gas,tread,spec.axles.radius,delta)
	var b: Dictionary = spec.brakes
	for i in (wheels.size() if measured else 4):
		var wheel := wheels[i]
		var pair: int = int(measured_fit.wheels[i].pair_index) if measured else i^1
		var other: TruckWheel = wheels[pair] if pair>=0 else null
		var arm := frame.basis*wheel.hub+frame.origin-(frame*center_of_mass)
		var body_rate := -(linear_velocity+angular_velocity.cross(arm)).dot(up)
		var sway: float = 0.0
		if other!=null:
			sway = (spec.suspension.sway_front if wheel.front else spec.suspension.sway_rear)*(wheel.lift-other.lift)
		var weight := wheel.suspend(body_rate,sway)
		if weight>0:
			apply_force(wheel.push*weight,wheel.point-frame.origin)
		var at := wheel.point-frame.origin
		var contact := linear_velocity+angular_velocity.cross(wheel.point-(frame*center_of_mass))
		wheel.forward = frame.basis.z.rotated(up,wheel.steer).slide(wheel.normal).normalized()
		var across := wheel.normal.cross(wheel.forward)
		var share: float = float(measured_fit.wheels[i].drive_share) if measured else (spec.engine.front_share if wheel.front else 1-spec.engine.front_share)*.5
		var push := force*share
		var bite: float = brake*b.force*float(measured_fit.wheels[i].brake_share) if measured else brake*b.force*.5*(b.bias if wheel.front else 1-b.bias)
		var most: float = weight*spec.surfaces[wheel.surface].grip
		# Keep the wheels turning under the foot brake and full throttle so they still steer.
		if absf(speed)>1.5:
			bite = minf(bite,most*b.anti_lock)
		push = clampf(push,-most*1.12,most*1.12)
		if hand and not wheel.front:
			# Optional layout distributes the reviewed aggregate parking brake
			# through its explicit non-steering brake shares, not dummy axles.
			if measured:
				bite = b.hand*float(measured_fit.wheels[i].brake_share)/measured_hand_share if measured_hand_share>0 else 0.0
			else:
				bite = b.hand
			push = 0
		var carried: float=engine.carried()
		if measured:
			# The current engine reports one quarter of aggregate carried
			# inertia; use the reviewed actual driven shares in this layout.
			carried*=4.0*float(measured_fit.wheels[i].drive_share)
		var out := wheel.grip(delta,contact.dot(wheel.forward),contact.dot(across),push,bite,carried)
		if wheel.grounded:
			# Side load acts a little above the road, as the suspension links would carry it.
			apply_force(wheel.forward*out.x,at)
			apply_force(across*out.y,at+up*.18)
	apply_central_force(-linear_velocity*linear_velocity.length()*spec.body.drag)
	steady(up)


# Full lock is for parking. At speed the same thumb asks for no more cornering than the tyres can give.
func turn_wheels(delta: float, speed: float) -> void:
	var s: Dictionary = spec.steering
	var a: Dictionary = spec.axles
	var base: float = a.front-a.rear
	var grip_now: float = spec.surfaces[wheels[0].surface].grip
	var most := minf(s.lock,atan(base*7.6*grip_now/maxf(speed*speed,.1))+.05)
	if hand:
		most = minf(s.lock,most+.16)
	var ask := axis.x if running else 0.0
	ask = signf(ask)*pow(absf(ask),1.35)
	var aim := ask*most
	# Lean into a slide so a tail that steps out can be caught without counter-steering.
	var drift := linear_velocity.dot(global_basis.x)
	if speed>5:
		var slide := atan2(drift,speed)
		aim += signf(slide)*maxf(0,absf(slide)-.05)*s.counter
	aim = clampf(aim,-s.lock,s.lock)
	var quick: float = (s.return if absf(aim)<absf(steer) or aim*steer<0 else s.rate)*clampf(1.15-absf(speed)*.017,.55,1)
	steer = move_toward(steer,aim,quick*delta)
	for wheel in wheels:
		if wheel.front:
			var bend := tan(steer)
			if measured_fit.is_empty():
				wheel.steer = atan(base*bend/(base-bend*wheel.hub.x))
			else:
				# Same virtual steering geometry, now using this actual
				# measured steer axle's longitudinal offset.
				var arm: float=wheel.hub.z-float(a.rear)
				wheel.steer=atan(arm*bend/(base-bend*wheel.hub.x))


# A light hand on yaw spin and body roll. Full control stays with the tyres.
func steady(up: Vector3) -> void:
	var ground := 0
	for wheel in wheels:
		ground += int(wheel.grounded)
	var turn := angular_velocity
	if ground>=2 and not hand:
		var want: float = pace()*tan(steer)/(spec.axles.front-spec.axles.rear)
		var extra: float = turn.dot(up)-want
		if absf(extra)>.25:
			apply_torque(-up*signf(extra)*(absf(extra)-.25)*inertia.y*2.4)
	var lean := global_basis.x.y
	if absf(lean)>.42 and up.y>.2:
		apply_torque(-global_basis.z*signf(lean)*(absf(lean)-.42)*mass*40)
	elif ground==0:
		# Fall flat instead of nose first.
		apply_torque(up.cross(Vector3.UP)*mass*2.2-(turn-up*turn.dot(up))*mass*1.1)
		if running:
			# A nudge of the nose in the air, enough to straighten a landing.
			apply_torque((global_basis.x*axis.y*.8+up*axis.x*1.6)*mass)


# On its side or roof and going nowhere: lift, roll the wheels under and set it down.
func recover(delta: float) -> void:
	var up := global_basis.y
	if righting<=0:
		var lost := up.y<.5 and linear_velocity.length()<2.2
		tipped = tipped+delta if lost and running else 0.0
		if tipped>FLIP_WAIT:
			righting = FLIP_TIME
			tipped = 0
		return
	righting -= delta
	var way := up.cross(Vector3.UP)
	if way.length()<.05 and up.y<0:
		way = global_basis.z
	var off := up.angle_to(Vector3.UP)
	angular_velocity = way.normalized()*minf(1.9,off*2.6)
	linear_velocity = Vector3(linear_velocity.x*.9,1.1 if off>.5 else -.3,linear_velocity.z*.9)
	if off<.12:
		righting = 0
	elif righting<=0:
		stranded.emit()


# Parked trucks stop costing anything.
func rest(delta: float) -> void:
	var quiet := linear_velocity.length()<.04 and angular_velocity.length()<.09 and global_basis.y.y>.5
	still = still+delta if quiet and not running else 0.0
	if still>.6:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		freeze = true
		sleep.begin()
