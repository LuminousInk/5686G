extends Node

const OwnerYard = preload("res://private_preview/owner_derived_yard.gd")
const Landscape = preload("res://private_preview/owner_landscape_resources.gd")
const OwnerWrist = preload("res://private_preview/handcraft_wrist_pack.gd")
const OWNER_WRIST_REFUSAL := "The exact original owner wrist could not verify. No fallback world was started."
const OWNER_PROFILE_REFUSAL := "Owner yard or landscape could not verify. The earlier map was not loaded."
const GRAPHICS_REFUSAL := "Graphics setup couldn't finish. Your checkpoint is unchanged."
const LANDINGS := [[-3,.08,11],[-53,0,-52],[54.5,0,-16],[-43,0,28],[-5,0,43],[90,0,-1]]
const IDS := ["","capitol","mission","river_walk","stockyards","dealey"]
var menu := preload("res://beta/desk.gd").new()
var game
var mail := preload("res://beta/dispatch.gd").new()
var guide := preload("res://beta/compass.gd").new()
var wind
var engine
var tick
var current := 0
@export var beta_demo_mode := true
var check
var closing := false
var auto_quit := true
var transit := preload("res://beta/transit.gd").new()
var class_picker := preload("res://beta/class_picker.gd").new()
var pending_class := ""
var continuing := false
var startup
var owner_landscape_world := false


static func first_watch_enabled() -> bool:
	return OS.has_feature("owner_first_watch") or OS.get_environment("LONESTAR_FIRST_WATCH")=="1"


func owner_yard_requested() -> bool:
	return OwnerYard.requested() or Landscape.requested()


func owner_profile_requested() -> bool:
	return owner_yard_requested() or OwnerWrist.requested()


func owner_profile_ready() -> bool:
	if not owner_profile_requested():
		return true
	# Full requested landscape is not a substitute for the original full
	# long-yard freight cohort. An owner request cannot fall into stock.
	if startup==null:
		return false
	if OwnerWrist.requested() and not OwnerWrist.mount():
		return false
	if not owner_yard_requested():
		return true
	if not OwnerYard.requested() or not OwnerYard.ready():
		return false
	return not Landscape.requested() or Landscape.validate()


func owner_profile_refusal() -> String:
	if OwnerWrist.requested() and (not OwnerWrist.loaded or startup==null):
		return OWNER_WRIST_REFUSAL
	return OWNER_PROFILE_REFUSAL


func _ready():
	# Explicit owner-private regional cache: verify before title, game or save startup.
	if bool(ProjectSettings.get_setting("application/config/owner_private_metroplex_forecourts_cache", false)):
		var helper_path := "res://world/owner_regional_cache_uid.gd"
		if not FileAccess.file_exists(helper_path) or FileAccess.get_sha256(helper_path) != "e93bcc575fb73c38ef4b6192466c004e2e2580af9f786545a79aaec6b9646b41":
			push_error("OWNER_REGION_STARTUP_HOLD exact private cache helper absent or changed")
			get_tree().quit(2)
			return
		var helper = load(helper_path)
		if not helper is GDScript:
			push_error("OWNER_REGION_STARTUP_HOLD private cache helper invalid")
			get_tree().quit(2)
			return
		var exact_cache: Dictionary = helper.prepare()
		if not bool(exact_cache.get("enabled", false)) or not bool(exact_cache.get("ready", false)):
			push_error("OWNER_REGION_STARTUP_HOLD exact private cache verification failed")
			get_tree().quit(2)
			return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer=110
	add_child(layer)
	layer.add_child(guide)
	guide.hide()
	layer.add_child(menu)
	layer.add_child(class_picker)
	class_picker.setup()
	class_picker.chosen.connect(choose_class)
	add_child(mail)
	mail.add_child(mail.chime)
	layer.add_child(mail.ledger)
	mail.ledger.mail=mail
	menu.picked.connect(request_destination)
	menu.back.connect(resume)
	menu.resumed.connect(func():
		continuing = true
		launch(0))
	menu.quit_requested.connect(shutdown)
	if menu.LOADING.touch_loading():
		get_tree().quit_on_go_back = false
	auto_quit = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(shutdown)
	tick = voice("click",false)
	menu.sound.connect(tick.play.bind(0.0))
	wind = voice("wind",true)
	engine = voice("engine",true)
	engine.volume_db = -80
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var args := OS.get_cmdline_user_args()
	# The existing beta smoke remains the legacy route unless First Watch is explicitly selected.
	if first_watch_enabled() and beta_demo_mode and not "--beta-smoke" in args and not "--beta-capture" in args:
		startup = preload("res://first_watch/play/startup.gd").new()
		Input.emulate_mouse_from_touch = false
		startup.attach(self,layer)
	if "--beta-smoke" in args or "--beta-capture" in args:
		check=preload("res://beta/check.gd").new()
		check.run.call_deferred(self,"--beta-capture" in args)
	elif not beta_demo_mode:
		launch.call_deferred(0)


