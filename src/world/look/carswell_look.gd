extends "res://world/look/place_look.gd"
# Carswell: a bomber base that took a hit of its own. The runway stops at a wall of dark glass, under a sick amber-green haze.


func _init() -> void:
	sector = "carswell"
	middle = Vector2(-2856,-5786)
	sky_map = "sky_late"
	sun = Vector3(.86,.78,.44)
	cast = Vector3(.92,1.04,.72)
	under = Vector3(.020,.034,.010)
	exposure = 1.75
	saturation = .96
	haze = [Color(.58,.62,.40),.0034]
	bare = true
	plated = true
	lush = .8
	soot = .9
	burn = Vector3(.80,.80,.66)
	if phone:
		haze = [Color(.60,.64,.42),.0018]
		phone_sun = [Color(1.,.97,.74),.62]
	way = ["asphalt",15.,.7]
	wash = 1.1
	spread = Vector2(90,140)
	lane = Vector2(0,4)
	sow = Rect2(-66,-34,132,86)
	wanted.append_array(["plaster_a","plaster_n"])
	works_kit = "res://world/look/maps/bomber.glb"
	also_kit = "res://world/look/maps/scrap.glb"


func shelter() -> Array:
	return [Vector2(-50,-18),Vector2(-16,-18),Vector2(16,-18),Vector2(49,-18),Vector2(20,16),Vector2(52,16),Vector2(36,34),Vector2(-28,0),Vector2(-44,6),Vector2(-14,42)]


func hold() -> Node3D:
	var works := preload("res://world/look/carswell_works.gd").new()
	works.build(relief,maps,kit,also)
	works.runway(relief,maps)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	for slot: Node in mounted.get_children():
		match slot.get_meta("asset_tag",""):
			"landmark.crater_rim":
				works.stand_for("rim_%d" % roundi(slot.get_meta("fallback_greybox").size[1]),kit,slot,320.)
			"landmark.hangar_ruin":
				works.stand_for("ruin",kit,slot,260.)
	return works
