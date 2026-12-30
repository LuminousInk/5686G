class_name TruckWheel
extends RefCounted

# One raycast wheel: progressive spring, damper, bump stop and a bristle tyre that grips at rest and slides past its limit.
const PROBES := [-.39,-.22,0.0,.22,.39]
const REACH := .55
const CEILING := 34000.0
var spec: Dictionary
var hub: Vector3
var front := false
var side := 1.0
var radius := .46
var static_load := 5400.0
var lift := 0.0
var speed_up := 0.0
var grounded := false
var normal := Vector3.UP
var point := Vector3.ZERO
var push := Vector3.UP
var load := 0.0
var surface := "yard"
var ground: Object
var steer := 0.0
# Rolling speed at the tread, and the turn angle for the model.
var roll := 0.0
var spin := 0.0
var slip := 0.0
var forward := Vector3.BACK
var bristle := Vector2.ZERO
var previous := Vector3.ZERO
var patch := Vector2.ZERO
var wet := 0.0


func _init(config: Dictionary, at: Vector3, weight: float) -> void:
	spec = config
	radius = config.axles.radius
	hub = at
	front = at.z>0
	side = signf(at.x)
	static_load = weight


func reset() -> void:
	bristle = Vector2.ZERO
	lift = 0
	speed_up = 0
	roll = 0
	load = static_load
	slip = 0
	steer = 0
	grounded = false
	ground = null
	normal = Vector3.UP
	point = Vector3.ZERO
	previous = Vector3(spin,0,0)
	patch = Vector2.ZERO
	wet = 0


# Lift is hub travel above rest. Five probes trace the round tread, so a kerb is climbed rather than hit.
func sense(space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D, frame: Transform3D, delta: float, moisture := Callable()) -> void:
	previous = Vector3(spin,steer,lift)
	var up := frame.basis.y
	var along := frame.basis.z.rotated(up,steer)
	var home := frame*hub
	var low: float = -spec.suspension.down
	var best := low
	var middle := low-1
	var tilt := 0.0
	grounded = false
	for x: float in PROBES:
		var round_off := sqrt(radius*radius-x*x)
		query.from = home+along*x+up*REACH
		query.to = home+along*x+up*(low-round_off)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or hit.normal.dot(up)<.35:
			continue
		var tall: float = (hit.position-home).dot(up)
		# Anything above the axle is a wall for the body to meet, not a bump.
		if tall>-.04+maxf(0,lift):
			continue
		var need: float = tall+round_off
		if x==0:
			middle = need
		if need>=best:
			best = need
			tilt = x
			normal = hit.normal
			point = hit.position
			ground = hit.collider
			grounded = true
	push = normal
	if grounded and tilt!=0 and best-middle>.03:
		var radial := (up*sqrt(radius*radius-tilt*tilt)-along*tilt)/radius
		push = normal.lerp(radial,clampf((best-middle-.03)/.08,0,1)).normalized()
	# A hub cannot jump. Let it rise quickly, and fall as the spring would drive it.
	var was := lift
	lift = clampf(best,was-6*delta,was+9*delta)
	if lift>best+.02:
		grounded = false
	speed_up = (lift-was)/delta
	wet = 0
	if grounded:
		var kind := String(ground.name) if ground is Node else ""
		surface = "pavement" if kind.ends_with("Pavement") else "yard" if kind in ["DepotYard","Rails","Sidings"] else "dirt" if ground is Terrain3D or kind.ends_with("Ground") else "metal"
		# A contact patch straddles a seam briefly. A new tread length or
		# 80 ms at rest is enough to transfer the load to the new surface.
		var material: Dictionary = spec.surfaces[surface]
		var target := Vector2(material.grip,material.rolling)
		if moisture.is_valid() and Vector2(point.x,point.z).length_squared()<=3136:
			var rail := kind.contains("Rail") or kind.contains("Siding")
			if surface!="metal" or rail:
				wet = clampf(moisture.call(point),0,1)
				# Wet steel loses more lateral bite than rough concrete.
				# Dirt resists rolling as the contact sinks into it.
				var loss := .24 if rail else .12 if surface=="dirt" else .15
				target.x *= 1-wet*(loss+.09*smoothstep(2,20,absf(roll)))
				target.y += wet*(.014 if surface=="dirt" else .002)
		var crossing := clampf(maxf(absf(roll)/.24,12.5)*delta,0,1)
		patch = target if patch.x==0 else patch.lerp(target,crossing)
	else:
		patch = Vector2.ZERO


