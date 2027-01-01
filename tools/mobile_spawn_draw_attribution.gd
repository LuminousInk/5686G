extends "res://tests/terrain_verge_native.gd"

# Read-only rendering attribution. The ordinary camera, quality, lights, actor
# transforms, physical colliders and world state are held fixed. Only the
# listed existing static mesh leaves are hidden or have cast_shadow disabled,
# one group at a time, then restored exactly. No production change.
const SIZE := Vector2i(960,540)
const CAP := 2000
const DEFICIT := 312
var folder := OS.get_environment("QA_DIR")
var rows := []
var groups := {}
var failed := 0
var passed := 0

func check(ok: bool,label: String) -> bool:
	print("SPAWN_DRAWS ", "PASS " if ok else "FAIL ",label)
	if ok: passed+=1
	else: failed+=1
	return ok

func finish() -> void:
	print("SPAWN_DRAWS_RESULT passed=%d failed=%d frames=%d" % [passed,failed,rows.size()])
	quit(1 if failed else 0)

func run() -> void:
	if not check(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="gl_compatibility" and not folder.is_empty(),"actual public Compatibility renderer"):
		finish()
		return
	if not check(await launch(),"actual ordinary fresh First Watch get-up"):
		finish()
		return
	if not check(not world.active and not is_instance_valid(world.terrain),"actual ordinary depot spawn, no Terrain3D yet"):
		finish()
		return
	var front = game.front
	if not check(is_instance_valid(front),"actual ordinary quality controller"):
		finish()
		return
	var tuner_before := {"level":front.level,"tuned":front.tuned,"settle":front.settle,"frames":front.frames}
	await record("initial_getup")
	for frame in 480:
		if front.tuned or front.level==0:
			break
		await process_frame
	if not check(front.tuned or front.level==0,"ordinary tuner settled naturally before profiling"):
		finish()
		return
	var tuner_after := {"level":front.level,"tuned":front.tuned,"settle":front.settle,"frames":front.frames}
	var camp = game.watch.camp
	if not check(is_instance_valid(camp) and camp.name==&"Encampment" and is_instance_valid(camp.ward) and is_instance_valid(camp.furnishings),"exact current Camp producer groups"):
		finish()
		return
	var yard: Node3D = game.get_node("YardSet")
	var furniture: Array = [camp.furnishings.book,camp.furnishings.bulbs,camp.furnishings.cook,camp.stations.get("chair")]
	var freight: Array = []
	for model in yard.get_children():
		if model is Node3D and model.scene_file_path.begins_with("res://archive/freight/"):
			freight.append(model)
	var selected := {"ward":[camp.ward],"furnishings":furniture,"freight":freight}
	var all := []
	var states := {}
	for id in selected:
		var leaves := collect(selected[id])
		groups[id]=inventory(leaves)
		if not check(not leaves.is_empty() or id=="freight","exact named static group "+id):
			finish()
			return
		for mesh in leaves:
			if states.has(mesh):
				check(false,"duplicate static leaf across exact groups")
				finish()
				return
			states[mesh]=[mesh.visible,mesh.cast_shadow]
			all.append(mesh)
		selected[id]=leaves
	var player = game.player
	var cam: Camera3D = player.camera
	var old_game: Node.ProcessMode = game.process_mode
	var old_player: Node.ProcessMode = player.process_mode
	var old_corridor: bool = world.is_physics_processing()
	var old_front_process: bool = front.is_processing()
	var old_front_mode: Node.ProcessMode = front.process_mode
	var input_modes := {}
	var input_previous := []
	for child in player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			input_modes[child]=child.process_mode
			input_previous.append({"mode":child.process_mode,"processing":child.is_processing(),"physics_processing":child.is_physics_processing()})
			child.process_mode=Node.PROCESS_MODE_DISABLED
	front.set_process(false)
	game.process_mode=Node.PROCESS_MODE_DISABLED
	player.process_mode=Node.PROCESS_MODE_DISABLED
	world.set_physics_process(false)
	var inv := snapshot(cam)
	check(not front.is_processing() and not input_modes.is_empty(),"actual Front tuner and PlayerInput suspended only after natural settle")
	for frame in 12: await process_frame
	await RenderingServer.frame_post_draw
	var a := await record("baseline")
	var aa := await record("baseline_repeat")
	check(not a.is_empty() and not aa.is_empty() and stable(a,aa),"actual repeated baseline same draw counters")
	check(snapshot(cam)==inv,"actual camera, quality, lights, colliders and state unchanged during baseline")
	for id in selected:
		var leaves: Array = selected[id]
		if leaves.is_empty(): continue
		for node in leaves: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		await record(id+"_shadow_off")
		check(snapshot(cam)==inv,"no actor/light/collision/world changes in shadow attribution "+id)
		restore(leaves,states)
		var restored_shadow := await record(id+"_shadow_restore")
		check(stable(a,restored_shadow),"exact original rendering counters after shadow restore "+id)
		for node in leaves: node.visible=false
		await record(id+"_hidden")
		check(snapshot(cam)==inv,"no actor/light/collision/world changes in visibility attribution "+id)
		restore(leaves,states)
		var restored_hidden := await record(id+"_hidden_restore")
		check(stable(a,restored_hidden),"exact original rendering counters after visibility restore "+id)
	# Explicit combined eligible static group diagnostic. Actual draw difference,
	# never sum individual deltas or infer that a reduced scene is a fix.
	for node in all: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	await record("combined_shadow_off")
	check(snapshot(cam)==inv,"combined shadow diagnostic preserves other state")
	restore(all,states)
	check(stable(a,await record("combined_shadow_restore")),"combined shadow exact restore")
	for node in all: node.visible=false
	await record("combined_hidden")
	check(snapshot(cam)==inv,"combined visibility diagnostic preserves other state")
	restore(all,states)
	check(stable(a,await record("combined_hidden_restore")),"combined visibility exact restore")
	var leaves_restored := true
	for node in states:
		leaves_restored = leaves_restored and node.visible==states[node][0] and node.cast_shadow==states[node][1]
	check(leaves_restored,"every exact static leaf restored")
	check(snapshot(cam)==inv,"final actual camera, original quality, lights, collisions and state parity")
	game.process_mode=old_game
	player.process_mode=old_player
	world.set_physics_process(old_corridor)
	front.set_process(old_front_process)
	for child in input_modes:
		child.process_mode=input_modes[child]
	var input_restored := true
	for child in input_modes:
		input_restored = input_restored and child.process_mode==input_modes[child]
	check(front.is_processing()==old_front_process and front.process_mode==old_front_mode and input_restored,"original Front and PlayerInput processing restored")
	var out := FileAccess.open(folder.path_join("spawn_draws.json"),FileAccess.WRITE)
	if out: out.store_string(JSON.stringify({"scope":"public native first-spawn measurement only; temporarily change exact existing mesh leaves, restore all; no physical Android or optimization claim","renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"cap":CAP,"prior_deficit":DEFICIT,"groups":groups,"rows":rows,"passed":passed,"failed":failed,"initial_quality":inv.quality,"natural_tuner_before":tuner_before,"natural_tuner_after":tuner_after,"front_process_before":old_front_process,"front_mode_before":old_front_mode,"front_process_restored":front.is_processing()==old_front_process,"input_previous":input_previous,"input_modes_restored":input_restored}))
	await process_frame
	finish()

func eligible(node: Node) -> bool:
	if not node is MeshInstance3D or node.get_child_count()!=0 or not node.mesh or not node.visible or not node.is_visible_in_tree() or node.skin!=null or node.get_blend_shape_count()>0:
		return false
	var parent := node.get_parent()
	while parent:
		if parent is Skeleton3D or parent is CharacterBody3D or parent is RigidBody3D or parent.has_meta("person"):
			return false
		parent=parent.get_parent()
	return true

func collect(roots: Array) -> Array:
	var found := []
	for base in roots:
		if not is_instance_valid(base): continue
		if eligible(base): found.append(base)
		for node in base.find_children("*","MeshInstance3D",true,false):
			if eligible(node) and not found.has(node): found.append(node)
	return found

func inventory(leaves: Array) -> Dictionary:
	var surfaces := 0
	var casters := 0
	var repeated := {}
	for node in leaves:
		surfaces+=node.mesh.get_surface_count()
		if node.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: casters+=1
		# Candidate repeated resource identity only, NOT native draw counts.
		# Later batching must independently prove transform, culling, material
		# and interaction eligibility; no batching is performed in this test.
		if node.mesh.get_surface_count()==1:
			var mat: Material = node.get_active_material(0)
			if mat:
				var key := str(node.mesh.get_instance_id())+":"+str(mat.get_instance_id())+":"+str(node.cast_shadow)+":"+str(node.layers)+":"+str(node.visibility_range_begin)+":"+str(node.visibility_range_end)
				repeated[key]=int(repeated.get(key,0))+1
	var duplicate_sets := 0
	var duplicate_leaves := 0
	for count in repeated.values():
		if count>1:
			duplicate_sets+=1
			duplicate_leaves+=count
	return {"native_mesh_leaves":leaves.size(),"potential_surfaces_before_frustum":surfaces,"shadow_enabled_leaves":casters,"same_resource_property_sets":duplicate_sets,"same_resource_property_leaves":duplicate_leaves}

func restore(leaves: Array, states: Dictionary) -> void:
	for node in leaves:
		node.visible=states[node][0]
		node.cast_shadow=states[node][1]

func snapshot(cam: Camera3D) -> Dictionary:
	var zone = game.get_parent()
	var env: Environment = zone.lighting.env
	var sun: DirectionalLight3D = zone.lighting.sun
	var lights := []
	for light in zone.find_children("*","Light3D",true,false):
		lights.append([light.get_instance_id(),light.global_transform,light.visible,light.is_visible_in_tree(),light.light_energy,light.light_color,light.shadow_enabled])
	var collisions := []
	for body in zone.find_children("*","CollisionObject3D",true,false):
		collisions.append([body.get_instance_id(),body.global_transform,body.collision_layer,body.collision_mask])
	for shape in zone.find_children("*","CollisionShape3D",true,false):
		collisions.append([shape.get_instance_id(),shape.global_transform,shape.disabled,shape.shape.get_instance_id() if shape.shape else 0])
	var save_hash := FileAccess.get_sha256(ConvoyState.SLOT) if FileAccess.file_exists(ConvoyState.SLOT) else ""
	var quality := [GameSettings.value("quality"),game.front.level if is_instance_valid(game.front) else -1,game.visual_preset,root.scaling_3d_scale,root.mesh_lod_threshold,root.msaa_3d,root.use_taa,sun.directional_shadow_mode,sun.directional_shadow_max_distance,sun.directional_shadow_split_1,env.ambient_light_energy,env.ambient_light_color,env.fog_density,env.tonemap_mode]
	return {"camera":cam.global_transform,"player":game.player.global_transform,"quality":quality,"lights":lights,"collisions":collisions,"save":save_hash,"corridor_active":world.active,"terrain_present":is_instance_valid(world.terrain)}

func stable(a: Dictionary,b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty(): return false
	for key in ["global_draws","visible_draws","shadow_draws","canvas_draws","triangles"]:
		if a[key]!=b[key]:return false
	return true

func record(id: String) -> Dictionary:
	for frame in 3: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img==null or img.is_empty() or img.get_size()!=SIZE:
		check(false,"actual capture size "+id)
		return {}
	var path := folder.path_join(id+".png")
	if img.save_png(path)!=OK:
		check(false,"actual capture save "+id)
		return {}
	var r := {"id":id,"file":id+".png","sha256":FileAccess.get_sha256(path),"front_level":game.front.level if is_instance_valid(game.front) else -1,"front_tuned":game.front.tuned if is_instance_valid(game.front) else false,"global_draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"visible_draws":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"shadow_draws":root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"canvas_draws":root.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"triangles":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}
	check(r.global_draws>0 and r.triangles>0,"actual rendered counters "+id)
	rows.append(r)
	print("SPAWN_DRAWS_ROW ",JSON.stringify(r))
	return r
