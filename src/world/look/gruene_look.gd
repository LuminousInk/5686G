extends "res://world/look/place_look.gd"
# Gruene Hall: a dance hall on a hillside, the crimson vines coming over one end of it, and a pilgrims' convoy that got no further.


func _init() -> void:
	sector = "gruene"
	middle = Vector2(-270,5724)
	sky_map = "sky_late"
	sun = Vector3(.92,.66,.42)
	cast = Vector3(1.05,.94,.90)
	under = Vector3(.030,.006,.008)
	exposure = 1.75
	saturation = 1.02
	haze = [Color(.66,.56,.52),.0024]
	bare = true
	lush = 1.9
	soot = .4
	burn = Vector3(.98,.92,.84)
	if phone:
		haze = [Color(.68,.58,.54),.0012]
		phone_sun = [Color(1.,.90,.78),.64]
	way = ["earth",-6.,0.]
	spread = Vector2(95,150)
	lane = Vector2(33,4)
	road = true
	sow = Rect2(-48,-52,92,104)
	wanted.append_array(["plaster_a","plaster_n","daub"])
	works_kit = "res://world/look/maps/hall.glb"
	also_kit = "res://world/look/maps/convent.glb"


func shelter() -> Array:
	return [Vector2(-10,-36),Vector2(-24,-14),Vector2(-10,4),Vector2(4,-8),Vector2(12,2),Vector2(-34,-26),Vector2(6,16),Vector2(-28,6)]


func hold() -> Node3D:
	var works := preload("res://world/look/gruene_works.gd").new()
	works.build(relief,maps,kit,also)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	var stands := 0
	for slot: Node in mounted.get_children():
		match slot.get_meta("asset_tag",""):
			"landmark.wooden_hall":
				works.stand_for("hall",kit,slot,260.)
			"landmark.dance_floor":
				works.stand_for("deck",kit,slot,200.)
			"foliage.crimson_vines":
				works.stand_for("vines_a" if stands%2==0 else "vines_b",kit,slot,160.)
				stands += 1
	return works
