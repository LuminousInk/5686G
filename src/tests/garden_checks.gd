extends RefCounted


static func run(game) -> bool:
	var world = game.corridor
	var stream = world.sectors
	var tree: SceneTree = game.get_tree()
	var saves = game.saves
	var ok: bool = game.car.continuous_cd and world.daylight.camera_attributes is CameraAttributesPractical
	var at: Vector3 = stream.location("mart",[0,0,0])
	stream.request(at)
	for i in 180:
		await tree.process_frame
		if stream.loaded.has("mart") and not stream.building.has("mart"):
			break
	var mart = stream.loaded.mart
	var gi = mart.find_child("LightmapGI",true,false)
	ok = ok and gi is LightmapGI and gi.interior and not gi.directional and gi.use_denoiser
	var food = null
	for part in mart.get_children():
		if part.get_meta("resource_id","")=="food":
			food = part
	# The current Garden floor is raised: exercise an accessible aisle, not terrain inside its foundation.
	var floor := mart.get_node_or_null("Room_mart_mart_shell_02/PermanentShell/FloorCenter") as Marker3D
	if floor==null:
		print("Garden floor marker missing")
		return false
	var stand := floor.global_position+Vector3.UP*.03
	game.car.leave(stand)
	game.player.set_physics_process(false)
	game.player.rotation.y = floor.global_rotation.y
	game.player.camera.rotation.x = 0
	game.player.force_update_transform()
	game.player.camera.force_update_transform()
	await tree.physics_frame
	var drop_at: Vector3 = game.player.position-game.player.global_basis.z*1.2
	var excluded: Array[RID] = [game.player.get_rid(),game.car.get_rid()]
	for point in [stand,drop_at]:
		var support: Dictionary = game.ray(point+Vector3.UP*.5,point-Vector3.UP*.5,excluded)
		if support.is_empty() or support.collider.name!=&"Foundation" or support.normal.y<.99 or absf(support.position.y-floor.global_position.y)>.03:
			print("Garden fixture floor support failed ",support)
			return false
	if not game.ray(game.player.camera.global_position,drop_at+Vector3.UP*.16,excluded).is_empty():
		print("Garden fixture clear drop ray blocked")
		return false
	var initial: int = game.bag.count("food")
	var taken: bool = saves.salvage(food)
	var dropped: bool = saves.drop("food")
	var text := JSON.stringify(saves.snapshot(),"",true,true)
	var doc: Dictionary = SaveManager.decode(text)
	if not taken or not dropped or doc.is_empty():
		print("Garden transfer ",taken," ",dropped," decoded ",not doc.is_empty())
		return false
	stream.clear()
	await tree.process_frame
	saves.deltas = SaveManager.new()
	if not saves.restore(text):
		print("Garden restore rejected")
		return false
	ok = ok and saves.deltas.changes()==doc.runtime.sector_deltas
	ok = ok and saves.deltas.parked_sector=="paluxy" and saves.deltas.sectors.paluxy.has("@buggy")
	for i in 180:
		await tree.process_frame
		if stream.loaded.has("mart") and not stream.building.has("mart"):
			break
	await tree.process_frame
	var recovered := 0
	for part in stream.loaded.mart.get_children():
		if part.get_meta("resource_id","")=="food":
			if not part.has_meta("dropped") or not saves.salvage(part):
				return false
			recovered += 1
	ok = ok and recovered==1 and game.bag.count("food")==initial+1
	for point in [Vector3(-824,0,7559),Vector3(-993,0,-6619)]:
		var stable := await edge(game,point)
		ok = ok and stable
	return ok


