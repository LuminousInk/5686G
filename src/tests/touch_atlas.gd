extends "res://tests/touch_play.gd"
# The Texas map by finger: open it from the truck and the yard map, move it, pick a place and go there.
# Fresh XDG_DATA_HOME, LONESTAR_FRONT=1 LONESTAR_TOUCH=1, and LONESTAR_FIRST_WATCH=1 or 0.
# godot --headless --path src --fixed-fps 60 -s res://tests/touch_atlas.gd [-- WIDTHxHEIGHT]


func begin() -> bool:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var asked := OS.get_cmdline_user_args()
	root.size = Vector2i(int(asked[0].get_slice("x",0)),int(asked[0].get_slice("x",1))) if asked else Vector2i(1280,720)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	beta = current_scene
	await ticks()
	if beta.startup:
		await panel(beta.startup.title,"new")
	elif not await Driver.retry_title(self):
		return false
	for i in 6000:
		if is_instance_valid(beta.game) and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	if not check(is_instance_valid(game) and game.front and game.front.thumbs,"a game on a touch screen"):
		return false
	t = game.front.thumbs
	if beta.startup:
		await panel(game.watch.sub,"advance")
		await panel(game.watch.sub,"advance")
		await ticks(130)
	else:
		for page in 4:
			await ticks(30)
			tap(0,t.size*.5)
	await ticks(20)
	return check(t.mode=="walk","on foot in the yard")


func has(id: String) -> bool:
	return t.pads.any(func(p): return p.id==id)


func apart() -> bool:
	for spot in t.pads:
		for other in t.pads:
			if spot.id<other.id and spot.at.distance_to(other.at)<(spot.r+other.r)*1.18:
				print(spot.text," and ",other.text," overlap")
				return false
	return true


func run() -> void:
	if not await begin():
		quit(1)
		return
	var atlas = game.corridor.atlas
	if game.watch:
		# The convoy is signed on and its truck runs, as after the first evening's work.
		game.convoy.profile = ConvoyState.DEFAULT.duplicate()
		game.watch.bind_stock()
		game.convoy.fixed.append("truck")
		game.watch.camp.sync(game.convoy)
		await ticks(10)
	game.player.position = game.car.position+Vector3(2.4,.1,0)
	await ticks()
	game.car.enter_vehicle()
	await ticks(30)
	check(t.mode=="drive","in the truck")
	tap(1,pad("N"))
	await ticks()
	check(atlas.visible and paused and t.mode=="atlas","MAP opens Texas and stops the clock")
	check(not has("T"),"nothing is picked yet, so there is nowhere to go")
	check(apart(),"its buttons stand apart")

	var middle: Vector2 = t.size*.5
	var was: Vector2 = atlas.center
	tap(1,pad("Equal"))
	tap(1,pad("Equal"))
	check(is_equal_approx(atlas.zoom,2.25),"+ comes closer")
	tap(1,pad("Minus"))
	check(is_equal_approx(atlas.zoom,1.5),"- backs away")
	touch(1,middle,true)
	drag(1,middle,Vector2(0,90))
	touch(1,middle+Vector2(0,90),false)
	check(absf(atlas.center.y-(was.y-90/atlas.ratio()))<1,"one finger takes the map along")
	var still: Vector2 = middle-Vector2(80,0)
	var under: Vector2 = atlas.center+(still-atlas.size*.5)/atlas.ratio()
	touch(1,still,true)
	touch(2,middle+Vector2(80,0),true)
	drag(2,middle+Vector2(80,0),Vector2(160,0))
	check(is_equal_approx(atlas.zoom,3.0),"two fingers zoom: %.2f" % atlas.zoom)
	check((atlas.project(under)-still).length()<1,"the place under the resting finger stays there")
	touch(2,middle+Vector2(240,0),false)
	touch(1,still,false)
	var sheet: bool = atlas.printed
	tap(1,pad("P"))
	check(atlas.printed!=sheet,"STYLE turns the sheet over")

	# A place the player has found, and one they have not.
	game.progress.beacons.append("mission")
	atlas.center = Vector2(atlas.world.sectors.catalog.mission.xz[0]-atlas.world.position.x,atlas.world.sectors.catalog.mission.xz[1]-atlas.world.position.z).clamp(atlas.VIEW.position,atlas.VIEW.end)
	tap(1,atlas.marker("mission")+Vector2(14,8))
	await ticks()
	check(has("T"),"a finger near the ring picks the mission")
	game.yard.defense.active = true
	await ticks()
	check(not has("T"),"no way out during a raid")
	game.yard.defense.active = false
	await ticks()
	tap(1,pad("T"))
	await ticks()
	check(not atlas.visible and not paused,"TRAVEL puts the map away")
	var row: Dictionary = atlas.world.sectors.catalog.mission
	var spawn: Vector3 = atlas.world.sectors.location("mission",row.vehicle_spawn)
	check(Vector2(game.car.position.x-spawn.x,game.car.position.z-spawn.z).length()<12,"the truck stands at the mission")
	check(t.mode=="drive","and the wheel is back under the thumbs")
	tap(1,pad("N"))
	await ticks()
	tap(1,pad("Escape"))
	await ticks()
	check(not atlas.visible and not paused and t.mode=="drive" and not (game.watch and game.watch.pause.visible),"CLOSE goes back to the road and opens nothing else")
	check(atlas.world.travel("boneyard"),"back to the yard")
	if game.watch:
		# On the first night BUILD opens the work orders. The yard map comes at dawn.
		game.convoy.day = 2
		game.watch.camp.sync(game.convoy)
	await ticks(30)
	game.car.exit_vehicle()
	await ticks(30)
	game.player.position = Vector3(-4,.3,-12)
	await ticks(20)
	tap(1,pad("B"))
	await ticks()
	check(game.overview.visible and t.mode=="map","BUILD opens the yard map")
	check(apart(),"the yard map's buttons stand apart")
	tap(1,pad("N"))
	await ticks()
	check(atlas.visible and not game.overview.visible and paused,"TEXAS opens the state in its place")
	tap(1,pad("Escape"))
	await ticks()
	check(t.mode=="walk" and not paused,"CLOSE puts the player back on foot")
	print("TOUCH ATLAS %d passed, %d failed" % [passed,failed])
	quit(int(failed>0))
