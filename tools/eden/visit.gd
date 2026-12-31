extends SceneTree

# Exercise stream-in, unload during travel, a revisit, and the source fallback.
var world
var actor
var game
var mode := "stock"
var high_us := 0
var frames := 0
var upload_us := 0
var high_upload := 0
var total_us := 0
var peak_faces := 0
var minimum := INF


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if "--mounted" in args:
		mode = "mounted"
	if "--invalid" in args:
		mode = "invalid"
	run.call_deferred()


func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	for i in 16:
		await physics_frame
	game = scene.get_node("Game")
	world = game.corridor
	actor = game.player
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	if not await check_visit():
		quit(1)
		return
	# Depart until the normal load radius and its extra 150 m have cleared.
	if not await leave():
		quit(1)
		return
	if mode=="mounted":
		# Interrupt an early load; there must be no dangling worker requests.
		warp(Vector3(-722,16,5409))
		for tick in 1200:
			await process_frame
			if get_first_node_in_group("eden_canopy"):
				break
		if not await leave():
			quit(1)
			return
	# Also revisit without one or both files, and with a rejected file.
	if not await check_visit() or not await leave():
		quit(1)
		return
	if mode!="mounted":
		print("PASS Eden sector ",mode," kept source placements")
		quit(0)
		return
	print("PASS Eden sector ",mode,". Trees clear road centre by ",minimum,
			" m. Tree faces peak ",peak_faces,". Update microseconds mean ",
			float(total_us)/maxi(frames,1),", peak ",high_us,
			". Upload microseconds mean ",float(upload_us)/maxi(frames,1),", peak ",high_upload)
	quit(0)


func warp(at: Vector3) -> void:
	actor.position = at
	world.refresh(at)


func leave() -> bool:
	warp(Vector3.ZERO)
	for i in 5:
		await process_frame
	return check(not world.sectors.loaded.has("eden") and get_nodes_in_group("eden_canopy").is_empty(),
			"unloaded Eden and its trees")


func check_visit() -> bool:
	warp(world.sectors.location("eden",[0,1.7,20]))
	var grove
	for tick in 3600:
		await process_frame
		if not world.sectors.loaded.has("eden") or world.sectors.building.has("eden"):
			continue
		grove = get_first_node_in_group("eden_canopy")
		if mode=="stock" or (grove and (grove.ready_to_visit or grove.failed)):
			break
	if not check(world.sectors.loaded.has("eden") and not world.sectors.failed,"streamed"):
		return false
	var sector: Node3D = world.sectors.loaded.eden
	var first := sector.get_node("crimson_banyan_01")
	if mode=="stock" and not check_gate_accounting():
		return false
	if mode!="mounted":
		if mode=="invalid" and not check(grove and grove.failed,"unexpected file rejected"):
			return false
		return check((mode!="stock" or not grove) and first.get_meta("placeholder_pending")
				and first.get_node("VisualRoot").get_child(0).mesh is BoxMesh,
				"pending tree slot preserved")
	if not check(grove and grove.ready_to_visit and grove.trunks.swapped==10,"all ten canopy replacements"):
		return false
	if not check(grove.sources.size()==grove.stand.MODELS.size() and grove.crowns.displayed>800,"visible grove"):
		return false
	if not check_clearance(grove) or not check_assets(grove):
		return false
	for id: String in grove.stand.anchors:
		var tree: StaticBody3D = sector.get_node(NodePath(id))
		var stem := tree.find_children("*","CollisionShape3D",false,false)[0] as CollisionShape3D
		if not check(tree.get_meta("instance_id")=="eden_"+id and stem.shape is CylinderShape3D and
				not tree.get_meta("placeholder_pending") and tree.has_meta("canopy_file"),id):
			return false
		# Probe both slopes and along each bank. At the uphill edge the
		# ground can be 1.14 m above the centre just 1.6 m from the root.
		var p: Vector3 = tree.global_position+Vector3.UP*1.20
		for axis: Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
			var ray = game.ray(p+axis*1.28,p,[actor.get_rid()])
			if not check(ray.get("collider")==tree,"Jolt trunk "+id+" from "+str(axis)):
				return false
			if not check(absf(p.distance_to(ray.position)-stem.shape.radius)<.06,"trunk radius "+id):
				return false
	return sweep(grove)


