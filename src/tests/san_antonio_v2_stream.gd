extends SceneTree

# Isolated source checkout. --owner requires the exact Lavaca review inputs.
# Public travel exercises the same desk but never qualifies private scenery.
const Readiness = preload("res://tests/san_antonio_v2_readiness.gd")
const Dispatch = Readiness.Dispatch
const Kit = Readiness.Kit
const Driver = preload("res://beta/check.gd")
const Trip = preload("res://tests/desktop_trip.gd")
var owner := false
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool,detail: String) -> void:
	if not ok:
		printerr("FAIL San Antonio V2 | ",detail)
		failures += 1


func authored_sources(audit: Readiness) -> void:
	check(audit.source_ready(),"source pins, 2,551 static placements, 143 fittings, 28 residents and 15 notes")
	# Exercise the live UID lookup with a real V2 script in the public import.
	# Never create a resource or alter the registry to simulate the private kit.
	var path := Dispatch.VERSIONED+"flores.gd"
	var token := FileAccess.get_file_as_string(path+".uid").strip_edges()
	check(Readiness.mounted_uid(token,path),"registered Flores script")
	check(not Readiness.mounted_uid(token,Dispatch.VERSIONED+"landing.gd"),"registered UID reused for another file")
	check(audit.source_ready(true)==owner,"all 271 kit UIDs still resolve only on a verified mount")
	check(audit.same_groups(audit.buildings,audit.fittings,audit.notes,audit.cast),"authored group counts")
	for address: String in ["FloresBend/cafe_corner","LavacaFront/clerk","RiversideFront/corner","BakeryPassage/store"]:
		var partial := audit.buildings.duplicate()
		check(partial.erase(address),"missing expected address "+address)
		# Keep the overall count. A duplicate elsewhere cannot fill this block.
		Readiness.add(partial,"Commerce","pier")
		check(Readiness.total(partial)==Readiness.STATIC_COUNT and not audit.same_groups(
			partial,audit.fittings,audit.notes,audit.cast),"wrong district counted as "+address)
	var contract: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Kit.CONTRACT))
	var altered := contract.duplicate(true)
	altered.roles.erase("radio")
	check(not audit.source_roles(altered),"missing radio")
	altered = contract.duplicate(true)
	altered.roles.radio.mesh_names = contract.roles.cup.mesh_names
	check(not audit.source_roles(altered),"same GLB with wrong submesh")
	altered = contract.duplicate(true)
	altered.roles.case.original_uid = contract.roles.terminal.original_uid
	check(not audit.source_roles(altered),"wrong source UID")
	altered = contract.duplicate(true)
	altered.pack_sha256 = Readiness.Gate.OriginalKit.DIGEST
	check(not audit.source_roles(altered),"historical Models namespace")
	check(not Dispatch.v2_source_receipt(),"ordinary V2 activation remains held")
	check(Dispatch.v2_review_source_receipt()==Readiness.Gate.requested(),"review source receipt")
	check(not Dispatch.uses_v2(Dispatch.Gate.V1),"historical generation")
	if failures==0:
		print("PASS Lavaca source only | 24 kit roles, 16 GLBs, 2694 authored placements")


func district_ready(world) -> void:
	var sectors = world.sectors
	check(not sectors.failed and not sectors.busy(),"stream settled")
	if not sectors.loaded.has_all(["river_walk","mission"]):
		check(false,"missing original sectors")
		return
	var river: Node3D = sectors.loaded.river_walk
	check(river.has_node("VehicleSpawn") and sectors.loaded.mission.has_node("VehicleSpawn"),"original spawns")
	var audit := Readiness.new(world.relief)
	authored_sources(audit)
	if owner:
		check(audit.live(world),"HOLD exact V2 publisher, roles and live scene required")
	else:
		check(world.relief.antone_generation==Dispatch.Gate.FALLBACK and not river.has_node("SanAntonio"),"public route only")
		check(not audit.live(world) and not Kit.loaded,"public travel must not qualify V2")


