class_name Front
extends Control

# What a first-time player needs around the yard: title, death and retry, wave prompts, supplies and settings.
# Built only for shared builds (feature tag "beta") or when LONESTAR_FRONT is set, so tests and films stay bare.
const SETTINGS := "user://settings.cfg"
const LEVELS := ["Low","Medium","High"]
const SUPPLIES := {"ammo":48,"food":2,"water":1}
const SLOW := 42.0
var game
var hosted_ui := false
var state := ""
var level := 2
var feel := 1.0
var cleared := 0
var fighting := false
var last_hp := 100
var pain := 0.0
var fall_tween: Tween
var settle := 0.0
var frames := 0
var tuned := false
var home: Transform3D
static var touch := false
var thumbs: Thumbs
var spots := []

static func wanted() -> bool:
	return OS.has_feature("beta") or OS.get_environment("LONESTAR_FRONT")!=""

func setup(session, hosted := false) -> void:
	game = session
	hosted_ui = hosted
	game.front = self
	name = "Front"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.layer = 30
	game.add_child(layer)
	layer.add_child(self)
	touch = OS.has_feature("mobile") or OS.get_environment("LONESTAR_TOUCH")!="" or (OS.has_feature("web") and OS.has_feature("owner_preview") and OS.has_feature("owner_web"))
	if touch:
		get_tree().quit_on_go_back = false
		thumbs = Thumbs.new()
		thumbs.setup(self)
		layer.add_child(thumbs)
	home = game.player.transform
	get_tree().auto_accept_quit = false
	# The practice target would stand in the open like a broken enemy.
	if is_instance_valid(game.dummy):
		game.targets.erase(game.dummy);game.dummy.collision_layer=0;game.dummy.hide()
	var saved := ConfigFile.new()
	if saved.load(SETTINGS)==OK:
		level = clampi(int(saved.get_value("video","level",2)),0,2)
		feel = clampf(float(saved.get_value("input","feel",1.0)),.2,4)
		tuned = true
	elif Picture.simple():
		level = 1
	elif RenderingServer.get_video_adapter_type()!=RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		level = 0
	Picture.ambient = game.get_parent().lighting.env.ambient_light_energy
	apply()
	bind_picture_view()
	if not hosted_ui:show_state("title")

func show_state(next: String) -> void:
	if state!=next:
		spots.clear()
	state = next
	get_tree().paused = not next.is_empty() and next!="falling"
	queue_redraw()

func apply() -> void:
	Picture.apply(game,level)
	GameSettings.grade_exterior(game)

# The quality choice stays as it was; only the simple renderer's 3D target
# needs refitting when the viewport changes. A Front owns one connection.
func bind_picture_view() -> void:
	if not Picture.simple():
		return
	var view := get_viewport()
	if not view.size_changed.is_connected(resize_picture):
		view.size_changed.connect(resize_picture)
	resize_picture()

func resize_picture() -> void:
	if Picture.simple():
		Picture.fit_simple_scale(get_viewport(),level)

func store() -> void:
	tuned = true
	var saved := ConfigFile.new()
	# Preserve the stock GameSettings option section in the shared config file.
	if FileAccess.file_exists(SETTINGS) and saved.load(SETTINGS)!=OK:
		push_warning("Settings could not be read; preserving existing file")
		return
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
		# Touch modal buttons own only their drawn hit targets. Desktop keeps click-anywhere.
		code = KEY_NONE if touch and not state.is_empty() else KEY_ENTER
		for spot in spots:
			if spot.rect.has_point(event.position):
				code = spot.key
	if code==KEY_F11:
		var full := get_window().mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]
		get_window().mode = Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN
		return true
	if state.is_empty():
		# The standalone yard keeps its original restriction; the hosted campaign has the actual world Atlas.
		return (code==KEY_N and not hosted_ui) or (code==KEY_G and not get_tree().paused)
	match code:
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
			if state=="dead":
				if not retry():
					return true
			if state=="credits":
				show_state("credits" if FrontWords.turn() else "title")
			elif state!="falling":
				var fresh := state=="title"
				show_state("")
				if fresh:
					game.director.begin()
		KEY_C:
			if state=="title" and saved_game() and game.saves.load_game():
				cleared = game.yard.defense.completed
				last_hp = game.hp
				show_state("")
		KEY_K:
			if state=="title":
				show_state("credits")
		KEY_Q:
			if state not in ["falling","credits"]:
				leave()
	return true

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and not hosted_ui:
		leave()
	elif thumbs and what==NOTIFICATION_WM_GO_BACK_REQUEST:
		thumbs.key(KEY_ESCAPE)
	elif thumbs and what==NOTIFICATION_APPLICATION_PAUSED and state.is_empty() and not get_tree().paused:
		game.player.set_paused(true)


# Windows builds corrupt the heap while tearing down leaked renderer objects (exit 0xC0000374).
# Saves and settings are already on disk, so end the process before that teardown. Remove once the leak is fixed.
func leave() -> void:
	if hosted_ui:
		game.get_parent().get_parent().shutdown()
		return
	if OS.get_name()=="Windows" and OS.has_feature("template"):
		OS.kill(OS.get_process_id())
	get_tree().quit()


# Pause page keys, from the keyboard or a click on the page.
func command(event: InputEvent) -> bool:
	if not (event is InputEventKey and event.pressed) or game.hud.screen.current()!="pause":
		return false
	match event.physical_keycode if event.physical_keycode else event.keycode:
		KEY_Q: leave()
		KEY_F5,KEY_F9,KEY_B,KEY_M,KEY_F:
			if not touch:
				return false
			game.player.set_paused(false)
			return false
		KEY_G:
			level = (level+1)%LEVELS.size()
			apply()
		KEY_LEFT,KEY_MINUS: feel = maxf(.2,feel-.1)
		KEY_RIGHT,KEY_EQUAL: feel = minf(4,feel+.1)
		_: return false
	store()
	return true

