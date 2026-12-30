extends SceneTree

# Exercise the real destination desk, streamed visuals and gameplay verbs.
var host
var game
var sky
var pilot := preload("res://beta/check.gd").new()
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, description: String) -> bool:
	print("PASS " if ok else "FAIL ",description)
	checks += 1
	if not ok:
		failures += 1
	return ok


func hold(frames: int) -> void:
	for i in frames:
		await process_frame


func key(code: Key) -> void:
	pilot.press(host,code)


func start() -> bool:
	seed(56862254)
	root.size = Vector2i(1280,720)
	host = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(host)
	current_scene = host
	await hold(3)
	if not check(host.menu.opened and not host.game,"desktop destination desk"):
		return false
	key(KEY_ENTER)
	for i in 5000:
		await process_frame
		if not host.menu.loading:
			break
	if not check(host.game and not paused and not host.menu.opened,"walk in from the desk"):
		return false
	game = host.game
	if DisplayServer.get_name()=="headless" and not Front.wanted():
		game.player.add_child(preload("res://gameplay/player_input.gd").new())
	sky = game.get_node_or_null("Afterstorm")
	if not check(sky!=null,"one presentation attached to the real session"):
		return false
	await hold(45)
	return true


func equipment() -> void:
	var arm = game.armory
	for index in arm.weapons.size():
		var spec: Dictionary = arm.weapons[index]
		check(arm.equip(index),"equip "+spec.name)
		var held = arm.view
		if not check(held is Viewmodel and held.muzzle and held.muzzle.is_inside_tree(),"mounted muzzle "+spec.name):
			continue
		if not Visuals.source(spec.mesh_path).begins_with(Visuals.BUNDLED):
			continue
		check(held.hands!=null and held.irons!=null and held.meter!=null,"mounted gloves, sights and charge dial")
		var left: Skeleton3D = held.hands.rig
		var anchor := left.get_bone_pose_position(left.find_bone("lowerarm_l"))
		check(anchor.distance_to(HeldHands.SADDLE[0])<.001,"palm contacts the cradle after equip")
		held.place_reload(.29,1.)
		var delta: Vector3 = held.cell.position-held.cell_home
		var reach := left.get_bone_pose_position(left.find_bone("lowerarm_l"))
		check(delta.x<-.018 and reach.distance_to(HeldHands.PACK[0]+delta)<.001,"support follows the extracted cell")
		held.place_reload(0.,1.)
	key(KEY_1)
	await hold(30)
	var tool = arm.view
	if not tool is Viewmodel or not tool.meter:
		return
	var charge: float = tool.meter.position
	check(game.shoot(),"real fire event")
	await hold(25)
	check(tool.meter.position<charge-.04 and tool.meter.position>charge-.15,"dial tracks one spent round")
	check(game.reload_weapon(),"start reload")
	await hold(27)
	check(tool.unseated()==1 and tool.meter.position<.29,"meter drops as the battery comes clear")
	await hold(49)
	check(tool.unseated()==0 and is_equal_approx(tool.reload_left,0.) and tool.meter.position>.93,"latch, readout and dial agree at rest")


func inventory() -> void:
	key(KEY_TAB)
	await hold(70)
	var worn: bool = game.wrist.ready_to_show()
	print("Viewport ",root.size," UI ",root.get_visible_rect().size," screen scale ",root.get_screen_transform().x.length()," wrist ",worn)
	check(game.pad.tab==0 and game.hud.screen.current()=="pad","Tab opens the real inventory")
	check(game.wrist.unit!=null and game.wrist.hands!=null,"terminal fits the forearm")
	if worn:
		check(game.wrist.visible and game.wrist.lift>.99 and game.wrist.power>.99,"arm and glass settle")
		check(game.wrist.tube.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"terminal paints while visible")
	key(KEY_TAB)
	await hold(32)
	check(game.pad.tab<0 and not game.hud.screen.visible and not game.wrist.visible,"both inventory surfaces are cleared")
	check(game.armory.can_aim() and not game.wrist.up() and game.hud.art.visible,"control and HUD return")
	check(game.wrist.tube.render_target_update_mode==SubViewport.UPDATE_DISABLED,"terminal sleeps while stowed")


