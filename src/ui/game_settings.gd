class_name GameSettings
extends RefCounted

# Player options. One table feeds the title, pause and Field Pad pages, so they can never disagree.
const FILE := "user://settings.cfg"
const WINDOWS := ["Windowed","Fullscreen","Borderless"]
const SWITCH := ["Off","On"]
const LEVELS := ["Low","Medium","High"]
const MOTION := ["Off","Less","Full"]
# 0 is the sky, light, ground and time of day of world/look. 2 is the Claude picture from before it. Saved numbers keep
# their meaning, so a new one goes last.
const VISUAL_PRESETS := ["Claude","Hyperrealism","Claude classic"]
# id, label, group, low, high, step, words (a list turns the row into a choice)
const ROWS := [
	["sensitivity","Mouse sensitivity","Controls",.2,3.0,.1,[]],
	["fov","Field of view","Controls",60,100,1,[]],
	["motion","Head motion","Controls",0,2,1,MOTION],
	["master","Master volume","Sound",0,100,5,[]],
	["sfx","Effects volume","Sound",0,100,5,[]],
	["music","Music volume","Sound",0,100,5,[]],
	["radio","Radio volume","Sound",0,100,5,[]],
	["radio_receiver","Radio receiver","Sound",0,1,1,SWITCH],
	["window","Display","Picture",0,2,1,WINDOWS],
	["vsync","VSync","Picture",0,1,1,SWITCH],
	["quality","Quality","Picture",0,2,1,LEVELS],
	["fsr","FSR 2 upscaling","Picture",0,1,1,SWITCH],
	["fsr_scale","FSR 2 render scale","Picture",.67,.77,.01,[]],
	["visual_preset","Visual preset","Picture",0,2,1,VISUAL_PRESETS]
]
const BUSES := {"master":"Master","sfx":"SFX","music":"Music","radio":"Radio"}
const EFFECTS := ["ssr_enabled","ssil_enabled","volumetric_fog_enabled","ssao_enabled"]
static var sensitivity := 1.0
static var fov := 78.0
static var full := {}
static var visual_pending := false
static var visual_unavailable := false
static var book := {"sensitivity":1.0,"fov":78.0,"motion":2.0,"master":100.0,"sfx":100.0,"music":80.0,"radio":80.0,"radio_receiver":1.0,"window":0.0,"vsync":1.0,"quality":2.0,"fsr":1.0,"fsr_scale":.7,"visual_preset":0.0}


static func value(id: String) -> float:
	return book[id]


static func start() -> void:
	for id in ["SFX","Music","Radio"]:
		if AudioServer.get_bus_index(id)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,id)
	full.clear()
	visual_pending = false
	visual_unavailable = false
	if DisplayServer.get_name()=="headless":
		return
	var file := ConfigFile.new()
	if FileAccess.file_exists(FILE) and file.load(FILE)==OK:
		for row in ROWS:
			var saved = file.get_value("options",row[0],0.0 if row[0]=="visual_preset" else book[row[0]])
			if saved is float or saved is int:
				book[row[0]] = clampf(saved,row[3],row[4])
	fov = book.fov
	sensitivity = book.sensitivity


# Called once the world exists. Only touches what differs from the shipped picture.
static func restore(game) -> void:
	book.fsr = float(game.get_parent().garden.quality)
	for row in ROWS:
		if row[0] not in ["fsr","window","vsync"] or (row[0]!="fsr" and book[row[0]]!={"window":0.0,"vsync":1.0}[row[0]]):
			apply(game,row[0])


static func change(game, id: String, to: float) -> void:
	for row in ROWS:
		if row[0]==id:
			book[id] = clampf(snappedf(to,row[5]),row[3],row[4])
			apply(game,id)
			save()
			return


# Move one step. Choices wrap round, amounts stop at their ends.
static func nudge(game, id: String, way: int) -> void:
	for row in ROWS:
		if row[0]==id:
			change(game,id,posmod(int(book[id])+way,row[6].size()) if row[6] else book[id]+way*row[5])


