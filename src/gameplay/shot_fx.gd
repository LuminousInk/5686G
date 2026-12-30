class_name ShotFx
extends Node3D

# Light left by one accepted shot: a beam in the world lens, a flare on the muzzle and a hit burst.
const BEAM := .096
const FLARE := .076
const BURST := .2
static var star: GradientTexture2D
static var spray: ImageTexture
var ribbon := MeshInstance3D.new()
var paint := ShaderMaterial.new()
var bounce := OmniLight3D.new()
var burst: MeshInstance3D
var chips := CPUParticles3D.new()
var flare: MeshInstance3D
var emitter: Node3D
var project: Callable
var endpoint: Vector3
var pulsed := false
var tint: Color
var flash: OmniLight3D
var beam_left := 0.0
var flare_left := 0.0
var burst_left := 0.0


func _init() -> void:
	name = "ShotFx"
	var quad := QuadMesh.new()
	paint.shader = preload("res://gameplay/beam.gdshader")
	quad.material = paint
	ribbon.mesh = quad
	ribbon.extra_cull_margin = 200
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ribbon)
	bounce.omni_range = 4
	bounce.light_bake_mode = Light3D.BAKE_DISABLED
	add_child(bounce)
	burst = sprite(.3,Color("ff7a3c"),2.4,true)
	add_child(burst)
	var grain := BoxMesh.new()
	grain.size = Vector3(.005,.07,.005)
	grain.material = Viewmodel.light_paint(Color("ffb060"),3)
	chips.mesh = grain
	chips.amount = 18
	chips.lifetime = .38
	chips.one_shot = true
	chips.explosiveness = 1
	chips.emitting = false
	chips.direction = Vector3.UP
	chips.spread = 62
	chips.initial_velocity_min = 1.6
	chips.initial_velocity_max = 5
	chips.particle_flag_align_y = true
	chips.scale_amount_curve = Curve.new()
	chips.scale_amount_curve.add_point(Vector2(0,1))
	chips.scale_amount_curve.add_point(Vector2(1,0))
	add_child(chips)
	clear()


# A soft disc turned to the eye, so it can never drift off its point.
static func sprite(wide: float, color: Color, energy: float, torn := false) -> MeshInstance3D:
	if not star:
		star = GradientTexture2D.new()
		star.fill = GradientTexture2D.FILL_RADIAL
		star.fill_from = Vector2(.5,.5)
		star.fill_to = Vector2(1,.5)
		star.width = 128
		star.height = 128
		star.gradient = Gradient.new()
		star.gradient.offsets = PackedFloat32Array([0,.12,.34,1])
		star.gradient.colors = PackedColorArray([Color.WHITE,Color(1,.9,.8,.9),Color(1,.5,.3,.22),Color(1,.2,.1,0)])
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*wide
	var glow := Viewmodel.light_paint(color,energy,.99)
	glow.albedo_texture = splash() if torn else star
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.billboard_keep_scale = true
	quad.material = glow
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


# A ragged burst: hot core, uneven rays and no edge to read as a ball.
static func splash() -> ImageTexture:
	if not spray:
		var dice := RandomNumberGenerator.new()
		dice.seed = 90
		var rays := []
		for i in 26:
			rays.append([dice.randf()*TAU,dice.randf_range(.35,1),dice.randf_range(.03,.10)])
		var image := Image.create(128,128,false,Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var at := Vector2(x-63.5,y-63.5)/63.5
				var far := at.length()
				var heat := exp(-far*9.5)*1.3
				for ray in rays:
					heat += exp(-pow(angle_difference(at.angle(),ray[0])/ray[2],2))*maxf(0,1-far/ray[1])*.34*smoothstep(0,.12,far)
				heat *= 1-smoothstep(.7,1,far)
				image.set_pixel(x,y,Color(minf(1,heat*1.6),minf(1,heat*heat*1.3+heat*.3),minf(1,heat*heat*.8),clampf(heat,0,1)))
		image.generate_mipmaps()
		spray = ImageTexture.create_from_image(image)
	return spray


# The muzzle has its own projection in first person. Both ends of the
# luminous core and the jet must be evaluated after recoil, on that frame.
func arm(muzzle: Node3D, color: Color, to_world := Callable()) -> void:
	emitter = muzzle
	project = to_world
	tint = color
	flare = preload("res://afterstorm/ordnance/plume.gd").new()
	muzzle.add_child(flare)
	flash = OmniLight3D.new()
	flash.light_color = color.lerp(Color("ffe4c6"),.31)
	flash.omni_range = 3.5
	flash.light_size = .057
	flash.light_bake_mode = Light3D.BAKE_DISABLED
	flash.light_energy = 0
	flash.position.z = -.075 if project.is_valid() else .075
	muzzle.add_child(flash)
	bounce.light_color = color
	bounce.light_size = .115
	clear()


func fire(from: Vector3, finish: Vector3, laser: bool, contact := true) -> void:
	endpoint = finish
	pulsed = false
	flare_left = FLARE
	flare.ignite(from,from.direction_to(finish),tint,1. if laser else 1.71,laser)
	burst_left = BURST if contact else 0.
	if contact:
		burst.global_position = finish
		bounce.global_position = finish+finish.direction_to(from)*.16
		if not laser:
			chips.global_position = finish
			chips.direction = finish.direction_to(from)
			chips.restart()
	if laser and from.distance_squared_to(finish)>.0025:
		paint.set_shader_parameter("from",from)
		paint.set_shader_parameter("finish",finish)
		ribbon.global_position = Vector3.ZERO
		beam_left = BEAM


func clear() -> void:
	beam_left = 0
	flare_left = 0
	burst_left = 0
	pulsed = false
	bounce.light_energy = 0
	ribbon.hide()
	burst.hide()
	chips.emitting = false
	if is_instance_valid(flare):
		flare.hide()
		flash.light_energy = 0


func tick(delta: float) -> void:
	if beam_left+flare_left+burst_left<=0.:
		return
	# Keep one sample at low frame rates. A 100 ms hitch cannot swallow
	# the whole impulse. On the following frame, resume normal decay.
	var dt := delta if pulsed else minf(delta,.009)
	pulsed = true
	beam_left = maxf(0,beam_left-dt)
	flare_left = maxf(0,flare_left-dt)
	burst_left = maxf(0,burst_left-dt)
	ribbon.visible = beam_left>0
	var hot := burst_left/BURST
	burst.visible = hot>0
	burst.scale = Vector3.ONE*maxf(.01,1.14*sqrt(hot))
	bounce.light_energy = 2.9*hot*hot
	if not is_instance_valid(flare):
		return
	var burning := flare_left/FLARE
	flare.after(1.-burning)
	flash.light_energy = burning*burning*2.2
	if not (ribbon.visible or burning>0.):
		return
	var tip := emitter.global_position
	if project.is_valid():
		tip = project.call(tip)
	var axis := tip.direction_to(endpoint)
	flare.global_position = tip+axis*.077
	if ribbon.visible:
		paint.set_shader_parameter("from",tip)
		paint.set_shader_parameter("fade",beam_left/BEAM)
