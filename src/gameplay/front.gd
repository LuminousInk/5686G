class_name Front
extends Control

# What a first-time player needs around the yard: title, death and retry, wave prompts, supplies and settings.
# Built only for shared builds (feature tag "beta") or when LONESTAR_FRONT is set, so tests and films stay bare.
const SETTINGS := "user://settings.cfg"
const LEVELS := ["Low","Medium","High"]
const SUPPLIES := {"ammo":48,"food":2,"water":1}
const SLOW := 42.0
var game
var state := ""
var level := 2
var feel := 1.0
var cleared := 0
var fighting := false
var last_hp := 100
var pain := 0.0
var settle := 0.0
var frames := 0
var tuned := false
var home: Transform3D
var ambient := -1.0


static func wanted() -> bool:
	return OS.has_feature("beta") or OS.get_environment("LONESTAR_FRONT")!=""


func setup(session) -> void:
	game = session
	game.front = self
	name = "Front"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.layer = 30
	game.add_child(layer)
	layer.add_child(self)
	home = game.player.transform
	get_tree().auto_accept_quit = false
	# The practice target would stand in the open like a broken enemy.
	game.targets.erase(game.dummy)
	game.dummy.collision_layer = 0
	game.dummy.hide()
	var saved := ConfigFile.new()
	if saved.load(SETTINGS)==OK:
		level = clampi(int(saved.get_value("video","level",2)),0,2)
		feel = clampf(float(saved.get_value("input","feel",1.0)),.2,4)
		tuned = true
	elif RenderingServer.get_video_adapter_type()!=RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		level = 0
	ambient = game.get_parent().lighting.env.ambient_light_energy
	apply()
	show_state("title")


func show_state(next: String) -> void:
	state = next
	get_tree().paused = not next.is_empty() and next!="falling"
	queue_redraw()


func apply() -> void:
	var env: Environment = game.get_parent().lighting.env
	env.volumetric_fog_enabled = level==2
	env.ssr_enabled = level==2
	env.ssao_enabled = level>=1
	env.sdfgi_enabled = level>=1
	# Without bounced light the open sky would flood every shadow and the held weapon with blue.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if level>=1 else Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9ae90")
	if level==0:
		env.ambient_light_energy = .32
	elif ambient>=0:
		env.ambient_light_energy = ambient
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if level>=1 else Environment.REFLECTION_SOURCE_DISABLED
	var view := get_viewport()
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if level<2 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = [.67,.8,1.0][level]
	RenderingServer.directional_shadow_atlas_set_size([1024,2048,2048][level],true)


func store() -> void:
	tuned = true
	var saved := ConfigFile.new()
	saved.set_value("video","level",level)
	saved.set_value("input","feel",feel)
	saved.save(SETTINGS)


# Raw input first. Returns true when the front owns the event.
func take(event: InputEvent) -> bool:
	var code := 0
	if event is InputEventKey and event.pressed and not event.echo:
		code = event.physical_keycode
	elif event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_A:
		code = KEY_ENTER
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		code = KEY_ENTER
	if code==KEY_F11:
		var full := get_window().mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]
		get_window().mode = Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN
		return true
	if state.is_empty():
		# The road beyond the yard and the lighting inspector are not part of this build.
		return code==KEY_N or (code==KEY_G and not get_tree().paused)
	match code:
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
			if state=="dead":
				retry()
			if state!="falling":
				show_state("")
		KEY_C:
			if state=="title" and saved_game() and game.saves.load_game():
				cleared = game.yard.defense.completed
				last_hp = game.hp
				show_state("")
		KEY_Q:
			if state!="falling":
				leave()
	return true


func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		leave()


# Windows builds corrupt the heap while tearing down leaked renderer objects (exit 0xC0000374).
# Saves and settings are already on disk, so end the process before that teardown. Remove once the leak is fixed.
func leave() -> void:
	if OS.get_name()=="Windows" and OS.has_feature("template"):
		OS.kill(OS.get_process_id())
	get_tree().quit()


# Pause page keys, from the keyboard or a click on the page.
func command(event: InputEvent) -> bool:
	if not (event is InputEventKey and event.pressed) or game.hud.screen.current()!="pause":
		return false
	match event.physical_keycode if event.physical_keycode else event.keycode:
		KEY_Q: leave()
		KEY_G:
			level = (level+1)%LEVELS.size()
			apply()
		KEY_LEFT,KEY_MINUS: feel = maxf(.2,feel-.1)
		KEY_RIGHT,KEY_EQUAL: feel = minf(4,feel+.1)
		_: return false
	store()
	return true


func rows() -> Array:
	return [["Graphics",LEVELS[level]],["Mouse speed","%.1f" % feel],["Move","W A S D"],["Sprint / Jump","Shift / Space"],["Fire / Aim","LMB / RMB"],
		["Reload","R"],["Interact","E"],["Field Pad","Tab"],["Eat","H"],["Build","B"],["Yard map","M"],["Headlamp","F"],["Save / Load","F5 / F9"],["Full screen","F11"]]


