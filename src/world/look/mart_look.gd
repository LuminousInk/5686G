extends "res://world/look/place_look.gd"
# The Super-Duper Mart: a supermarket on top of its own parking deck, one corner of its roof down. Ghouls sleep at the back,
# scavengers hold the ramp, and Wattz has put its name on what is left.


func _init() -> void:
	sector = "mart"
	middle = Vector2(-101,2624)
	sky_map = "sky_late"
	sun = Vector3(.92,.70,.46)
	cast = Vector3(1.01,.99,.94)
	exposure = 1.74
	saturation = .95
	haze = [Color(.62,.59,.53),.0014]
	lift = 1.5
	bare = true
	soot = .45
	lush = 1.1
	burn = Vector3(.84,.79,.70)
	if phone:
		haze = [Color(.62,.59,.53),.0009]
		phone_sun = [Color(1.,.91,.77),.66]
	way = ["asphalt",11.,.8]
	spread = Vector2(62,110)
	lane = Vector2(0,3.4)
	road = true
	walk = Vector2(-33,-46)
	sow = Rect2(-50,-46,100,104)
	wanted.append_array(["plaster_a","plaster_n","daub"])
	works_kit = "res://world/look/maps/mart.glb"
	also_kit = "res://world/look/maps/scrap.glb"


func shelter() -> Array:
	return [Vector2(-26,14),Vector2(-27,-4),Vector2(-27,-16),Vector2(27,10),Vector2(28,-8),Vector2(-8,24),Vector2(8,24),Vector2(14,36)]


func shop() -> Node3D:
	for node: Node in world.sectors.loaded[sector].get_children():
		if node is Marker3D and node.name.contains("mart_shell") and node.has_node("PermanentShell/FloorCenter"):
			return node.get_node("PermanentShell")
	return null


func decks() -> Array:
	var room := shop()
	if room==null:
		return []
	var things := []
	for slot: Node in world.sectors.loaded[sector].get_children():
		if slot.get_meta("asset_tag","") in ["prop.food","prop.water","prop.shopping_cart"]:
			things.append(slot.global_position)
	var at: Vector3 = room.get_node("FloorCenter").global_position
	return [{"y":at.y,"start":Vector2(at.x,at.z+13.),"area":Rect2(at.x-23.4,at.z-15.3,46.8,30.6),"things":things}]


func hold() -> Node3D:
	var works := preload("res://world/look/mart_works.gd").new()
	var room := shop()
	works.sales = room.get_node("FloorCenter").global_position if room!=null else Vector3.INF
	works.build(relief,maps,kit,also)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	if room!=null:
		works.house(room,kit)
	var rows := 0
	for slot: Node in mounted.get_children():
		match slot.get_meta("asset_tag",""):
			"landmark.super_duper_mart":
				works.stand_for("flank_l" if slot.global_position.x<middle.x else "flank_r",kit,slot,220.)
			"landmark.mart_shell":
				works.stand_for("rear",kit,slot,220.)
			"prop.aisle":
				works.stand_for("aisle_a" if rows%2==0 else "aisle_b",kit,slot,70.)
				rows += 1
			"prop.shopping_cart":
				works.stand_for("one_cart",kit,slot,40.)
	return works
