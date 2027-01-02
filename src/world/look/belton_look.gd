extends "res://world/look/place_look.gd"
# Belton Dam, west of the yard: a cracked wall with no lake behind it, ghouls in the spillway, and an Ironhide with his powder by the pump room.


func _init() -> void:
	sector = "belton"
	middle = Vector2(-403,100)
	# The yard is four hundred metres off and keeps its own sky, and its memory.
	load_at = 335.
	enter_at = 240.
	leave_at = 300.
	sky_map = "sky_front"
	sun_at = Vector3(-.68,.40,.62)
	sun = Vector3(.92,.74,.52)
	cast = Vector3(1.,.99,.96)
	exposure = 1.65
	saturation = .94
	haze = [Color(.66,.62,.55),.0017]
	bare = true
	plated = true
	lush = 5.
	soot = .8
	burn = Vector3(.96,.94,.90)
	if phone:
		haze = [Color(.68,.64,.57),.0008]
		phone_sun = [Color(1.,.90,.75),.74]
	way = ["earth",4.,.5]
	spread = Vector2(75,120)
	lane = Vector2(1,3.5)
	sow = Rect2(-50,-52,100,92)
	works_kit = "res://world/look/maps/dam.glb"
	also_kit = "res://world/look/maps/horde.glb"


func shelter() -> Array:
	return [Vector2(-33,-4),Vector2(-20,3),Vector2(-20,27),Vector2(-10,-3),Vector2(10,-3),Vector2(20,-2),Vector2(31,-2),Vector2(-18,16),Vector2(14,10),Vector2(-34,20),Vector2(-8,-18),Vector2(9,-18)]


func hold() -> Node3D:
	var works := preload("res://world/look/belton_works.gd").new()
	works.build(relief,maps,kit,also)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	for slot: Node in mounted.get_children():
		match slot.get_meta("asset_tag",""):
			"landmark.concrete_dam":
				var which: int = [-20.,0.,20.,INF].find_custom(func(x): return slot.global_position.x+403.<x)
				works.stand_for(["mono_w","mono_a","mono_b","mono_e"][which],kit,slot,420.)
				works.raise(slot,[18.2,14.4,10.5,9.][which])
			"landmark.spillway":
				works.stand_for("spillway",kit,slot,420.)
				works.gate_house(slot)
			"landmark.pump_room":
				works.stand_for("powerhouse",kit,slot,420.)
			"npc.demolitionist":
				works.stand_in("brute_b",also,slot,160.)
	return works
