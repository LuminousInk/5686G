extends Node3D
# Visual-only adaptation of historical Afterstorm Skyline (73a0bcf).
# Keep current world, current Hours, current Weather, current night lamps,
# current collision, materials and campaign. No Experience/DryLine instance.
const ROOT := "res://afterstorm/landscape/"
const HDR := ROOT+"maps/evening_road_01_puresky_2k.hdr"
const SHELF := ROOT+"shelf.gdshader"
const RADIANCE := ROOT+"radiance.gdshader"
const ATMOSPHERE := ROOT+"atmosphere.gdshaderinc"
const PINS := {
	"res://afterstorm/landscape/maps/evening_road_01_puresky_2k.hdr":"c120097c261e61264363f9c85daa07fd362ca35e007a2fc121ff293fa2316552",
	"res://afterstorm/landscape/shelf.gdshader":"86d215af79bdead0deab63c20b715b79df7b0bc0726f88e6b9c310a5d939f9b2",
	"res://afterstorm/landscape/radiance.gdshader":"74d9a6629988b78f259838a32a6ac5027e4805daf07aa14d3390e3862089bb92",
	"res://afterstorm/landscape/atmosphere.gdshaderinc":"bb16f7e55f2f437b595fca577bc9f2e765f0af791c45e69ba2eab7f84d4bdacc"
}
const ENV_KEYS := ["sky","ambient_light_color","ambient_light_sky_contribution","ambient_light_energy","fog_density","fog_light_color","fog_light_energy","fog_sky_affect","volumetric_fog_density","volumetric_fog_anisotropy","volumetric_fog_albedo","background_energy_multiplier"]
const SUN_KEYS := ["light_color","light_energy","light_volumetric_fog_energy"]
const EXPOSURE_KEYS := ["auto_exposure_min_exposure_value","auto_exposure_scale"]
# These are historical visual advection constants, not gameplay wind.
const CLEAR_CLOUD := .08
const CLEAR_DRIFT := Vector2(1.3,2.5)
const WIND_SCALE := 14.230249
var game
var rig
var selected := false
var applied := false
var full := false
var source_energy := 1.
var sky: Sky
var radiance: ShaderMaterial
var cloud_layer: ShaderMaterial
var dome: MeshInstance3D
var air_mass := Vector2.ZERO
var reflected_band := -1
var last_sun := Vector3.INF
var saved_env := {}
var saved_sun := {}
var saved_exposure := {}
var saved_dust := {}
static var full_available := -1


# Headless is explicitly logical validation only, never HDR proof.
static func full_render() -> bool:
	return DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus"


# Forward+ requires the real recovered visual dependencies. In Compatibility
# and Mobile, the source-authentic scalar colour/fog treatment remains usable
# without claiming HDR, volumetric effects or visual equivalence.
static func available() -> bool:
	if not full_render():return true
	if full_available<0:full_available=1 if verify_sources() else 0
	return full_available==1


static func verify_sources() -> bool:
	for path: String in PINS:
		if OS.has_feature("editor") and (not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=PINS[path]):
			return false
		if FileAccess.file_exists(path) and FileAccess.get_sha256(path)!=PINS[path]:
			return false
	return ResourceLoader.exists(HDR,"Texture2D") and ResourceLoader.exists(SHELF,"Shader") and ResourceLoader.exists(RADIANCE,"Shader") and ResourceLoader.exists(ATMOSPHERE,"ShaderInclude")


static func status_label() -> String:
	if full_render():
		return "Hyperrealism - historical HDR yard" if available() else "Hyperrealism - original sky unavailable"
	if DisplayServer.get_name()=="headless":return "Hyperrealism - headless colour-only validation"
	var renderer:=RenderingServer.get_current_rendering_method()
	return "Hyperrealism - Compatibility colour-only" if renderer=="gl_compatibility" else "Hyperrealism - Mobile colour-only"


func setup(session) -> bool:
	if game!=null or not is_inside_tree() or get_parent()!=session:
		return false
	if not is_instance_valid(session) or not is_instance_valid(session.storm) or not session.director or not session.director.hours or not session.corridor or not session.get_node_or_null("YardSet"):
		return false
	game=session
	rig=game.get_parent().lighting
	if rig==null or not is_instance_valid(rig.env) or not is_instance_valid(rig.sun) or not is_instance_valid(rig.exposure):
		game=null
		return false
	var authored: Dictionary=game.data("zones/roundhouse_greybox")
	if not authored.has("sun") or not authored.sun.has("energy"):
		game=null
		return false
	source_energy=float(authored.sun.energy)
	if not is_finite(source_energy) or source_energy<=0.:
		game=null
		return false
	name="HyperrealismPreset"
	process_priority=6 # after ordinary Hours, but never writes during Weather.
	game.director.hours.watch_hour_set.connect(refresh.bind(0.))
	set_process(false)
	return true


func profile_status() -> String:
	return status_label() if selected else "Claude"