func rows() -> Array:
	if touch:
		return [["Graphics",LEVELS[level]],["Look speed","%.1f" % feel],["Move","Left thumb"],["Sprint","Push the stick far up"],["Look","Drag on the right"],["Fire","Hold to repeat, drag to steer"],["Aim","Tap on, tap off"]]
	return [["Graphics",LEVELS[level]],["Mouse speed","%.1f" % feel],["Move","W A S D"],["Sprint / Jump","Shift / Space"],["Crouch","C / Ctrl"],["Fire / Aim","LMB / RMB"],
		["Reload","R"],["Interact","E"],["Field Pad","Tab"],["Eat","H"],["Build","B"],["Yard map","M"],["Headlamp","F"],["Save / Load","F5 / F9"],["Full screen","F11"]]

func saved_game() -> bool:
	return FileAccess.file_exists(game.saves.slot)

func hint() -> String:
	var defense = game.yard.defense
	if touch and not defense.active:
		return ""
	if defense.active:
		return "Hostiles %d" % defense.attackers.size()
	return ("V) Ring the bell\n" if game.director.ready_to_ring() else "")+"Tab) Field Pad\nEsc) Menu"


# The same wave again from the turntable, with what was built and carried still in place.
func retry() -> bool:
	# The admitted Day1 original prologue owns an exact pre-wave save.
	# Restore it instead of preserving each failed attempt's kill XP/ammo.
	if game.watch!=null and game.watch.early_prologue_in_progress():
		return game.watch.retry_early_prologue()
	var defense = game.yard.defense
	for enemy in defense.attackers:
		if is_instance_valid(enemy):
			game.targets.erase(enemy)
			enemy.queue_free()
	defense.attackers.clear()
	defense.active = false
	# A panel left open at the moment of death would swallow every key afterwards.
	game.car.bay.screen = ""
	game.plots.desk.screen = ""
	game.pad.tab = -1
	game.armory.active = false
	game.yard.select(-1)
	if game.modal:
		game.ticket.close()
	fighting = false
	game.director.again()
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
	return true


# Called only after Watch's ordinary exact checkpoint restore succeeded.
# Preserve its restored position, yaw and pitch, removing only death presentation.
func finish_early_prologue_retry() -> void:
	if fall_tween and fall_tween.is_valid():
		fall_tween.kill()
	fall_tween = null
	fighting = false
	cleared = game.yard.defense.completed
	last_hp = game.hp
	pain = 0.0
	game.player.camera.rotation.z = 0.
	show_state("")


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
		var got: Dictionary = game.bag.take(SUPPLIES)
		game.saves.checkpoint()
		var save_notice := ""
		if game.saves.owed:
			save_notice = "   ·   Get out to save" if game.car.driving else "   ·   Save delayed"
		game.notify("Wave %d clear   ·   %s" % [defense.completed,("   ".join(got.keys().map(func(id): return "+%d %s" % [got[id],PadPages.label(id)])) if got else "Bag full")+GunShelf.wave_news(game,true)+save_notice])
		if defense.completed==defense.waves.size():
			get_tree().create_timer(3,false).timeout.connect(show_state.bind("won"))
	# Nobody should be stranded with an empty gun halfway through a wave.
	if defense.active and game.rounds==0 and game.bag.count("ammo")==0 and game.bag.exchange({"ammo":12}):
		game.notify("Last cells   ·   +12 Ammo")
	game.saves.settle()
	fighting = defense.active
	cleared = defense.completed


func fall() -> void:
	show_state("falling")
	fall_tween = create_tween().set_parallel().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall_tween.tween_property(game.player.camera,"rotation:z",.9,.7)
	fall_tween.tween_property(game.player.camera,"rotation:x",.25,.7)
	fall_tween.chain().tween_callback(show_state.bind("dead"))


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
	frames += int(settle>=2)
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
		Picture.rim(self,pain)
	spots.clear()
	if state in ["","falling"]:
		return
	var unit := clampf(size.y/720,.8,3)
	draw_rect(Rect2(Vector2.ZERO,size),Color("1a0502c8") if state=="dead" else Color("0f0a03a8"))
	var lines: Array = FrontWords.lines(self)
	unit = minf(unit,size.y/(lines.size()*30+130))
	var big := roundi(44*unit)
	var text := roundi(20*unit)
	var left := roundf(size.x*.12)
	var y := roundf(size.y*.5-(lines.size()*30+40)*unit*.5)
	HudArt.write(self,Vector2(left,y),FrontWords.HEADS[state],big)
	HudArt.line(self,Rect2(left,y+16*unit,minf(620*unit,size.x*.76),2*unit))
	y += 56*unit
	for line: String in lines:
		var choice := line.find(") ")==1 or line.begins_with("Enter)")
		if choice and touch:
			var box := Rect2(left,y-26*unit,minf(300*unit,size.x-left-14.) if state=="dead" else 300*unit,maxf(44.,44*unit) if state=="dead" else 44*unit)
			HudArt.line(self,Rect2(box.position,Vector2(box.size.x,2)))
			HudArt.line(self,Rect2(box.position+Vector2(0,box.size.y),Vector2(box.size.x,2)))
			spots.append({"rect":box if state=="dead" else box.grow(5*unit),"key":OS.find_keycode_from_string(line.get_slice(")",0))})
		HudArt.write(self,Vector2(left+(12*unit if choice and touch else 0.0),roundf(y+(3*unit if choice and touch else 0.0))),Thumbs.plain(line),text)
		y += (58 if choice and touch else 30)*unit
