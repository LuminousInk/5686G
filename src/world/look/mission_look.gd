extends "res://world/look/place_look.gd"
# Mission San José, as the Order of the Ashen Rose keeps it: old honey limestone, a clinic under canvas, oak, wax and roses.


func _init() -> void:
	sector = "mission"
	middle = Vector2(-771,7540)
	sky_map = "sky_late"
	sun = Vector3(.90,.66,.42)
	exposure = 1.75
	saturation = 1.02
	masonry = ["limestone",3.2]
	soot = .22
	lush = 2.6
	oak = true
	open_arch = true
	faded = .22
	wash = .56
	if phone:
		haze = [Color(.66,.62,.56),.0007]
		phone_sun = [Color(1.,.90,.76),.72]
	way = ["limestone",3.4,0.]
	sow = Rect2(-44,-24,88,72)
	wanted.append_array(["plaster_a","plaster_n","daub"])
	works_kit = "res://world/look/maps/convent.glb"


func shelter() -> Array:
	return [Vector2(-12,-8),Vector2(12,-8),Vector2(-12,6),Vector2(12,6),Vector2(-9,-9),Vector2(-18,21),Vector2(16,21),Vector2(-9,21),Vector2(9,21)]


func hold() -> Node3D:
	var works := preload("res://world/look/ashen_mission.gd").new()
	works.build(relief,maps,kit)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	for person: Node in mounted.get_children():
		if person.get_meta("asset_tag","")=="npc.mother_superia":
			works.stand_in("superior",kit,person)
	return works


func paint_on(tone: String, size: Vector3) -> int:
	match tone:
		"171817":
			return 2
		"911d20":
			return 3
		"582c1a":
			return 6
		"775038":
			# The same brown is a wall, a cornice and a door panel.
			return 6 if size.y<.7 and size.z<.12 and size.x<1.2 else 8
		"53867a":
			return 5
		"915638","764131","4a403b","883c26":
			return 1
		"644b34":
			return 6
		"302e2d":
			return 6 if size.x<.1 and size.y>.6 else 1
		"decda3","99412b","b8996e":
			return 3 if size.z>1. else 7
		"a32715":
			return 7
		"806e55":
			return 8
	return super(tone,size)