func environment() -> void:
	var deck = sky.skyline
	check(deck.pendants.size()==9,"nine roundhouse lights")
	check(deck.rig.mode==0 and deck.visible,"live atmospheric stage")
	var sector = game.corridor.sectors.loaded.get("boneyard")
	if check(sector!=null,"boneyard sector published"):
		for id in [&"reactor_core_01",&"mr_handy_randy_00",&"engine_bay_3_05"]:
			var part = sector.get_node_or_null(NodePath(id))
			if check(part!=null,"streamed "+id) and part.get_meta("placeholder_pending",false):
				check(not part.get_node("VisualRoot").visible,"greybox hidden "+id)
				if id!=&"engine_bay_3_05":
					check(part.find_children("*","CollisionShape3D",true,false).size()==1,"original collision retained "+id)
					check(part.find_children("*","MeshInstance3D",true,false).size()>=3,"mechanical asset "+id)
	key(KEY_G)
	await hold(3)
	check(not deck.visible,"reference lighting returns")
	for i in 3:
		key(KEY_G)
		await hold(2)
	check(deck.rig.mode==0 and deck.visible,"live sky resumes after diagnostic cycle")


# Stand in front of a real post. The armory owns the shot ray, including
# obstructions. No synthetic contact or direct invocation of the switch.
func face_box(box: StaticBody3D, distance: float) -> void:
	var player: FPSController = game.player
	var foot := box.to_global(Vector3(0,.09,distance))
	player.position = foot
	player.velocity = Vector3.ZERO
	player.rotation.y = box.rotation.y
	player.camera.rotation.x = 0.
	await hold(18)
	var delta: Vector3 = box.to_global(Vector3(0,1.28,.23))-player.camera.global_position
	player.camera.rotation.x = atan2(delta.y,Vector2(delta.x,delta.z).length())
	await hold(3)


