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
var lit := false
var before := Transform3D.IDENTITY
var now := Transform3D.IDENTITY
var source_wheels: Array[Dictionary] = []


func setup(vehicle) -> void:
	car = vehicle
	name = "Chassis"
	top_level = true
	car.add_child(self)
	if not car.measured_fit.is_empty() and car.measured_fit.scope=="full":
		setup_measured()
		return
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
	lamps()
	snap()


# Actual existing original model and its original wheels, never clone a
# stock hub for an owner variant. Full measured profile was reviewed before
# construction; chassis-only evidence cannot reach this path.
func setup_measured() -> void:
	var fit: Dictionary=car.measured_fit
	model=fit.model
	model.transform=fit.alignment*model.transform
	add_child(model)
	for row in fit.wheels:
		source_wheels.append(row)
	for id: String in MARKS:
		if fit.anchors[id]!=null:
			marks[id]=Visuals.pivot(self,id,TruckChassis.vector(fit.anchors[id]))
	marks.Armor=Visuals.pivot(self,"Armor",TruckChassis.vector(fit.anchors.Armor))
	var roof_at:=TruckChassis.vector(fit.anchors.RoofGun)
	roof=Visuals.pivot(self,"RoofGun",roof_at)
	pitch=Visuals.pivot(roof,"GunPitch",TruckChassis.vector(fit.anchors.GunPitch)-roof_at)
	# The existing VehicleBay owns its own current authored accessory
	# visuals. Original source body geometry is not a stock gun component.
	gun_parts=[]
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
		if not marks.has(id):
			continue
		var front: bool = id.begins_with("Head")
		var glow := ShotFx.sprite(.5 if front else .3,Color("ffe2b0") if front else Color("ff2a12"),1.6 if front else 1.9)
		glow.position = Vector3(0,0,.05 if front else -.05)
		glow.hide()
		marks[id].add_child(glow)
		(heads if front else tails).append(glow)
	if not source_wheels.is_empty() and not (marks.has("HeadlampL") and marks.has("HeadlampR")):
		return # No invented beam position for an unresolved original source.
	# One shared beam without shadows is all a phone should pay for.
	beam = SpotLight3D.new()
	beam.position = (marks.HeadlampL.position+marks.HeadlampR.position)*.5 if not source_wheels.is_empty() else Vector3(0,1.02,2.7)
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
	lit = on and (is_instance_valid(beam) or not heads.is_empty())
	if is_instance_valid(beam):
		beam.visible = lit
	for glow in heads:
		glow.visible = lit


func snap() -> void:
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
	global_transform = before.interpolate_with(now,Engine.get_physics_interpolation_fraction())
	var ease := 1-exp(-delta*24)
	if source_wheels.is_empty():
		for i in wheels.size():
			var wheel: TruckWheel = car.wheels[i]
			wheels[i].position.y = lerpf(wheels[i].position.y,wheel.hub.y+clampf(wheel.lift,-.13,.24),ease)
			wheels[i].basis = Basis(Vector3.UP,wheel.steer)*Basis(Vector3.RIGHT,wheel.spin)
	else:
		for i in source_wheels.size():
			var wheel: TruckWheel=car.wheels[i]
			var row: Dictionary=source_wheels[i]
			var part: Node3D=row.art
			var rest: Transform3D=row.rest
			var old: Transform3D=global_transform.affine_inverse()*part.global_transform
			var origin:=rest.origin
			origin.y=lerpf(old.origin.y,wheel.hub.y+clampf(wheel.lift,-.13,.24),ease)
			# Same proven virtual +X rolling axis and Y steering; true
			# measured original wheel rest basis/parent chain retained.
			part.global_transform=global_transform*Transform3D(Basis(Vector3.UP,wheel.steer)*Basis(Vector3.RIGHT,wheel.spin)*rest.basis,origin)
	if helm:
		helm.basis = helm_rest*Basis(Vector3.BACK,-car.steer*5)
	for glow in tails:
		glow.visible = car.driving and (car.braking or car.hand)


# Turn a ground-fixed point near the truck into the drawn pose.
func muzzle(node: Node3D, reach: float) -> Vector3:
	return car.global_transform*(global_transform.affine_inverse()*(node.global_transform*Vector3(0,0,reach)))
