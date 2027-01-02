class_name Hours
extends Node

signal watch_hour_set

# The act takes one night. Each beat has its hour, and the light eases from one to the next.
# The yard's bounce light is baked for the afternoon, so it is turned down as the sun goes and a light grade does the rest.
const LOOKS := {
	# brightness, saturation, shadows, highlights, sun colour, sun strength, lamps, bounced light, darkness, clock out on the road
	"noon":[1.0,.94,Color(0,0,0),Color(1,1,1),Color("fff3e2"),1.0,1.0,1.0,0.0,15.9],
	"late":[.98,.95,Color(.006,.004,.002),Color(1,.985,.95),Color("ffe6c8"),1.0,1.1,1.0,0.0,16.4],
	"sunset":[.94,.98,Color(.022,.01,.014),Color(1,.9,.78),Color("ffa765"),.95,1.5,.9,.1,17.5],
	# A raid outside the story: the sun goes low and gold over whoever is coming up the track.
	"raid":[.97,1.0,Color(.008,.007,.012),Color(1,.955,.84),Color("ffdba6"),1.05,1.6,.62,.1,17.6],
	# The yard exactly as it is lit with no story running.
	"plain":[1.0,1.0,Color(0,0,0),Color(1,1,1),Color(1,1,1),1.0,1.0,1.0,0.0,15.9],
	"dusk":[.92,.9,Color(.014,.012,.03),Color(.95,.92,1),Color("e58f7a"),.42,2.0,.55,.45,18.1],
	"night":[1.0,.86,Color(.004,.008,.018),Color(.9,.95,1),Color("9fbcff"),.3,2.6,.36,1.0,20.0],
	"small":[1.0,.82,Color(.003,.01,.018),Color(.88,.96,1),Color("8fb2f2"),.26,2.8,.32,1.0,20.0],
	"dawn":[.98,.92,Color(.025,.014,.025),Color(1,.93,.86),Color("ffbf94"),.85,1.2,.85,.05,7.6]}
const TIMES := {"wake":"late","meet":"late","pilot":"late","build":"late","first_bell":"sunset","waybill":"sunset","trail":"dusk","second_bell":"night",
	"scout":"night","road":"night","last_call":"small","hold":"small","send":"small","talk":"small","held":"dawn","sent":"dawn","relieved":"dawn"}
const CLOCK := {"wake":"5:24 pm","meet":"5:31 pm","pilot":"5:40 pm","build":"6:02 pm","first_bell":"6:38 pm","waybill":"6:55 pm","trail":"7:30 pm",
	"second_bell":"9:12 pm","scout":"9:40 pm","road":"11:05 pm","last_call":"3:20 am","hold":"4:08 am","send":"4:08 am","talk":"4:08 am","held":"6:12 am","sent":"6:12 am","relieved":"6:12 am"}
var game
var now := []
var goal := "noon"
var ramp := GradientTexture1D.new()
var lent := false
# How far a raid has pulled the sun down, and where it stood.
const SINK := 15.0
const SHADE_POINT := .065
const MIDTONE_POINT := .27
var low := 0.0
var height := 0.0
var strength := -1.0
var lamp := 1.0
var yard: NightYard
# The hybrid shader's own default.
const BOUNCE := 3.6
var filled := 1.0
var ambient := 1.0
var bounced := {}
var colour := Color.WHITE
var daylight_haze: Color
var shadow_lift := 0.0


func _init(session) -> void:
	game = session
	name = "Hours"
	daylight_haze = game.get_parent().lighting.env.fog_light_color
	ramp.gradient = Gradient.new()
	ramp.gradient.add_point(SHADE_POINT,Color.BLACK)
	ramp.gradient.add_point(MIDTONE_POINT,Color.BLACK)
	ramp.width = 128
	ramp.use_hdr = false
	yard = NightYard.new(session)
	add_child(yard)


func clock() -> String:
	if game.watch!=null and game.convoy.day==1:
		return "11:35 pm"
	return CLOCK.get(game.story.quests["act1_timetable"].stage,"")


# Take the daylight readings before either the first story beat or a saved
# alternate preset changes them. The host has applied its quality level by now.
func remember_day() -> void:
	if strength>=0:
		return
	var light = game.get_parent().lighting
	strength = light.sun.light_energy
	colour = light.sun.light_color
	height = light.sun.rotation_degrees.x
	lamp = light.lamp.light_energy
	ambient = light.env.ambient_light_energy


