extends "res://world/look/place_look.gd"
# Dealey Crater, as the Ironhide Horde holds it: a foundry of ship's plate under a green storm, lit from below by its own fires.


func _init() -> void:
	sector = "dealey"
	middle = Vector2(-938,-6600)
	sky_map = "sky"
	cast = Vector3(.78,.84,.66)
	under = Vector3(.085,.040,.008)
	sun = Vector3(.54,.54,.36)
	exposure = 1.9
	lift = 2.4
	saturation = 1.
	haze = [Color(.50,.54,.43),.0026]
	plated = true
	bare = true
	burn = Vector3(.46,.44,.43)
	soot = 1.25
	lush = .35
	if phone:
		phone_sun = [Color(.98,1.,.86),.50]
	way = ["asphalt",7.,.6]
	sow = Rect2(-52,-44,104,92)
	wanted.append_array(["plaster_a","plaster_n","daub"])
	works_kit = "res://world/look/maps/horde.glb"
	rooms_kit = "res://world/look/maps/rooms.glb"
	burning = true


func shelter() -> Array:
	return [Vector2(-20,-8),Vector2(20,-8),Vector2(-20,20),Vector2(20,20)]


func decks() -> Array:
	return [deck_of("corporate_vault",Vector2(9.4,9.4),Vector2(5.5,8.),["payroll.","prop.north","prop.waco"])].filter(func(deck): return not deck.is_empty())


func hold() -> Node3D:
	var works := preload("res://world/look/iron_citadel.gd").new()
	works.build(relief,maps,kit)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	furnish(works,"corporate_vault")
	var guard := ["brute_a","brute_b","brute_c"]
	var n := 0
	for person: Node in mounted.get_children():
		match person.get_meta("asset_tag",""):
			"npc.ironhide":
				works.stand_in(guard[n%3],kit,person)
				n += 1
			"npc.hephaestus":
				works.stand_in("overlord",kit,person)
	return works


func paint_on(tone: String, size: Vector3) -> int:
	match tone:
		"514c44","242325","302e2d","99412b","383b30":
			return 1
		"8b8472","93877b":
			return 8
		"495154","2e393a","202728":
			return 2
	return super(tone,size)
