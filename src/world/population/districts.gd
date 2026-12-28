extends RefCounted

# Larger groups of buildings use the same streaming lifecycle as an
# individual post. Measure the load radius from the local work area.
const EXCHANGE = preload("res://world/population/exchange.gd")
const ASPHALT = preload("res://world/population/motor_pool.gd")


static func register(catalog,site: Dictionary) -> void:
	var at := Vector2(site.xz[0],site.xz[1])
	match site.id:
		"stockyards":
			catalog.register("exchange",at+Vector2.LEFT*5.,0.,EXCHANGE.staff,384.)
		"nukees":
			catalog.register("pit_lane",at,0.,ASPHALT.staff,465.)
		"fort_hood":
			catalog.register("air_recovery",at,0.,preload("res://world/population/connally.gd").staff,422.)
		"waco_bridge":
			catalog.register("vehicle_inspection",at,0.,preload("res://world/population/bridge_detail.gd").staff,383.)
		"dealey":
			catalog.register("casting_yard",at,0.,preload("res://world/population/iron_gate.gd").staff,466.)
		"mission":
			catalog.register("hospital",at,0.,preload("res://world/population/sanctuary.gd").staff,430.)
		"gruene":
			catalog.register("pilgrimage",at,0.,preload("res://world/population/refuge.gd").staff,399.)
