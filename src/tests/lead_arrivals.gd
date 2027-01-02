extends "res://tests/first_watch_checkpoint.gd"
# Each companion sends the convoy somewhere. Go there, step down from the truck and see that the trip counts.
# XDG_DATA_HOME=$(mktemp -d) LONESTAR_CHECKPOINT_FIXTURE=1 LONESTAR_FRONT=1 LONESTAR_FIRST_WATCH=1 godot --headless --path src --fixed-fps 60 -s res://tests/lead_arrivals.gd


func settle(place: String) -> bool:
	for i in 1800:
		if game.corridor.sectors.loaded.has(place) and not game.corridor.sectors.building.has(place):
			return true
		await physics_frame
	return false


func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	if not check(await launch("new") and await register(),"first night begins"):
		quit(1)
		return
	var state: ConvoyState = game.convoy
	state.day = 2
	state.heard = ConvoyState.CREW.keys()
	if "truck" not in state.fixed:
		state.fixed.append("truck")
	watch.bind_stock()
	watch.camp.sync(state)
	for route in ConvoyState.CREW:
		var place: String = ConvoyState.CREW[route].place
		state.route = route
		state.visited = false
		state.tracked = ""
		paused = false
		if not place in game.progress.beacons:
			game.progress.beacons.append(place)
		if not check(game.corridor.travel(place),"%s: the map travels to %s"%[route,place]):
			continue
		check(await settle(place),"%s: %s is there"%[route,place])
		for i in 20:
			await physics_frame
		var goal: Vector3 = watch.destination()
		print("LEAD %s lands %.0f m from the mark, visited=%s note=%s"%[route,game.player.global_position.distance_to(goal),state.visited,watch.note.visible])
		if not state.visited:
			# The marker stands at the gate. Follow it.
			game.player.global_position = goal+Vector3.UP*.3
			for i in 20:
				await physics_frame
		check(state.visited,"%s: arriving is recorded"%route)
		check(watch.note.visible and watch.note.origin=="arrival","%s: and told"%route)
		await key(KEY_E)
		for i in 10:
			await process_frame
		check(not watch.note.visible and not watch.busy() and not game.player.frozen if "frozen" in game.player else not watch.note.visible,"%s: E gives control back"%route)
		for n in 4:
			var b: Vector3 = game.player.global_position
			var under: Dictionary = game.ray(b+Vector3.UP*60,b+Vector3.DOWN*300,[game.player.get_rid()])
			print("LEAD %s t%d at %s floor=%s hp=%s ground %.2f (%s) mark %.2f"%[route,n,b,game.player.is_on_floor(),game.hp,under.get("position",Vector3(0,-999,0)).y,under.collider.name if under else "none",goal.y])
			for i in 60:
				await physics_frame
		check(game.player.global_position.y>-5 and game.hp>0,"%s: standing on the ground, alive"%route)
	print("lead_arrivals: %d failed"%failed)
	quit(1 if failed else 0)
