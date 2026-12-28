class_name Hours
extends Node

# The act takes one night. Each beat has its hour, and the light eases from one to the next.
# The yard's bounce light is baked for the afternoon, so night is a grade over the finished picture: cheap, and the same on every renderer.
const LOOKS := {
	# bright, saturation, shadows, highlights, sun colour, sun strength, lamps
	"noon":[1.0,.9,Color(0,0,0),Color(1,1,1),Color("ffe2b8"),1.0,1.0],
	"late":[.96,.95,Color(.02,.008,0),Color(1,.95,.86),Color("ffc98a"),1.0,1.2],
	"sunset":[.88,1.02,Color(.035,.012,.02),Color(1,.86,.7),Color("ff9a55"),1.0,1.6],
	"dusk":[.72,.86,Color(.02,.018,.05),Color(.88,.84,.95),Color("e58f7a"),.55,2.4],
	"night":[.56,.62,Color(.008,.018,.045),Color(.66,.82,1),Color("a9c4ff"),.5,4.0],
	"small":[.5,.52,Color(.006,.02,.04),Color(.66,.86,.98),Color("9fc0ee"),.42,4.5],
	"dawn":[.98,.92,Color(.04,.02,.04),Color(1,.92,.84),Color("ffbf94"),.85,1.2]}
const TIMES := {"wake":"late","meet":"late","pilot":"late","build":"late","first_bell":"sunset","waybill":"sunset","trail":"dusk","second_bell":"night",
	"scout":"night","road":"night","last_call":"small","hold":"small","send":"small","talk":"small","held":"dawn","sent":"dawn","relieved":"dawn"}
const CLOCK := {"wake":"5:24 pm","meet":"5:31 pm","pilot":"5:40 pm","build":"6:02 pm","first_bell":"6:38 pm","waybill":"6:55 pm","trail":"7:30 pm",
	"second_bell":"9:12 pm","scout":"9:40 pm","road":"11:05 pm","last_call":"3:20 am","hold":"4:08 am","send":"4:08 am","talk":"4:08 am","held":"6:12 am","sent":"6:12 am","relieved":"6:12 am"}
var game
var now := []
var goal := "noon"
var ramp := GradientTexture1D.new()
var strength := -1.0
var lamp := 1.0
var head := 1.0
var colour := Color.WHITE


func _init(session) -> void:
	game = session
	name = "Hours"
	ramp.gradient = Gradient.new()
	ramp.width = 128
	ramp.use_hdr = false


func clock() -> String:
	return CLOCK.get(game.story.quests["act1_timetable"].stage,"")


func _process(delta: float) -> void:
	if not game.director.acting or not game.story:
		return
	goal = TIMES.get(game.story.quests["act1_timetable"].stage,"noon")
	var to: Array = LOOKS[goal]
	var light = game.get_parent().lighting
	if strength<0:
		strength = light.sun.light_energy
		colour = light.sun.light_color
		lamp = light.lamp.light_energy
		head = light.headlamp.light_energy
	if now.is_empty():
		now = to.duplicate()
	# Half a minute from one hour to the next, unless nobody is looking.
	var ease_in := 1.0 if game.news.reading() else 1-exp(-delta*.16)
	var still := true
	for i in to.size():
		if to[i] is Color:
			still = still and now[i].is_equal_approx(to[i])
			now[i] = now[i].lerp(to[i],ease_in)
		else:
			still = still and is_equal_approx(now[i],to[i])
			now[i] = lerpf(now[i],to[i],ease_in)
	light.sun.light_energy = strength*now[5]
	light.sun.light_color = colour*now[4]
	light.lamp.light_energy = lamp*now[6]
	light.headlamp.light_energy = head*now[6]*.6 if now[6]>1.7 else head
	if not still or Engine.get_process_frames()%30==0:
		ramp.gradient.set_color(0,now[2])
		ramp.gradient.set_color(1,now[3])
		var sky: Environment = game.get_parent().get_node("Sky").environment
		for env: Environment in [light.env,sky]:
			env.adjustment_enabled = true
			env.adjustment_brightness = now[0]
			env.adjustment_saturation = now[1]
			env.adjustment_color_correction = ramp