# Ongoing legacy visible-dome ownership is gated by existing YardSet and
# NightYard._process. Their mesh resources and actual clock/lamps are never
# changed or removed. A separate active corridor Sky3D is always authoritative.
func wants_own_yard_sky() -> bool:
	return selected and full and applied and game!=null and rig.mode==0 and game.corridor.daylight==null


func in_weather() -> bool:
	return game!=null and is_instance_valid(game.storm) and game.storm.phase!=Weather.Phase.CALM


func set_selected(value: bool) -> bool:
	if not is_instance_valid(game) or in_weather():return false
	if value==selected:return true
	if value:
		if not available():return false
		full=full_render()
		if full and not verify_sources():
			full_available=0
			return false
		if full and not build_sky():return false
		selected=true
		applied=false
		air_mass=Vector2.ZERO
		reflected_band=-1
		last_sun=Vector3.INF
		# A saved title choice arrives inside Session._ready, before Front
		# sets the graphics level and the host sets its camera exposure.
		if is_instance_valid(game.front) or is_instance_valid(game.shell):
			activate()
		else:
			activate.call_deferred()
		return true
	selected=false
	set_process(false)
	restore_snapshot()
	release_sky()
	applied=false
	full=false
	sync_legacy_visibility()
	return true


func activate() -> void:
	if not selected or not is_instance_valid(game) or not is_inside_tree():return
	game.director.hours.remember_day()
	snapshot()
	refresh(0.)
	set_process(true)
	sync_legacy_visibility()


func snapshot() -> void:
	saved_env.clear()
	saved_sun.clear()
	saved_exposure.clear()
	saved_dust.clear()
	for key: String in ENV_KEYS:saved_env[key]=rig.env.get(key)
	for key: String in SUN_KEYS:saved_sun[key]=rig.sun.get(key)
	for key: String in EXPOSURE_KEYS:saved_exposure[key]=rig.exposure.get(key)
	# Only the original yard's own static FogVolume children. Do not touch
	# active Weather volumes, regional climate or other gameplay effects.
	for node in game.get_parent().find_children("*","FogVolume",false,false):
		var volume:=node as FogVolume
		if volume.material is FogMaterial:saved_dust[volume.material]=volume.material.density


func restore_snapshot() -> void:
	# The scene can be disposing independently of this visual child.
	# Restore only still-valid recipients; no dereference of freed nodes.
	if is_instance_valid(rig):
		if is_instance_valid(rig.env):
			for key: String in saved_env:rig.env.set(key,saved_env[key])
		if is_instance_valid(rig.sun):
			for key: String in saved_sun:rig.sun.set(key,saved_sun[key])
		if is_instance_valid(rig.exposure):
			for key: String in saved_exposure:rig.exposure.set(key,saved_exposure[key])
	for mat in saved_dust:
		if is_instance_valid(mat):mat.density=saved_dust[mat]
	applied=false


func sync_legacy_visibility() -> void:
	if not is_instance_valid(game):return
	var yard=game.get_node_or_null("YardSet")
	if is_instance_valid(yard) and is_instance_valid(yard.dome):
		yard.dome.visible=not game.corridor.active and not wants_own_yard_sky()
	var night=game.director.hours.yard
	if is_instance_valid(night) and is_instance_valid(night.dome):
		night.dome.visible=night.amount>.12 and not wants_own_yard_sky()


func build_sky() -> bool:
	var panorama:=load(HDR) as Texture2D
	var shelf_shader:=load(SHELF) as Shader
	var radiance_shader:=load(RADIANCE) as Shader
	if panorama==null or shelf_shader==null or radiance_shader==null:
		return false
	if panorama.get_width()!=2048 or panorama.get_height()!=1024:
		return false
	var sphere:=SphereMesh.new()
	sphere.radius=300.
	sphere.height=600.
	sphere.radial_segments=32
	sphere.rings=16
	cloud_layer=ShaderMaterial.new()
	cloud_layer.shader=shelf_shader
	var water:=FastNoiseLite.new()
	water.seed=1871
	water.frequency=.027
	water.fractal_octaves=5
	water.fractal_gain=.53
	water.fractal_lacunarity=2.12
	water.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var turbulence:=water.get_seamless_image(384,384,false,false,.19,true)
	if turbulence==null or turbulence.is_empty():
		cloud_layer=null
		return false
	turbulence.generate_mipmaps()
	cloud_layer.set_shader_parameter("vapour",ImageTexture.create_from_image(turbulence))
	cloud_layer.render_priority=-100
	dome=MeshInstance3D.new()
	dome.name="HistoricalShelfCloud"
	dome.mesh=sphere
	dome.material_override=cloud_layer
	dome.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	dome.hide()
	add_child(dome)
	radiance=ShaderMaterial.new()
	radiance.shader=radiance_shader
	for shader: ShaderMaterial in [radiance,cloud_layer]:
		shader.set_shader_parameter("panorama",panorama)
		shader.set_shader_parameter("sun",rig.sun.global_basis.z)
	sky=Sky.new()
	sky.sky_material=radiance
	sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	return true


