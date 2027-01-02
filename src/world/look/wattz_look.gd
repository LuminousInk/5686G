extends "res://world/look/place_look.gd"
# The Wattz Mega-Fab at Taylor: the one place whose machines never stopped. Washed glass, straight wire and neon, under a pale cold day.


func _init() -> void:
	sector = "wattz"
	middle = Vector2(686,1906)
	sky_map = "sky"
	sun = Vector3(.84,.74,.60)
	cast = Vector3(1.50,1.64,1.70)
	exposure = 1.7
	saturation = .96
	haze = [Color(.63,.67,.68),.0015]
	lift = 1.5
	bare = true
	soot = .25
	lush = .75
	burn = Vector3(.86,.83,.76)
	if phone:
		haze = [Color(.63,.67,.68),.0010]
		phone_sun = [Color(1.,.95,.86),.64]
	way = ["asphalt",30.,.35]
	spread = Vector2(70,120)
	lane = Vector2(2,3.5)
	sow = Rect2(-58,-52,120,104)
	wanted.append_array(["plaster_a","plaster_n","daub"])
	works_kit = "res://world/look/maps/fab.glb"


func shelter() -> Array:
	return [Vector2(-40,-34),Vector2(42,-28),Vector2(34,-22),Vector2(-36,9),Vector2(16,18),Vector2(30,24),Vector2(34,-2)]


func hold() -> Node3D:
	var works := preload("res://world/look/wattz_works.gd").new()
	works.build(relief,maps,kit,also)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	var bays := ["bay_a","bay_b","bay_c","bay_d"]
	var clerks := ["clerk_a","clerk_b"]
	for slot: Node in mounted.get_children():
		match slot.get_meta("asset_tag",""):
			"landmark.chip_fab":
				works.stand_for("plant",kit,slot,600.)
				works.breathe(slot)
			"landmark.executive_dome":
				works.stand_for("tower",kit,slot,600.)
			"landmark.loading_bay":
				works.stand_for(bays.pop_front(),kit,slot,260.)
			"landmark.wattz_billboard":
				works.stand_for("billboard",kit,slot,400.)
				works.shine(slot)
			"npc.robobrain_dave":
				works.stand_for("boss",kit,slot,70.)
			"npc.securitron_wattz":
				works.stand_for(clerks.pop_front(),kit,slot,70.)
			"npc.protectron":
				works.stand_for("meter",kit,slot,70.)
			"npc.assaultron":
				works.stand_for("shopper",kit,slot,70.)
	# The names and the lit tubes are thin: they are drawn whole for as long as they can be read.
	for node: Node in works.get_children():
		if node is MeshInstance3D and node.name in ["plant","tower","billboard","bay_a","bay_b","bay_c","bay_d"]:
			node.lod_bias = 6. if phone else 16.
		elif node is MeshInstance3D and node.name in ["boss","clerk_a","clerk_b","meter","shopper"]:
			node.lod_bias = 2. if phone else 4.
	return works
