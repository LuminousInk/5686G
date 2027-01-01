class_name ShotFx
extends Node3D

# Show the accepted shot at once. Only WeaponVfxPool knows whether it
# actually hit a surface, and when a travelling round arrives.
const BEAM := .13
const FLARE := .09
static var star: GradientTexture2D
static var spray: ImageTexture
var ribbon := MeshInstance3D.new()
var paint := ShaderMaterial.new()
var flare: MeshInstance3D
var flash: OmniLight3D
var beam_left := 0.0
var flare_left := 0.0


func _init() -> void:
	name = "ShotFx"
	var quad := QuadMesh.new()
	paint.shader = preload("res://gameplay/beam.gdshader")
	quad.material = paint
	ribbon.mesh = quad
	ribbon.extra_cull_margin = 200
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ribbon)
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


# Fit a fresh flare and light to the weapon that was just drawn.
func arm(muzzle: Node3D, color: Color) -> void:
	flare = sprite(.3,color,3.4)
	flare.hide()
	muzzle.add_child(flare)
	flash = OmniLight3D.new()
	flash.light_color = color
	flash.omni_range = 3.5
	flash.light_energy = 0
	flash.position.z = -.12
	muzzle.add_child(flash)
	flare_left = 0


func fire(from: Vector3, finish: Vector3, laser: bool) -> void:
	var reduced := VfxParts.reduced_motion()
	flare_left = 0 if reduced else FLARE
	flare.rotation.z = randf()*TAU
	flash.light_energy = 0 if reduced else 1.6
	beam_left = 0
	if laser and from.distance_to(finish)>.05:
		paint.set_shader_parameter("from",from)
		paint.set_shader_parameter("finish",finish)
		ribbon.global_position = Vector3.ZERO
		beam_left = BEAM
	tick(0)


func clear() -> void:
	beam_left = 0
	flare_left = 0
	if flash:
		flash.light_energy = 0
	tick(0)


func tick(delta: float) -> void:
	beam_left = maxf(0,beam_left-delta)
	flare_left = maxf(0,flare_left-delta)
	ribbon.visible = beam_left>0
	paint.set_shader_parameter("fade",beam_left/BEAM)
	if flare:
		flare.visible = flare_left>0
		flare.scale = Vector3.ONE*maxf(.01,flare_left/FLARE)
		flash.light_energy = move_toward(flash.light_energy,0,delta*22)
