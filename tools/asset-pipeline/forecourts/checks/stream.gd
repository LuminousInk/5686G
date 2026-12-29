extends SceneTree

# Exercise the same 180-frame window as the corridor and Garden checks.
# After a timeout, continue recording through the real publication frame.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for tick in 12:
		await physics_frame
	var game = zone.get_node("Game")
	var world = game.corridor
	var stream = world.sectors
	if not (stream.forecourts.has("wattz") and stream.forecourts.has("capitol")):
		push_error("Both staged sectors are required")
		quit(1)
		return
	world.set_physics_process(false)
	game.player.set_physics_process(false)
	var failures := 0
	for k in 3:
		stream.request(Vector3(0,0,-9000))
		await process_frame
		var route := ["capitol","wattz","mart","cavern","cota"] if k%2==0 else ["mart","wattz","capitol"]
		for id in route:
			var at = stream.location(id,[0,0,0])
			stream.request(at)
			world.director.update(at,.1)
			var t = Time.get_ticks_usec()
			var f = 0
			for i in 750:
				await process_frame
				f += 1
				if stream.loaded.has(id) and not stream.building.has(id):
					break
				if f==180:
					print("DELAY ",id," jobs=",stream.jobs.keys()," building=",stream.building.keys(),
						" queue=",stream.steps.size()," head=",stream.sector)
			var ok = f<=180 and stream.loaded.has(id) and not stream.building.has(id) and not stream.failed
			if id=="capitol":
				ok = ok and stream.loaded.capitol.has_node("DrumlinCounter")
			if id=="wattz":
				ok = ok and stream.loaded.wattz.has_node("BlacklandSeed") and stream.loaded.wattz.has_node("RelayHill")
			if id=="mart":
				ok = ok and stream.loaded.mart.has_node("Room_mart_mart_shell_02/PermanentShell/FloorCenter")
			if not ok:
				failures+=1
			print("COLD run=",k," sector=",id," frames=",f," msec=",(Time.get_ticks_usec()-t)*.001," ok=",ok)
	# Adjacent sectors can still have threaded scene requests in flight.
	# Drain those after timing the last stop, before freeing the game.
	stream.clear()
	for tick in 1200:
		await process_frame
		if not stream.busy() and not world.cities.busy():
			break
	if stream.busy() or world.cities.busy() or stream.failed:
		push_error("Unexpected sector work at shutdown")
		failures += 1
	zone.queue_free()
	for tick in 4:
		await process_frame
	print("TOUR failures=",failures)
	quit(int(failures>0))
