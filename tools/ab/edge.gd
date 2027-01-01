extends RefCounted
var shop
func set_on(_tree, zone, on: bool) -> void:
	var plots = zone.get_node("Game").plots
	if not shop:
		# A finished repair shop on the first plot, as a player would have it.
		var row: Dictionary = plots.plan.plots[0]
		shop = StaticBody3D.new()
		zone.add_child(shop)
		shop.position = Vector3(row.position[0],0,row.position[1])
		shop.rotation_degrees.y = row.yaw
		BuildSite.raise(shop,plots.catalog.repair_shop,plots.plan.factions.yard,3)
	BuildSite.coat("solid","yard",{}).set_shader_parameter("edge_wear",1.0 if on else 0.0)
	var found := 0
	for node in zone.find_children("Masonry","MultiMeshInstance3D",true,false):
		if node.is_visible_in_tree() and node.material_override is ShaderMaterial:
			node.material_override.set_shader_parameter("edge_wear",1.0 if on else 0.0)
			found += 1
	print("AB kit groups=",found," shared=",load("res://world/civic.gd").materials.keys())
	for skin in load("res://world/civic.gd").materials.values():
		if skin is ShaderMaterial:
			skin.set_shader_parameter("edge_wear",1.0 if on else 0.0)