func saved_game() -> bool:
	return FileAccess.file_exists(game.saves.slot)


func hint() -> String:
	var defense = game.yard.defense
	if defense.active:
		return "Wave %d\nHostiles %d" % [defense.completed+1,defense.attackers.size()]
	if defense.completed<defense.waves.size():
		return "V) Start wave %d\nTab) Field Pad\nEsc) Menu" % (defense.completed+1)
	return "Esc) Menu"


# The same wave again from the turntable, with what was built and carried still in place.
func retry() -> void:
	var defense = game.yard.defense
	for enemy in defense.attackers:
		if is_instance_valid(enemy):
			game.targets.erase(enemy)
			enemy.queue_free()
	defense.attackers.clear()
	defense.active = false
	fighting = false
	game.hp = game.progress.max_hp()
	game.ap = 100
	last_hp = game.hp
	var short: int = 24-game.bag.count("ammo")
	if short>0:
		game.bag.exchange({"ammo":short})
	game.player.transform = home
	game.player.velocity = Vector3.ZERO
	game.player.camera.rotation = Vector3.ZERO
	game.ttl = 0


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	var defense = game.yard.defense
	if game.hp<last_hp:
		pain = minf(1,pain+.55)
	last_hp = game.hp
	if game.hp==0 and state.is_empty():
		fall()
	if fighting and not defense.active and defense.completed==cleared+1:
		var got: bool = game.bag.exchange(SUPPLIES)
		game.notify("Wave %d clear   ·   %s" % [defense.completed,"+48 Ammo   +2 Food   +1 Water" if got else "Bag full"])
		game.saves.save_game()
		if defense.completed==defense.waves.size():
			get_tree().create_timer(3,false).timeout.connect(show_state.bind("won"))
	# Nobody should be stranded with an empty gun halfway through a wave.
	if defense.active and game.rounds==0 and game.bag.count("ammo")==0 and game.bag.exchange({"ammo":12}):
		game.notify("Last cells   ·   +12 Ammo")
	fighting = defense.active
	cleared = defense.completed


func fall() -> void:
	show_state("falling")
	var drop := create_tween().set_parallel().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	drop.tween_property(game.player.camera,"rotation:z",.9,.7)
	drop.tween_property(game.player.camera,"rotation:x",.25,.7)
	drop.chain().tween_callback(show_state.bind("dead"))


func _process(delta: float) -> void:
	if pain>0 and not get_tree().paused:
		pain = maxf(0,pain-delta*1.4)
		queue_redraw()
	tune(delta)


# Judge the first seconds of real play once per level, and step down when they stutter.
func tune(delta: float) -> void:
	if tuned or get_tree().paused or level==0:
		return
	settle += delta
	if settle<2:
		return
	frames += 1
	if settle>=6:
		if frames/(settle-2)<SLOW:
			level -= 1
			apply()
			game.notify("Graphics set to %s   ·   Esc) Menu to change" % LEVELS[level])
		else:
			store()
		settle = 0
		frames = 0


func _draw() -> void:
	if pain>0:
		# Four smooth edges that meet on the diagonals.
		var rim := size.y*.2
		var outer := [Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)]
		var inner := [Vector2(rim,rim),Vector2(size.x-rim,rim),size-Vector2(rim,rim),Vector2(rim,size.y-rim)]
		var red := Color(.55,.03,.01,pain*.5)
		var clear := Color(.55,.03,.01,0)
		for i in 4:
			var j := (i+1)%4
			draw_polygon(PackedVector2Array([outer[i],outer[j],inner[j],inner[i]]),PackedColorArray([red,red,clear,clear]))
	if state in ["","falling"]:
		return
	var unit := clampf(size.y/720,.8,3)
	draw_rect(Rect2(Vector2.ZERO,size),Color("1a0502c8") if state=="dead" else Color("0f0a03a8"))
	var heads := {"title":"FALLOUT: LONE STAR","dead":"YOU DIED","won":"THE YARD HOLDS"}
	var lines := []
	match state:
		"title":
			lines = ["Fan-made beta. Hold the rail yard for five waves.","",
				"WASD  Move      Mouse  Look      Shift  Sprint","Left click  Fire      Right click  Aim      R  Reload","V  Start a wave      E  Interact      Tab  Field Pad","",
				"Enter) Start"]
			if saved_game():
				lines.append("C) Continue")
		"dead": lines = ["Wave %d got through." % (game.yard.defense.completed+1),"","Enter) Try again"]
		"won": lines = ["That is the end of the beta. Thanks for playing.","","Enter) Stay in the yard"]
	lines.append("Q) Quit")
	var big := roundi(44*unit)
	var text := roundi(20*unit)
	var left := roundf(size.x*.12)
	var y := roundf(size.y*.5-(lines.size()*30+40)*unit*.5)
	HudArt.write(self,Vector2(left,y),heads[state],big)
	HudArt.line(self,Rect2(left,y+16*unit,minf(620*unit,size.x*.76),2*unit))
	y += 56*unit
	for line in lines:
		HudArt.write(self,Vector2(left,roundf(y)),line,text)
		y += 30*unit
