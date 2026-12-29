class_name VfxParts
extends RefCounted

# Builders for pooled effect nodes, shared by weapons and vehicles.
const GONE := Transform3D(Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO),Vector3.DOWN*500)
static var soft: GradientTexture2D
static var pit: ImageTexture


# Soft round texture shared by every cloud.
static func haze() -> GradientTexture2D:
	if not soft:
		soft = GradientTexture2D.new()
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(.5,.5)
		soft.fill_to = Vector2(1,.5)
		soft.width = 64
		soft.height = 64
		soft.gradient = Gradient.new()
		soft.gradient.offsets = PackedFloat32Array([0,.4,1])
		soft.gradient.colors = PackedColorArray([Color(1,1,1,.85),Color(1,1,1,.34),Color(1,1,1,0)])
	return soft


# A drifting cloud. Colour and speed are set by whoever fires it.
static func puff(parent: Node, amount: int, life: float, small: float, large: float) -> CPUParticles3D:
	var node := CPUParticles3D.new()
	var quad := QuadMesh.new()
	var paint := StandardMaterial3D.new()
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.albedo_texture = haze()
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.proximity_fade_enabled = true
	paint.proximity_fade_distance = .25
	paint.roughness = 1
	quad.material = paint
	node.mesh = quad
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.amount = amount
	node.lifetime = life
	node.emitting = false
	node.local_coords = false
	node.direction = Vector3.UP
	node.spread = 34
	node.gravity = Vector3(.15,.25,.1)
	node.damping_min = 1.5
	node.damping_max = 3
	node.angle_max = 360
	node.scale_amount_min = .75
	node.scale_amount_curve = Curve.new()
	node.scale_amount_curve.max_value = maxf(1,large)
	node.scale_amount_curve.add_point(Vector2(0,small))
	node.scale_amount_curve.add_point(Vector2(1,large))
	node.color_ramp = Gradient.new()
	node.color_ramp.offsets = PackedFloat32Array([0,.08,1])
	node.color_ramp.colors = PackedColorArray([Color(1,1,1,.4),Color.WHITE,Color(1,1,1,0)])
	parent.add_child(node)
	return node


static func grit(parent: Node, amount: int, size: Vector3, hot: bool) -> CPUParticles3D:
	var node := CPUParticles3D.new()
	var grain := BoxMesh.new()
	grain.size = size
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = .95
	if hot:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = Color(4,2.3,.9)
	grain.material = paint
	node.mesh = grain
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.amount = amount
	node.lifetime = .3 if hot else .55
	node.one_shot = true
	node.explosiveness = 1
	node.emitting = false
	node.local_coords = false
	node.spread = 55 if hot else 38
	node.initial_velocity_min = 2 if hot else 1.2
	node.initial_velocity_max = 7.5 if hot else 4
	node.particle_flag_align_y = hot
	node.scale_amount_min = .4
	node.scale_amount_curve = Curve.new()
	node.scale_amount_curve.add_point(Vector2(0,1))
	node.scale_amount_curve.add_point(Vector2(1,.1 if hot else .7))
	parent.add_child(node)
	return node


# One draw call for every hole. The oldest is overwritten.
static func holes(count: int) -> MultiMeshInstance3D:
	if not pit:
		var dice := RandomNumberGenerator.new()
		dice.seed = 77
		var rim := []
		for i in 24:
			rim.append(dice.randf_range(.5,1))
		var image := Image.create(64,64,false,Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var at := Vector2(x-31.5,y-31.5)/31.5
				var turn := fposmod(at.angle()/TAU,1.0)*24
				var edge: float = lerpf(rim[int(turn)%24],rim[(int(turn)+1)%24],fposmod(turn,1.0))
				var far := at.length()
				var core := 1-smoothstep(.2,.32,far)
				var chip := 1-smoothstep(edge*.62,edge*.86,far)
				var shade := lerpf(2.6,.35,core)
				image.set_pixel(x,y,Color(shade*.38,shade*.38,shade*.38,maxf(core,chip*.72)))
		image.generate_mipmaps()
		pit = ImageTexture.create_from_image(image)
	var node := MultiMeshInstance3D.new()
	var quad := QuadMesh.new()
	var paint := StandardMaterial3D.new()
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.albedo_color = Color(2.6,2.6,2.6)
	paint.albedo_texture = pit
	paint.roughness = .95
	quad.material = paint
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = quad
	node.multimesh.instance_count = count
	node.multimesh.visible_instance_count = 0
	node.custom_aabb = AABB(Vector3.ONE*-30000,Vector3.ONE*60000)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


# Spent cases, also one draw call for the lot.
static func brass(count: int) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = .0048
	tube.bottom_radius = .0055
	tube.height = .024
	tube.radial_segments = 8
	tube.rings = 1
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("c39343")
	paint.metallic = .8
	paint.roughness = .32
	tube.material = paint
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = tube
	node.multimesh.instance_count = count
	for i in count:
		node.multimesh.set_instance_transform(i,GONE)
	node.custom_aabb = AABB(Vector3.ONE*-30000,Vector3.ONE*60000)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
