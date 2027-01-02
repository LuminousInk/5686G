class_name Thumbs
extends Control

# Touch play for the shared phone build. Every button ends in the same input route as the keyboard.
const REPEAT := 14
const Layout = preload("res://gameplay/thumbs_portrait_layout.gd")
var game
var front
var route
var axis := Vector2.ZERO
var sprint := false
var aim := false
var fire := false
var gestures := preload("res://gameplay/thumb_gestures.gd").new()
var stick := -1
var gaze := -1
var root := Vector2.ZERO
var held := {}
var decisions := preload("res://gameplay/thumb_decisions.gd").new()
var pads := []
var mode := ""
var inventory_id := 0
var walk_focus := ""
var suspension_committed := false
static var keys: RegEx


func setup(owner_front) -> void:
	front = owner_front
	game = front.game
	name = "Thumbs"
	process_mode = Node.PROCESS_MODE_ALWAYS
	# PlayerInput samples held vehicle actions at the default priority.
	# Retire quick taps only after that poll.
	process_physics_priority = 1
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.emulate_mouse_from_touch = false
	resized.connect(func():
		if not mode.is_empty():release())
	for child in game.player.get_children():
		if child.has_method("pull_trigger"):
			route = child


func travel_desk_open() -> bool:
	# The host can own the title or travel desk before Watch exists, and
	# throughout stock play. A canceled load can leave this node alive.
	if not front.hosted_ui:
		return false
	var host = game.get_parent().get_parent()
	return host.menu.opened or (host.startup and host.startup.title.visible)


func current() -> String:
	if travel_desk_open():
		return "travel_desk"
	if game.watch and game.watch.busy():
		return "first_watch"
	if front.state:
		return "front"
	if game.news.reading():
		return "page"
	if game.corridor.atlas.visible:
		return "atlas"
	if game.overview.visible:
		return "map"
	var page: String = game.hud.screen.current()
	if page:
		return page
	if game.car.driving:
		return "drive"
	return "build" if game.yard.selected>=0 else "walk"


func release() -> void:
	mode = current()
	inventory_id = game.bag.get_instance_id()
	axis = Vector2.ZERO
	sprint = false
	aim = false
	fire = false
	stick = -1
	gaze = -1
	if held.values().has("bar"):
		game.yard.bar.cancel()
	held.clear()
	gestures.reset()
	decisions.reset()
	game.yard.hand.pull = false
	game.armory.aiming = false


func sync_context() -> void:
	# Loading replaces the inventory even when both saves are on foot
	# with the same gun. No old finger should act on that new session.
	if current()!=mode or game.bag.get_instance_id()!=inventory_id:
		release()


func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_RESUMED:
		suspension_committed = false
	elif game and what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		release()
		if what==NOTIFICATION_APPLICATION_PAUSED and not suspension_committed and mode not in ["front","travel_desk"]:
			suspension_committed = game.saves.put_away()


func _process(_delta: float) -> void:
	sync_context()
	lay()
	decisions.validate(self)
	queue_redraw()


func _physics_process(_delta: float) -> void:
	sync_context()
	gestures.tick(self)


# Thumbs are coarse. A shot that would pass within a few degrees of a visible hostile is brought onto it.
func settle_aim() -> void:
	if game.targets.has(game.aim(40)):
		return
	var eye: Camera3D = game.player.camera
	var best := deg_to_rad(4.5 if aim else 3.2)
	var turn := Vector2.ZERO
	for body in game.targets:
		if not is_instance_valid(body) or not body.visible or body==game.dummy:
			continue
		var chest: Vector3 = body.global_position+Vector3.UP*1.1
		var way: Vector3 = eye.global_transform.affine_inverse()*chest
		if way.z>=0 or way.length()>40:
			continue
		var off := Vector2(atan2(way.x,-way.z),-atan2(way.y,Vector2(way.x,way.z).length()))
		if off.length()<best and game.ray(eye.global_position,chest,[game.player.get_rid()]).get("collider")==body:
			best = off.length()
			turn = off
	game.player.look(turn)


func pad(id: String, text: String, x: float, y: float, r: float) -> void:
	var u := size.y/720
	pads.append({"id":id,"text":text,"at":Vector2(size.x-x*u if x>=0 else size.x*.5,size.y-y*u if y>=0 else -y*u),"r":r*u})

