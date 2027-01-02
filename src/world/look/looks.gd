extends Node
# The places that have a near-photoreal look of their own. At most one is showing; everywhere else nothing changes.
# Each has a project setting that turns it off: lone_star/look/<sector>.
const PLACES := [preload("res://world/look/gate_look.gd"),preload("res://world/look/capitol_look.gd"),preload("res://world/look/mission_look.gd"),preload("res://world/look/dealey_look.gd"),preload("res://world/look/nukees_look.gd"),preload("res://world/look/robco_look.gd"),preload("res://world/look/waco_look.gd"),preload("res://world/look/connally_look.gd"),preload("res://world/look/belton_look.gd"),preload("res://world/look/poseidon_look.gd"),preload("res://world/look/comanche_look.gd"),preload("res://world/look/paluxy_look.gd"),preload("res://world/look/cota_look.gd"),preload("res://world/look/gruene_look.gd"),preload("res://world/look/cavern_look.gd"),preload("res://world/look/carswell_look.gd")]
const Country = preload("res://world/look/country_look.gd")
var world
var places := {}
var country: Node	# the open road, wherever no place is showing
var fronts := {}	# the walls of the cities by day: world/look/facade.gdshader and its maps
var lit := 0.
var by_night: Shader
var last := {}	# the sky that showed a moment ago


func setup(corridor) -> void:
	world = corridor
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


# The sky every other place uses, even while one is showing its own.
func shared_sky() -> Environment:
	for id: String in places:
		if places[id].inside:
			return places[id].shared
	return country.shared if country.inside else world.daylight.environment


# The story moves the clock for its one night. Then nobody's sky shows but the night's own.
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
	var dark := after_dark()
	if dark:
		leave()
	for id: String in places:
		places[id].update(at,id==near and not dark)
	var taken := false
	for id: String in places:
		taken = taken or places[id].inside
	country.tend(at,not dark,not taken)
	if lit>0. and by_night==null:
		skyline(lit)


# By day the cities wear the shader that shows them in full light. Its maps are read the first time they are wanted.
func skyline(day: float) -> void:
	lit = day
	var walls: ShaderMaterial = world.cities.kit.material
	walls.set_shader_parameter("daylight",day)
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