# Android Back is Escape on the title and travel desk. Front takes over in play.
func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and not is_instance_valid(game):
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = true
		get_viewport().push_input(event)


func voice(id, loop):
	var node := AudioStreamPlayer.new()
	add_child(node)
	var stream: AudioStreamWAV = preload("res://beta/media.gd").sound(id)
	if loop:
		preload("res://beta/ambience_loop.gd").configure(stream)
	node.stream = stream
	if loop:
		node.play()
	return node


func _process(delta):
	if not game or (startup and startup.title.visible):
		return
	# First Watch owns its narrative canvas; retain the legacy news/desk behavior otherwise.
	var watching: bool = game.watch!=null
	menu.visible = menu.opened or menu.loading if watching else not game.news.reading()
	if watching:
		guide.hide()
	var story: bool = not watching and game.director.acting and not game.story.has("raid_640")
	if menu.in_story!=story:
		menu.in_story = story
		menu.queue_redraw()
	var driving: bool = game.car.driving and not get_tree().paused
	engine.volume_db = move_toward(engine.volume_db,-3 if driving else -80,delta*130)
	engine.pitch_scale = clampf(.85+game.car.linear_velocity.length()*.038,.85,2.2)
	wind.volume_db = -12 if watching else (-8 if menu.opened else 0)


func shutdown() -> void:
	if closing:
		return
	closing = true
	set_process_input(false)
	get_tree().paused = true
	# Release looping playback while the mixer is still consuming commands.
	for type in ["AudioStreamPlayer","AudioStreamPlayer3D","AudioStreamPlayer2D"]:
		for source in find_children("*",type,true,false):
			source.stop()
			source.stream = null
	await get_tree().create_timer(.18,true,false,true).timeout
	get_tree().quit()


func _exit_tree() -> void:
	if OwnerYard.requested():
		OwnerYard.release_world()
	if Landscape.requested():
		if owner_landscape_world:
			YardFar.paint = null
			BuildSite.coats.clear()
			BuildSite.plans.clear()
			PlotGround.plans.clear()
		Landscape.release()
	get_tree().auto_accept_quit = auto_quit


func toggle_sound() -> void:
	menu.muted = not AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0,menu.muted)
	menu.queue_redraw()
	if startup:
		startup.title.queue_redraw()


