extends Node

# Arrive just inside the bell gate, with the well to the right of the mail route.
const LANDINGS := [[-3,.08,11],[-53,0,-52],[50.37,0,-11.74],[-43,0,28],[-5,0,43],[90,0,-1]]
const IDS := ["","capitol","mission","river_walk","stockyards","dealey"]
var menu := preload("res://beta/desk.gd").new()
var game
var mail := preload("res://beta/dispatch.gd").new()
var guide := preload("res://beta/compass.gd").new()
var wind
var tick
var cancelled := false
var current := 0
var check


func _ready():
	add_child(preload("res://beta/telemetry.gd").new())
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer=110
	add_child(layer)
	layer.add_child(guide)
	guide.hide()
	layer.add_child(menu)
	add_child(mail)
	mail.add_child(mail.chime)
	layer.add_child(mail.ledger)
	mail.ledger.mail=mail
	if "--range-debug" in OS.get_cmdline_user_args():
		# Bypass the playtest desk, which takes control of travel and the camera.
		layer.hide()
		set_process(false)
		set_process_input(false)
		get_tree().change_scene_to_file.call_deferred("res://main.tscn")
		return
	menu.picked.connect(launch)
	menu.back.connect(resume)
	tick = voice("click",false)
	menu.sound.connect(tick.play.bind(0.0))
	wind = voice("wind",true)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var args := OS.get_cmdline_user_args()
	if "--beta-smoke" in args or "--beta-capture" in args:
		check=preload("res://beta/check.gd").new()
		check.run.call_deferred(self,"--beta-capture" in args)
	else:
		begin.call_deferred()


func begin():
	await launch(0)
	if DisplayServer.get_name()!="headless" and not GameShell.greeted:
		game.shell.welcome()


func voice(id, loop):
	var node := AudioStreamPlayer.new()
	add_child(node)
	var stream: AudioStreamWAV = load("res://beta/sound/"+id+".wav")
	if loop:
		stream.loop_end = stream.data.size()/2
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	node.stream = stream
	if loop:
		node.play()
	return node


func _process(delta):
	if not game:
		return
	if game.shell:
		menu.visible = not game.shell.opened()
		guide.visible = menu.visible and not menu.opened and not game.modal and not game.corridor.atlas.visible
	wind.volume_db = -8 if menu.opened else 0


func _input(event):
	if game and game.shell and game.shell.opened():
		return
	var key = event.keycode if event is InputEventKey and event.pressed and not event.echo else 0
	if menu.loading:
		get_viewport().set_input_as_handled()
		if key == KEY_ESCAPE:
			cancelled = true
		return
	if key==KEY_F11 or key==KEY_F4:
		get_viewport().set_input_as_handled()
		if key==KEY_F11:
			var full := DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			menu.muted = not menu.muted
			AudioServer.set_bus_mute(0,menu.muted)
			menu.queue_redraw()
		return
	if menu.opened:
		get_viewport().set_input_as_handled()
		menu.handle(event)
		return
	if mail.mail_open:
		get_viewport().set_input_as_handled()
		if key in [KEY_LEFT,KEY_RIGHT]:
			mail.ledger.show_file(mail.ledger.page+(-1 if key==KEY_LEFT else 1))
			tick.play()
		elif key in [KEY_ESCAPE,KEY_E,KEY_ENTER,KEY_F3]:
			mail.close_mail()
		return
	if not game or game.modal or game.overview.visible or game.corridor.atlas.visible or game.car.bay.screen or game.pad.tab>=0 or game.armory.active or LimboConsole.is_open():
		return
	if key==KEY_F3 and not game.car.driving and game.hp>0:
		get_viewport().set_input_as_handled()
		mail.ledger.show_file(mail.ledger.page)
		return
	if key==KEY_E and mail.read_mail():
		get_viewport().set_input_as_handled()
		return
	if (key==KEY_F1 and ProjectSettings.get_setting("application/beta_demo_mode",true)):
		get_viewport().set_input_as_handled()
		pause()
	elif key==KEY_F2:
		get_viewport().set_input_as_handled()
		guide.track=(guide.track+1)%4
		game.notify(["Track job","Track supplies" if not game.looted.has("locker") else "Locker empty","Track truck","Tracker off"][guide.track])
	elif key in [KEY_V,KEY_M,KEY_B] and game.player.position.length()>75:
		get_viewport().set_input_as_handled()
		game.notify("F1   Return to the Boneyard for base defense")


