extends "res://world/look/place_look.gd"
# Poseidon refinery, the Ordo Machina's cathedral: halls with round-headed windows, flares burning over them, and a dead forest of pumpjacks in black ground.


func _init() -> void:
	sector = "poseidon"
	middle = Vector2(1440,6990)
	sky_map = "sky"
	sun = Vector3(.84,.50,.25)
	cast = Vector3(1.06,.96,.84)
	under = Vector3(.07,.028,.008)
	exposure = 1.95
	saturation = .96
	haze = [Color(.60,.48,.36),.0022]
	masonry = ["brick",2.44]
	bare = true
	plated = true
	lush = .7
	soot = 1.2
	burn = Vector3(.60,.55,.50)
	if phone:
		haze = [Color(.62,.50,.38),.0011]
		phone_sun = [Color(1.,.82,.62),.72]
	way = ["earth",5.,.5]
	spread = Vector2(150,190)
	lane = Vector2(13,3.5)
	road = true
	sow = Rect2(-100,-70,130,170)
	wanted.append_array(["plaster_a","plaster_n"])
	works_kit = "res://world/look/maps/plant.glb"
	rooms_kit = "res://world/look/maps/rooms.glb"
	burning = true


func shelter() -> Array:
	return [Vector2(-12,-18),Vector2(6,-18),Vector2(-20,-8),Vector2(-7,2),Vector2(-60,3),Vector2(-46,3),Vector2(-13,-38),Vector2(-29,-38)]


func decks() -> Array:
	return [deck_of("reactor_control",Vector2(6.4,5.9),Vector2(0,5.),["prop.reactor_control"])].filter(func(deck): return not deck.is_empty())


func hold() -> Node3D:
	var works := preload("res://world/look/poseidon_works.gd").new()
	works.build(relief,maps,kit)
	mounted.add_child(works)
	works.global_transform = Transform3D(Basis.IDENTITY,works.origin)
	furnish(works,"reactor_control")
	var halls := ["hall_w","hall_s","hall_a","hall_b","hall_c"]
	var flares := {"11":["flare_a",51.],"12":["flare_b",43.],"13":["flare_c",47.]}
	for slot: Node in mounted.get_children():
		var number := String(slot.get_meta("instance_id","")).get_slice("_",String(slot.get_meta("instance_id","")).get_slice_count("_")-1)
		match slot.get_meta("asset_tag",""):
			"landmark.refinery_tower":
				works.stand_for(halls[int(number)/2],kit,slot,430.)
			"landmark.flare_stack":
				works.stand_for(flares[number][0],kit,slot,430.)
				works.light_flare(slot,flares[number][1])
			"landmark.catwalk":
				works.stand_for("catwalk",kit,slot,430.)
				works.hang(slot)
			"prop.oil_tank":
				works.stand_for("tank",kit,slot,260.)
			"prop.pumpjack_rusted":
				works.stand_for("jack_a" if int(number)%4==0 else "jack_b",kit,slot,220.)
			"prop.pump_beam":
				works.stand_for(["beam_a","beam_b","beam_c"][int(number)/2%3],kit,slot,220.)
			"prop.tanker_wreck":
				works.stand_for("tanker",kit,slot,220.)
			"npc.odessa":
				works.stand_in("odessa",kit,slot,195.)
	return works


# The control room is a brick shell of its own (interiors/reactor_control.tscn), in the same old picture at four times its size.
func weather(part: GeometryInstance3D) -> void:
	if OriginalModels.preserve_model(part):
		return
	if part is MeshInstance3D and part.mesh!=null:
		var old: StandardMaterial3D = part.get_active_material(0) as StandardMaterial3D
		if old!=null and old.albedo_texture!=null and "brick_color" in old.albedo_texture.resource_path:
			var box: AABB = part.mesh.get_aabb()
			var mat: ShaderMaterial = skin("loose").duplicate()
			mat.set_shader_parameter("loose",true)
			mat.set_shader_parameter("loose_paint",Vector3(.44,.27,.20))
			mat.set_shader_parameter("loose_kind",8)
			mat.set_shader_parameter("loose_size",box.size)
			mat.set_shader_parameter("loose_heart",box.get_center())
			mat.set_shader_parameter("brick",true)
			part.material_override = mat
			return
	super(part)
