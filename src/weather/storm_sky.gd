class_name StormSky
extends Node3D

# Everything seen: the wall on the horizon, the murk inside it, the sun going copper and brown, and the rinsed sky after.
# High and medium march the wall through a small 3D noise block. Low bends one sheet into the same shape, and has no volumetric murk.
const COPPER := Color("c98452")
const BROWN := Color("5c4030")
var storm
var light
var loan := StormLoan.new()
var volume_loan := StormLoan.new()
var billow: NoiseTexture3D
var wall := MeshInstance3D.new()
var paint := ShaderMaterial.new()
var veil := MeshInstance3D.new()
var air := ShaderMaterial.new()
var murk: FogVolume
var fog: ShaderMaterial
var flash := 0.0
var next_bolt := 9.0
var pulses := []
var strike := Vector3.ZERO
var cheap := false
var detail := -1
var bounced := 1.0
var bounce_base := -1.0
var bounce_skins: Array = []
var lamps_up := false
var blown := 0.0


func _init(owner) -> void:
	storm = owner


func _ready() -> void:
	light = storm.game.get_parent().lighting
	# Keep the same cell scale, with one eighth the voxels for a Low start.
	var side := 48 if Picture.sky_detail(storm.game)==0 else 96
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN_SQUARED
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	noise.frequency = .045*96.0/side
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	noise.fractal_gain = .45
	# About one megabyte, made off the main thread, dropped when the storm is over.
	billow = NoiseTexture3D.new()
	billow.width = side
	billow.height = side
	billow.depth = side
	billow.seamless = true
	billow.invert = true
	billow.noise = noise
	paint.render_priority = -50
	apply_budget()
	cover(wall,paint)
	air.shader = preload("res://weather/veil.gdshader")
	air.render_priority = -90
	air.set_shader_parameter("heading",Weather.HEADING)
	var ball := SphereMesh.new()
	ball.radius = 860
	ball.height = 1720
	ball.radial_segments = 32
	ball.rings = 16
	veil.mesh = ball
	cover(veil,air)


# Front can step down automatically while the wall is approaching. Keep its
# clock, noise, lighting and gameplay intact when changing how it's drawn.
func apply_budget() -> void:
	var level := Picture.sky_detail(storm.game)
	var volume: bool = level>0 and light.env.volumetric_fog_enabled
	if level==detail and volume==(murk!=null):
		return
	if detail<0 or cheap!=(level==0):
		cheap = level==0
		paint.shader = load("res://weather/shell.gdshader" if cheap else "res://weather/wall.gdshader")
		paint.set_shader_parameter("billow",billow)
		paint.set_shader_parameter("heading",Weather.HEADING)
		wall.mesh = preload("res://weather/shell_mesh.gd").build() if cheap else QuadMesh.new()
	detail = level
	if not cheap:
		paint.set_shader_parameter("steps",44 if level==2 else 30)
	if not volume and murk:
		volume_loan.give_back()
		murk.hide()
		murk.queue_free()
		murk = null
		fog = null
	elif volume and not murk:
		murk = FogVolume.new()
		murk.shape = RenderingServer.FOG_VOLUME_SHAPE_WORLD
		fog = ShaderMaterial.new()
		fog.shader = preload("res://weather/murk.gdshader")
		fog.set_shader_parameter("billow",billow)
		fog.set_shader_parameter("heading",Weather.HEADING)
		murk.material = fog
		murk.hide()
		add_child(murk)


func cover(node: MeshInstance3D, material: Material) -> void:
	node.material_override = material
	node.extra_cull_margin = 16000
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.hide()
	add_child(node)


func jumped() -> void:
	pulses.clear()
	flash = 0
	next_bolt = 3


