extends Node
# The places that have a near-photoreal look of their own. At most one is showing; everywhere else nothing changes.
# Each has a project setting that turns it off: lone_star/look/<sector>.
const PLACES := [preload("res://world/look/gate_look.gd"),preload("res://world/look/capitol_look.gd"),preload("res://world/look/mission_look.gd"),preload("res://world/look/dealey_look.gd"),preload("res://world/look/nukees_look.gd"),preload("res://world/look/robco_look.gd"),preload("res://world/look/waco_look.gd")]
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


func update(at: Vector3) -> void:
	for id: String in places:
		places[id].update(at)


func leave() -> void:
	for id: String in places:
		places[id].leave()
