extends RefCounted
var shops := {}
# The same finished shop built both ways, one shown at a time.
func set_on(_tree, zone, on: bool) -> void:
	var plots = zone.get_node("Game").plots
	if shops.is_empty():
		var row: Dictionary = plots.plan.plots[0]
		for soft in [false,true]:
			var spec: Dictionary = plots.catalog.repair_shop
			var kit := BuildWorks.new(plots.plan.factions.yard,spec.id,3)
			kit.bevelled = soft
			BuildSite.MAKERS[spec.id].call(spec.id,kit,3)
			BuildSite.plans["%s_3" % spec.id] = {"meshes":kit.meshes(spec.faction,plots.plan.factions.yard),"solids":kit.solids,"lamps":kit.lamps}
			var shop := StaticBody3D.new()
			zone.add_child(shop)
			shop.position = Vector3(row.position[0],0,row.position[1])
			shop.rotation_degrees.y = row.yaw
			BuildSite.raise(shop,spec,plots.plan.factions.yard,3)
			shops[soft] = shop
	shops[false].visible = not on
	shops[true].visible = on
