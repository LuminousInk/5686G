class_name TruckLook
extends Node3D

# What is seen: the authored truck, or plain boxes of the same size, drawn smoothly between physics ticks.
const MODEL := "res://archive/vehicle/truck.gltf"
const MARKS := {"HoodMount":Vector3(0,1.27,1.72),"BumperMount":Vector3(0,.7,2.8),"Exhaust":Vector3(-.92,.5,-2.45),
	"HeadlampL":Vector3(.68,.98,2.62),"HeadlampR":Vector3(-.68,.98,2.62),"TailL":Vector3(.875,1.09,-2.68),"TailR":Vector3(-.875,1.09,-2.68)}
const ROOF := Vector3(0,2.05,-.05)
var car
var model: Node3D
var wheels: Array[Node3D] = []
var marks := {}
var roof: Node3D
var pitch: Node3D
var gun_parts := []
var helm: Node3D
var helm_rest: Basis
var tails := []
var heads := []
var beam: SpotLight3D
const FITTINGS := preload("res://vehicles/truck_fittings.gd")
var fittings
var courier
var door: Node3D
var stroke := 0.
var phase := 1.
var lit := false
var afterglow := 0
var before := Transform3D.IDENTITY
var now := Transform3D.IDENTITY


func setup(vehicle) -> void:
	car = vehicle
	name = "Chassis"
	top_level = true
	car.add_child(self)
	model = Visuals.mount(self,{"mesh_path":MODEL},["Body","Wheel"])
	var hub: Node3D = model.find_child("Wheel",true,false) if model else null
	if hub:
		hub.get_parent().remove_child(hub)
		hub.owner = null
	else:
		boxes()
	for wheel: TruckWheel in car.wheels:
		var node := Visuals.pivot(self,"Hub",wheel.hub)
		if hub:
			var copy: Node3D = hub.duplicate()
			copy.transform = Transform3D(Basis(Vector3.UP,PI if wheel.side<0 else 0.0)*Basis.from_scale(hub.scale),Vector3.ZERO)
			node.add_child(copy)
		else:
			tyre(node)
		wheels.append(node)
	if hub:
		hub.free()
	for id: String in MARKS:
		marks[id] = part(id)
		if not marks[id]:
			marks[id] = Visuals.pivot(self,id,MARKS[id])
	roof = part("RoofGun")
	if roof:
		pitch = roof.find_child("GunPitch",true,false)
	if not roof:
		roof = Visuals.pivot(self,"RoofGun",ROOF)
	if not pitch:
		pitch = Visuals.pivot(roof,"GunPitch",Vector3.UP*.3)
	gun_parts = roof.find_children("*","GeometryInstance3D",true,false)
	helm = part("SteeringWheel")
	if helm:
		helm_rest = helm.basis
	if model and roof.position.is_equal_approx(FITTINGS.SOCKET):
		fittings = FITTINGS.new()
		fittings.attach(self)
		if helm:
			courier = preload("res://vehicles/truck_driver.gd").new()
			add_child(courier)
	lamps()
	snap()


func part(id: String) -> Node3D:
	return model.find_child(id,true,false) as Node3D if model else null


func boxes() -> void:
	var paint := Color("6f5a3c")
	var dark := Color("3a3c3a")
	for row in [[Vector3(1.5,.24,5),Vector3(0,.62,0),dark],[Vector3(1.9,.5,1.7),Vector3(0,.98,1.7),paint],[Vector3(1.86,.62,2),Vector3(0,1.02,.05),paint],
		[Vector3(1.68,.66,1.75),Vector3(0,1.66,.02),dark],[Vector3(1.78,.08,1.9),Vector3(0,2.01,.02),paint],[Vector3(1.96,.12,1.8),Vector3(0,.82,-1.75),dark],
		[Vector3(.1,.55,1.8),Vector3(.97,1.08,-1.75),paint],[Vector3(.1,.55,1.8),Vector3(-.97,1.08,-1.75),paint],[Vector3(1.9,.55,.1),Vector3(0,1.08,-2.63),paint],
		[Vector3(2.0,.28,.2),Vector3(0,.7,2.6),dark]]:
		car.game.yard.block(self,row[0],row[1],row[2])


func tyre(node: Node3D) -> void:
	var a: Dictionary = car.spec.axles
	for ring in [[a.radius,a.width,Color("242325")],[a.radius*.55,a.width+.02,Color("8a7a5c")]]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = CylinderMesh.new()
		mesh.mesh.top_radius = ring[0]
		mesh.mesh.bottom_radius = ring[0]
		mesh.mesh.height = ring[1]
		mesh.mesh.radial_segments = 24
		mesh.mesh.rings = 0
		mesh.mesh.material = StandardMaterial3D.new()
		mesh.mesh.material.albedo_color = ring[2]
		mesh.rotation.z = PI/2
		node.add_child(mesh)