static func edge(game, point: Vector3) -> bool:
	# A thin isolated Jolt test surface above the landscape. At 150 m/s the
	# chassis travels 2.5 m in one tick, more than its height plus the slab.
	var tree: SceneTree = game.get_tree()
	var car: RigidBody3D = game.car
	var player: FPSController = game.player
	var slab := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(30,.08,30)
	slab.add_child(shape)
	game.add_child(slab)
	slab.position = point+Vector3.UP*450
	player.set_physics_process(false)
	player.position = slab.position+Vector3(6,.05,0)
	player.rotation = Vector3(0,.83,0)
	player.camera.rotation.x = -.25
	var view: Node3D = player.camera.get_node("WeaponView")
	var worst := 0.
	var drift := 0.
	var fixed_eye := player.camera.global_position
	car.freeze = true
	car.transform = Transform3D(Basis.IDENTITY,slab.position+Vector3.UP*1.34)
	car.angular_velocity = Vector3.ZERO
	await tree.physics_frame
	car.freeze = false
	car.sleeping = false
	car.linear_velocity = Vector3.DOWN*150
	var low := INF
	var origin_low := INF
	for step in 12:
		await tree.physics_frame
		var eye: Transform3D = player.global_transform.affine_inverse()*player.camera.global_transform
		var weapon: Transform3D = player.camera.global_transform.affine_inverse()*view.global_transform
		drift = maxf(drift,player.camera.global_position.distance_to(fixed_eye))
		worst = maxf(worst,maxf(eye.origin.distance_to(player.camera.position),weapon.origin.distance_to(view.position)))
		origin_low = minf(origin_low,car.position.y-slab.position.y)
		# TruckChassis uses a ground-frame origin; measure the actual lowest
		# point of every rigid physical box, not that visual/coordinate origin.
		for child in car.get_children():
			if child is CollisionShape3D and not child.disabled and child.shape is BoxShape3D:
				var half:Vector3=child.shape.size*.5
				var bounds:AABB=child.global_transform*AABB(-half,half*2.)
				low=minf(low,bounds.position.y-slab.global_position.y)
	print("Jolt endpoint ",point," CCD=",car.continuous_cd," minimum actual hull height=",low," body origin=",origin_low," max camera/weapon error mm=",worst*1000.," stationary drift mm=",drift*1000.)
	slab.queue_free()
	return car.continuous_cd and low>=0 and low<1 and worst<.002 and drift<.002


static func gate(game) -> bool:
	var tree: SceneTree = game.get_tree()
	var yard = game.yard
	var point := Vector3(0,0,25)
	game.player.position = point+Vector3(0,.01,4)
	game.player.rotation = Vector3.ZERO
	game.player.camera.rotation = Vector3.ZERO
	await tree.physics_frame
	if yard.site("boxcar_gate",point)!="":
		# Exact native full gate proof at the adjacent legal site in the baked
		# yard with Claude's new plot markers. Actual placement must still pass.
		point=Vector3(0,0,24)
		game.player.position=point+Vector3(0,.01,4)
		await tree.physics_frame
	if not yard.place("boxcar_gate",point):
		return false
	await tree.physics_frame
	if not game.interact():
		return false
	for i in 72:
		await tree.physics_frame
	if not yard.placed[point].barrier.disabled:
		return false
	if not game.saves.restore(JSON.stringify(game.saves.snapshot())):
		return false
	for i in 3:
		await tree.physics_frame
	var door = yard.placed[point]
	game.player.position = point+Vector3(0,.01,1.14)
	for i in 2:
		await tree.physics_frame
	return door.barrier.disabled and not yard.toggle_gate(door)


