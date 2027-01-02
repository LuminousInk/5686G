extends Node

const CLIMATES := {
	"iron":["e2bd86",.00055],"metro":["54bc66",.005],"chalk":["b6a678",.0023],
	"scorch":["c17a40",.0023],"hollow":["ba5965",.002],"blacktop":["e2c19c",.00168]}
const Front = preload("res://world/south/antone/weather.gd")
var near_antone := false
var near_capitol := false
var current := "iron"
var exposure := 0.0
var ambient := AudioStreamPlayer.new()
var motes := CPUParticles3D.new()
var world
var clock := 0.0


func region(p: Vector3) -> String:
	if p.x>=-3400 and p.x<=-1500 and p.z>=-6100 and p.z<=-3000:
		return "chalk"
	if p.z<=-5200:
		return "metro"
	if p.x>=800 and p.x<=1500 and p.z>=4600 and p.z<=7200:
		return "scorch"
	if p.x>=-1100 and p.x<=100 and p.z>=4900 and p.z<=6300:
		return "hollow"
	if p.z>=1800 or p.z<=-2400:
		return "blacktop"
	return "iron"


func setup(corridor) -> void:
	world = corridor
	add_child(ambient)
	add_child(motes)
	motes.emitting = false
	motes.amount = 180
	motes.lifetime = 5
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(12,5,12)
	motes.gravity = Vector3(.55,-.55,.1)
	var quad := QuadMesh.new()
	quad.size = Vector2(.045,.045)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = paint
	motes.mesh = quad


func update(at: Vector3, dt: float) -> void:
	clock += dt
	var next := region(at)
	if next!=current or not ambient.has_meta("biome"):
		current = next
		ambient.set_meta("biome",current)
		ambient.stop()
		ambient.stream_paused = false
		var path := "res://archive/ambient/"+current+".ogg"
		if not ResourceLoader.exists(path):
			# Eden uses the real recorded insect bed already owned by Score
			# when present, never the generic regional WAV on top of it.
			var has_eden_recording: bool = current=="hollow" and is_instance_valid(world.game.score) and world.game.score.able("ambience.night")
			path = "" if has_eden_recording else "res://assets/archive/LS-5C6D6D2996.wav"
		if not path.is_empty() and ResourceLoader.exists(path):
			ambient.stream = load(path)
			ambient.volume_db = -45
			ambient.play()
	if not world.daylight:
		motes.emitting = false
		return
	ambient.volume_db = move_toward(ambient.volume_db,-16,dt*12)
	# While a place has its own light, keep easing the shared sky it will hand back.
	var env: Environment = world.look.shared_sky()
	var dust := Color(CLIMATES[current][0])
	# Warm dust near the road, cooler scattered skylight over the far skyline.
	var prairie := current=="blacktop"
	var haze := Color("9ebad1") if prairie else dust
	var density: float = .00208 if prairie else CLIMATES[current][1]
	# Set regional targets first so city overrides can still shape the horizon.
	var scatter := .085 if current=="metro" else .18
	if prairie:
		scatter *= float(CLIMATES[current][1])/density
	if current=="iron" and fmod(clock,420)>390:
		density = .004
	var impact := Front.weight(at) if world.relief.antone else 0.
	if near_antone and impact<=0.:
		Front.front(world.daylight,0.,at)
		near_antone = false
	# Let the low autumn sun reach the street. Ease back to the original
	# blacktop haze and shadow range before leaving the city reserve.
	var capitol_blend := 0.
	if world.relief.austin:
		var blend := 1.-smoothstep(198.,425.,Vector2(at.x-8.,at.z-3376.).length())
		capitol_blend = blend
		if blend>0. or near_capitol:
			near_capitol = blend>0.
			haze = haze.lerp(Color("d6c4ac"),blend)
			dust = dust.lerp(Color("d6c4ac"),blend)
			scatter = lerpf(scatter,.18,blend)
			density = lerpf(density,.00083,blend)
			env.adjustment_contrast = lerpf(1.11,1.21,blend)
			world.daylight.sun.directional_shadow_max_distance = lerpf(235.,342.,blend)
			world.daylight.sun_energy = lerpf(2.85,3.52,blend)
			world.daylight.ambient_energy = lerpf(.83,.61,blend)
	if impact>0.:
		near_antone = true
		Front.front(world.daylight,impact,at)
		haze = haze.lerp(Color("abae9d"),impact)
		dust = dust.lerp(Color("abae9d"),impact)
		scatter = lerpf(scatter,.18,impact)
		density = lerpf(density,.00068,impact)
	var weight := 1.-exp(-dt*1.6)
	# Cut exposure as the bright scattering layer builds over the Metroplex.
	env.tonemap_exposure = lerpf(env.tonemap_exposure,.36 if current=="metro" else .74,weight)
	env.fog_light_color = env.fog_light_color.lerp(haze,weight)
	env.volumetric_fog_albedo = env.volumetric_fog_albedo.lerp(dust,weight)
	env.volumetric_fog_density = lerpf(env.volumetric_fog_density,density*scatter,weight)
	env.fog_density = lerpf(env.fog_density,density,weight)
	env.fog_sun_scatter = lerpf(env.fog_sun_scatter,.09 if prairie else 0.,weight)
	# Scatter the same green haze across the skydome below the horizon.
	env.fog_sky_affect = lerpf(env.fog_sky_affect,.72 if current=="metro" else .08+.31*impact,weight)
	var sky_mix := .30 if current=="metro" else (.39 if prairie else .67)
	if current!="metro":
		sky_mix = lerpf(sky_mix,.67,capitol_blend)
		sky_mix = lerpf(sky_mix,.67-.29*impact,impact)
	env.fog_aerial_perspective = lerpf(env.fog_aerial_perspective,sky_mix,weight)
	world.daylight.sky.ground_color = world.daylight.sky.ground_color.lerp(dust,weight)
	world.daylight.sky.atm_horizon_light_tint = world.daylight.sky.atm_horizon_light_tint.lerp(haze,weight)
	motes.global_position = at+Vector3.UP*3
	motes.emitting = current in ["metro","hollow"]
	motes.color = Color("ed4f44" if current=="hollow" else "bdc79c")
	var rad := current=="metro" or (current=="chalk" and (at.distance_to(Vector3(-3158,at.y,-3672))<210 or at.x< -2900 and at.z< -5500))
	exposure = exposure+dt if rad else 0.
	if exposure>=12:
		exposure = 0
		world.game.damage(1)
