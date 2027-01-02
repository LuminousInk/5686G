extends Node
# The places that have a near-photoreal look of their own. At most one is showing; everywhere else nothing changes.
# Each has a project setting that turns it off: lone_star/look/<sector>.
const PLACES := [preload("res://world/look/gate_look.gd"),preload("res://world/look/capitol_look.gd"),preload("res://world/look/mission_look.gd"),preload("res://world/look/dealey_look.gd"),preload("res://world/look/nukees_look.gd"),preload("res://world/look/robco_look.gd"),preload("res://world/look/waco_look.gd"),preload("res://world/look/connally_look.gd"),preload("res://world/look/belton_look.gd"),preload("res://world/look/poseidon_look.gd"),preload("res://world/look/comanche_look.gd"),preload("res://world/look/paluxy_look.gd"),preload("res://world/look/cota_look.gd"),preload("res://world/look/gruene_look.gd"),preload("res://world/look/cavern_look.gd"),preload("res://world/look/carswell_look.gd")]
var world
var places := {}


func setup(corridor) -> void:
	world = corridor
	for script: GDScript in PLACES:
		var place = script.new()
		place.setup(corridor)
		place.name = place.sector.capitalize()
		add_child(place)
		places[place.sector] = place


# The sky every other place uses, even while one is showing its own.
func shared_sky() -> Environment:
	for id: String in places:
		if places[id].inside:
			return places[id].shared
	return world.daylight.environment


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
	for id: String in places:
		places[id].update(at,id==near)


func leave() -> void:
	for id: String in places:
		places[id].leave()
