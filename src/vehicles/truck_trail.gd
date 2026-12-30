class_name TruckTrail
extends Node3D

# Dust by surface, skid marks, and a puff from the exhaust.
const TINT := {"dirt":Color("cfa67a"),"yard":Color("ccb490"),"pavement":Color("b9b4ab"),"metal":Color("b9b4ab")}
static var soft: GradientTexture2D
var car
var clouds := []
var smoke: CPUParticles3D
var marks := TruckMarks.new()


func setup(vehicle) -> void:
	car = vehicle
	name = "Trail"
	top_level = true
	car.add_child(self)
	var few: bool = Picture.simple()
	for i in 2:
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
	var weather = car.game.get_node_or_null("Afterstorm") if car.driving else null
	for i in 2:
		var wheel: TruckWheel = car.wheels[i+2]
		var node: CPUParticles3D = clouds[i]
		var loose: float = car.spec.surfaces[wheel.surface].loose
		var thick := clampf(speed/19,0,1)*loose+clampf((wheel.slip-1.5)/7,0,1)*(.35+loose)
		var wet: float = weather.moisture_at(wheel.point) if weather and wheel.grounded else 0.
		var spray := clampf(speed*.068,0.,1.)*wet
		thick = thick*(1.-wet)+spray*.74
		node.emitting = wheel.grounded and thick>.07 and not car.freeze
		if node.emitting:
			node.global_position = wheel.point+Vector3.UP*.12
			var shade: Color = TINT[wheel.surface].lerp(Color("acbac3"),wet)
			node.color = Color(shade,clampf(thick*(.7-.34*wet),.06,.6))
			node.gravity = Vector3(.4,.25-wet*3.6,.2)
			node.direction = (Vector3.UP-wheel.forward*spray*signf(car.pace())).normalized()
			node.initial_velocity_min = .5+thick
			node.initial_velocity_max = 1.4+thick*2.2
	var engine: TruckEngine = car.engine
	smoke.emitting = car.running and (engine.load>.55 and engine.rpm<3000 or speed<2)
	if smoke.emitting:
		smoke.global_position = car.body.marks.Exhaust.global_position
		smoke.color.a = .1+.32*engine.load
		smoke.initial_velocity_max = .5+engine.load*1.4
	for i in 4:
		marks.skid(i,car.wheels[i])
	marks.flush()
