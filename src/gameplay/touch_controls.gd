extends CanvasLayer
# Native touch overlay; existing owner input still owns all gameplay actions.
class Overlay:
	extends Control
	var touch
	func _draw() -> void:
		if touch != null:
			touch.paint(self)

var game
var route
var overlay: Overlay
var enabled := false
var axis := Vector2.ZERO
var sprint := false
var roof_held := false
var hood_held := false
var aim_owner := -1
var stick_owner := -1
var look_owner := -1
var map_owner := -1
var stick_center := Vector2.ZERO
var map_pointer := Vector2.ZERO
var mode := ""
var buttons: Array[Dictionary] = []
var fingers: Dictionary = {}
var button_style: StyleBoxFlat
const INK := Color("ffb642")
const BG := Color("19150eaa")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	game = get_parent()
	enabled = OS.has_feature("android") or DisplayServer.is_touchscreen_available() or "--touch-controls" in OS.get_cmdline_user_args()
	if not enabled:
		return
	for child in game.player.get_children():
		if child.get_script() != null and child.get_script().resource_path == "res://gameplay/player_input.gd":
			route = child
			break
	if route == null:
		push_error("TouchControls: existing input router missing")
		enabled = false
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	overlay = Overlay.new()
	overlay.touch = self
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mode = current_mode()
	layout()

func current_mode() -> String:
	if game.hp <= 0: return "dead"
	if game.corridor.atlas.visible: return "atlas"
	if game.overview.visible: return "overview"
	if get_tree().paused: return "pause"
	if game.car.bay.screen: return "bay"
	if game.pad.tab >= 0: return "pad"
	if game.armory.active: return "bench"
	if game.modal: return "talk"
	if game.car.driving: return "drive"
	if game.yard.selected >= 0: return "build"
	return "walk"

func cancel_touches() -> void:
	axis = Vector2.ZERO
	sprint = false
	roof_held = false
	hood_held = false
	stick_owner = -1
	look_owner = -1
	if map_owner >= 0 and game.corridor.atlas.visible:
		mouse_event(MOUSE_BUTTON_LEFT, false, map_pointer)
	map_owner = -1
	if aim_owner >= 0:
		game.armory.aiming = false
	aim_owner = -1
	fingers.clear()

func _notification(what: int) -> void:
	if not enabled or not is_instance_valid(route): return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_touches()
		game.player.move(Vector2.ZERO)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		cancel_touches()
		game.player.move(Vector2.ZERO)
		if game.hp <= 0:
			dismiss_dead_panels()
		else:
			key(KEY_ESCAPE)


