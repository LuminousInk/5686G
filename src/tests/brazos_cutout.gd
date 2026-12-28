extends SceneTree

# Run standalone with --fixed-fps 60. Start on the last straight inside the depot.
var game
var steps := 0
var trace: FileAccess
var crown_samples := 0
var tow := OS.get_environment("BRAZOS_TOW")=="1"


func sample_route(mode: String, at: Vector3) -> void:
	if trace and Engine.get_physics_frames()%6==0:
		trace.store_csv_line([str(Engine.get_physics_frames()),mode,str(at.x),str(at.y),str(at.z)])


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	if OS.has_environment("BRAZOS_TRACE"):
		trace = FileAccess.open(OS.get_environment("BRAZOS_TRACE"),FileAccess.WRITE)
		trace.store_line("physics_tick,mode,x,y,z")
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 15:
		await physics_frame
	game = zone.get_node("Game")
	var player = game.player
	for child in player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	if not await drive_in():
		printerr("Drive failed ",game.car.position)
		quit(1)
		return
	print("Dismount at ",player.position)
	player.rotation = Vector3.ZERO
	var w = game.corridor
	w.refresh(player.position)
	for i in 300:
		await physics_frame
		if w.sectors.loaded.has("boneyard") and not w.sectors.building.has("boneyard") and player.is_on_floor():
			break
	if not await check_loop(w):
		printerr("Cutout failed at ",player.position," focus ",game.focus())
		quit(1)
		return
	print("PASS Cutout walk ticks ",steps," at ",Engine.physics_ticks_per_second," Hz, salvage and save")
	quit()


func valid_visual(body) -> bool:
	if not body:
		return false
	var path: String = body.get_meta("mesh_path")
	var loaded: String = body.get_meta("resolved_path")
	if body.get_meta("placeholder_pending"):
		return loaded.is_empty() and not ResourceLoader.exists(path) and OS.get_environment("BRAZOS_ART")!="1"
	if loaded!=path:
		printerr("Wrong replacement for ",body.name," ",loaded)
		return false
	var meshes := body.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false) as Array
	if meshes.is_empty():
		return false
	for mesh in meshes:
		for index in mesh.mesh.get_surface_count():
			var mat = mesh.get_active_material(index)
			if not mat is BaseMaterial3D or not mat.albedo_texture:
				printerr("Missing surface texture ",body.name," ",index)
				return false
			var tex: Texture2D = mat.albedo_texture
			if maxi(tex.get_width(),tex.get_height())>2048 or mini(tex.get_width(),tex.get_height())<1:
				return false
	print("Resolved ",body.name," ",loaded)
	return true


func check_loop(w) -> bool:
	var dismount: Vector3 = game.player.position
	var before := {}
	for resource in ["metal_scrap","rubber","circuitry"]:
		before[resource] = game.bag.count(resource)
	var sector = w.sectors.loaded.get("boneyard")
	if not sector:
		return false
	for key in ["mast","screen","dynamo","set","return"]:
		var body = sector.get_node_or_null("cutout_"+key)
		if not valid_visual(body):
			return false
		var here: Vector3 = body.global_position-w.position
		var size: Array = body.get_meta("fallback_greybox").size
		for lane in w.roads:
			if lane.nearby(here,11.4):
				return false
		for x in [-.5,.5]:
			for z in [-.5,.5]:
				var p: Vector3 = here+body.basis*Vector3(x*size[0],0,z*size[2])
				var floor_y: float = w.terrain.data.get_height(p+w.position)
				if not is_finite(floor_y) or absf(floor_y-p.y)>.06:
					return false
	var bluff := OS.get_environment("BRAZOS_BLUFF")=="1"
	var crossing := 106 if bluff else 119
	var mast: StaticBody3D = sector.get_node("cutout_mast")
	for point in [Vector2(crossing,35),Vector2(crossing,18)]:
		if not await walk(point,null if bluff else mast):
			return false
	if tow and not await visit_tow(sector,w):
		return false
	if not await walk(Vector2(106,-98),null if bluff else mast):
		return false
	if not bluff:
		print("Clear mast crown samples ",crown_samples)
		if crown_samples==0:
			return false
	for point in [Vector2(96,-98),Vector2(96,-94)]:
		if not await walk(point):
			return false
	if not take_part(sector,"cutout_set","circuitry"):
		return false
	if not await walk(Vector2(86,-94)):
		return false
	if not take_part(sector,"cutout_return","metal_scrap"):
		return false
	for point in [Vector2(86,-90),Vector2(91,-84),Vector2(100,-80),Vector2(107,20)]:
		if not await walk(point):
			return false
	# The westbound shoulder must clear the bluff without sliding along it.
	if not await walk(Vector2(88,20),null,true):
		return false
	for point in [Vector2(88,35),Vector2(dismount.x,dismount.z)]:
		if not await walk(point):
			return false
	# Prove the return reaches the parked car through the normal interaction ray.
	game.player.camera.look_at(game.car.position+Vector3.UP*.32)
	if not game.interact() or not game.car.driving:
		return false
	print("Re-entered parked buggy at ",game.car.position)
	await physics_frame
	if not game.car.exit_vehicle():
		return false
	game.player.camera.rotation = Vector3.ZERO
	var expected: Dictionary = game.saves.deltas.changes()
	var looted := ["cutout_set","cutout_return"]
	if tow:
		looted.append_array(["tow_spare","tow_tools"])
	for key in looted:
		if expected.get("boneyard",{}).get("boneyard_"+key,{}).get("kind")!="looted":
			return false
	var text := JSON.stringify(game.saves.snapshot(),"",true,true)
	if not game.saves.restore(text) or game.saves.deltas.changes()!=expected:
		return false
	var gains := {"metal_scrap":2 if tow else 1,"rubber":1 if tow else 0,"circuitry":1}
	for resource in gains:
		if game.bag.count(resource)!=before[resource]+gains[resource]:
			printerr("Unexpected salvage after restore ",resource)
			return false
	print("Restored salvage gains ",gains)
	return true