func _process(delta: float) -> void:
	# A storm brings its own light, so a raid inside one borrows nothing.
	var raid: bool = game.yard.defense.active and game.storm.phase==Weather.Phase.CALM
	if not game.story or not game.director.acting and not raid and not lent:
		return
	goal = TIMES.get(game.story.quests["act1_timetable"].stage,"noon") if game.director.acting else "plain"
	if game.watch!=null and game.convoy.day==1:
		goal = "night"
	if raid and goal in ["plain","noon","late"]:
		goal = "raid"
	var to: Array = LOOKS[goal]
	remember_day()
	var watch_instant: bool = game.watch!=null and now.is_empty()
	if now.is_empty():
		now = to.duplicate() if game.director.acting else LOOKS.plain.duplicate()
	lent = not game.director.acting
	# Half a minute from one hour to the next, unless nobody is looking.
	var ease_in := 1.0 if game.news.reading() else 1-exp(-delta*.16)
	var still := is_equal_approx(low,float(goal=="raid"))
	low = lerpf(low,float(goal=="raid"),ease_in)
	for i in to.size():
		if to[i] is Color:
			still = still and now[i].is_equal_approx(to[i])
			now[i] = now[i].lerp(to[i],ease_in)
		else:
			still = still and is_equal_approx(now[i],to[i])
			now[i] = lerpf(now[i],to[i],ease_in)
	if still and lent and goal=="plain":
		rest()
		return
	cast()
	if watch_instant or not still or not is_equal_approx(shadow_lift,night_shadows()) or Engine.get_process_frames()%30==0:
		tint()
	# The treatment pauses normal world processing before the first draw.
	if watch_instant:
		watch_hour_set.emit()
		game.get_node("YardSet").refresh_profile_domes()


# Hands the yard back the way a raid found it, at once.
func rest() -> void:
	if not lent:
		return
	lent = false
	now = LOOKS.plain.duplicate()
	low = 0
	cast()
	tint()
	game.get_parent().lighting.env.adjustment_color_correction = null
	now = []


func cast() -> void:
	var light = game.get_parent().lighting
	light.sun.light_energy = strength*now[5]
	# The afternoon amber filter would cancel the blue of moonlight. Keep
	# the lamps warm, but let the key and the horizon cool together.
	var night := smoothstep(.24,.95,now[8])
	light.sun.light_color = colour.lerp(Color("cad7ed"),night)*now[4]
	if game.visual_preset!=1 and game.storm.phase==Weather.Phase.CALM:
		light.env.fog_light_color = daylight_haze.lerp(Color("8499b5"),night)
		# The color-only preset can hand back a daylight snapshot even if
		# the clock hasn't moved enough for fill() to update the probes.
		if Picture.simple() and is_instance_valid(game.front):
			light.env.ambient_light_energy = ambient*now[7]
	light.sun.rotation_degrees.x = height+SINK*low
	light.lamp.light_energy = lamp*now[6]
	fill(light,now[7])
	yard.set_dark(now[8])
	yard.air.set_shader_parameter("sun",light.sun.global_basis.z)
	var above = game.get_node("YardSet").dome
	if above and above.mesh and above.mesh.material is ShaderMaterial:
		# Both the photographed and procedural skies follow the same sun.
		var hue: Color = Color.WHITE.lerp(now[4],lerpf(.55,.25,low))*lerpf(.30,1.0,clampf(now[5],0,1))
		above.mesh.material.set_shader_parameter("hour",Vector3(hue.r,hue.g,hue.b))
		above.mesh.material.set_shader_parameter("sun",light.sun.global_basis.z)
		above.mesh.material.set_shader_parameter("low_detail",Picture.sky_detail(game)==0)


# Preserve the lamps, black point and midtones while separating the shaded
# freight cars from the stalls. Only the Claude yard uses this night curve.
func night_shadows() -> float:
	if game.visual_preset==1 or game.corridor.daylight!=null:
		return 0.
	return .028*smoothstep(.45,1.,now[8])


func tint() -> void:
	var light = game.get_parent().lighting
	shadow_lift = night_shadows()
	var black: Color = now[2]
	var white: Color = now[3]
	var lift := Color(shadow_lift,shadow_lift,shadow_lift,0.)
	ramp.gradient.set_color(0,black)
	ramp.gradient.set_color(1,black.lerp(white,SHADE_POINT)+lift)
	ramp.gradient.set_color(2,black.lerp(white,MIDTONE_POINT))
	ramp.gradient.set_color(3,white)
	grade(light.env)
	# What a raid borrows it borrows for the yard alone.
	var outside = game.corridor.daylight if game.director.acting else null
	if outside and is_instance_valid(outside):
		grade(outside.environment)
		if not is_equal_approx(outside.current_time,now[9]):
			outside.current_time = now[9]
		outside.ambient_energy = lerpf(.66,.5,now[8])
		# The far skyline is painted for daylight.
		var ridge: Node3D
		for child in outside.get_children():
			if child is MeshInstance3D and child.material_override is ShaderMaterial and child.extra_cull_margin>9000:
				ridge = child
		if ridge:
			ridge.visible = now[8]<.6


func grade(env: Environment) -> void:
	env.adjustment_enabled = true
	env.adjustment_brightness = now[0]
	env.adjustment_saturation = now[1]
	env.adjustment_color_correction = ramp


# The baked bounce, the open sky and the fill lights on moving things all fall together.
func fill(light, level: float) -> void:
	if is_equal_approx(level,filled):
		return
	filled = level
	for skin in light.hybrid.cache.values():
		if skin is ShaderMaterial:
			skin.set_shader_parameter("bounce_gain",BOUNCE*level)
	if bounced.is_empty():
		for lamp in game.get_node("YardSet").get_children():
			if lamp is OmniLight3D:
				bounced[lamp] = lamp.light_energy
	light.env.ambient_light_energy = ambient*level
	YardLight.dim(game.get_parent(),level)
	light.env.fog_light_energy = maxf(level,.12)
	for lamp in bounced:
		lamp.light_energy = bounced[lamp]*maxf(level,.3)