func _input(event):
	if class_picker.handle(event):
		get_viewport().set_input_as_handled()
		return
	var key = event.keycode if event is InputEventKey and event.pressed and not event.echo else 0
	if key==KEY_F11 or key==KEY_F4:
		get_viewport().set_input_as_handled()
		if key==KEY_F11:
			var full := DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			toggle_sound()
		return
	if startup and startup.title.visible:
		get_viewport().set_input_as_handled()
		startup.title.handle(startup.title.logical_event(event))
		return
	if menu.opened:
		get_viewport().set_input_as_handled()
		menu.handle(event)
		return
	# Touch ownership stays with Thumbs after the game exists; it forwards Watch-owned overlays once.
	var watch_touch: bool = is_instance_valid(game) and game.watch and game.front and is_instance_valid(game.front.thumbs) and (event is InputEventScreenTouch or event is InputEventScreenDrag)
	if watch_touch:
		return
	if is_instance_valid(game) and game.watch and game.watch.handle(event):
		get_viewport().set_input_as_handled()
		return
	# Authored story pages own their input; travel/pause must not eat the continue tap.
	if is_instance_valid(game) and game.news.reading():
		if game.news.take(event):
			get_viewport().set_input_as_handled()
		return
	if mail.mail_open:
		get_viewport().set_input_as_handled()
		if key in [KEY_LEFT,KEY_RIGHT]:
			mail.ledger.show_file(mail.ledger.page+(-1 if key==KEY_LEFT else 1))
			tick.play()
		elif key in [KEY_ESCAPE,KEY_E,KEY_ENTER,KEY_F3]:
			mail.close_mail()
		return
	if not game or (game.shell and game.shell.opened()) or (game.front and not game.front.state.is_empty()) or game.modal or game.overview.visible or game.corridor.atlas.visible or game.car.bay.screen or game.pad.tab>=0 or game.armory.active or LimboConsole.is_open():
		return
	if key==KEY_F3 and not game.car.driving and game.hp>0:
		get_viewport().set_input_as_handled()
		mail.ledger.show_file(mail.ledger.page)
		return
	if key==KEY_E and mail.read_mail():
		get_viewport().set_input_as_handled()
		return
	if not beta_demo_mode and key in [KEY_F1,KEY_ESCAPE]:
		return
	if key==KEY_F1 or (key==KEY_ESCAPE and game.yard.selected<0):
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
	menu.show()
	menu.selected=current
	guide.hide()
	menu.opened=true
	get_viewport().disable_3d=true
	menu.hint="" if Front.touch else "WASD  Move    E  Use    R  Reload    H  Eat    B  Build    N  Atlas"
	menu.queue_redraw()


func resume():
	if startup and not menu.running and not menu.loading:
		startup.home()
		return
	if not game or (not menu.running and not menu.loading):
		return
	guide.visible = not game.watch
	menu.visible = not game.watch
	menu.opened=false
	get_viewport().disable_3d=false
	menu.loading=false
	menu.running=true
	menu.queue_redraw()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	game.player.set_paused(false)


func request_destination(index: int) -> void:
	if startup:
		launch(index)
		return
	if index==0 and not menu.running and not menu.loading and check==null and (OS.has_feature("owner_story_start") or OS.get_environment("LONESTAR_OWNER_STORY_START")=="1"):
		pending_class = ""
		class_picker.open()
		return
	launch(index)


func choose_class(id: String) -> void:
	if id not in class_picker.IDS:
		return
	pending_class = id
	launch(0)


