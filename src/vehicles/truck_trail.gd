class_name TruckTrail
extends Node3D

# Dust by surface, skid marks, and a puff from the exhaust.
const TINT := {"dirt":Color("cfa67a"),"yard":Color("ccb490"),"pavement":Color("b9b4ab"),"metal":Color("b9b4ab")}
static var soft: GradientTexture2D
var car
var clouds := []
var smoke: CPUParticles3D
var marks := TruckMarks.new()
var dust_indices: Array[int]=[2,3]


func setup(vehicle) -> void:
	car = vehicle
	name = "Trail"
	top_level = true
	car.add_child(self)
	if not car.measured_fit.is_empty():
		dust_indices.clear()
		for i in car.wheels.size():
			if absf(car.wheels[i].hub.z-float(car.spec.axles.rear))<.025:
				dust_indices.append(i)
	var few: bool = Picture.simple()
	for i in dust_indices.size():
		clouds.append(cloud(9 if few else 20,1.5,.5,2.3))
	smoke = cloud(6 if few else 10,.9,.14,.7)
	smoke.color = Color(.2,.19,.18,.3)
	marks.setup(car)
	add_child(marks)


func cloud(amount: int, life: float, small: float, large: float) -> CPUParticles3D:
	if not soft:
		soft = GradientTexture2D.new()
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(.5,.5)
		soft.fill_to = Vector2(1,.5)
		soft.width = 64
		soft.height = 64
		soft.gradient = Gradient.new()
		soft.gradient.offsets = PackedFloat32Array([0,.45,1])
		soft.gradient.colors = PackedColorArray([Color(1,1,1,.8),Color(1,1,1,.32),Color(1,1,1,0)])
	var node := CPUParticles3D.new()
	var quad := QuadMesh.new()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.albedo_texture = soft
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad.material = paint
	node.mesh = quad
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.amount = amount
	node.lifetime = life
	node.emitting = false
	node.local_coords = false
	node.direction = Vector3.UP
	node.spread = 50
	node.gravity = Vector3(.4,.25,.2)
	node.damping_min = 1
	node.damping_max = 2
	node.angle_max = 360
	node.scale_amount_curve = Curve.new()
	node.scale_amount_curve.max_value = large
	node.scale_amount_curve.add_point(Vector2(0,small))
	node.scale_amount_curve.add_point(Vector2(1,large))
	node.color_ramp = Gradient.new()
	node.color_ramp.offsets = PackedFloat32Array([0,.12,1])
	node.color_ramp.colors = PackedColorArray([Color(1,1,1,0),Color.WHITE,Color(1,1,1,0)])
	add_child(node)
	return node


func tick() -> void:
	var speed: float = absf(car.pace())
	for i in dust_indices.size():
		var wheel: TruckWheel = car.wheels[dust_indices[i]]
		var node: CPUParticles3D = clouds[i]
		var loose: float = car.spec.surfaces[wheel.surface].loose
		var thick := clampf(speed/19,0,1)*loose+clampf((wheel.slip-1.5)/7,0,1)*(.35+loose)
		node.emitting = wheel.grounded and thick>.07 and not car.freeze
		if node.emitting:
			node.global_position = wheel.point+Vector3.UP*.12
			node.color = Color(TINT[wheel.surface],clampf(thick*.7,.06,.6))
			node.initial_velocity_min = .5+thick
			node.initial_velocity_max = 1.4+thick*2.2
	var engine: TruckEngine = car.engine
	smoke.emitting = car.body.marks.has("Exhaust") and car.running and (engine.load>.55 and engine.rpm<3000 or speed<2)
	if smoke.emitting:
		smoke.global_position = car.body.marks.Exhaust.global_position
		smoke.color.a = .1+.32*engine.load
		smoke.initial_velocity_max = .5+engine.load*1.4
	for i in (4 if car.measured_fit.is_empty() else car.wheels.size()):
		marks.skid(i,car.wheels[i])
	marks.flush()
