class_name Picture
extends RefCounted

# Graphics levels for shared builds, on the desktop and the phone renderer.
static var ambient := -1.0


# The phone renderer has no bounced light, screen reflections or volumetric dust.
static func simple() -> bool:
	return RenderingServer.get_current_rendering_method()!="forward_plus"


static func sky_detail(game) -> int:
	if simple():
		return 0
	if is_instance_valid(game.front):
		return game.front.level
	# World rendering does not require the campaign settings class until this fallback.
	var settings = load("res://ui/game_settings.gd")
	return int(settings.value("quality"))


# Forward+ implements viewport debanding as a final-color dither. Keep the
# low tier unchanged and leave Mobile/Compatibility renderer state alone.
static func apply_debanding(view: Viewport, level: int) -> void:
	if not simple():
		view.use_debanding = level>=1


static func apply(game, level: int) -> void:
	var env: Environment = game.get_parent().lighting.env
	var view: Viewport = game.get_viewport()
	apply_debanding(view,level)
	# Free travel can change quality while the story clock is stopped.
	var dome: MeshInstance3D = game.get_node("YardSet").dome
	if dome and dome.mesh and dome.mesh.material is ShaderMaterial:
		dome.mesh.material.set_shader_parameter("low_detail",simple() or level==0)
	if simple():
		apply_simple(env,view,level)
		lighten(game,view,level)
		keep_hour(game,env)
		return
	env.volumetric_fog_enabled = level==2
	env.ssr_enabled = level==2
	env.ssao_enabled = level>=1
	# The photographed yard is lit by its own sky and bakes. Bounced light on top would wash it out a second time.
	var kept: bool = game.get_parent().lighting.hybrid.scanned
	env.sdfgi_enabled = level>=1 and not kept
	if not kept:
		# Without bounced light the open sky would flood every shadow and the held weapon with blue.
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if level>=1 else Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("c9ae90")
	if level==0 and not kept:
		env.ambient_light_energy = .32
	elif ambient>=0:
		env.ambient_light_energy = ambient
	keep_hour(game,env)
	var sun: DirectionalLight3D = game.get_parent().lighting.sun
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level==0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = .32 if level==0 else .13
	sun.directional_shadow_max_distance = [36.,52.,64.][level]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if level>=1 else Environment.REFLECTION_SOURCE_DISABLED
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if level<2 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = [.67,.8,1.0][level]
	RenderingServer.directional_shadow_atlas_set_size([1024,2048,4096][level],true)


# The quality controls select a daytime fill. Preserve the hour when the
# player (or the automatic frame-rate check) changes level after dark.
static func keep_hour(game, env: Environment) -> void:
	var hours = game.director.hours
	hours.ambient = env.ambient_light_energy
	env.ambient_light_energy = hours.ambient*hours.filled


static func apply_simple(env: Environment, view: Viewport, level: int) -> void:
	env.volumetric_fog_enabled = false
	env.ssr_enabled = false
	env.ssao_enabled = false
	env.sdfgi_enabled = false
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9ae90")
	env.ambient_light_energy = .55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if level==2 else Environment.REFLECTION_SOURCE_DISABLED
	view.use_taa = false
	view.msaa_3d = [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][level]
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	fit_simple_scale(view,level)
	RenderingServer.directional_shadow_atlas_set_size([1024,2048,3072][level],true)
	Engine.max_fps = 60


# The 3D target follows the actual viewport height, including rotation and
# fullscreen changes. Leave a temporarily zero-height viewport unchanged.
# This must not reapply lighting, quality, audio or gameplay on resize.
static func fit_simple_scale(view: Viewport, level: int) -> void:
	var height := view.get_visible_rect().size.y
	if height<=0.:
		return
	var scale := clampf([540.0,720.0,1000.0][level]/height,.35,1.)
	if not is_equal_approx(view.scaling_3d_scale,scale):
		view.scaling_3d_scale = scale


# Phones cannot draw the yard once per shadow split. One short split, near casters only, coarser distant shapes.
static func lighten(game, view: Viewport, level: int) -> void:
	var zone: Node3D = game.get_parent()
	view.mesh_lod_threshold = [6.0,3.0,1.5][level]
	var sun: DirectionalLight3D = zone.lighting.sun
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if level<2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = .32
	sun.directional_shadow_max_distance = [24.0,34.0,48.0][level]
	zone.lighting.lamp.shadow_enabled = false
	for part: GeometryInstance3D in zone.find_children("*","GeometryInstance3D",true,false):
		if part.name in [&"Sage",&"Bunchgrass",&"MesaWalls"] or (part.global_position.length()>34 and zone.get_node("Game/YardSet").is_ancestor_of(part)):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# Pain reddens the edge of the view: four smooth bands that meet on the diagonals.
static func rim(on: Control, pain: float) -> void:
	var size := on.size
	var deep := size.y*.2
	var outer := [Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)]
	var inner := [Vector2(deep,deep),Vector2(size.x-deep,deep),size-Vector2(deep,deep),Vector2(deep,size.y-deep)]
	var red := Color(.55,.03,.01,pain*.5)
	var clear := Color(.55,.03,.01,0)
	for i in 4:
		var j := (i+1)%4
		on.draw_polygon(PackedVector2Array([outer[i],outer[j],inner[j],inner[i]]),PackedColorArray([red,red,clear,clear]))
