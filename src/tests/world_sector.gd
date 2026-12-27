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


static func publish_nest(w, id: String) -> bool:
	var stream = w.sectors
	stream.request(stream.location(id,[0,0,0]))
	for i in 550:
		await w.get_tree().process_frame
		if stream.failed:
			return false
		if stream.loaded.has(id) and not stream.building.has(id) and not (stream.pending!=null and stream.sector==id):
			return true
	return false


static func live_nest(w, id: String) -> Array:
	var members := []
	for actor in w.encounters.threats.get(id,[]):
		if is_instance_valid(actor) and w.game.targets.has(actor):
			members.append(actor)
	return members


static func nest_slot(actor, sector: String, key: String) -> bool:
	return actor.get_meta("unique_sector","")==sector and actor.get_meta("instance_id","")==key


static func nest_checkpoint(game, expected: Dictionary, xp: int) -> bool:
	# Exercise the real canonical save codec and restore, without overwriting the suite's save slot.
	var text := JSON.stringify(game.saves.snapshot(),"",true,true)
	var doc: Dictionary = SaveManager.decode(text)
	return not doc.is_empty() and doc.runtime.sector_deltas==expected and game.saves.restore(text) \
		and game.saves.deltas.changes()==expected and game.progress.xp==xp


static func nest_lifecycle(w, target: Vector3, seed_phase: float) -> bool:
	var game = w.game
	var tree: SceneTree = w.get_tree()
	var director = w.encounters
	var belton: Vector3 = w.sectors.location("belton",[0,0,0])
	var paluxy: Vector3 = w.sectors.location("paluxy",[0,0,0])
	var expected: Dictionary = game.saves.deltas.changes()
	var xp: int = game.progress.xp
	director.nest("paluxy",target)
	var apex := live_nest(w,"paluxy")
	if apex.size()!=1 or not nest_slot(apex[0],"paluxy","paluxy_apex") or apex[0].get_meta("asset_tag")!="npc.deathclaw" or apex[0].get_meta("enemy")!="deathclaw" or apex[0].get_meta("hp")!=260:
		return false
	game.hurt(apex[0],int(apex[0].get_meta("hp")))
	game.hurt(apex[0],1)
	if not expected.has("paluxy"):
		expected.paluxy = {}
	expected.paluxy["paluxy_apex"] = {"kind":"killed"}
	if game.progress.xp!=xp+20 or game.saves.deltas.changes()!=expected:
		return false
	# Use the existing safe yard fixture on foot; keep the real buggy parked at Paluxy.
	game.car.leave(Vector3(4,.003,15))
	game.player.set_physics_process(false)
	game.player.move(Vector2.ZERO)
	w.protect_parked_car(game.player.position)
	w.sectors.request(belton)
	director.nest("paluxy",belton)
	await tree.process_frame
	if w.sectors.loaded.has("paluxy") or director.threats.has("paluxy") or not await publish_nest(w,"belton"):
		return false
	director.nest("belton",belton)
	var ordinary := live_nest(w,"belton")
	if ordinary.size()!=2 or not nest_slot(ordinary[0],"belton","nest_member_0") or not nest_slot(ordinary[1],"belton","nest_member_1"):
		return false
	# Capture the CURRENT authored slot (including the new Belton -8.5 offset), not an obsolete coordinate.
	var survivor: Vector3 = ordinary[1].position
	game.hurt(ordinary[0],int(ordinary[0].get_meta("hp")))
	game.hurt(ordinary[0],1)
	if not expected.has("belton"):
		expected.belton = {}
	expected.belton["nest_member_0"] = {"kind":"killed"}
	if game.progress.xp!=xp+40 or game.saves.deltas.changes()!=expected:
		return false
	w.sectors.request(paluxy)
	director.nest("belton",paluxy)
	await tree.process_frame
	if w.sectors.loaded.has("belton") or director.threats.has("belton") or not await publish_nest(w,"paluxy"):
		return false
	director.nest("paluxy",paluxy)
	if not live_nest(w,"paluxy").is_empty() or not await publish_nest(w,"belton"):
		return false
	director.nest("belton",belton)
	var partial := live_nest(w,"belton")
	if partial.size()!=1 or not nest_slot(partial[0],"belton","nest_member_1") or not partial[0].position.is_equal_approx(survivor) or game.progress.xp!=xp+40:
		return false
	if not nest_checkpoint(game,expected,xp+40):
		return false
	await tree.process_frame
	if not await publish_nest(w,"belton"):
		return false
	director.nest("belton",belton)
	var after_load := live_nest(w,"belton")
	if after_load.size()!=1 or not nest_slot(after_load[0],"belton","nest_member_1") or not after_load[0].position.is_equal_approx(survivor):
		return false
	game.hurt(after_load[0],int(after_load[0].get_meta("hp")))
	game.hurt(after_load[0],1)
	expected.belton["nest_member_1"] = {"kind":"killed"}
	if game.progress.xp!=xp+60 or game.saves.deltas.changes()!=expected:
		return false
	w.sectors.request(paluxy)
	director.nest("belton",paluxy)
	await tree.process_frame
	if not await publish_nest(w,"paluxy"):
		return false
	director.nest("paluxy",paluxy)
	if not live_nest(w,"paluxy").is_empty() or not await publish_nest(w,"belton"):
		return false
	director.nest("belton",belton)
	if not live_nest(w,"belton").is_empty() or not nest_checkpoint(game,expected,xp+60):
		return false
	await tree.process_frame
	if not await publish_nest(w,"belton"):
		return false
	director.nest("belton",belton)
	if not live_nest(w,"belton").is_empty() or not await publish_nest(w,"paluxy"):
		return false
	director.nest("paluxy",paluxy)
	var ok: bool = live_nest(w,"paluxy").is_empty() and game.progress.xp==xp+60 and game.saves.deltas.changes()==expected and director.routes.Wattz.phase==seed_phase
	if ok:
		print("W6 nest lifecycle: +60 XP exactly once, stable partial survivor, both sectors cleared across stream and codec/restore")
	return ok


