extends RefCounted


static func tour(world, route: Dictionary, required: Array) -> bool:
	var stream = world.sectors
	world.set_physics_process(false)
	var seen := {}
	var ok := true
	for id in route:
		var at: Vector3 = stream.location(id,[0,0,0])
		stream.request(at)
		world.director.update(at,.1)
		for i in 180:
			await world.get_tree().process_frame
			if stream.loaded.has(id) and not stream.building.has(id):
				break
		if not stream.loaded.has(id) or stream.building.has(id):
			ok = false
			break
		var root = stream.loaded[id]
		ok = ok and root.global_position.distance_to(at)<.01
		ok = ok and root.has_node("VehicleSpawn") and world.director.current==route[id]
		for item in root.get_children():
			if item is Marker3D:
				continue
			var key: String = item.get_meta("asset_tag")
			seen[key] = seen.get(key,0)+1
			var path: String = item.get_meta("resolved_path")
			ok = ok and item.has_meta("ls_tag") and item.has_meta("provider_id")
			ok = ok and item.get_node("VisualRoot").get_child_count()>0
			ok = ok and ((path=="" and item.get_meta("placeholder_pending")) or ResourceLoader.exists(path))
	for key in required:
		ok = ok and seen.has(key)
	if seen.has("npc.securitron_wattz"):
		ok = ok and seen["npc.securitron_wattz"]==seen["npc.protectron"]+seen["npc.assaultron"]
	if seen.has("prop.fuel_pump_row"):
		ok = ok and seen["prop.fuel_pump_row"]==120
	stream.request(Vector3(0,0,-9000))
	await world.get_tree().process_frame
	print("Sector publication peak us ",stream.peak_us)
	return ok and stream.loaded.is_empty() and not stream.failed


static func backbone(w, check: Callable) -> void:
	var example: Dictionary = w.resolver.spec("npc.test_proxy",Vector3.ONE,Color.WHITE,"QA")
	example.ls_tag = "LS-13C7BD58A6"
	var probe = w.resolver.create(example)
	var regions := {}
	for point in [Vector3.ZERO,Vector3(0,0,-6200),Vector3(-2600,0,-5800),Vector3(1200,0,6000),Vector3(-500,0,5500),Vector3(0,0,3300)]:
		w.director.update(point,.1)
		regions[w.director.current] = true
	check.call(regions.size()==6 and w.roads.size()==9 and w.roads[5].curve.get_baked_length()>2500
		and probe.get_meta("ls_tag") == example.ls_tag and probe.has_node("VisualRoot") and probe.get_child(1) is CollisionShape3D,
		"W0 | mounted corridor, six climate volumes and collision fallback")
	probe.free()