func lamps() -> void:
	for id in ["HeadlampL","HeadlampR","TailL","TailR"]:
		var front: bool = id.begins_with("Head")
		var glow := ShotFx.sprite(.5 if front else .3,Color("ffe2b0") if front else Color("ff2a12"),(.92 if fittings else 1.6) if front else (.49 if fittings else 1.9))
		glow.position = Vector3(0,0,.05 if front else (-.008 if fittings else -.05))
		glow.hide()
		marks[id].add_child(glow)
		(heads if front else tails).append(glow)
	# One shared beam without shadows is all a phone should pay for.
	beam = SpotLight3D.new()
	beam.position = Vector3(0,1.02,2.7)
	beam.rotation = Vector3(-.055,PI,0)
	beam.spot_range = 75
	beam.spot_attenuation = .7
	beam.spot_angle = 33
	beam.light_energy = 24
	beam.light_color = Color("ffe9c8")
	beam.light_volumetric_fog_energy = .3
	beam.hide()
	add_child(beam)


func light(on: bool) -> void:
	lit = on
	beam.visible = on
	if fittings:
		fittings.head(on)
	for glow in heads:
		glow.visible = on


func snap() -> void:
	shut()
	before = car.global_transform
	now = before
	global_transform = now


func advance() -> void:
	before = now
	now = car.global_transform
	if before.origin.distance_to(now.origin)>3:
		before = now


func tick(delta: float) -> void:
	if not is_inside_tree():
		return
	# Wheels and shell show the same instant, even on a 144 Hz display.
	var alpha := Engine.get_physics_interpolation_fraction()
	global_transform = before.interpolate_with(now,alpha)
	for i in wheels.size():
		var wheel: TruckWheel = car.wheels[i]
		var spin := lerp_angle(wheel.previous.x,wheel.spin,alpha)
		var steer := lerpf(wheel.previous.y,wheel.steer,alpha)
		var lift := lerpf(wheel.previous.z,wheel.lift,alpha)
		wheels[i].position.y = wheel.hub.y+clampf(lift,-.13,.24)
		wheels[i].basis = Basis(Vector3.UP,steer)*Basis(Vector3.RIGHT,spin)
	if helm:
		helm.basis = helm_rest*Basis(Vector3.BACK,-car.steer*5)
	if door:
		draw_door(delta)
	if courier:
		courier.tick(self,delta)
	var level := 2 if car.driving and (car.braking or car.hand) else int(lit)
	if level!=afterglow:
		afterglow = level
		if fittings:
			fittings.tail(level)
		for glow in tails:
			glow.visible = level>0
			glow.scale = Vector3.ONE*(1.0 if level==2 else .56)


# Turn a ground-fixed point near the truck into the drawn pose.
func muzzle(node: Node3D, reach: float) -> Vector3:
	return car.global_transform*(global_transform.affine_inverse()*(node.global_transform*Vector3(0,0,reach)))


func shut() -> void:
	if door:
		door.rotation.y = 0.
		door = null
	phase = 1.


func handle(where: Vector3, leaving: bool) -> void:
	shut()
	if not fittings or car.mounts.chassis_armor or car.hp<=0 or absf(car.pace())>3:
		return
	var local: Vector3 = car.to_local(where)
	if absf(local.x)<.97 or absf(local.z)>1.35:
		return
	var side := signf(local.x)
	var panel := part("DoorL" if side>0 else "DoorR")
	if not panel:
		return
	# A post or a person at the hinge limits its travel. The established
	# shell collision stays in force while the driver takes a step.
	var travel := .30 if leaving else .59
	var test := PhysicsShapeQueryParameters3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(.11,1.24,.90)
	test.shape = slab
	test.exclude = [car.get_rid(),car.game.player.get_rid()]
	test.transform = car.global_transform*Transform3D(Basis.IDENTITY,Vector3(side*1.05,1.31,.43))
	test.motion = car.global_basis.x*(side*travel)
	var space: PhysicsDirectSpaceState3D = car.get_world_3d().direct_space_state
	if space.intersect_shape(test,1):
		return
	var available: float = travel*space.cast_motion(test)[0]-.025
	if available<.06:
		return
	door = panel
	phase = .40 if leaving else 0.
	stroke = -side*asin(available/.96)
	draw_door(0.)


func draw_door(delta: float) -> void:
	phase = minf(1.,phase+delta/.58)
	var amount := smoothstep(0,.36,phase)-smoothstep(.46,.96,phase)
	door.rotation.y = stroke*amount
	if phase>=1:
		shut()