static func travel(w) -> bool:
	var game = w.game
	var at: Vector3 = w.sectors.location("paluxy",[0,0,0])
	var ok: bool = not w.travel("paluxy")
	w.discover(at+Vector3.RIGHT*249)
	var state := ProgressionState.new()
	state.setup(game.progress.catalog.values())
	ok = ok and state.restore(game.progress.snapshot()) and state.beacons.has("paluxy")
	ok = ok and state.corridor_seed==game.progress.corridor_seed and w.travel("paluxy")
	if not await publish_nest(w,"paluxy"):
		return false
	var target: Vector3 = w.sectors.loaded.paluxy.get_node("VehicleSpawn").global_position
	# Preserve the exact prior W6 fixture for subsequent Garden/Boneyard checks.
	var baseline_text := JSON.stringify(game.saves.snapshot(),"",true,true)
	var baseline: Dictionary = SaveManager.decode(baseline_text)
	if baseline.is_empty():
		return false
	var was_driving: bool = game.car.driving
	var was_player_physics: bool = game.player.is_physics_processing()
	var seed_phase: float = w.encounters.routes.Wattz.phase
	var lifecycle: bool = await nest_lifecycle(w,target,seed_phase)
	var restored: bool = game.saves.restore(baseline_text)
	if not restored:
		return false
	for i in 10:
		if not game.car.freeze:
			break
		w.protect_parked_car(game.car.position)
		await w.get_tree().physics_frame
	if was_driving:
		restored = not game.car.freeze and game.car.enter_vehicle()
	else:
		game.player.set_physics_process(was_player_physics)
	# Compare exact decoded values; JSON numbers restore as native integers in several fields.
	var current_rows := [game.progress.snapshot(),game.saves.deltas.changes(),SaveManager.rows(game.bag),game.car.mounts,SaveManager.rows(game.car.trunk)]
	var baseline_rows := [baseline.runtime.progress,baseline.runtime.sector_deltas,baseline.player.inventory,baseline.runtime.vehicle.mounts,baseline.runtime.vehicle.trunk]
	var canonical_ok := true
	for i in current_rows.size():
		var decoded = JSON.parse_string(JSON.stringify(current_rows[i],"",true,true))
		canonical_ok = canonical_ok and decoded==baseline_rows[i]
	restored = restored and canonical_ok and game.car.hp==baseline.runtime.vehicle.hp and game.car.driving==was_driving and game.car.position.distance_to(target)<4
	for row in w.plan.sectors:
		w.discover(w.sectors.location(row.id,[0,0,0]))
		var marker_ok: bool = w.atlas.nearest_beacon(w.atlas.marker(row.id))==row.id
		ok = ok and marker_ok
	return ok and lifecycle and restored and w.encounters.routes.Wattz.phase==seed_phase and game.progress.beacons.size()>=20
