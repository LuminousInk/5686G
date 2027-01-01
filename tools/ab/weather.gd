extends RefCounted
var shop
var calls := 0
# The first two views are a calm day, the next two the morning after a storm.
func set_on(_tree, zone, on: bool) -> void:
	var plots = zone.get_node("Game").plots
	if not shop:
		var row: Dictionary = plots.plan.plots[0]
		shop = StaticBody3D.new()
		zone.add_child(shop)
		shop.position = Vector3(row.position[0],0,row.position[1])
		shop.rotation_degrees.y = row.yaw
		BuildSite.raise(shop,plots.catalog.repair_shop,plots.plan.factions.yard,3)
	RenderingServer.global_shader_parameter_set("storm",Vector4(.9 if calls>=4 else 0.0,0,Weather.HEADING.x,Weather.HEADING.y))
	BuildSite.coat("solid","yard",{}).set_shader_parameter("weathering",1.0 if on else 0.0)
	print("AB weathering=",on," after_storm=",calls>=4)
	calls += 1
