extends "res://world/look/place_look.gd"
# Inner Space Cavern: a show cave by the highway, then a fallout shelter, now a den. Warm dusk outside, lamplight and pale fungus within.


func _init() -> void:
	sector = "cavern"
	middle = Vector2(-304,2136)
	sky_map = "sky_late"
	sun = Vector3(.88,.68,.44)
	cast = Vector3(.98,.98,.94)
	exposure = 1.75
	saturation = .98
	haze = [Color(.60,.58,.52),.0022]
	bare = true
	lush = 2.2
	soot = .35
	burn = Vector3(1.02,.98,.90)
	if phone:
		haze = [Color(.62,.60,.54),.0011]
		phone_sun = [Color(1.,.92,.80),.62]
	way = ["earth",3.4,.3]
	wash = .9
	spread = Vector2(70,120)
	lane = Vector2(0,1.6)
	road = true
	sow = Rect2(-46,-40,92,92)
	wanted.append_array(["plaster_a","plaster_n"])
	works_kit = "res://world/look/maps/cave.glb"
	also_kit = "res://world/look/maps/scrap.glb"


func shelter() -> Array:
	return [Vector2(-17,8),Vector2(17,6),Vector2(-17,-8),Vector2(17,-8),Vector2(-8,17),Vector2(8,17),Vector2(-7,-18),Vector2(8,-18),Vector2(12,24)]


func hold() -> Node3D:
	var works := preload("res://world/look/cavern_works.gd").new()
	works.build(relief,maps,kit,also)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	var beds := 0
	for slot: Node in mounted.get_children():
		match slot.get_meta("asset_tag",""):
			"landmark.cave_entrance":
				works.stand_for("mass_w" if slot.global_position.x<middle.x else "mass_e",kit,slot,240.)
			"landmark.shelter_lintel":
				works.stand_for("frame",kit,slot,180.)
			"prop.vault_bunk":
				works.stand_for(["bunk_a","bunk_b","bunk_c"][beds%3],kit,slot,60.)
				beds += 1
	return works