static func apply(game, id: String) -> void:
	match id:
		"sensitivity": sensitivity = book.sensitivity
		"fov": fov = book.fov
		"radio_receiver":
			apply(game,"radio")
		"master","sfx","music","radio":
			var bus := AudioServer.get_bus_index(BUSES[id])
			if bus>=0:
				AudioServer.set_bus_volume_db(bus,SoundBank.full() if id=="music" else linear_to_db(maxf(.0001,book[id]*.01)))
				if id!="master":
					AudioServer.set_bus_mute(bus,book[id]<=0 or (id=="radio" and value("radio_receiver")<=0.0))
		"window":
			if DisplayServer.get_name()!="headless":
				var mode: int = [DisplayServer.WINDOW_MODE_WINDOWED,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN,DisplayServer.WINDOW_MODE_FULLSCREEN][int(book.window)]
				DisplayServer.window_set_mode(mode)
		"vsync":
			if DisplayServer.get_name()!="headless":
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if book.vsync else DisplayServer.VSYNC_DISABLED)
		"quality":
			grade(game)
			grade_exterior(game)
		"visual_preset":
			visual_pending = false
			visual_unavailable = false
			if is_instance_valid(game) and game.has_node("YardSet"):
				game.get_node("YardSet").request_visual_preset(int(book.visual_preset))
			elif int(book.visual_preset)==1 and not visual_available():
				book.visual_preset = 0.0
				visual_unavailable = true
		"fsr","fsr_scale":
			var garden = game.get_parent().garden
			if garden.quality!=bool(book.fsr):
				garden.apply_quality(bool(book.fsr),DisplayServer.get_name()!="headless")
			if book.fsr and garden.viewport.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2:
				garden.viewport.scaling_3d_scale = book.fsr_scale


# High is the picture as authored. Lower levels switch off the costliest effects and shrink the shadows.
static func grade(game) -> void:
	var level := int(book.quality)
	var skies: Array[Environment] = [game.get_parent().lighting.env]
	if game.corridor and game.corridor.daylight:
		skies.append(game.corridor.daylight.environment)
	for sky in skies:
		if not sky:
			continue
		if not full.has(sky):
			if level==2:
				continue
			full[sky] = EFFECTS.map(func(key): return sky.get(key))
		for i in EFFECTS.size():
			sky.set(EFFECTS[i],full[sky][i] and (level==2 or (level==1 and i>=2)))
	if DisplayServer.get_name()!="headless" and (level<2 or not full.is_empty()):
		RenderingServer.directional_shadow_atlas_set_size([1024,2048,4096][level],true)
		game.get_viewport().mesh_lod_threshold = [4.0,2.0,1.0][level]


# A newly streamed exterior needs the same active rendering budget.
static func grade_exterior(game) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.corridor) or not is_instance_valid(game.corridor.daylight):
		return
	var sky: Environment = game.corridor.daylight.environment
	var level: int = game.front.level if is_instance_valid(game.front) else int(book.quality)
	if not full.has(sky):
		full[sky] = EFFECTS.map(func(key): return sky.get(key))
	for i in EFFECTS.size():
		sky.set(EFFECTS[i],not Picture.simple() and full[sky][i] and (level==2 or level==1 and i>=2))


# Require the real historical module: no silent substitute.
static func visual_available() -> bool:
	var path := "res://rendering/hyperrealism_preset.gd"
	if not ResourceLoader.exists(path,"GDScript"):
		return false
	return bool(load(path).available())


# Match Garden's actual FSR 2 availability without changing either saved
# preference or renderer configuration. A held preference is not active FSR.
static func fsr_availability(renderer: String, display: String) -> String:
	if renderer!="forward_plus":
		return "Forward+ only"
	if display=="headless":
		return "N/A"
	return ""


static func text(id: String) -> String:
	if id in ["fsr","fsr_scale"]:
		var unavailable := fsr_availability(RenderingServer.get_current_rendering_method(),DisplayServer.get_name())
		if not unavailable.is_empty():
			return unavailable
	for row in ROWS:
		if row[0]==id:
			if row[6]:
				var label: String = row[6][int(book[id])]
				if id=="visual_preset" and int(book[id])==1 and (DisplayServer.get_name()=="headless" or Picture.simple()):
					label += " color"
				return label+(" *" if id=="visual_preset" and visual_pending else " !" if id=="visual_preset" and visual_unavailable else "")
			return "%d%%" % roundi(book[id]*100) if id=="fsr_scale" else "%.1f" % book[id] if id=="sensitivity" else str(roundi(book[id]))
	return ""


static func save() -> void:
	if DisplayServer.get_name()=="headless":
		return
	var file := ConfigFile.new()
	# Preserve Front's independent video/input sections in the shared config file.
	if FileAccess.file_exists(FILE) and file.load(FILE)!=OK:
		push_warning("Settings could not be read; preserving existing file")
		return
	for id in book:
		file.set_value("options",id,book[id])
	file.save(FILE)