func adhesion() -> float:
	return patch.x if patch.x>0 else spec.surfaces[surface].grip


# A wheel hanging over the shoulder contributes no steering authority.
static func axle_grip(a: TruckWheel, b: TruckWheel) -> float:
	var first := a.load if a.grounded else 0.0
	var second := b.load if b.grounded else 0.0
	var share := second/(first+second) if first+second>1 else .5
	return lerpf(a.adhesion(),b.adhesion(),share)


# Spring, damper and stop. Sway is the anti-roll share from the other end of the axle.
func suspend(body_rate: float, sway: float) -> float:
	var s: Dictionary = spec.suspension
	if not grounded:
		load = 0
		return 0
	# A sharp edge moves the hub far quicker than the body. Only the body's own share is damped hard.
	var rate := clampf(speed_up,-3.0,maxf(body_rate,0)+1.1)
	var force: float = static_load+s.stiffness*lift+rate*(s.bump if rate>0 else s.rebound)+sway
	# Let go of a hard landing slowly, so the truck squats instead of hopping.
	if rate<0 and lift>.08:
		force += rate*s.rebound*1.1
	if lift>s.up:
		force += minf(lift-s.up,.12)*s.stop
	load = clampf(force,0,CEILING)
	return load


# Returns longitudinal and lateral force. Drive and brake are forces at the tread.
func grip(delta: float, along: float, across: float, drive: float, brake: float, extra: float) -> Vector2:
	var t: Dictionary = spec.tyre
	var inertia: float = (t.inertia+extra)/(radius*radius)
	brake += load*(patch.y if patch.x>0 else spec.surfaces[surface].rolling)
	if not grounded or load<=0:
		bristle = Vector2.ZERO
		slip = 0
		roll = move_toward(roll+drive*delta/inertia,0,brake*delta/inertia)
		roll = clampf(roll,-34,34)
		spin = wrapf(spin+roll/radius*delta,-PI,PI)
		return Vector2.ZERO
	var k: float = t.stiffness
	var limit: float = load*adhesion()*clampf(1-t.load_loss*(load/static_load-1),.6,1.15)
	limit *= 1-t.slide_loss*smoothstep(1,7,slip)
	# Bristles deflect with slip and let go as the tread rolls out of contact.
	var pace := maxf(absf(roll),absf(along)*.25)
	var keep: float = 1/(1+pace*delta/t.relaxation)
	var damp := 1700.0/(1+absf(along))
	# As a braked wheel stops, couple it to its share of the body
	# mass. Half critical damping absorbs the last few millimetres.
	if brake>load*.1 and absf(along)<1.4:
		damp += sqrt(k*static_load/9.8)*(1-smoothstep(.08,1.4,absf(along)))
	var gain := k*keep*delta+damp
	var base := k*keep*bristle.x
	var mass := inertia/delta+gain
	var free := (roll*inertia/delta+drive-base+gain*along)/mass
	var next := move_toward(free,0,brake/mass)
	var force := Vector2(base+gain*(next-along),-(k*keep*(bristle.y+across*delta)+damp*across))
	var total := force.length()
	if total>limit:
		force *= limit/total
		free = roll+(drive-force.x)*delta/inertia
		next = move_toward(free,0,brake*delta/inertia)
		# The tread cannot pass the ground speed because of friction alone.
		if (next-along)*force.x<0:
			next = along
	roll = next
	# Breakaway and recovery take a few ticks. This also keeps rubber
	# marks and squeal continuous as individual lugs regain contact.
	var slide := Vector2(roll-along,across).length() if total>limit else 0.0
	slip = lerpf(slip,slide,1-exp(-delta*(36 if slide>slip else 24)))
	if slip<.025:
		slip = 0
	# Keep only spring strain. Feeding viscous damping back into the
	# next tick's spring makes a stopped truck rock against its brakes.
	if total>limit:
		bristle = Vector2(force.x,-force.y)/k
	else:
		bristle = (bristle+Vector2(roll-along,across)*delta)*keep
	spin = wrapf(spin+roll/radius*delta,-PI,PI)
	return force
