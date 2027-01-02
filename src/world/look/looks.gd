extends Node
# The places that have a near-photoreal look of their own. At most one is showing; everywhere else nothing changes.
# Each has a project setting that turns it off: lone_star/look/<sector>.
const PLACES := [preload("res://world/look/gate_look.gd"),preload("res://world/look/capitol_look.gd"),preload("res://world/look/mission_look.gd"),preload("res://world/look/dealey_look.gd"),preload("res://world/look/nukees_look.gd"),preload("res://world/look/robco_look.gd"),preload("res://world/look/waco_look.gd"),preload("res://world/look/connally_look.gd"),preload("res://world/look/belton_look.gd"),preload("res://world/look/poseidon_look.gd"),preload("res://world/look/comanche_look.gd"),preload("res://world/look/paluxy_look.gd"),preload("res://world/look/cota_look.gd"),preload("res://world/look/gruene_look.gd"),preload("res://world/look/cavern_look.gd"),preload("res://world/look/carswell_look.gd"),preload("res://world/look/mart_look.gd"),preload("res://world/look/wattz_look.gd"),preload("res://world/look/river_look.gd")]
const Country = preload("res://world/look/country_look.gd")
var world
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
const SHADERS := [preload("res://world/look/air.gdshader"),preload("res://world/look/bark.gdshader"),preload("res://world/look/daub.gdshader"),preload("res://world/look/facade.gdshader"),preload("res://world/look/fire.gdshader"),preload("res://world/look/grass.gdshader"),preload("res://world/look/leaves.gdshader"),preload("res://world/look/murk.gdshader"),preload("res://world/look/pool.gdshader"),preload("res://world/look/road.gdshader"),preload("res://world/look/rock.gdshader"),preload("res://world/look/scrap.gdshader"),preload("res://world/look/smoke.gdshader"),preload("res://world/look/surface.gdshader")]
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
	RenderingServer.global_shader_parameter_set("look_dark",1.)
	country = Country.new()
	country.setup(corridor)
	country.name = "Country"
	add_child(country)


# The sky every other place uses, even while one is showing its own.
func shared_sky() -> Environment:
	for id: String in places:
		if places[id].bright:
			return places[id].shared
	return country.shared if country.bright else world.daylight.environment


# The story moves the clock for its one night. A wall or a wreck stays the same thing in the dark: only the light goes round.
var by := "sun"	# what it is lit by: its own sun, its own moon, or the story
var dimmed := 1.
var heard := 16.4	# the clock a moment ago, and for how long it has stood still
var still := 0
const LOW := [.52,.32]	# the story's evening is lit for darker ground than the look's: how much of their colour things keep by nightfall


# None at half past five and all of it by half past seven. Dawn takes it off again.
static func nightfall(hour: float) -> float:
	return smoothstep(17.3,19.6,hour) if hour>12. else 1.-smoothstep(5.6,8.6,hour)


func after_dark() -> bool:
	return is_instance_valid(world.daylight) and absf(world.daylight.current_time-16.4)>.9


# Where two places lie close together the nearer one shows, with a few metres' grace so the choice never flickers.
func update(at: Vector3) -> void:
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
	# By day and deep at night the look lights itself. Sunset, dusk and dawn are the story's own.
	still = still+1 if absf(hour-heard)<.003 else 0
	heard = hour
	var now := "sun" if not after_dark() else ("moon" if nightfall(hour)>.6 else "story")
	# Dawn runs the clock back through the whole afternoon. The look's own sun waits until it has come to rest.
	if now=="sun" and by!="sun" and still<30:
		now = "story"
	if now!=by:
		by = now
		for look: Node in places.values()+[country]:
			if look.inside:
				look.light_down()
				if by!="story":
					look.light_up()
	var dim := lerpf(1.,LOW[0 if Picture.simple() else 1],nightfall(hour)) if by=="story" else 1.
	if not is_equal_approx(dim,dimmed):
		dimmed = dim
		RenderingServer.global_shader_parameter_set("look_dark",dimmed)
	for id: String in places:
		places[id].update(at,id==near)
	var taken := false
	for id: String in places:
		taken = taken or places[id].inside
	country.tend(at,not taken)
	keep_sun()
	if lit>0. and by_night==null:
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
	if not is_instance_valid(world.daylight):
		return
	for id: String in places:
		if places[id].bright:
			places[id].keep_sun()
	if country.bright:
		country.keep_sun()


func _process(delta: float) -> void:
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
	for id: String in places:
		places[id].leave()
	country.leave()
	country.untend()
