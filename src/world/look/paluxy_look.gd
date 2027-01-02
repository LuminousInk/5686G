extends "res://world/look/place_look.gd"
# The Paluxy canyon: white chalk in beds, dead cedar, a transport that came down short, and whatever keeps the bones clean.


func _init() -> void:
	sector = "paluxy"
	middle = Vector2(-3174,-3452)
	sky_map = "sky_late"
	sun = Vector3(.90,.74,.50)
	cast = Vector3(1.,1.,.94)
	exposure = 1.6
	saturation = .94
	haze = [Color(.68,.66,.58),.0018]
	bare = true
	lush = 1.6
	soot = .35
	burn = Vector3(1.32,1.28,1.16)
	if phone:
		haze = [Color(.70,.68,.60),.0009]
		phone_sun = [Color(1.,.94,.82),.62]
	way = ["earth",7.,.7]
	wash = 1.15
	spread = Vector2(110,170)
	lane = Vector2(0,4)
	road = true
	sow = Rect2(-18,-80,36,160)
	afar = 420.
	works_kit = "res://world/look/maps/canyon.glb"


func shelter() -> Array:
	var out := []
	for i in 7:
		for side in [-1,1]:
			out.append(Vector2(side*[21.,22.,19.,26.,27.,22.,21.][i],-66.+i*22.+side*5.))
	return out


func hold() -> Node3D:
	var works := preload("res://world/look/paluxy_works.gd").new()
	works.build(relief,maps,kit)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	raise(works)
	return works


func outline() -> Node3D:
	var works := bare_works(preload("res://world/look/paluxy_works.gd"))
	raise(works)
	return works


func raise(works: Node3D) -> void:
	for slot: Node in mounted.get_children():
		match slot.get_meta("asset_tag",""):
			"landmark.chalk_ledge":
				# Rows run south from z -70, 22 metres apart (world/paluxy.gd).
				var row := roundi((slot.global_position.z+3448.+70.)/22.)
				works.stand_for("cliff_%d%s" % [row,"w" if slot.global_position.x<middle.x else "e"],kit,slot,360.)
			"prop.vertibird_wreck":
				works.stand_for("wreck",kit,slot,160.)


# The canyon's own pieces (world/paluxy_kit.gd) are boxes painted one by one: iron for the workings, rock for the adit.
func mount(root: Node3D) -> void:
	super(root)
	if mounted!=root or not seen.has("all") or seen.has("canyon"):
		return
	seen["canyon"] = true
	for group: MultiMeshInstance3D in root.find_children("*","MultiMeshInstance3D",true,false):
		if OriginalModels.preserve_model(group) or group.material_override!=null or not group.get_parent().name=="VisualRoot":
			continue
		var tag := str(group.get_parent().get_parent().get_meta("asset_tag",""))
		if not tag.contains("paluxy_"):
			continue
		var stone := tag=="landmark.paluxy_adit" or tag=="landmark.paluxy_shelf"
		var rows := group.multimesh
		group.material_override = skin("stone")
		for i in rows.instance_count:
			var tint := rows.get_instance_color(i)
			tint.a = (8 if stone else 1)/8.
			rows.set_instance_color(i,tint)
