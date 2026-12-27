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
	var car: VehicleBody3D = game.car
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
	for step in 12:
		await tree.physics_frame
		var eye: Transform3D = player.global_transform.affine_inverse()*player.camera.global_transform
		var weapon: Transform3D = player.camera.global_transform.affine_inverse()*view.global_transform
		drift = maxf(drift,player.camera.global_position.distance_to(fixed_eye))
		worst = maxf(worst,maxf(eye.origin.distance_to(player.camera.position),weapon.origin.distance_to(view.position)))
		low = minf(low,car.position.y-slab.position.y)
	print("Jolt endpoint ",point," CCD=",car.continuous_cd," minimum center height=",low," max camera/weapon error mm=",worst*1000.," stationary drift mm=",drift*1000.)
	slab.queue_free()
	return car.continuous_cd and low>=0 and low<1 and worst<.002 and drift<.002


static func gate(game) -> bool:
	var tree: SceneTree = game.get_tree()
	var yard = game.yard
	var point := Vector3(0,0,25)
	game.player.position = point+Vector3(0,.01,4)
	game.player.rotation = Vector3.ZERO
	game.player.camera.rotation = Vector3.ZERO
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
