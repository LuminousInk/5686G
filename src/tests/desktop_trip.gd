extends RefCounted

const InputDriver = preload("res://beta/check.gd")

static func run(tree: SceneTree) -> bool:
	var host = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	tree.root.add_child(host)
	var passed: bool = await tour(tree,host)
	tree.paused = false
	tree.root.disable_3d = false
	host.queue_free()
	await tree.process_frame
	return passed

static func visit(tree: SceneTree, host, index: int, cancel := false, stall := false) -> bool:
	var driver := InputDriver.new()
	driver.press(host,KEY_F1)
	if not host.menu.opened:
		return false
	if stall:
		host.transit.stall_ms = 0
	host.menu.choose(index)
	driver.press(host,KEY_ENTER)
	var sent := false
	var until := Time.get_ticks_msec()+90000
	while host.menu.loading and Time.get_ticks_msec()<until:
		await tree.process_frame
		if cancel and not sent and host.game.corridor.budget.travel:
			driver.press(host,KEY_ESCAPE)
			sent = true
	host.transit.stall_ms = host.transit.STALL_MS
	var w = host.game.corridor
	print("Desktop travel ",index," cancel=",sent," arrived=",host.current," loading=",host.menu.loading)
	if tree.paused or w.budget.travel or host.loading_world(w) or w.sectors.failed:
		return false
	if stall:
		return host.current!=index and not host.menu.opened
	if cancel:
		return sent and host.current!=index
	if host.current!=index:
		return false
	if index==0:
		return host.game.player.position.distance_to(Vector3(-3,0,11))<1
	var id: String = host.IDS[index]
	if not w.sectors.loaded.has(id):
		return false
	var sector: Node = w.sectors.loaded[id]
	var expected: int = host.game.data("zones/"+id).objects.size()
	return sector.has_node("VehicleSpawn") and sector.get_child_count()>=expected+1 and w.cities.active.size()>0

static func tour(tree: SceneTree, host) -> bool:
	await host.launch(0)
	var g = host.game
	var w = g.corridor
	# The real hosted title now opens the campaign. Finish its actual pages
	# before replaying the legacy travel fixture; F1 belongs to News while reading.
	if g.news.reading():
		var opening_driver := InputDriver.new()
		if not tree.paused or g.news.pages.size()!=4:
			print("A0_OPENING_HOLD unexpected page state")
			return false
		for page in range(4):
			if not g.news.reading() or g.news.page!=page:
				print("A0_OPENING_HOLD page=",page," actual=",g.news.page)
				return false
			await tree.create_timer(.4,true,false,true).timeout
			opening_driver.press(host,KEY_ENTER)
			await tree.process_frame
		if g.news.reading() or tree.paused:
			print("A0_OPENING_HOLD reading=",g.news.reading()," paused=",tree.paused)
			return false
		print("A0_OPENING_COMPLETE actual pages continued before legacy restore")
	if not g.saves.restore(FileAccess.get_file_as_string("res://tests/legacy_83362f4.json")):
		print("A0_LEGACY_RESTORE_HOLD")
		return false
	await tree.physics_frame
	if not await visit(tree,host,2):
		return false
	var box: Node3D = host.mail.boxes.mission
	g.player.position = box.global_position+Vector3.BACK*1.65+Vector3.UP*.1
	await tree.physics_frame
	g.player.camera.look_at(box.global_position+Vector3.UP*.66)
	var before: int = g.bag.count("caps")
	if not host.mail.read_mail():
		return false
	host.mail.close_mail()
	var saved := JSON.stringify(g.saves.snapshot())
	if not g.saves.restore(saved):
		return false
	for i in 500:
		await tree.process_frame
		if not w.sectors.busy():
			break
	if w.sectors.busy():
		return false
	await tree.physics_frame
	box = host.mail.boxes.mission
	g.player.camera.look_at(box.global_position+Vector3.UP*.66)
	if not host.mail.read_mail():
		return false
	host.mail.close_mail()
	if g.bag.count("caps")!=before+10 or not host.mail.recovered("mission"):
		return false
	print("Desktop legacy and receipt OK")
	var anchor: Vector3 = g.player.position
	if not await visit(tree,host,5,true) or g.player.position.distance_to(anchor)>.5:
		return false
	if not await visit(tree,host,5,false,true) or g.player.position.distance_to(anchor)>.5:
		return false
	print("Desktop watchdog restored Mission")
	if not await visit(tree,host,5) or not await visit(tree,host,0):
		return false
	# Exercise both live publishers on a warm return, away from the F1 pump.
	w.set_physics_process(false)
	var at: Vector3 = w.sectors.location("mission",[0,0,0])
	w.sectors.request(at)
	w.cities.request(at)
	var driver := InputDriver.new()
	driver.press(host,KEY_F10)
	var hud = host.get_node("PerformanceHUD")
	if not hud.label.visible:
		return false
	for i in 2400:
		await tree.process_frame
		if w.cities.active.has("antone") and w.cities.active.antone.get_child_count()>0 and not w.sectors.busy():
			break
	hud.update_stats()
	if not hud.latest.has_all(["avg_fps","p99_frame_ms","sector_publish_peak_ms","city_publish_peak_ms",
			"over_budget_updates","draw_calls","primitives","vram_bytes"]):
		return false
	var b = w.budget
	print("Desktop warm sector ",b.sector_peak," city ",b.city_peak," combined ",b.peak," us updates ",b.updates," over ",b.over)
	return w.sectors.loaded.has("mission") and w.cities.active.has("antone") and w.cities.active.antone.get_child_count()>0 \
		and not w.sectors.busy() and b.sector_peak>0 and b.city_peak>0 and not w.sectors.failed