func release_sky() -> void:
	if is_instance_valid(dome):
		dome.hide()
		dome.queue_free()
	dome=null
	cloud_layer=null
	radiance=null
	sky=null
	reflected_band=-1


func bind_static() -> void:
	var env: Environment=rig.env
	env.fog_sky_affect=.035
	env.ambient_light_sky_contribution=.67
	# Exact historical host camera defaults, visual-only.
	rig.exposure.auto_exposure_min_exposure_value=3.65
	rig.exposure.auto_exposure_scale=.87
	if full:
		env.sky=sky
		env.volumetric_fog_anisotropy=.54
		env.volumetric_fog_albedo=Color("f3e9d3")
		rig.sun.light_volumetric_fog_energy=1.06
		for mat in saved_dust:
			if is_instance_valid(mat):mat.density=.0075
	applied=true


func day_value() -> float:
	return clampf(1.-game.director.hours.yard.amount,0.,1.)


# Original Skyline.light's exact clear-weather formula using current actual
# Hours day, light strength and palette. Do not invent rain or extra sky
# flash in the current dry Weather. No gameplay clock or biome modification.
func cast_clear() -> void:
	var day:=day_value()
	var hours: Hours=game.director.hours
	var power:=lerpf(.28,1.,day)
	var tint:=Color("9fbcff").lerp(Color("ffd39b"),day)
	var bounce:=lerpf(.36,1.,day)
	if hours.now.size()>7:
		power=float(hours.now[5])
		tint=hours.now[4].lerp(Color("ffd9b2"),.15*day)
		bounce=float(hours.now[7])
	var cover:=smoothstep(.12,.94,CLEAR_CLOUD)
	var strength:=bounce*(1.-.60*cover)
	var env: Environment=rig.env
	var sun: DirectionalLight3D=rig.sun
	sun.light_color=tint.lerp(Color("c3d5f4"),.76*cover)
	sun.light_energy=source_energy*power*(1.03-.96*cover)
	env.ambient_light_color=Color("b6c9e7").lerp(Color("adbfdd"),cover)
	env.ambient_light_energy=.72*strength+.48*cover*day
	env.background_energy_multiplier=.12+.88*day
	env.fog_light_color=Color("e7c99f").lerp(Color("a3b5c6"),cover)
	env.fog_light_energy=.95*strength
	env.fog_density=.00186
	if full:env.volumetric_fog_density=.00175
	# Original Skyline's dry source light formula only. Do not rebind old
	# coatings, workshop, terrain, vehicles, held art or collision geometry.


func update_sky(delta: float) -> void:
	if not full or not is_instance_valid(dome):return
	dome.visible=wants_own_yard_sky()
	if not dome.visible:return
	var day:=day_value()
	# Existing Weather's actual veil/wall and lightning remain above this
	# background. Keep historical clear shelf so there is no second visible
	# storm front or fabricated rainfall. Coarse radiance may reflect actual
	# current dry core; never alter Weather, sight or story state.
	var active:=in_weather()
	var core: float=clampf(game.storm.core(),0.,1.) if active else 0.
	var cloud:=CLEAR_CLOUD+.92*core
	var cover:=smoothstep(.12,.94,cloud)
	var band:=clampi(roundi(cover*2.),0,2)
	if band!=reflected_band:
		radiance.set_shader_parameter("cover",band*.44)
		reflected_band=band
	var flow:=CLEAR_DRIFT
	if active:flow=Weather.HEADING*clampf(game.storm.wind,0.,1.)*WIND_SCALE
	air_mass+=flow*delta
	var sun_direction: Vector3=rig.sun.global_basis.z
	if not last_sun.is_finite() or sun_direction.distance_squared_to(last_sun)>.000001:
		radiance.set_shader_parameter("sun",sun_direction)
		cloud_layer.set_shader_parameter("sun",sun_direction)
		last_sun=sun_direction
	cloud_layer.set_shader_parameter("travel",air_mass)
	cloud_layer.set_shader_parameter("event",Vector4(day,CLEAR_CLOUD,0.,0.))


func _process(delta: float) -> void:
	refresh(delta)


func refresh(delta: float) -> void:
	if not selected or not is_instance_valid(game):return
	if in_weather():
		# Weather/StormLoan owns the currently borrowed fog/sun/ambient. Never
		# compete with it, never restore its properties mid-storm.
		update_sky(delta)
		return
	if rig.mode!=0:
		if applied:restore_snapshot()
		update_sky(delta)
		return
	if not applied:bind_static()
	if game.corridor.daylight==null:cast_clear()
	update_sky(delta)


func _exit_tree() -> void:
	# Normal selector detach is calm-only. A disposed game must not publish
	# stale lighting into another world or fight an active Weather loan.
	if selected and is_instance_valid(game) and not in_weather():
		restore_snapshot()