# Death owns the recovery overlay regardless of the interrupted panel.
# Close through the existing handlers before F9 can reach the input router.
func dismiss_dead_panels() -> void:
	cancel_touches()
	game.player.move(Vector2.ZERO)
	if game.corridor.atlas.visible: game.corridor.atlas.toggle()
	if game.overview.visible: game.overview.toggle()
	if game.car.bay.screen: game.car.bay.input_key(KEY_ESCAPE)
	if game.pad.tab >= 0: game.pad.input_key(KEY_ESCAPE)
	game.armory.active = false
	game.ticket.close()
	if game.yard.selected >= 0: game.yard.select(-1)
	if get_tree().paused: game.player.set_paused(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func retry_dead() -> void:
	dismiss_dead_panels()
	# Same existing death-exit behavior as wasteland_vehicle.gd, if physics
	# has not yet had a tick to perform it (for example after a paused atlas).
	if game.car.driving:
		game.car.leave(game.car.position+Vector3.UP*2)
	key(KEY_F9)

func _process(_dt: float) -> void:
	if not enabled: return
	var next := current_mode()
	if next != mode:
		cancel_touches()
		game.player.move(Vector2.ZERO)
		mode = next
		if mode=="atlas": map_pointer=overlay.size*.5
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	layout()
	overlay.queue_redraw()

func add_button(id: String, caption: String, rect: Rect2) -> void:
	buttons.append({"id":id, "caption":caption, "rect":rect})

func panel_buttons(entries: Array) -> void:
	var s := overlay.size
	var cols := 2 if mode=="talk" and not game.ticket.shopping else mini(4, maxi(1, int(s.x/76.0)))
	var bw: float = (s.x-16.0-(cols-1)*6.0)/cols
	var rows := ceili(float(entries.size())/cols)
	for i in range(entries.size()):
		add_button(str(entries[i][0]),str(entries[i][1]),Rect2(8.0+(i%cols)*(bw+6.0),s.y-8.0-(rows-int(i/cols))*48.0,bw,44.0))

func layout() -> void:
	buttons.clear()
	if not is_instance_valid(overlay): return
	var s := overlay.size
	if mode in ["walk","drive","build"]:
		stick_center = Vector2(82.0,s.y-211.0)
		var rows: Array
		match mode:
			"walk": rows = [["fire","Fire"],["aim","Aim"],["reload","Reload"],["jump","Jump"],["interact","Use"],["pad","Pad"],["weapon","Next gun"],["pause","Menu"]]
			"drive": rows = [["roof","Roof"],["hood","Hood"],["interact","Exit"],["camera","Camera"],["pause","Menu"],["atlas","Atlas"]]
			_: rows = [["fire","Place"],["nextpiece","Next"],["jump","Jump"],["close","Cancel"],["overview","Yard"],["wire","Wire"],["pause","Menu"]]
		var bw := minf(105.0,(s.x-172.0)/2.0)
		for i in range(rows.size()):
			add_button(rows[i][0],rows[i][1],Rect2(s.x-8.0-(2-i%2)*(bw+5.0),s.y-110.0-(ceili(float(rows.size())/2.0)-int(i/2))*61.0,bw,56.0))
		# Menu opens Atlas/Save/Load via existing routes; no extra world action.
		return
	if mode == "atlas":
		panel_buttons([["zoomin","+"],["zoomout","−"],["travel","Travel"],["close","Close"]])
	elif mode == "pause":
		panel_buttons([["resume","Resume"],["save","Save"],["load","Load"],["openatlas","Atlas"],["build","Build"],["heal","Heal"],["overview","Yard"]])
	elif mode == "pad":
		var entries := [["prev","Prev tab"],["next","Next tab"],["close","Close"]]
		if game.pad.tab in [1,2]:
			entries.append_array([["up","Up"],["down","Down"]])
		if game.pad.tab == 1:
			entries.append(["reload","Drop"])
		if game.pad.tab in [2,4]:
			entries.append(["enter","Select"])
		if game.pad.tab < 2:
			entries.append_array([["scrap","Scrap"],["eat","Eat"],["drink","Drink"]])
		panel_buttons(entries)
	elif mode == "bay":
		var entries := [["up","Up"],["down","Down"],["reload","Repair"],["close","Close"]]
		if game.car.bay.screen=="trunk":
			entries.append_array([["store","Store"],["take","Take"]])
		else:
			entries.append_array([["enter","Fit"],["scrap","Clear"]])
		panel_buttons(entries)
	elif mode == "bench":
		var entries := []
		for i in range(mini(9,game.armory.MODS.size())):
			entries.append([str(i+1),str(i+1)])
		entries.append(["close","Close"])
		panel_buttons(entries)
	elif mode == "talk":
		var entries := []
		if game.ticket.shopping and not game.conversation.active:
			for i in range(6): entries.append([str(i+1),str(i+1)])
		else:
			for line in game.modal.split("\n"):
				var clean: String = str(line).strip_edges()
				var token: String = clean.get_slice(" ",0)
				if token.is_valid_int() and token.to_int()>=1 and token.to_int()<=9 and clean.begins_with(token+"    "):
					entries.append([token,token+" · "+clean.substr(token.length()).strip_edges()])
		entries.append(["close","Close"])
		panel_buttons(entries)
	elif mode == "overview":
		panel_buttons([["wave","Start wave"],["close","Close"]])
	elif mode == "dead":
		# Existing F9 handles revive/reload; no new game mechanism.
		panel_buttons([["load","Load / Retry"]])

func paint(canvas: Control) -> void:
	if not enabled: return
	var font := ThemeDB.fallback_font
	for b in buttons:
		var rect: Rect2 = b.rect
		if button_style==null:
			button_style = StyleBoxFlat.new()
			button_style.bg_color = Color("17130dac")
			button_style.border_color = INK
			button_style.set_border_width_all(2)
			button_style.set_corner_radius_all(7)
		canvas.draw_style_box(button_style,rect)
		var pts := 17
		while pts>11 and font.get_string_size(b.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x>rect.size.x-5:
			pts -= 1
		canvas.draw_string(font,rect.position+Vector2(0,rect.size.y*.68),b.caption,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,pts,INK)
	if mode in ["walk","drive","build"]:
		canvas.draw_circle(stick_center,60.0,BG)
		canvas.draw_arc(stick_center,60.0,0.0,TAU,48,INK,2.0,true)
		canvas.draw_circle(stick_center+axis*42.0,17.0,INK)

func key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	route._unhandled_input(event)

func mouse_event(button: int, down: bool, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.position = point
	route._unhandled_input(event)

func action(id: String, index: int) -> void:
	match id:
		"fire": mouse_event(MOUSE_BUTTON_LEFT,true,Vector2.ZERO)
		"aim":
			aim_owner = index
			mouse_event(MOUSE_BUTTON_RIGHT,true,Vector2.ZERO)
		"weapon":
			for i in game.armory.weapons.size():
				if game.armory.weapons[i].id==game.weapon.id:
					key(KEY_1+posmod(i+1,game.armory.weapons.size()))
					break
		"heal":
			if mode=="pause": key(KEY_ESCAPE)
			key(KEY_H)
		"wire": key(KEY_Y)
		"build","overview":
			if mode=="pause": key(KEY_ESCAPE)
			key(KEY_B if id=="build" else KEY_M)
		"roof": roof_held = true
		"hood": hood_held = true
		"nextpiece": key(KEY_1+posmod(game.yard.selected+1,6))
		"pause","resume","close": key(KEY_ESCAPE)
		"save","load","openatlas":
			if id=="load" and game.hp<=0:
				retry_dead()
				return
			if mode=="pause": key(KEY_ESCAPE)
			key(KEY_F5 if id=="save" else KEY_F9 if id=="load" else KEY_N)
		"zoomin","zoomout": mouse_event(MOUSE_BUTTON_WHEEL_UP if id=="zoomin" else MOUSE_BUTTON_WHEEL_DOWN,true,map_pointer)
		"travel": mouse_event(MOUSE_BUTTON_RIGHT,true,map_pointer)
		_:
			var keys := {"reload":KEY_R,"jump":KEY_SPACE,"interact":KEY_E,"pad":KEY_TAB,"atlas":KEY_N,"build":KEY_B,"camera":KEY_C,"overview":KEY_M,"wave":KEY_V,"prev":KEY_Q,"next":KEY_E,"up":KEY_UP,"down":KEY_DOWN,"enter":KEY_ENTER,"scrap":KEY_X,"eat":KEY_H,"drink":KEY_J,"store":KEY_F,"take":KEY_G}
			if keys.has(id): key(keys[id])
			elif id.is_valid_int(): key(KEY_0+id.to_int())

func _input(event: InputEvent) -> void:
	if not enabled or not is_instance_valid(overlay): return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag): return
	get_viewport().set_input_as_handled()
	var index: int = event.index
	var point: Vector2 = event.position
	if event is InputEventScreenTouch:
		if event.pressed:
			for b in buttons:
				if b.rect.has_point(point):
					fingers[index] = b.id
					action(b.id,index)
					return
			if mode == "atlas" and map_owner < 0:
				map_owner = index
				map_pointer = point
				mouse_event(MOUSE_BUTTON_LEFT,true,point)
			elif mode in ["walk","drive","build"]:
				if stick_owner < 0 and point.distance_to(stick_center)<=76:
					stick_owner = index
					axis = ((point-stick_center)/60.0).limit_length()
				elif look_owner < 0 and point.x>overlay.size.x*.35 and mode!="drive":
					look_owner = index
		else:
			if index==stick_owner: stick_owner=-1; axis=Vector2.ZERO; sprint=false
			if index==look_owner: look_owner=-1
			if index==aim_owner: aim_owner=-1; game.armory.aiming=false
			if index==map_owner: map_owner=-1; map_pointer=point; mouse_event(MOUSE_BUTTON_LEFT,false,point)
			if fingers.get(index,"")=="roof": roof_held=false
			if fingers.get(index,"")=="hood": hood_held=false
			fingers.erase(index)
	elif event is InputEventScreenDrag:
		if index==stick_owner:
			axis=((point-stick_center)/60.0).limit_length()
			if axis.length()<.12: axis=Vector2.ZERO
		elif index==look_owner and mode in ["walk","build"]:
			game.player.look(event.relative*.002)
		elif index==map_owner and mode=="atlas":
			map_pointer=point
			var motion := InputEventMouseMotion.new()
			motion.position=point
			motion.relative=event.relative
			motion.button_mask=MOUSE_BUTTON_MASK_LEFT
			route._unhandled_input(motion)

