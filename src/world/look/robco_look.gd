extends "res://world/look/place_look.gd"
# The RobCo arena, as the Ironhide Horde runs it: an open-air foundry and rig pit between broken stands, under the same storm as Dealey Crater.


func _init() -> void:
	sector = "robco"
	middle = Vector2(-1802,-6142)
	sky_map = "sky"
	cast = Vector3(.56,.88,.60)	# the emerald storm over the Metroplex, as a sky can really go before hail
	under = Vector3(.075,.038,.009)
	sun = Vector3(.60,.62,.36)
	exposure = 2.2
	wash = 1.5
	saturation = 1.06
	haze = [Color(.36,.53,.38),.0026]
	plated = true
	bare = true
	burn = Vector3(.52,.48,.45)
	soot = 1.2
	lush = .30
	if phone:
		exposure = 2.75
		wash = 2.
		phone_sun = [Color(1.,.97,.82),.56]
	way = ["asphalt",38.,.8]
	lane = Vector2(-7,4)
	sow = Rect2(-46,-74,92,104)
	wanted.append_array(["plaster_a","plaster_n","daub"])
	works_kit = "res://world/look/maps/dome.glb"
	also_kit = "res://world/look/maps/horde.glb"


func shelter() -> Array:
	return [Vector2(-31,-20),Vector2(17,-20),Vector2(-34,8),Vector2(25,0),Vector2(-10,-66),Vector2(-24,20),Vector2(16,16)]


func hold() -> Node3D:
	var works := preload("res://world/look/rig_pit.gd").new()
	works.build(relief,maps,kit,also)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	for slot: Node in mounted.get_children():
		match slot.get_meta("asset_tag",""):
			"landmark.robco_dome":
				works.stand_for("ring_%d" % roundi(slot.get_meta("fallback_greybox").size[1]),kit,slot,600.)
			"landmark.foundry_bay":
				works.stand_for("shed",kit,slot,260.)
			"prop.foundry_smelter":
				works.stand_for("smelter",kit,slot,320.)
			"prop.war_rig":
				works.stand_for("warrig_a",kit,slot,190.)
			"prop.foundry_sign":
				works.stand_for("sign",kit,slot,180.)
	return works
