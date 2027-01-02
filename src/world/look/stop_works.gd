extends "res://world/look/works.gd"
# One stop by the open road, modelled: what stands on the lot that world/roadside_kit.gd laid out in plain blocks.
# Near to, the model is drawn and the blocks are not. Far off it is the other way round. Everything a body runs into is
# still the blocks' own, and so are the words on the signs. A slot that holds a real model of its own is left alone.

const PHONE_REACH := 85.
const DESK_REACH := 150.
var veiled: Array[GeometryInstance3D] = []


# site: the row the road keeps for this stop. kit: every modelled piece by name.
func stand(anchor: Node3D, site: Dictionary, number: int, maps: Dictionary, kit: Dictionary) -> void:
	name = "Stop"
	meshes = kit
	scrap = coat(maps)
	scrap.set_shader_parameter("upkeep",.6)
	scrap.set_shader_parameter("ruddy",.8)
	scrap.set_shader_parameter("rust",.55)
	scrap.set_shader_parameter("floor_y",anchor.global_position.y+.12)
	anchor.add_child(self)
	var waco: bool = site.caption=="WACO IRON EXCHANGE"	# its shelves and its counter hold what is for sale there
	for body: Node in anchor.get_children():
		if not body is StaticBody3D or not body.get_meta("placeholder_pending",false) or not body.has_node("VisualRoot"):
			continue
		var at: Transform3D = body.transform
		match str(body.get_meta("asset_tag")):
			"prop.fuel_pump_row":
				put("pump_a" if (number+body.get_index())%2 else "pump_b",at)
			"prop.counter":
				put("table_c" if waco else ("table_b" if site.kind=="market" else "table_a"),at)
			"landmark.wattz_billboard":
				var draw := RandomNumberGenerator.new()
				draw.seed = number	# the same throw the blocks took their colour from
				put("board_%d"%draw.randi_range(0,3),at)
			"landmark.red_rocket":
				put("station",at)
				lot(at,number,"sign_red")
			"landmark.travel_store":
				put("market_bare" if waco else "market",at)
				lot(at,number,"sign_teal")
			"landmark.shelter_lintel":
				put("rest",at)
				lot(at,number,"sign_teal")
			_:
				continue
		veil(body)


func reach() -> float:
	return PHONE_REACH if phone else DESK_REACH


func lot(at: Transform3D, number: int, board: String) -> void:
	var side := 1. if number%2 else -1.
	put(board,at*Transform3D(Basis.IDENTITY,Vector3(9.4*side,0,1.35)))
	put("fence_b" if number%3 else "fence_a",at*Transform3D(Basis.IDENTITY,Vector3(-9.4*side,0,-1.5)))
	for d in [-1,1]:
		put("kerb_a" if d<0 else "kerb_b",at*Transform3D(Basis.IDENTITY,Vector3(9.25*d,0,5.7)))
	for i in 3:
		put("drum_%d"%i,at*Transform3D(Basis(Vector3.UP,number+i),Vector3(-9.4*side+side*(.7+.72*(i%2)),0,-1.1+floori(i*.5)*.79)))


func put(id: String, at: Transform3D) -> void:
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = meshes[id]
	node.material_override = scrap
	node.transform = at
	node.lod_bias = .30 if phone else .8
	var big := id.begins_with("board") or id in ["station","market","market_bare","rest"]
	node.visibility_range_end = reach() if big or id.begins_with("sign") or id.begins_with("fence") else reach()*.7
	if phone and not big:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node,true)


func veil(body: Node3D) -> void:
	var small: bool = body.get_meta("asset_tag") in ["prop.fuel_pump_row","prop.counter"]
	for part: GeometryInstance3D in body.find_children("*","GeometryInstance3D",true,false):
		if part is Label3D:
			continue
		part.visibility_range_begin = reach()*(.7 if small else 1.)
		veiled.append(part)


# The blocks as they were.
func take_down() -> void:
	for part in veiled:
		if is_instance_valid(part):
			part.visibility_range_begin = 0.
	queue_free()
