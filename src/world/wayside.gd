extends RefCounted

# Coordinates are in the same southern atlas frame as the road curves.
const NAMES := {"rocket":"Red Rocket","market":"Trading post","board":"Billboard","rest":"Rest stop"}
var active := {}
var previous := Vector3.INF
var kit = preload("res://world/roadside_kit.gd").new()

static func name_of(site:Dictionary) -> String:
	return "Red Rocket · "+site.caption if site.kind=="rocket" else site.caption

func stream(world, player:Vector3) -> void:
	if player.distance_squared_to(previous)<32.*32.:
		return
	previous = player
	var here:Vector3 = player-world.position
	for i in world.stops.size():
		var site:Dictionary = world.stops[i]
		var gap := Vector2(site.x-here.x,site.z-here.z).length()
		if active.has(i):
			if gap>510:
				active[i].queue_free()
				active.erase(i)
		elif gap<425:
			var anchor := Node3D.new()
			anchor.name = "Wayside_%02d"%i
			anchor.position = Vector3(site.x,world.relief.grade(site.x,site.z),site.z)
			anchor.rotation.y = site.yaw
			anchor.set_meta("stop_id",i)
			world.add_child(anchor)
			kit.build(anchor,world,site.kind,site.caption,i)
			active[i] = anchor

func clear() -> void:
	for anchor in active.values():
		anchor.queue_free()
	active.clear()
	previous = Vector3.INF