func visit_tow(sector, w) -> bool:
	for key in ["unit","notices","desk","courier","spare","tools"]:
		var body = sector.get_node_or_null("tow_"+key)
		if not valid_visual(body):
			return false
		var size: Array = body.get_meta("fallback_greybox").size
		for x in [-.5,.5]:
			for z in [-.5,.5]:
				var p: Vector3 = body.global_position+body.basis*Vector3(x*size[0],0,z*size[2])
				for lane in w.roads:
					if lane.nearby(p-w.position,11.4):
						return false
				var hit = game.ray(p+Vector3.UP*.1,p-Vector3.UP*.2,[body.get_rid()])
				# The existing counter trim stands 65 mm above its collision box.
				if key=="tools":
					if hit.get("collider")!=sector.get_node("tow_desk") or absf(p.y-hit.position.y-.065)>.005:
						return false
				elif not hit or absf(p.y-hit.position.y)>.04:
					return false
	if not await walk(Vector2(118.7,-53),null,true) or not take_part(sector,"tow_spare","rubber"):
		return false
	for point in [Vector2(119,-57.6),Vector2(124.5,-58)]:
		if not await walk(point,null,true):
			return false
	if not take_part(sector,"tow_tools","metal_scrap"):
		return false
	for point in [Vector2(119,-57.6),Vector2(116,-63)]:
		if not await walk(point,null,true):
			return false
	return true


func take_part(sector, key: String, resource: String) -> bool:
	var part = sector.get_node(key)
	game.player.camera.look_at(part.global_position+Vector3.UP*.04)
	var ok: bool = game.focus()=="Salvage "+resource and game.interact()
	game.player.camera.rotation = Vector3.ZERO
	return ok


func walk(goal: Vector2, mast: StaticBody3D = null, check_walls := false) -> bool:
	var player = game.player
	for i in 2100:
		if check_walls:
			for index in player.get_slide_collision_count():
				var contact = player.get_slide_collision(index)
				if absf(contact.get_normal().y)<.7:
					printerr("Route blocked at ",player.position," by ",contact.get_collider())
					return false
		var delta: Vector2 = goal-Vector2(player.position.x,player.position.z)
		if delta.length()<.12:
			player.move(Vector2.ZERO)
			for settle in 20:
				if player.is_on_floor():
					break
				await physics_frame
			print("Reached ",player.position," tick ",steps)
			return player.is_on_floor()
		# Sample the upper box until the approach passes the windbreak.
		if mast and player.position.z > -90 and steps%6==0:
			var height: float = mast.get_meta("fallback_greybox").size[1]
			var crown := mast.global_position+Vector3.UP*(height-.25)
			var hit = game.ray(player.camera.global_position,crown,[player.get_rid()])
			if hit.get("collider")!=mast:
				printerr("Mast blocked at ",player.position," by ",hit.get("collider"))
				return false
			crown_samples += 1
		player.move(delta.normalized())
		sample_route("walk",player.position)
		steps += 1
		await physics_frame
	return false


func drive_in() -> bool:
	var car = game.car
	game.player.position = car.position+Vector3(1.6,-.52,0)
	if not car.enter_vehicle():
		return false
	car.position = Vector3(51,.65,35)
	car.rotation = Vector3(0,PI/2,0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.drive(Vector2(0,.8))
	for tick in 420:
		await physics_frame
		sample_route("drive",car.position)
		if car.position.x>=93:
			print("Brake at ",car.position," tick ",tick+1)
			break
	car.drive(Vector2.ZERO,true)
	for tick in 240:
		await physics_frame
		sample_route("brake",car.position)
		if car.linear_velocity.length()<.5:
			break
	print("Stop at ",car.position)
	return car.position.x>=93 and car.position.x<145 and absf(car.position.z-35)<2 and car.exit_vehicle()