func storm() -> void:
	var grid = sky.grid
	var weather = sky.weather
	var before: int = game.progress.xp
	var save := JSON.stringify(game.saves.snapshot())
	check(grid.boxes.size()==2 and grid.circuit.bulbs.size()==12,"service posts and wire drops")
	check(weather.wall.SOURCE.get_depth()==96,"3D outflow inside the build")
	key(KEY_TAB)
	key(KEY_L)
	await hold(3)
	check(not grid.engaged and not weather.active(),"inventory owns input")
	key(KEY_TAB)
	await hold(30)
	key(KEY_L)
	await hold(4)
	if not check(grid.engaged and weather.active(),"L calls the dry line"):
		return
	await face_box(grid.boxes[0],2.35)
	check(game.aim(3.5)==grid.boxes[0] and "west" in game.focus(),"prompt follows western lever")
	key(KEY_E)
	await hold(28)
	check(grid.switched==1 and grid.boxes[0].connected and grid.boxes[0].blade.rotation.x>2.3,"west lever thrown through E")
	key(KEY_E)
	check(grid.switched==1,"double activation leaves one closed line")
	await face_box(grid.boxes[1],4.5)
	check(game.aim(10.)==grid.boxes[1] and game.aim(3.5)!=grid.boxes[1],"east is beyond reach")
	var ammo: int = game.rounds
	check(game.shoot(),"Ember contact")
	await hold(6)
	check(sky.copper.bursts==2 and sky.copper.seen>0 and sky.copper.seen<=52,"both contacts emit cooling metal")
	check(grid.switched==2 and game.rounds==ammo-1 and not grid.repaired,"two grounds, one spent cell, no early payout")
	check(grid.objective()==grid.plant.TERMINAL,"follow the lightning rod before discharge")
	key(KEY_F1)
	var when: float = weather.age
	await hold(8)
	check(paused and when==weather.age,"pause freezes the storm clock")
	key(KEY_ESCAPE)
	await hold(2)
	if not check(not paused,"resume storm"):
		return
	for i in 1550:
		await physics_frame
		if weather.age>7.62:
			break
	check(weather.wall.visible and weather.sand>.9 and weather.bolt.heard==1,"visible wall, single delayed thunderclap")
	var bolt = weather.bolt
	print("First sound arrived ",bolt.arrive," seconds, expected ",bolt.expected)
	check(bolt.arrive>=bolt.expected and bolt.arrive-bolt.expected<.03,"arrival within one physics tick")
	var forearm_peak := 0.
	var first_stroke := false
	for i in 1550:
		await physics_frame
		if weather.age>17.48 and weather.age<17.6:
			first_stroke = first_stroke or (bolt.arc.visible and not grid.repaired and sky.flash==0.)
		if weather.age>17.6 and weather.age<18.:
			forearm_peak = maxf(forearm_peak,sky.hands.flash_strength)
		if weather.age>22.6:
			break
	check(first_stroke and forearm_peak>.65,"faint leader precedes circuit, full pulse reaches the hand")
	check(grid.show_engine() and grid.objective()==grid.ENGINE,"the whistle owns the compass during startup")
	check(sky.copper.bursts==4 and sky.copper.seen==0 and sky.copper.hits>0,"struck copper bounces and cools")
	var plant = grid.plant
	check(plant.train.to_global(plant.PORT).distance_to(grid.ENGINE)<.001,"steam outlet and whistle sound align to 1 mm")
	check(plant.TERMINAL==bolt.impact,"discharge ends at the tip of the arrester")
	check(plant.pressure>.92 and plant.projector.visible and plant.projector.global_basis.z.y>.16,"boiler on, headlight follows track")
	check(plant.releases.all(func(p):return p.visible),"both drains and whistle open on cue")
	check(grid.calls==1 and grid.charge>.99 and sky.skyline.power_progress>.99,"connected lamps and one whistle")
	check(grid.repaired and game.story.has(grid.MEMORY) and game.progress.xp==before+35,"reward persisted once")
	check(sky.rain>.4 and sky.wetness>.1 and sky.front<.76,"rain follows sand and wets exposed metal")
	var lit := JSON.stringify(game.saves.snapshot())
	check(game.saves.restore(save),"load pre-storm save")
	await hold(3)
	check(not weather.active() and not grid.repaired and grid.calls==1 and not weather.wall.visible,"old save restores a clear, dark yard")
	check(not plant.projector.visible and not plant.pressure and plant.releases.all(func(p):return not p.visible),"unpowered save clears steam and lamp")
	check(game.saves.restore(lit),"load live yard save")
	await hold(3)
	check(grid.repaired and grid.charge>.99 and grid.calls==1 and game.progress.xp==before+35,"service restored without duplicate sound or XP")
	check(plant.projector.visible and plant.pressure==0. and plant.age>5.,"powered save does not reopen the taps")
	var original: float = GameSettings.value("lightning")
	GameSettings.book.lightning = 0.
	bolt.strike(Vector3(0,130,-80),Vector3(0,4,-8),1.,1)
	bolt.tick(.05)
	check(sky.flash==0. and not bolt.arc.visible and not bolt.base.visible,"reduced flash hides the discharge and light")
	GameSettings.book.lightning = original
	bolt.reset()
	key(KEY_L)
	await hold(2)
	check(grid.engaged and weather.active() and not grid.primed,"event can repeat")
	# Test the opposite order after the strike with the shared interaction verb.
	weather.tick(18.)
	grid.tick(.02,sky.clock,weather.age,sky.wind)
	check(grid.primed and grid.switched==0 and grid.engaged,"arrestors hold until both breakers close")
	check(grid.set_line(1) and grid.set_line(0),"alternate order engages")
	check(game.progress.xp==before+35 and grid.east_first,"replaying does not farm the reward")


func transit() -> void:
	var gate := preload("res://beta/transit.gd").new()
	check(not gate.timed_out([0],0,15000) and not gate.timed_out([0],80000,15000),"cold pipeline compile is not a stalled job")
	check(not gate.timed_out([1],80120,15000),"publication resets the travel timer")
	for i in 4:
		gate.timed_out([1],80200+i*100,15000)
	check(gate.timed_out([1],95120,15000),"a real 15 second stream stall still times out")


func run() -> void:
	transit()
	if await start():
		await equipment()
		await inventory()
		await environment()
		await preload("afterstorm_floor.gd").new().test(self)
		await storm()
		await preload("afterstorm_paths.gd").new().test(self)
		await preload("afterstorm_speech.gd").new().test(self)
		await preload("afterstorm_watch.gd").new().test(self)
		await preload("afterstorm_hits.gd").new().test(self)
	print("AFTERSTORM ",checks," checks, ",failures," failed")
	host.auto_quit = false
	quit(1 if failures else 0)
