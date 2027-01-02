extends "res://world/look/place_look.gd"
# Nuk-ee's Atomic Travel Plaza, as the Asphalt Comanches run it: a war-rig yard on an oil-black forecourt, in the dust of its own traffic.


func _init() -> void:
	sector = "nukees"
	middle = Vector2(-633,-3545)
	sky_map = "sky_late"
	cast = Vector3(1.04,.94,.78)
	sun = Vector3(.90,.58,.30)
	exposure = 1.9
	bare = true
	haze = [Color(.66,.60,.50),.0014]
	if phone:
		phone_sun = [Color(1.,.87,.70),.74]
	lush = .5
	way = ["asphalt",46.,1.]
	lane = Vector2(-13.5,2.25)
	sow = Rect2(-82,-60,175,130)
	wanted.append("daub")
	works_kit = "res://world/look/maps/road.glb"


func shelter() -> Array:
	return [Vector2(-43,31),Vector2(-43,2),Vector2(-43,-5),Vector2(-20,47),Vector2(10,47),Vector2(34,47)]


func hold() -> Node3D:
	var works := preload("res://world/look/war_rig_yard.gd").new()
	works.build(relief,maps,kit)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	var n := 0
	for slot: Node in mounted.get_children():
		match slot.get_meta("asset_tag",""):
			"prop.fuel_pump_row":
				# Seven in ten still have their glass; the rest were opened up for parts.
				works.stand_for(["pump_a","pump_b","pump_a","pump_c","pump_b","pump_a","pump_d","pump_a","pump_b","pump_c"][(n*7+n/10)%10],kit,slot,56. if phone else 95.,0.,0. if n%3 else 180.)
				n += 1
			"landmark.nukees_beaver_sign":
				works.stand_for("beaver",kit,slot,700.)
			"prop.atomic_v8":
				works.stand_for("rig_a",kit,slot,120.)
			"vehicle.comanche_buggy":
				works.stand_for("rig_b" if str(slot.name).ends_with("3") else "rig_d",kit,slot,120.)
			"prop.bike":
				works.stand_for("bike",kit,slot,80.)
			"npc.cutter_rawls":
				# A block has no face, so he watches the road.
				works.stand_in("rawls",kit,slot,135.)
	return works
