extends RefCounted

# Drive a virtual keyboard through the same FPS controller as a human.
func stride(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_W
	event.physical_keycode = KEY_W
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func marks(tracks) -> int:
	var count := 0
	for cell in tracks.deck:
		var tile: Image = tracks.layers[tracks.deck[cell].layer]
		for y in tile.get_height():
			for x in tile.get_width():
				if tile.get_pixel(x,y).r>.03:
					count += 1
	return count


func test(scene) -> void:
	var sky = scene.sky
	var tracks = sky.tracks
	var game = scene.game
	var player: FPSController = game.player
	var before := player.position
	var saved := JSON.stringify(game.saves.snapshot())
	scene.check(tracks.receivers.size()>=2 and tracks.available.size()==96,"dry floor and empty print set")
	sky.rain = .85
	sky.wetness = .88
	await scene.hold(3)
	var cover: float = sky.moisture_at(Vector3(2.5,.01,-28.5))
	var glass: float = sky.moisture_at(Vector3(2.1,.01,-24.))
	var apron: float = sky.moisture_at(player.position)
	print("Wetness at cover, skylight and apron ",cover," ",glass," ",apron)
	scene.check(cover<.03 and glass>.80 and apron>.80,"bays shelter the floor except at actual skylights")
	scene.check(sky.shower.visible and sky.shower.level>=0 and sky.shower.multimesh.visible_instance_count>=3500,"wind-driven rain active")
	stride(true)
	await scene.hold(55)
	stride(false)
	await scene.hold(16)
	scene.check(player.position.distance_to(before)>2.3 and tracks.pressed>=2,"walk imprints both boots on wet concrete")
	scene.check(tracks.soles.x>.8 and tracks.soles.y>.8 and tracks.splashed>=2,"acoustic footfalls share wet contacts with the water")
	var dark := marks(tracks)
	print("Footprints ",tracks.pressed," dark pixels ",dark," tile uploads ",tracks.jobs)
	scene.check(dark>140 and dark<3800 and tracks.jobs>0,"tread pressure transferred to occupied tiles")
	var busy: int = tracks.jobs
	await scene.hold(8)
	scene.check(tracks.jobs==busy,"idle soles don't upload new textures")
	sky.rain = 0.
	sky.wetness = .0
	await scene.hold(3)
	scene.check(not sky.shower.visible,"rain geometry leaves the draw list")
	tracks.clear("restored")
	tracks.press(Vector2.ZERO,Vector2.UP,.6,1)
	scene.check(tracks.deck.size()==4 and marks(tracks)>100,"one boot straddles four tiles without clipping")
	for i in 113:
		tracks.press(Vector2(i%12+.5,i/12+.5)*1.5,Vector2.DOWN,.5,0)
	tracks.tick(.01)
	scene.check(tracks.deck.size()==96 and tracks.available.is_empty(),"tracks recycle within fixed layer budget")
	tracks.tick(123.)
	scene.check(tracks.deck.is_empty() and tracks.available.size()==96,"wind and time clear the oldest tracks")
	scene.check(game.saves.restore(saved),"restore before testing the circuit")
	await scene.hold(3)
	scene.check(tracks.deck.is_empty() and tracks.soles.is_zero_approx(),"no footprints leak through restore")