func pause():
	game.player.set_paused(true)
	game.armory.aiming=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	menu.selected=current
	guide.hide()
	menu.opened=true
	get_viewport().disable_3d=true
	menu.hint="WASD  Move    E  Use    R  Reload    H  Eat    B  Build    N  Atlas"
	menu.queue_redraw()


func resume():
	if not game:
		return
	guide.show()
	menu.opened=false
	get_viewport().disable_3d=false
	menu.loading=false
	menu.running=true
	menu.queue_redraw()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	game.player.set_paused(false)


func launch(index):
	if menu.loading:
		return
	if game and (game.car.driving or game.yard.defense.active or game.hp<=0):
		menu.hint="Resume and exit the truck with E." if game.car.driving else "Finish the raid before traveling."
		if game.hp<=0:
			menu.hint="Resume and press F9 to reload or restart."
		menu.queue_redraw()
		return
	tick.play()
	menu.selected=index
	cancelled=false
	menu.loading=true
	get_viewport().disable_3d=true
	menu.queue_redraw()
	get_tree().paused=true
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
	if not game:
		var scene = preload("res://main.tscn").instantiate()
		scene.process_mode=Node.PROCESS_MODE_PAUSABLE
		add_child(scene)
		game=scene.get_node("Game")
		guide.game=game
		guide.mail=mail
		mail.setup(game)
		menu.mail=mail
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var world = game.corridor
	var p = game.player
	var safe: Transform3D = p.transform
	var truck: Transform3D = game.car.transform
	var look: Vector3 = p.camera.rotation
	var previous := current
	var unlocked := false
	game.yard.select(-1)
	if index==0:
		game.spawn_car()
		p.position=Vector3(-3,.08,11)
		world.refresh(p.position)
	else:
		var id = IDS[index]
		if not id in game.progress.beacons:
			unlocked = true
			game.progress.beacons.append(id)
		if not world.travel(id):
			if unlocked:
				game.progress.beacons.erase(id)
			resume()
			game.notify("Route unavailable")
			return
		p.position=world.sectors.location(id,LANDINGS[index])+Vector3.UP*.5
	p.velocity=Vector3.ZERO
	p.rotation=Vector3.ZERO
	p.camera.rotation=Vector3(.03 if index==0 else .25 if index==5 else .11,0,0)
	current=index
	guide.track=0
	# Front-load the destination before spending time on the distant skyline.
	# Wall time is unreliable on a cold shader cache or a software renderer.
	var returning := false
	while loading_world(world) or (cancelled and not returning):
		if cancelled and not returning:
			returning = true
			if unlocked:
				game.progress.beacons.erase(IDS[index])
			p.transform = safe
			p.camera.rotation = look
			game.car.transform = truck
			current = previous
			menu.selected = previous
			menu.queue_redraw()
			world.refresh(p.position)
		var cutoff := Time.get_ticks_usec()+1650
		for step in 32:
			if world.sectors.jobs or world.sectors.building or world.sectors.pending:
				world.sectors._process(.016)
			elif world.cities.busy():
				world.cities._process(.016)
			else:
				break
			if Time.get_ticks_usec() >= cutoff:
				break
		await get_tree().process_frame
	resume()
	if returning:
		game.notify("Travel cancelled")
		return
	game.notify("E   Interact     •     B   Build     •     V   Start raid" if not index else menu.STOPS[index][1]+"    /    F1   Travel")


func loading_world(world) -> bool:
	return world.cities.busy() or not world.sectors.jobs.is_empty() or not world.sectors.building.is_empty() or world.sectors.pending != null
