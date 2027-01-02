extends Node
# The places that have a near-photoreal look of their own. At most one is showing; everywhere else nothing changes.
# Each has a project setting that turns it off: lone_star/look/<sector>.
const PLACES := [preload("res://world/look/gate_look.gd"),preload("res://world/look/capitol_look.gd"),preload("res://world/look/mission_look.gd"),preload("res://world/look/dealey_look.gd"),preload("res://world/look/nukees_look.gd"),preload("res://world/look/robco_look.gd"),preload("res://world/look/waco_look.gd"),preload("res://world/look/connally_look.gd"),preload("res://world/look/belton_look.gd"),preload("res://world/look/poseidon_look.gd"),preload("res://world/look/comanche_look.gd"),preload("res://world/look/paluxy_look.gd"),preload("res://world/look/cota_look.gd"),preload("res://world/look/gruene_look.gd"),preload("res://world/look/cavern_look.gd"),preload("res://world/look/carswell_look.gd"),preload("res://world/look/mart_look.gd"),preload("res://world/look/wattz_look.gd"),preload("res://world/look/river_look.gd")]
const Works = preload("res://world/look/works.gd")
const Country = preload("res://world/look/country_look.gd")
var world
var ownership_live := false
var places := {}
var country: Node	# the open road, wherever no place is showing
var fronts := {}	# the walls of the cities by day: world/look/facade.gdshader and its maps
var lit := 0.
var by_night: Shader
var last := {}	# the sky that showed a moment ago
# How much of the look's own extras are drawn: 0 few, 1 some, 2 all. The player's Low, Medium and High set the most it
# may be, and a slow machine brings it down by itself.
var fill := 2
var spared := 0
var watch := {"time":0.,"frames":0,"slow":0,"was":0.,"done":false}
const SLOW := 38.	# frames a second


# Reading a shader for the first time takes as long as a frame or two. All of them are read while the game loads.
const SHADERS := [preload("res://world/look/air.gdshader"),preload("res://world/look/bark.gdshader"),preload("res://world/look/daub.gdshader"),preload("res://world/look/facade.gdshader"),preload("res://world/look/fire.gdshader"),preload("res://world/look/grass.gdshader"),preload("res://world/look/leaves.gdshader"),preload("res://world/look/murk.gdshader"),preload("res://world/look/road.gdshader"),preload("res://world/look/rock.gdshader"),preload("res://world/look/scrap.gdshader"),preload("res://world/look/smoke.gdshader"),preload("res://world/look/surface.gdshader")]
var ready_made: Array[ShaderMaterial] = []


func setup(corridor) -> void:
	world = corridor
	process_priority = 100	# after hours.gd, which turns the story's clock
	for shader: Shader in SHADERS:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		shader.get_shader_uniform_list()
		ready_made.append(mat)
	for script: GDScript in PLACES:
		var place = script.new()
		place.setup(corridor)
		place.name = place.sector.capitalize()
		add_child(place)
		places[place.sector] = place
	country = Country.new()
	country.setup(corridor)
	country.name = "Country"
	add_child(country)


# Claude owns the exterior look only while its selected preset is calm.
# Weather and the historical preset hand their own light back themselves.
func weather_owns_light() -> bool:
	return is_instance_valid(world) and is_instance_valid(world.game) and is_instance_valid(world.game.storm) and world.game.storm.phase!=Weather.Phase.CALM


func visual_ownership_allowed() -> bool:
	return is_instance_valid(world) and is_instance_valid(world.game) and is_instance_valid(world.daylight) and world.game.visual_preset==0 and not weather_owns_light()


# The look's own ground, asphalt and dry grass belong to its preset too, but a storm blows over them and leaves them lying.
# What is modelled or repainted at a place or beside the road is there under every preset.
func ground_allowed() -> bool:
	return is_instance_valid(world) and (not is_instance_valid(world.game) or world.game.visual_preset==0)


# Called before the historical lens or StormLoan takes its snapshot.
func suspend_visual_ownership() -> void:
	if not ownership_live:
		return
	ownership_live = false
	for view: Node in places.values()+[country]:
		view.light_down()
	last = {}
	watch.time = 0.
	watch.frames = 0


# The sky every other place uses, even while one is showing its own.
func shared_sky() -> Environment:
	if not ownership_live or not visual_ownership_allowed():
		return world.daylight.environment
	for id: String in places:
		if places[id].bright:
			return places[id].shared
	return country.shared if country.bright else world.daylight.environment


# The story moves the clock: an evening and a night in Act One, and a morning that stays for good after it. A wall or a
# wreck is the same thing at every hour: only the light goes round.
var by := "sun"	# afternoon, "dusk", "moon" or "dawn"
var heard := 16.4	# the clock a moment ago, and for how long it has stood still
var still := 0


func hour_of(hour: float) -> String:
	if hour<12.:
		return "moon" if hour<5.9 else "dawn"
	if hour>17.3:
		return "dusk" if hour<18.7 else "moon"
	# Dawn runs the clock back through the whole afternoon. That sun waits until it has come to rest.
	return "sun" if by=="sun" or still>=30 else by


