extends "res://world/look/place_look.gd"
# Comanche Peak: two dead reactors that still breathe steam, a cracked containment, and a reservoir that lights itself.


func _init() -> void:
	sector = "comanche_peak"
	middle = Vector2(-3170,-3678)
	sky_map = "sky_late"
	sun = Vector3(.84,.70,.44)
	cast = Vector3(.94,1.01,.90)
	under = Vector3(.0,.018,.014)
	exposure = 1.75
	saturation = .94
	haze = [Color(.60,.64,.54),.0020]
	bare = true
	plated = true
	lush = 1.8
	soot = .7
	burn = Vector3(1.02,.99,.90)
	if phone:
		haze = [Color(.62,.66,.56),.0010]
		phone_sun = [Color(1.,.94,.80),.64]
	way = ["asphalt",9.,.3]
	wash = .9
	spread = Vector2(150,210)
	lane = Vector2(-8,3.5)
	road = true
	sow = Rect2(-75,-60,150,105)
	afar = 620.
	works_kit = "res://world/look/maps/reactor.glb"


func shelter() -> Array:
	return [Vector2(-58,-18),Vector2(-24,-20),Vector2(20,-20),Vector2(52,-20),Vector2(-40,10),Vector2(-22,10),Vector2(18,10),Vector2(36,10),Vector2(9,-46),Vector2(-20,-62),Vector2(14,-62)]


func hold() -> Node3D:
	var works := preload("res://world/look/comanche_works.gd").new()
	works.build(relief,maps,kit)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	raise(works,true)
	return works


func outline() -> Node3D:
	var works := bare_works(preload("res://world/look/comanche_works.gd"))
	raise(works,false)
	return works


func raise(works: Node3D, whole: bool) -> void:
	for slot: Node in mounted.get_children():
		var west: bool = slot is Node3D and slot.global_position.x<-3173.
		match slot.get_meta("asset_tag",""):
			"landmark.cooling_tower":
				works.stand_for("tower_a" if west else "tower_b",kit,slot,520.)
				works.breathe(slot)
			"landmark.containment_dome":
				works.stand_for("dome_a" if west else "dome_b",kit,slot,460.)
				if whole:
					works.crack(slot)
			"landmark.cooling_lake":
				if whole:
					works.stand_for("rim",kit,slot,420.)
					# Preserve the dry original world; no new water surface or pool lighting.
