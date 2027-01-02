extends "res://world/look/place_look.gd"
# The San Antone River Walk: a drained canal between shuttered terraces, choked with carts and nested in, under the leaning tower where the
# Sisters keep their watch. src/world/cities/paseo.gd builds the canal and the terraces; this only dresses them.


func _init() -> void:
	sector = "river_walk"
	middle = Vector2(-972,7358)
	sky_map = "sky_late"
	sun = Vector3(.90,.66,.42)
	exposure = 1.75
	saturation = 1.
	lift = 1.5
	masonry = ["limestone",3.2]
	soot = .55
	lush = 1.5
	faded = .42
	burn = Vector3(.92,.86,.76)
	if phone:
		haze = [Color(.66,.62,.56),.0007]
		phone_sun = [Color(1.,.90,.76),.72]
	way = ["limestone",20.,0.]
	wash = .62
	spread = Vector2(70,120)
	lane = Vector2(0,1.2)
	walk = Vector2(-33,-62)
	sow = Rect2(-46,-52,92,112)
	afar = 620.
	wanted.append_array(["brick_a","brick_n","plaster_a","plaster_n","daub"])
	works_kit = "res://world/look/maps/river.glb"
	also_kit = "res://world/look/maps/convent.glb"


func shelter() -> Array:
	return [Vector2(-4.6,-34),Vector2(4.6,-20),Vector2(-4.6,-6),Vector2(4.6,8),Vector2(-4.6,22),Vector2(4.6,36),Vector2(19.4,-30),Vector2(19.4,-2),Vector2(19.4,26),Vector2(-19.4,-16),Vector2(-19.4,12)]


func hold() -> Node3D:
	var works := preload("res://world/look/river_works.gd").new()
	works.build(relief,maps,kit,also)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	works.backs(relief,kit)
	raise(works,true)
	var murk := ShaderMaterial.new()
	murk.shader = preload("res://world/look/murk.gdshader")
	murk.set_shader_parameter("ripples",preload("res://world/materials/rock023_nrm_rgh.webp"))
	murk.set_shader_parameter("grime",preload("res://world/look/maps/grime.png"))
	for slot: Node in mounted.get_children():
		if slot.get_meta("asset_tag","")=="landmark.canal_bed":
			for part: MeshInstance3D in slot.find_children("*","MeshInstance3D",true,false):
				if part.mesh is PlaneMesh:
					part.material_override = murk
	return works


# The tower shows from the Mission, and from a long way down the road.
func outline() -> Node3D:
	var works := bare_works(preload("res://world/look/river_works.gd"))
	works.backs(relief,kit)
	raise(works,false)
	return works


func raise(works: Node3D, whole: bool) -> void:
	for slot: Node in mounted.get_children():
		if slot.get_meta("asset_tag","")=="landmark.tower_americas":
			works.stand_for("needle",kit,slot,1400.)
			if whole:
				works.watch(slot)


func paint_on(tone: String, size: Vector3) -> int:
	match tone:
		"33312d","242321","43625a":
			return 1
		"172023":
			return 2
		"9d4930","905335","b98b5d":
			return 8
		"c25834","50857a","c48c31","6a8588","984135","dfaa51":
			# Awnings and parasols are canvas; what is upright is a painted shutter or a door frame.
			return 3 if size.y<.1 else 4
		"cbaf83":
			return 3 if size.y<.1 else 8
	return super(tone,size)