# A stroke is two or three quick pulses somewhere behind the face.
func lightning(delta: float) -> void:
	next_bolt -= delta
	if next_bolt<=0 and storm.clock<Weather.HOLD-8:
		next_bolt = randf_range(5,15)
		strike = Vector3(randf_range(-1100,1100),randf_range(130,300),0)
		var at := 0.0
		for i in randi_range(2,4):
			pulses.append([at,randf_range(.6,1.7)])
			at += randf_range(.06,.16)
		storm.struck.emit(maxf(absf(storm.clock)*Weather.PACE,250) if storm.clock<0 else randf_range(250,1100))
	flash = move_toward(flash,0,delta*7)
	for pulse in pulses.duplicate():
		pulse[0] -= delta
		if pulse[0]<=0:
			flash = maxf(flash,pulse[1])
			pulses.erase(pulse)


func _process(delta: float) -> void:
	apply_budget()
	var clock: float = storm.clock
	lightning(delta)
	var eye := get_viewport().get_camera_3d()
	var at: Vector3 = eye.global_position if eye else Vector3.ZERO
	var deep: float = storm.depth_at(at)
	var fade: float = storm.fade()
	var night: float = storm.game.director.hours.now[8] if storm.game.director.hours.now else 0.0
	var sun_now: Color = loan.base(light.sun,"light_color")
	var day := lerpf(1.0,.12,night)
	wall.visible = clock<Weather.HOLD*.4 and deep<.97
	if wall.visible:
		paint.set_shader_parameter("front",clock*Weather.PACE)
		paint.set_shader_parameter("age",clock+Weather.LEAD)
		paint.set_shader_parameter("sun",light.sun.global_basis.z)
		paint.set_shader_parameter("sun_light",sun_now.lerp(Color("ffdcb4"),.35))
		paint.set_shader_parameter("bright",day)
		paint.set_shader_parameter("bolt",Vector3(strike.x,strike.y,flash*2.2))
		paint.set_shader_parameter("shown",1-smoothstep(.45,.95,deep))
	shade(deep,fade,night,sun_now)


func shade(deep: float, fade: float, night: float, sun_now: Color) -> void:
	var clock: float = storm.clock
	var env: Environment = light.env
	var gust: float = storm.gust
	# Copper first, brown once the sun is properly buried.
	var buried := smoothstep(2,26,clock)
	var before := smoothstep(-60,-4,clock)*.35
	var washed := smoothstep(Weather.HOLD+2,Weather.HOLD+Weather.CLEAR,clock)*(1-smoothstep(Weather.HOLD+Weather.CLEAR+Weather.WASH*.55,Weather.HOLD+Weather.CLEAR+Weather.WASH-2,clock))
	var dim := lerpf(1,.10,night)
	var tone: Color = (COPPER*.62).lerp(BROWN*lerpf(1.05,.62,gust),buried)*dim
	tone += Color(.55,.44,.52)*flash*.35
	tone.a = 1
	loan.put(light.sun,"light_energy",loan.base(light.sun,"light_energy")*lerpf(1,lerpf(.30,.035,buried),deep)*lerpf(1,.82,washed))
	loan.put(light.sun,"light_color",sun_now.lerp(COPPER,maxf(before,deep*.9)).lerp(Color("ff9d55"),washed*.55))
	loan.put(env,"ambient_light_energy",loan.base(env,"ambient_light_energy")*lerpf(1,.45,deep)+flash*deep*.5)
	for lamp in storm.game.get_node("YardSet").get_children():
		if lamp is OmniLight3D and lamp.omni_range>100:
			loan.put(lamp,"light_energy",loan.base(lamp,"light_energy")*lerpf(1,.38,deep))
	bounce(lerpf(1,.24,deep))
	# Beyond the lit murk, plain distance fog in the same colour.
	loan.put(env,"fog_light_color",loan.base(env,"fog_light_color").lerp(tone,smoothstep(0,.5,deep)))
	loan.put(env,"fog_light_energy",lerpf(loan.base(env,"fog_light_energy"),1.0,smoothstep(0,.5,deep)))
	var thin: float = loan.base(env,"fog_density")
	loan.put(env,"fog_density",lerpf(thin,lerpf(.03,.075,gust) if cheap or not murk else .014,deep)*lerpf(1,.25,washed))
	veil.visible = deep>.01 or washed>.01
	air.set_shader_parameter("murk",smoothstep(.02,.75,deep))
	air.set_shader_parameter("washed",washed*lerpf(.92,0,night))
	air.set_shader_parameter("tint",tone)
	air.set_shader_parameter("sun",light.sun.global_basis.z)
	air.set_shader_parameter("disc",(1-buried)*(1-night)+(1-fade)*deep)
	if murk:
		murk.visible = clock>-6 and fade>.004
		volume_loan.put(env,"volumetric_fog_length",62.0 if murk.visible else volume_loan.base(env,"volumetric_fog_length"))
		volume_loan.put(env,"volumetric_fog_density",volume_loan.base(env,"volumetric_fog_density")*lerpf(1,.2,washed))
		blown = fmod(blown+get_process_delta_time()*lerpf(6,23,storm.wind),6900)
		fog.set_shader_parameter("front",clock*Weather.PACE)
		fog.set_shader_parameter("thick",.105*fade)
		fog.set_shader_parameter("gust",gust)
		fog.set_shader_parameter("blown",blown)
		fog.set_shader_parameter("tint",Color("a08468"))
		fog.set_shader_parameter("glow",tone)
	lamps(deep)


