extends "res://world/look/place_look.gd"
# The New Austin Capitol, as the Texas Rangers hold it: shell-pocked pink granite behind a disciplined line, late in the day.


func _init() -> void:
	sector = "capitol"
	middle = Vector2(8,3320)
	sky_map = "sky_late"
	sun = Vector3(.86,.58,.33)
	exposure = 1.9
	saturation = 1.
	masonry = ["granite",3.2]
	soot = .35
	lush = 2.2
	if phone:
		haze = [Color(.62,.60,.58),.0007]
		phone_sun = [Color(1.,.88,.74),.72]
	way = ["granite",6.,0.]
	sow = Rect2(-52,-34,104,84)
	wanted.append_array(["plaster_a","plaster_n","daub"])
	works_kit = "res://world/look/maps/fort.glb"


func shelter() -> Array:
	return [Vector2(-9,12),Vector2(9,12),Vector2(-24,12),Vector2(24,12),Vector2(-18,-16),Vector2(18,-16)]


func hold() -> Node3D:
	# The old sandbags were a row of flat stones. Real ones stand in the same place, and the same body still stops you.
	for wall: Node in mounted.get_children():
		if wall.get_meta("asset_tag","")=="prop.sandbag_wall":
			for group in wall.find_children("*","MultiMeshInstance3D",true,false):
				group.visible = false
	var works := preload("res://world/look/ranger_fort.gd").new()
	works.build(relief,maps,kit)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	return works


func paint_on(tone: String, size: Vector3) -> int:
	match tone:
		"26272a":
			return 2 if size.y>1.4 and size.x>.7 and size.x<12. and size.z<1. else 1
		"42464a","343338":
			return 2
		"59827b":
			return 5
		"ffc971":
			return 6
		"96381d":
			return 3
		"6a4429","41312b","865941","946449","4b3329","593e33","4a403b","915638","764131","883c26","496963","4e6a65","277486","99412b","302e2d","dcbfa4":
			return 1
		"513c30","54311b","cfb890","806e55","85734f","b8996e","8b7457","897758":
			return 7
	return super(tone,size)