func launch(index):
	if owner_profile_requested() and not owner_profile_ready():
		if startup:
			if not startup.aborted(owner_profile_refusal()):
				startup.home(owner_profile_refusal())
		else:
			menu.hint = owner_profile_refusal()
			menu.queue_redraw()
		return
	# Preserve the existing free-travel demo and all subsequent travel. Start the authored campaign only once, upon a fresh Boneyard arrival.
	var first_watch_pending: bool = startup!=null and not startup.pending.is_empty()
	var opening: bool = startup==null and index==0 and not continuing and not menu.running and check==null and (not is_instance_valid(game) or game.story.order.is_empty())
	if menu.loading:
		return
	if game and (game.car.driving or game.yard.defense.active or game.hp<=0):
		menu.hint=("Resume, then tap EXIT to leave the truck." if Front.touch else "Resume and exit the truck with E.") if game.car.driving else "Finish the raid before traveling."
		if game.hp<=0:
			menu.hint="Resume to reload or restart." if Front.touch else "Resume and press F9 to reload or restart."
		menu.queue_redraw()
		return
	if startup:
		startup.begin()
	tick.play()
	menu.selected=index
	menu.begin_travel()
	get_viewport().disable_3d=true
	menu.queue_redraw()
	get_tree().paused=true
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
	await get_tree().process_frame
	if menu.cancelled:
		halt("Travel cancelled")
		return
	if not game:
		var scene = load("res://main.tscn").instantiate()
		scene.set_meta("campaign_opening",opening or (continuing and not first_watch_pending))
		scene.process_mode=Node.PROCESS_MODE_PAUSABLE
		add_child(scene)
		owner_landscape_world = Landscape.requested()
		var session = scene.get_node_or_null("Game")
		var rig = scene.get("lighting")
		var hybrid = rig.get("hybrid") if is_instance_valid(rig) else null
		# This refusal precedes wrist/owner-role checks. A failed graphics
		# shell must never become the visible game or bind a checkpoint.
		if session==null or not is_instance_valid(rig) or not is_instance_valid(hybrid) or not bool(hybrid.get("compat_ready")):
			var failure: String = OWNER_PROFILE_REFUSAL if owner_yard_requested() else GRAPHICS_REFUSAL
			var regional_refusal: String = str(scene.get_meta("owner_regional_data_refusal",""))
			if not regional_refusal.is_empty():
				failure=regional_refusal
			if startup:
				startup.exit_to_title(failure)
			else:
				scene.queue_free()
				get_tree().paused=false
				get_viewport().disable_3d=false
				halt(failure)
			return
		if owner_profile_requested():
			var wrist_live: bool = OwnerWrist.live(session)
			if not owner_profile_ready() or not wrist_live:
				# Preserve the original explicit owner admissions and refusal.
				startup.exit_to_title(OWNER_WRIST_REFUSAL if OwnerWrist.requested() and not wrist_live else owner_profile_refusal())
				return
		scene.lighting.exposure.auto_exposure_min_exposure_value=3.65
		scene.lighting.exposure.auto_exposure_scale=.87
		game=session
		guide.game=game
		guide.mail=mail
		mail.setup(game)
		menu.mail=mail
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if not menu.running:
		game.get_parent().set_meta("campaign_opening",opening or (continuing and not first_watch_pending))
	var world = game.corridor
	var reason: String = await transit.run(self,index)
	if reason:
		halt(reason)
		return
	var p = game.player
	game.yard.select(-1)
	if index==0:
		game.spawn_car()
		p.position=Vector3(-1,.08,11) if opening else Vector3(-3,.08,11)
		world.refresh(p.position)
	else:
		var id = IDS[index]
		if not id in game.progress.beacons:
			game.progress.beacons.append(id)
		if not world.travel(id):
			resume()
			game.notify("Route unavailable")
			return
		p.position=world.sectors.location(id,LANDINGS[index])+Vector3.UP*.5
	p.velocity=Vector3.ZERO
	p.rotation=Vector3.ZERO
	p.camera.rotation=Vector3(.03 if index==0 else .25 if index==5 else .11,0,0)
	current=index
	guide.track=0
	# The sandbox practice raider is not part of the authored convoy attack.
	if opening and is_instance_valid(game.dummy):
		game.targets.erase(game.dummy)
		game.dummy.collision_layer=0
		game.dummy.queue_free()
		game.dummy=null
	if opening and pending_class in class_picker.IDS and not preload("res://beta/class_starter.gd").commit(game,pending_class):
		halt("Class supplies unavailable")
		return
	if owner_profile_requested():
		var wrist_live: bool = OwnerWrist.live(game)
		if not owner_profile_ready() or (owner_yard_requested() and game.plots.plan.get("yard_layout")!="claude_long") or not wrist_live:
			startup.exit_to_title(OWNER_WRIST_REFUSAL if OwnerWrist.requested() and not wrist_live else owner_profile_refusal())
			return
	if startup and startup.arrive():
		continuing = false
		pending_class = ""
		return
	resume()
	if opening:
		pending_class = ""
		game.director.begin()
	elif continuing:
		continuing = false
		game.notify(menu.front_page.welcome(game))
	else:
		var place: String = menu.STOPS[index][1]
		if Front.touch:
			game.notify(place)
		else:
			game.notify("E   Interact     •     B   Build     •     V   Start raid" if not index else place+"    /    F1   Travel")


func halt(reason: String):
	continuing = false
	pending_class = ""
	menu.loading=false
	menu.returning=false
	if startup and startup.aborted(reason):
		return
	if menu.running:
		resume()
		game.notify(reason)
	else:
		menu.hint=reason
		menu.queue_redraw()


func loading_world(world) -> bool:
	return transit.busy(world)