func check_gate_accounting() -> bool:
	# Detached counter fixture only. The real open/restore path with the
	# original library is exercised separately by threshold.gd --works.
	var work := preload("res://world/eden/waterworks.gd").new()
	work.sector = Node3D.new()
	work.deltas = SaveManager.new()
	work.count = 201
	work.held.append("handwheel")
	work._process(0.)
	var ok := work.failed and not work.finished
	work.deltas.record("eden","eden_vault25_door_12",{"kind":"opened"})
	var gate := Node3D.new()
	gate.name = "vault25_door_12"
	work.sector.add_child(gate)
	work._process(0.)
	ok = ok and work.failed and not work.finished and work.held.has("handwheel")
	gate.free()
	work._process(0.)
	ok = ok and work.finished and not work.failed
	work.held.append("inspection")
	work._process(0.)
	ok = ok and work.failed and not work.finished
	work.sector.free()
	work.free()
	return check(ok,"only the saved open gate excuses the eight missing fittings")


func check_assets(grove) -> bool:
	for main: ArrayMesh in grove.sources:
		var faces: PackedInt32Array = main.get_meta("faces")
		var surface := main.surface_get_material(0) as StandardMaterial3D
		if not check(faces.size()==3 and faces[0]>=90000 and faces[-1]<=6950 and
				surface and surface.normal_enabled and surface.ao_enabled,"LOD and PBR"):
			return false
		for field in ["albedo_texture","normal_texture","roughness_texture","metallic_texture","ao_texture"]:
			var tex: Texture2D = surface.get(field)
			if not check(tex and tex.get_width()<=1024 and tex.get_height()<=1024 and
					tex.get_image().has_mipmaps(),"texture "+field):
				return false
		for field in ["views","normals"]:
			var sheet := main.get_meta(field) as Texture2D
			if not check(sheet and sheet.get_size()==Vector2.ONE*2048 and sheet.get_image().has_mipmaps(),
					"distance atlas "+field):
				return false
		var models: Array = [main]
		models.append_array(main.get_meta("levels"))
		for i in models.size():
			var mesh := models[i] as ArrayMesh
			if not check(mesh.surface_get_array_index_len(0)==faces[i]*3
					and absf(mesh.get_aabb().position.y)<.001,"root and triangle count"):
				return false
			if i>=2:
				var colors: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
				var brightness := 0.
				for color in colors:
					brightness += color.get_luminance()
				if not check(brightness>colors.size()*.01,"distance colour"):
					return false
	return true


func check_clearance(grove) -> bool:
	var road = world.get_node("sw")
	var seen := {}
	for i in grove.stand.ids.size():
		var p: Vector3 = grove.stand.poses[i].origin+grove.global_position-world.position
		var fall: float = world.relief.grade(p.x,p.z)-p.y
		if fall<.001 or fall>grove.stand.sizes[i]*.11:
			return check(false,"unsupported root "+grove.stand.ids[i])
		p.y = 0.
		var gap: float = road.curve.get_closest_point(p).distance_to(p)
		gap -= grove.stand.sizes[i]*grove.stand.RADII[grove.stand.kinds[i]]
		minimum = minf(minimum,gap)
		var id: String = grove.stand.ids[i]
		if seen.has(id):
			return check(false,"duplicate "+id)
		seen[id] = true
	return check(minimum>road.half+1.6,"road shoulder")