# The baked light of the yard falls with the sun. The same storm depth
# still needs refreshing after Hours writes a new base or the cache changes.
func bounce(level: float) -> void:
	var hour_base: float = storm.game.director.hours.filled
	var skins: Array = light.hybrid.cache.values()
	if absf(level-bounced)<.012 and not (level==1 and bounced!=1) and is_equal_approx(hour_base,bounce_base) and skins==bounce_skins:
		return
	bounced = level
	bounce_base = hour_base
	bounce_skins = skins
	for skin in skins:
		if skin is ShaderMaterial:
			skin.set_shader_parameter("bounce_gain",Hours.BOUNCE*hour_base*level)


# Somebody lights the crew's lamps as it closes in. They burn down again with the last of the dust.
func lamps(deep: float) -> void:
	var on: float = smoothstep(-14,-4,storm.clock)*(1-smoothstep(Weather.HOLD+Weather.CLEAR-6,Weather.HOLD+Weather.CLEAR+14,storm.clock))
	var yard: NightYard = storm.game.director.hours.yard
	if on>0:
		lamps_up = true
		var dark := smoothstep(.2,.6,yard.amount)
		var power: float = current()
		for i in yard.lights.size():
			var lamp: OmniLight3D = yard.lights[i]
			var shiver := 1-.35*(1-power)*absf(sin(storm.clock*(9+i)+i))
			lamp.show()
			lamp.light_energy = maxf(dark,on)*15*power*shiver
			loan.put(lamp,"light_volumetric_fog_energy",lerpf(1,1.7,deep))
	elif lamps_up:
		rest_lamps(yard)


func rest_lamps(yard: NightYard) -> void:
	lamps_up = false
	var was := yard.amount
	yard.amount = -1
	yard.set_dark(was)


func finish() -> void:
	bounce(1)
	volume_loan.give_back()
	loan.give_back()
	if lamps_up:
		rest_lamps(storm.game.director.hours.yard)


# Real lamps only: the crew's posts, and whatever the player has wired and fed.
func find_lamps() -> void:
	Weather.isles = []
	if storm.core()<=0:
		return
	for lamp in lit_lamps():
		if lamp.is_visible_in_tree() and lamp.light_energy>1:
			Weather.isles.append([Vector3(lamp.global_position.x,0,lamp.global_position.z),lamp.omni_range*.55])


func lit_lamps() -> Array:
	var found: Array = storm.game.director.hours.yard.lights.duplicate()
	for body in storm.game.yard.placed.values():
		if body.has_node("Lamp") and body.get_meta("powered",false):
			found.append(body.get_node("Lamp"))
	return found


# The crew's lamps hang off the yard's own supply. With a powerhouse behind them they hold; without, they sag with the gusts.
func current() -> float:
	return 1.0 if storm.game.plots.power.supply>0 else lerpf(.7,.22,storm.gust*storm.core())