# Final disposable trial only: actual wall, vehicle and ordinary encounter.
# No economy adjustment, save-slot write or subsequent gameplay scenario.
static func vehicle_occlusion(game) -> bool:
	var tree: SceneTree = game.get_tree()
	var yard = game.yard
	var car = game.car
	var player: FPSController = game.player
	var encounter = game.corridor.encounters
	var point := TestSpots.of(game,Vector3(12,0,4))
	if car.driving or yard.placed.has(point) or not encounter.threats.is_empty():
		return false
	for route in encounter.routes.values():
		if not route.members.is_empty():
			return false
	var car_before: Dictionary = car.bay.snapshot()
	var player_before := player.transform
	var camera_before := player.camera.rotation
	var stock: Dictionary = game.bag.stock.duplicate(true)
	var progress: Dictionary = game.progress.snapshot()
	var targets: Array = game.targets.duplicate()
	var buildings: Dictionary = yard.placed.duplicate()
	var hull_hp := int(car.hp)
	var player_hp := int(game.hp)
	var elapsed := float(encounter.elapsed)
	var next_check := float(encounter.next_check)
	player.position = TestSpots.of(game,Vector3(14,.003,5))
	player.move(Vector2.ZERO)
	await tree.physics_frame
	var site: String = yard.site("corrugated_wall",point)
	if site != "":
		return false
	# Fresh independent trial: construct the actual legal disposable wall
	# without granting/taking resources.
	yard.construct("corrugated_wall",point,int(yard.specs.corrugated_wall.max_hp))
	var wall: StaticBody3D = yard.placed[point]
	# Hold the parked vehicle for this isolated sight/damage check. The
	# independent driving/CCD tests still use actual moving physics.
	var prior_process:bool=car.is_physics_processing()
	car.set_physics_process(false)
	car.freeze=true
	car.transform = Transform3D(Basis(Vector3.UP,PI/2),TestSpots.of(game,Vector3(12,.12,5.8)))
	var hull_clear:bool=true
	var hull_count:int=0
	for hull in car.get_children():
		if hull is CollisionShape3D and hull.shape is BoxShape3D:
			hull_count+=1
			var q:=PhysicsShapeQueryParameters3D.new()
			q.shape=hull.shape
			q.transform=car.transform*hull.transform
			q.exclude=[car.get_rid(),player.get_rid()]
			hull_clear=hull_clear and game.get_world_3d().direct_space_state.intersect_shape(q,8).is_empty()
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.drive(Vector2.ZERO)
	for i in 15: await tree.physics_frame
	player.position = Vector3(car.position.x,.01,car.position.z+2.0)
	for i in 2: await tree.physics_frame
	var ok: bool = car.enter_vehicle()
	car.freeze=true
	ok=ok and hull_clear and hull_count==5
	for i in 5: await tree.physics_frame
	var blocked: CharacterBody3D = game.spawn_enemy("ghoul",TestSpots.of(game,Vector3(12,.003,3.14)))
	for i in 3: await tree.physics_frame
	var brain = blocked.get_node("Brain")
	var shape := car.get_child(0) as CollisionShape3D
	var hit: Dictionary = game.ray(blocked.global_position+Vector3.UP,shape.global_position,[blocked.get_rid(),player.get_rid()])
	ok = ok and blocked.position.distance_to(car.position)<3.4 and hit.get("collider")==wall and brain.cooldown==0
	encounter.next_check = INF
	encounter.threats = {"belton":[blocked]}
	encounter.update(car.position,1./60.)
	ok = ok and car.hp==hull_hp and brain.cooldown==0
	encounter.threats.clear()
	game.targets.erase(blocked)
	blocked.collision_layer = 0
	blocked.queue_free()
	yard.remove_piece(point)
	for i in 3: await tree.physics_frame
	var control: CharacterBody3D = game.spawn_enemy("ghoul",TestSpots.of(game,Vector3(12,.003,3.14)))
	for i in 3: await tree.physics_frame
	var control_brain = control.get_node("Brain")
	var visible: Dictionary = game.ray(control.global_position+Vector3.UP,shape.global_position,[control.get_rid(),player.get_rid()])
	ok = ok and control.position.distance_to(car.position)<3.4 and visible.get("collider")==car and control_brain.cooldown==0
	var unblocked_hp := int(car.hp)
	encounter.threats = {"belton":[control]}
	encounter.update(car.position,1./60.)
	ok = ok and car.hp==unblocked_hp-4 and control_brain.cooldown==64
	encounter.update(car.position,1./60.)
	ok = ok and car.hp==unblocked_hp-4 and control_brain.cooldown==63
	# Remove all fixture threats/routing additions and restore original state.
	encounter.reset()
	encounter.elapsed = elapsed
	encounter.next_check = next_check
	car.bay.restore(car_before)
	car.set_physics_process(prior_process)
	player.transform = player_before
	player.camera.rotation = camera_before
	await tree.process_frame
	await tree.process_frame
	return ok and not is_instance_valid(blocked) and not is_instance_valid(control) and game.targets==targets and yard.placed==buildings and game.bag.stock==stock and game.progress.snapshot()==progress and game.hp==player_hp and car.hp==hull_hp and not car.driving and encounter.threats.is_empty()