# Where two places lie close together the nearer one shows, with a few metres' grace so the choice never flickers.
func update(at: Vector3) -> void:
	if visual_ownership_allowed():
		ownership_live = true
	elif not weather_owns_light():
		suspend_visual_ownership()
	# Always stream the authored geometry and its collision, even with another lens.
	var here := Vector2(at.x,at.z)
	var near := ""
	var least := INF
	for id: String in places:
		var far: float = here.distance_to(places[id].middle)-(25. if places[id].inside else 0.)
		if places[id].on and far<least:
			least = far
			near = id
	for id: String in places:
		if id!=near and places[id].inside:
			places[id].leave()
	var hour: float = world.daylight.current_time if is_instance_valid(world.daylight) else 16.4
	still = still+1 if absf(hour-heard)<.003 else 0
	heard = hour
	var now := hour_of(hour)
	if now!=by:
		by = now
		Works.dark = {"dusk":.5,"moon":1.}.get(by,0.)
		for look: Node in places.values()+[country]:
			if look.inside:
				look.light_down()
				look.light_up()
	if ownership_live and visual_ownership_allowed():
		for view: Node in places.values()+[country]:
			if view.inside and not view.bright:
				view.light_up()
	for id: String in places:
		places[id].update(at,id==near)
	var taken := false
	for id: String in places:
		taken = taken or places[id].inside
	country.tend(at,not taken)
	keep_sun()
	if ownership_live and visual_ownership_allowed() and lit>0. and by_night==null:
		skyline(lit)
	var most := clampi(chosen()-spared,0,2)
	if most!=fill:
		fill = most
		for id: String in places:
			places[id].thin()
		country.thin()


func chosen() -> int:
	var game = world.game
	if is_instance_valid(game) and is_instance_valid(game.front):
		# Phones start on Medium, and what they get by default is already the light version. Only Low takes from it.
		return game.front.level+int(Picture.simple())
	return 2 if Picture.simple() else int(GameSettings.value("quality"))


# The game picks a level in its first seconds at the yard and never looks again. This goes on looking.
func keep_sun() -> void:
	if not ownership_live or not visual_ownership_allowed() or not is_instance_valid(world.daylight):
		return
	for id: String in places:
		if places[id].bright:
			places[id].keep_sun()
	if country.bright:
		country.keep_sun()


func _process(delta: float) -> void:
	if not ownership_live or not visual_ownership_allowed():
		return
	keep_sun()
	var showing: bool = country.inside or places.values().any(func(place) -> bool: return place.inside)
	if not showing or get_tree().paused or DisplayServer.get_name()=="headless" or not ProjectSettings.get_setting("lone_star/look/watch",true):
		watch.time = 0.
		watch.frames = 0
		return
	judge(delta)


func judge(delta: float) -> void:
	# One long frame is something loading, and says nothing about the rest.
	if watch.done or delta>.25:
		return
	watch.time += delta
	watch.frames += 1
	if watch.time<6.:
		return
	var rate: float = watch.frames/watch.time
	watch.time = 0.
	watch.frames = 0
	if watch.was>0.:
		# The first stretch after a step is spent putting things away. The second one counts.
		watch.slow += 1
		if watch.slow<2:
			return
		if rate<watch.was*1.08:
			# It made no difference, so the look isn't what is slow. Put it back and leave it.
			spared -= 1
			watch.done = true
		watch.was = 0.
		watch.slow = 0
	elif rate<SLOW and fill>0:
		watch.slow += 1
		if watch.slow>=2:
			spared += 1
			watch.was = rate
			watch.slow = 0
	else:
		watch.slow = 0



# By day the cities wear the shader that shows them in full light. Its maps are read the first time they are wanted.
func skyline(day: float) -> void:
	lit = day
	var walls: ShaderMaterial = world.cities.kit.material
	walls.set_shader_parameter("daylight",day)
	walls.set_shader_parameter("moonlight",1. if by=="moon" else 0.)
	if day<=0.:
		if by_night!=null:
			walls.shader = by_night
			by_night = null
		return
	if by_night!=null or not ProjectSettings.get_setting("lone_star/look/cities",true):
		return
	var at := "res://world/look/maps/"+("phone/" if Picture.simple() else "")
	if fronts.is_empty():
		for id in ["brick_a","brick_n","plaster_a","plaster_n"]:
			fronts[id] = null
			ResourceLoader.load_threaded_request(at+id+".webp","Texture2D")
	for id: String in fronts:
		if fronts[id]==null:
			if ResourceLoader.load_threaded_get_status(at+id+".webp")==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return
			fronts[id] = ResourceLoader.load_threaded_get(at+id+".webp")
	by_night = walls.shader
	walls.shader = preload("res://world/look/facade.gdshader")
	for id: String in fronts:
		walls.set_shader_parameter(id.trim_suffix("_a"),fronts[id])
	walls.set_shader_parameter("grime",preload("res://world/look/maps/grime.png"))


func leave() -> void:
	ownership_live = false
	for id: String in places:
		places[id].leave()
	country.leave()
	country.untend()