func lay() -> void:
	pads.clear()
	walk_focus = ""
	match mode:
		"walk":
			var yard_action: String = game.yard.focus()
			var act: String = yard_action if yard_action else game.focus()
			walk_focus = act
			pad("fire","FIRE",165,265,66)
			pad("aim","AIM",315,215,46)
			pad("R","LOAD",325,325,40)
			if GunShelf.next(game)>=0:
				pad("swap","GUN",430,215,38)
			pad("Space","JUMP",70,390,40)
			if act:
				pad("E","TALK" if act.begins_with("Talk") else "TAKE" if act.begins_with("Collect") or act.begins_with("Loot") else "DRIVE" if act.begins_with("Drive") else act.get_slice(" ",0).to_upper() if yard_action else "USE",230,405,46)
			if act.begins_with("Drive"):
				pad("T","TRUNK",340,430,40)
			pad("Escape","MENU",70,-62,38)
			pad("Tab","TX77" if game.watch else "PAD",165,-62,38)
			if game.watch and game.convoy.active():
				pad("I","PAD",450,-62,38)
			pad("B","BUILD",260,-62,38)
			if game.hp<game.progress.max_hp() and game.bag.count("food")>0:
				pad("H","EAT",355,-62,38)
			if not game.yard.defense.active and game.director.ready_to_ring():
				pad("V","BELL",-1,-70,50)
		"build":
			preload("res://gameplay/build_pads.gd").lay(self)
		"drive":
			pad("gas","GAS",140,205,72)
			pad("brake","BRAKE" if game.car.pace()>.8 else "REV",305,182,54)
			pad("hand","HAND",430,170,42)
			pad("boost","BOOST",275,330,54)
			pad("bomb","BOMB",70,470,42)
			if game.car.guns.armed():
				pad("fire","FIRE",118,350,52)
			pad("E","EXIT",70,-62,38)
			pad("C","VIEW",165,-62,38)
			pad("Escape","MENU",260,-62,38)
			if front.hosted_ui:
				pad("N","MAP",355,-62,38)
		"map":
			pad("Escape","CLOSE",70,-62,44)
			pad("B","BY HAND",180,-62,44)
			if not game.yard.defense.active and game.director.ready_to_ring():
				pad("V","BELL",290,-62,44)
			if front.hosted_ui:
				# Under CLOSE, as the top row is measured to fit the map's own captions.
				pad("N","TEXAS",70,-172,44)
		"atlas":
			var atlas = game.corridor.atlas
			pad("Escape","CLOSE",70,-62,44)
			pad("P","STYLE",180,-62,44)
			pad("Equal","+",70,330,44)
			pad("Minus","-",70,220,44)
			if atlas.ready_to_go():
				pad("T","TRAVEL",95,90,56)
		"pad":
			pad("Up","UP",70,430,42)
			pad("Down","DOWN",70,325,42)
			pad("Enter","SELECT",70,210,48)
			pad("Tab","CLOSE",70,-62,44)
			Layout.wrist_tabs(self)
		"front","page","first_watch","travel_desk":
			pass
		_:
			pad("Escape","BACK" if mode!="pause" else "RESUME",70,-62,44)
	Layout.apply(pads,size,mode)


# Steering on the stick, pedals on the right. Pushing the stick far up or down also drives, which frees a thumb to aim.
func pedals() -> Vector2:
	var down := held.values()
	var push := -signf(axis.y)*smoothstep(.55,.92,absf(axis.y))
	return Vector2(-axis.x,clampf(int(down.has("gas"))-int(down.has("brake"))+push,-1,1))


func _draw() -> void:
	var u := Layout.ink_unit(size)
	for item in pads:
		var down: bool = held.values().has(item.id) or (item.id=="aim" and aim)
		draw_circle(item.at,item.r,Color(HudArt.INK,.3) if down else Color("140c0266"))
		draw_arc(item.at,item.r,0,TAU,48,Color("140c02b0"),5*u,true)
		draw_arc(item.at,item.r,0,TAU,48,Color(HudArt.INK,1.0 if down else .78),2.2*u,true)
		var points := roundi(minf(21*u,item.r*2.9/maxf(3,item.text.length())))
		HudArt.write(self,item.at+Vector2(-item.r,points*.36),item.text,points,1,item.r*2,HORIZONTAL_ALIGNMENT_CENTER)
	if mode in ["walk","build","drive"]:
		var at := root if stick>=0 else Layout.stick_center(size)
		draw_circle(at,Layout.stick_radius(size),Color("140c0250"))
		draw_arc(at,Layout.stick_radius(size),0,TAU,56,Color(HudArt.INK,.7 if stick>=0 else .4),2.2*u,true)
		draw_circle(at+axis*(70 if sprint else 54)*Layout.stick_draw_unit(size),27*Layout.stick_draw_unit(size),Color(HudArt.INK,.75 if stick>=0 else .35))


func key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	# Android Back enters here. The actual host Desk owns it while open.
	if travel_desk_open():
		get_viewport().push_input(event)
		return
	# So does the open Texas map, or Back would open the camp's menu over it.
	if not game.corridor.atlas.visible and game.watch and game.watch.handle(event):
		return
	route._unhandled_input(event)


func click(at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = at
	if game.watch and game.watch.handle(event):
		return
	route._unhandled_input(event)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		sync_context()
		# Descendant input runs before the beta host. Let its open Desk
		# receive this exact event after releasing any held game input.
		if mode=="travel_desk":
			if gestures.stock_title(self,event):
				get_viewport().set_input_as_handled()
			return
	if mode=="first_watch" and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		game.watch.handle(event)
		get_viewport().set_input_as_handled()
		return
	if decisions.advance(self,event):get_viewport().set_input_as_handled();return
	if event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		if mode=="page":
			gestures.page_touch(game,event)
			return
		if event.pressed and not event.canceled:
			press(event.index,event.position)
		else:
			lift(event.index,event.position,event.canceled)
		sync_context()
	elif event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		drag(event.index,event.position,event.relative)


func press(finger: int, at: Vector2) -> void:
	gestures.press(self,finger,at)


func lift(finger: int, at := Vector2.INF, canceled := false) -> void:
	gestures.lift(self,finger,at,canceled)


func drag(finger: int, at: Vector2, by: Vector2) -> void:
	gestures.drag(self,finger,at,by)


# Assaults are called from the yard, not from down the highway.
static func in_yard(game) -> bool:
	return Vector2(game.player.position.x,game.player.position.z).length()<48


# Touch players have no keys to be told about.
static func plain(text: String) -> String:
	if not Front.touch:
		return text
	if not keys:
		keys = RegEx.create_from_string("\\b[A-Za-z0-9]+\\) |\\b[A-Z]  (?=[A-Z])")
	return keys.sub(text,"",true).replace("Click to place","Clear to build").replace("Click to set down","Clear to set down")
