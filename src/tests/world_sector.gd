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
			if path=="" and key in ["landmark.capitol_dome","landmark.bell_tower","prop.neon_sign","landmark.shattered_crown"]:
				var group = item.get_node_or_null("VisualRoot/Masonry")
				ok = ok and group is MultiMeshInstance3D and group.multimesh.instance_count>0
				ok = ok and not item.find_children("*","CollisionShape3D",false,false).is_empty()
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
	print("Sector publication peak us ",stream.peak_us," stage ",stream.peak_stage," mean us ",stream.total_us/maxf(stream.published_frames,1)," over budget ",stream.overshoots,"/",stream.published_frames)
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


static func regions(w, check: Callable) -> void:
	check.call(await tour(w,
		{"boneyard": "iron", "belton": "iron", "waco_bridge": "iron", "fort_hood": "iron"},
		["npc.mr_handy_randy", "prop.reactor_core", "landmark.vehicle_bay", "landmark.concrete_dam", "landmark.brazos_bridge", "landmark.military_hangar"]),"W1 | stream, resolve, climate and unload boneyard region")
	check.call(await tour(w,
		{"capitol": "blacktop", "wattz": "blacktop", "mart": "blacktop", "cavern": "blacktop", "cota": "blacktop"},
		["npc.marshal_pike", "npc.robobrain_dave", "npc.securitron_wattz", "landmark.super_duper_mart", "landmark.cave_entrance", "landmark.race_grandstand"]),"W2 | stream, resolve, climate and unload capitol region")
	check.call(await tour(w,
		{"poseidon": "scorch", "eden": "hollow", "gruene": "hollow", "mission": "blacktop", "river_walk": "blacktop"},
		["npc.odessa", "prop.pumpjack_rusted", "npc.scarlet", "landmark.vault25_door", "landmark.wooden_hall", "npc.mother_superia", "weapon.deliverance_flamer", "landmark.tower_americas"]),"W3 | stream, resolve, climate and unload poseidon region")
	check.call(await tour(w,
		{"nukees": "blacktop", "stockyards": "chalk", "comanche_peak": "chalk", "paluxy": "chalk", "carswell": "chalk"},
		["npc.cutter_rawls", "prop.fuel_pump_row", "landmark.nukees_beaver_sign", "npc.mireles", "npc.harkins", "npc.navarro", "landmark.cooling_tower", "prop.vertibird_wreck"]),"W4 | stream, resolve, climate and unload nukees region")
	check.call(await tour(w,
		{"robco": "metro", "dealey": "metro"},
		["landmark.robco_dome", "prop.relay_cipher", "landmark.reunion_tower", "landmark.crucible", "landmark.corporate_vault", "prop.calix_core", "npc.hephaestus"]),"W5 | stream, resolve, climate and unload robco region")


static func travel(w) -> bool:
	var game = w.game
	var at: Vector3 = w.sectors.location("paluxy",[0,0,0])
	var ok: bool = not w.travel("paluxy")
	w.discover(at+Vector3.RIGHT*249)
	var state := ProgressionState.new()
	state.setup(game.progress.catalog.values())
	ok = ok and state.restore(game.progress.snapshot()) and state.beacons.has("paluxy")
	ok = ok and state.corridor_seed==game.progress.corridor_seed and w.travel("paluxy")
	for i in 100:
		await w.get_tree().process_frame
		if w.sectors.loaded.has("paluxy"):
			break
	if not w.sectors.loaded.has("paluxy"):
		return false
	var target: Vector3 = w.sectors.loaded.paluxy.get_node("VehicleSpawn").global_position
	w.encounters.nest("paluxy",target)
	var apex = w.encounters.threats.get("paluxy",[])
	var had_beast: bool = apex.size()==1 and apex[0].get_meta("asset_tag")=="npc.deathclaw"
	var seed_phase: float = w.encounters.routes.Wattz.phase
	w.encounters.reset()
	ok = ok and w.encounters.routes.Wattz.phase==seed_phase and had_beast
	for row in w.plan.sectors:
		w.discover(w.sectors.location(row.id,[0,0,0]))
		ok = ok and w.atlas.nearest_beacon(w.atlas.marker(row.id))==row.id
	return ok and game.car.position.distance_to(target)<4 and game.progress.beacons.size()>=20
