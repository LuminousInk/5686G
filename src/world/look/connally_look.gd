extends "res://world/look/place_look.gd"
# Connally field, the Brotherhood's bunkers a little north of Waco Bridge: hardened hangars, blast shelters and a dead transport, under the same sky.


func _init() -> void:
	sector = "fort_hood"
	middle = Vector2(38,-2284)
	sky_map = "sky_front"
	sun_at = Vector3(-.68,.40,.62)
	sun = Vector3(.84,.74,.60)
	exposure = 1.7
	saturation = .96
	haze = [Color(.55,.60,.66),.0017]
	plated = true
	bare = true
	soot = .5
	lush = 1.5
	burn = Vector3(.88,.86,.84)
	if phone:
		haze = [Color(.60,.63,.66),.0008]
		phone_sun = [Color(1.,.93,.84),.76]
	way = ["asphalt",46.,.0]
	wash = .9
	spread = Vector2(95,150)
	lane = Vector2(-9,3)
	road = true
	sow = Rect2(-60,-58,124,112)
	wanted.append_array(["plaster_a","plaster_n","daub"])
	works_kit = "res://world/look/maps/airbase.glb"
	also_kit = "res://world/look/maps/span.glb"
	rooms_kit = "res://world/look/maps/rooms.glb"
	burning = true


func shelter() -> Array:
	return [Vector2(-32,-46),Vector2(-2,-46),Vector2(4,-46),Vector2(38,-46),Vector2(-34,-10),Vector2(-16,0),Vector2(0,-10),Vector2(10,-2),Vector2(33,-10),Vector2(-44,20)]


func decks() -> Array:
	return ["blast_bunker_01","blast_bunker_03"].map(func(id): return deck_of(id,Vector2(9.9,6.4),Vector2(0,5.4),["triage.","prop.mireles","prop.waco_archive"])).filter(func(deck): return not deck.is_empty())


func hold() -> Node3D:
	var works := preload("res://world/look/connally_field.gd").new()
	works.build(relief,maps,kit,also)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	for id in ["blast_bunker_01","blast_bunker_03"]:
		furnish(works,id)
	for slot: Node in mounted.get_children():
		match slot.get_meta("asset_tag",""):
			"landmark.military_hangar":
				works.stand_for("hangar_a" if slot.position.x<50. else "hangar_b",kit,slot,380.)
			# The two shelters already have real walls, ramps and rooms (interiors/shell_binding.gd).
			"prop.radar":
				works.stand_for("radar",kit,slot,300.)
			"prop.north_apc":
				works.stand_for("transport",kit,slot,120.)
			"prop.humvee":
				works.stand_for("scout",kit,slot,110.)
			"prop.t51_pool":
				works.stand_for("rack",kit,slot,60.)
			"npc.bos_paladin":
				works.stand_for("paladin",also,slot,90.,0.,180.)
	return works


func paint_on(tone: String, size: Vector3) -> int:
	return 1 if tone in ["262f32","9c4f32","e64126","f4dfaf","fbb047","378085"] else super(tone,size)