func reload_river(host,driver: Driver) -> void:
	var game = host.game
	# Let the player and parked vehicle settle after the travel desk returns.
	for tick in 45:
		await physics_frame
	var sectors = game.corridor.sectors
	var river: Node3D = sectors.loaded.river_walk
	var old: WeakRef = weakref(river)
	var static_id := 0
	var previous_cast: Array[WeakRef] = []
	if owner:
		var area := river.get_node("SanAntonio")
		static_id = area.get_instance_id()
		for node in area.get_children():
			if node.has_meta("san_antonio_resident"):
				previous_cast.append(weakref(node))
	# Never write the player's normal slot, even outside a test harness.
	var slot := "user://lavaca-visit-%d-%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	if FileAccess.file_exists(slot) or FileAccess.file_exists(slot+".tmp"):
		check(false,"isolated slot unavailable")
		return
	var original: String = game.saves.slot
	game.saves.slot = slot
	driver.press(host,KEY_F5)
	await process_frame
	if not FileAccess.file_exists(slot):
		game.saves.slot = original
		if FileAccess.file_exists(slot+".tmp"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(slot+".tmp"))
		check(false,"F5 River Walk save | "+game.message)
		return
	driver.press(host,KEY_F9)
	await process_frame
	game.saves.slot = original
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))==OK,"release test slot")
	var until := Time.get_ticks_msec()+90000
	await process_frame
	while sectors.busy() and Time.get_ticks_msec()<until:
		await process_frame
	await physics_frame
	check(not old.get_ref(),"F9 rebuilt the sector")
	district_ready(game.corridor)
	if failures:
		return
	if owner:
		check(sectors.loaded.river_walk.get_node("SanAntonio").get_instance_id()==static_id,"reused static district")
		for entry: WeakRef in previous_cast:
			check(not entry.get_ref(),"discarded previous resident")
	if failures==0:
		print("PASS River Walk F5/F9 | owner=",owner)


func travel(host) -> void:
	var driver := Driver.new()
	if host.startup:
		var title = host.startup.title
		for i in 12:
			if "travel" in title.links:
				break
			await process_frame
		for i in title.links.size():
			if title.cursor=="travel":
				break
			driver.press(host,KEY_DOWN)
		if title.cursor!="travel" or not title.visible:
			check(false,"First Watch Travel desk title row")
			return
	else:
		var front = host.menu.front_page
		var explore: int = front.rows().find_custom(func(row): return row[1]=="explore")
		for i in explore:
			driver.press(host,KEY_DOWN)
		if explore<0 or front.at!=explore:
			check(false,"Explore Texas title row")
			return
	driver.press(host,KEY_ENTER)
	var index: int = host.IDS.find("river_walk")
	if not host.menu.exploring or index<0:
		check(false,"travel desk unavailable")
		return
	print("PASS travel desk | ","First Watch" if host.startup else "Explore Texas")
	for i in host.IDS.size():
		if host.menu.selected==index:
			break
		driver.press(host,KEY_DOWN)
	if not host.menu.exploring or host.menu.selected!=index:
		check(false,"River Walk desk row")
		return
	driver.press(host,KEY_ENTER)
	var until := Time.get_ticks_msec()+90000
	while host.menu.loading and Time.get_ticks_msec()<until:
		await process_frame
	if paused or host.current!=index or not host.game:
		check(false,"River Walk arrival")
		return
	var world = host.game.corridor
	district_ready(world)
	if not failures:
		await reload_river(host,driver)
	if failures:
		return
	var old: WeakRef = weakref(world.sectors.loaded.river_walk)
	check(await Trip.visit(self,host,0),"depart for Boneyard")
	await process_frame
	check(not old.get_ref(),"River Walk released")
	check(await Trip.visit(self,host,index),"return to River Walk")
	district_ready(world)


func run() -> void:
	owner = "--owner" in OS.get_cmdline_user_args()
	if owner and (not Dispatch.v2_review_source_receipt() or not Readiness.Gate.inspect(Dispatch.folder())):
		printerr("HOLD Lavaca V2 | exact review receipt and companions required")
		quit(1)
		return
	# Have runtime_loader attach the standard gameplay listener even headless.
	OS.set_environment("LONESTAR_FRONT","1")
	var host = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(host)
	await process_frame
	await travel(host)
	paused = false
	for type: String in ["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"]:
		for player in host.find_children("*",type,true,false):
			player.stop()
	await create_timer(.18,true,false,true).timeout
	host.queue_free()
	await process_frame
	print("PASS" if failures==0 else "FAIL"," San Antonio travel | owner=",owner," issues=",failures)
	quit(0 if failures==0 else 1)