func sweep(grove) -> bool:
	for i in 88:
		var angle := TAU*i/87.
		var x := 97.*sin(angle)
		var z := 51.*cos(angle)
		var p: Vector3 = world.sectors.location("eden",[x,1.7,z])-grove.global_position
		if i==17:
			# A teleport can interrupt a normal streaming refresh.
			grove.crowns.schedule(p+Vector3.RIGHT*1.2)
		var since := Time.get_ticks_usec()
		grove.crowns.update(p)
		var cost := Time.get_ticks_usec()-since
		high_us = maxi(high_us,cost)
		total_us+=cost
		upload_us+=grove.crowns.cost
		high_upload = maxi(high_upload,grove.crowns.cost)
		if i%17==0 and not verify_buffers(grove):
			return false
		frames+=1
		peak_faces = maxi(peak_faces,grove.crowns.triangles)
	return check(peak_faces>0 and peak_faces<1800000,"tree triangle headroom")


func verify_buffers(grove) -> bool:
	var seen := {}
	var sight = grove.crowns.sight
	for i in sight.members.size():
		var records: PackedInt32Array = sight.members[i]
		var patch := grove.crowns.patches[i] as MultiMeshInstance3D
		var source: ArrayMesh = grove.sources[i/sight.LEVELS]
		if not check(patch.get_meta("canopy_indices",PackedInt32Array())==records
				and patch.get_meta("mesh_path","")==source.resource_path
				and patch.get_meta("canopy_file","")==source.get_meta("source"),"published canopy role order"):
			return false
		if not check(patch.visible==(not records.is_empty()),"batch visibility"):
			return false
		if records.is_empty():
			continue
		var data: PackedFloat32Array = sight.uploads[i]
		if not check(patch.multimesh.visible_instance_count==records.size() and
				data.size()==patch.multimesh.instance_count*12,"visible instance count"):
			return false
		for j in records.size():
			var id := records[j]
			if seen.has(id) or i/sight.LEVELS!=grove.stand.kinds[id]:
				return check(false,"wrong or duplicate tree")
			seen[id] = true
			var t: Transform3D = grove.stand.poses[id]
			var k := j*12
			var actual := Transform3D(Vector3(data[k],data[k+4],data[k+8]),
					Vector3(data[k+1],data[k+5],data[k+9]),Vector3(data[k+2],data[k+6],data[k+10]),
					Vector3(data[k+3],data[k+7],data[k+11]))
			if not actual.is_equal_approx(t):
				return check(false,"matrix "+str(id))
	return check(seen.size()==grove.crowns.displayed,"drawn tree count") and check_trunks(grove.trunks,false)


# The public route checks each real collider block off-tree, one at a time.
# With the canopy mounted, inspect only the blocks the player has streamed.
func check_trunks(trunks, all_blocks: bool) -> bool:
	var stand = trunks.stand
	var seen := {}
	for key: Vector2i in (stand.blocks if all_blocks else trunks.contact):
		var body: StaticBody3D = trunks.build_block(key) if all_blocks else trunks.contact[key]
		var ids: PackedInt32Array = body.get_meta("canopy_indices",PackedInt32Array())
		var ok := ids.size()==body.get_shape_owners().size()
		for slot in body.get_shape_owners():
			var index := body.shape_owner_get_shape_index(slot,0)
			if index>=ids.size() or ids[index] not in stand.blocks[key]:
				ok = false
				break
			var id := ids[index]
			var stem := body.shape_owner_get_shape(slot,0) as CylinderShape3D
			if not stem or seen.has(id) or stand.ids[id].begins_with("sanctuary_"):
				ok = false
				break
			var foot := body.shape_owner_get_transform(slot).origin-Vector3.UP*stem.height*.5
			ok = ok and foot.distance_to(stand.positions[id])<.001
			seen[id] = true
		if all_blocks:
			body.free()
		if not check(ok,"trunk shape binding "+str(key)):
			return false
	if all_blocks:
		print("Solid grove stem bindings ",seen.size())
	return check(seen.size()==5185 if all_blocks else not seen.is_empty(),"solid stem count")


func check(success: bool, description: String) -> bool:
	if not success:
		printerr("FAIL Eden ",description)
	return success
