extends SceneTree
# Drawing things once behind the loading page must leave the game exactly as it was.
var game
var zone
var passed := 0
var failed := 0
var heard := []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	print(("ok    " if ok else "FAIL  ")+what)


func state() -> Dictionary:
	var env: Environment = zone.lighting.env
	var vfx = game.armory.vfx
	return {"player":game.player.global_transform,"eye":game.player.camera.global_transform,"lens":root.get_camera_3d(),
		"lamp":zone.lighting.headlamp.visible,"lamp on":zone.lighting.headlamp_on,"fog":env.fog_enabled,"density":env.fog_density,
		"shadows":zone.lighting.sun.directional_shadow_max_distance,"ammo":game.armory.rounds.duplicate(true) if "rounds" in game.armory else {},
		"hp":game.hp,"map":game.overview.visible,"order":game.story.order.duplicate(),
		"children":game.get_child_count(),"eyes":game.player.camera.get_child_count(),"holes":vfx.holes.multimesh.visible_instance_count,
		"flare":vfx.flare.visible,"flash":vfx.flash.light_energy,"glint":vfx.glint.light_energy,"mode":vfx.process_mode,
		"tracers":vfx.rounds.map(func(r): return [r.live,r.node.visible]),"bursts":vfx.bursts.map(func(b): return b.map(func(n): return n.emitting or n.visible)),
		"view":root.disable_3d,"paused":paused}


func run() -> void:
	zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	for i in 30:
		await physics_frame
	if game.front:
		game.front.show_state("")
	game.news.pages = []
	# As on the loading page: the world stands still and is not being drawn.
	paused = true
	root.disable_3d = true
	game.armory.vfx.clear()
	await process_frame
	check(not FirstFrames.wanted(),"nothing is drawn ahead where there is no screen")
	var vfx = game.armory.vfx
	vfx.arrived.connect(func(kind,_at): heard.append(kind))
	vfx.passed.connect(func(_a,_b): heard.append("round"))
	var said := []
	var before := state()
	var drawn := await FirstFrames.warm(game,func(line): said.append(line))
	await process_frame
	var after := state()
	check(drawn==7,"it draws the yard, two lamps, a shot and the map in %d frames"%drawn)
	check(said==["Lighting the yard"],"the loading page says so")
	for key in before:
		check(before[key]==after[key],"%s is as it was"%key)
	check(heard.is_empty(),"no round flies, lands or is heard")
	check(FirstFrames.done and not FirstFrames.wanted(),"once is enough")
	# The map must come and go without touching the yard's air for good.
	paused = false
	game.overview.toggle()
	await process_frame
	var thin: bool = game.overview.camera.environment!=null
	check(zone.lighting.env.fog_enabled==(thin and before.fog),"the map clears the air its own way on this renderer")
	game.overview.toggle()
	await process_frame
	check(zone.lighting.env.fog_enabled==before.fog and zone.lighting.env.fog_density==before.density,"closing the map gives the haze back")
	var air: Environment = game.overview.clear_air()
	check(air.fog_density==0 and air.fog_height_density==0 and air!=zone.lighting.env and air.fog_enabled==before.fog,"clear air is a copy with the haze thinned to nothing")
	print("first_frames: %d passed, %d failed"%[passed,failed])
	quit(1 if failed else 0)
