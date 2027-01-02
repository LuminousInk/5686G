extends "res://first_watch/ui/display.gd"

signal command(id: String)
signal feedback(kind: String)
signal highlighted(id: String)

var targets := {}
var links := []
var cursor := ""
var pressed := ""
var pointer_owner := -2
var compact_layout := false
var spring := ""
var spring_left := 0.
var blocked := false
var using_pad := false
var scroll_locked := false
var stick := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(func():
		_release()
		queue_redraw())
	visibility_changed.connect(_release)
	set_process(false)


func _release() -> void:
	pressed = ""
	pointer_owner = -2
	spring = ""
	spring_left = 0
	stick = Vector2.ZERO
	set_process(false)


func _notification(what: int) -> void:
	if is_node_ready() and what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		_release()
		queue_redraw()


func _process(delta: float) -> void:
	spring_left = maxf(0.,spring_left-delta)
	if spring_left<=0:
		spring = ""
		set_process(false)
		queue_redraw()


# Root authored panels keep their original logical art and hit rectangles.
# Children inherit the same scale and receive the already-local event.
func fit_authored() -> void:
	set_anchors_preset(PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(_fit_authored)
	_fit_authored()


func _fit_authored() -> void:
	var actual := get_viewport_rect().size
	var logical := Vector2(1280,720)
	var physical := Handset.units(get_window())
	var mobile_profile: bool = OS.has_feature("mobile") or OS.get_environment("LONESTAR_TOUCH")!="" or (OS.has_feature("web") and OS.has_feature("owner_preview") and OS.has_feature("owner_web"))
	compact_layout = mobile_profile and physical.x>0 and physical.y>0 and (physical.x<960 or physical.y<620 or physical.x<physical.y)
	if compact_layout:
		logical = physical
	var factor := minf(actual.x/logical.x,actual.y/logical.y)
	if factor<=0:
		return
	size = logical
	scale = Vector2.ONE*factor
	position = (actual-logical*factor)*.5
	_release()
	queue_redraw()


func logical_event(event: InputEvent) -> InputEvent:
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		return event.xformed_by(get_global_transform_with_canvas().affine_inverse())
	return event


func layout() -> void:
	palette()
	links.clear()
	targets.clear()


func reset(id := "") -> void:
	cursor = id
	pressed = ""
	pointer_owner = -2
	targets.clear()
	links.clear()
	queue_redraw()


func target(id: String, r: Rect2, tab := true) -> void:
	targets[id] = r
	if tab and not id in links:
		links.append(id)
		if not cursor:
			cursor = id


func push(id: String) -> bool:
	return pressed == id or spring == id


func button(id: String, r: Rect2, label: String, primary := false, large := false) -> void:
	target(id,r.grow(3))
	var sel := cursor == id
	var face := relief(r,push(id),sel,FE if large else KEY)
	var d := minf(48.,face.size.y*.72)
	if primary or large:
		var cap := face.get_center()
		cap.x = face.position.x + d*.8 if large else face.end.x-d*.76
		draw_circle(cap+Vector2.DOWN,d*.51,RIM,true,-1,true)
		draw_texture_rect(DARK if push(id) else RED,Rect2(cap-Vector2.ONE*d*.5,Vector2.ONE*d),false,
			Color.WHITE if sel or primary else Color("d9c5c1"))
		face = face.grow_individual(-d*1.25 if large else 0,0,0 if large else -d*1.25,0)
	if large:
		for y in [face.position.y+11,face.end.y-11]:
			bolt(Vector2(face.end.x-12,y),8.5)
		face.size.x -= 24
	var cap_text := face.grow_individual(-6,0,-6,0)
	ink(cap_text,label.to_upper(),LABEL,30 if large else 23,IVORY if sel else gold,1,true)


func hit(at: Vector2) -> String:
	for id in targets:
		if targets[id].has_point(at):
			return id
	return ""


func select(id: String, sound := false) -> void:
	if not id or cursor == id:
		return
	cursor = id
	highlighted.emit(id)
	if sound:
		feedback.emit("step")
	queue_redraw()


func move_cursor(step: int) -> void:
	if not links.is_empty():
		var i := links.find(cursor)
		select(links[posmod((0 if i == -1 and step < 0 else i)+step,links.size())],true)


func activate(id: String) -> void:
	if not id or blocked:
		return
	spring = id
	spring_left = .08
	set_process(true)
	queue_redraw()
	command.emit(id)


func keypress(code: int, _event: InputEvent) -> bool:
	match code:
		KEY_UP, KEY_W: move_cursor(-1)
		KEY_DOWN, KEY_S, KEY_TAB: move_cursor(1)
		KEY_LEFT, KEY_A: move_cursor(-1)
		KEY_RIGHT, KEY_D: move_cursor(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E: activate(cursor)
		KEY_ESCAPE, KEY_BACKSPACE: activate("back")
		_: return false
	return true


func key_for(e: InputEvent) -> int:
	if e is InputEventKey:
		using_pad = false
		return e.keycode if e.pressed and not e.echo else 0
	if e is InputEventJoypadButton and e.pressed:
		using_pad = true
		return {JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_X,
			JOY_BUTTON_Y:KEY_Y,JOY_BUTTON_START:KEY_ENTER,JOY_BUTTON_DPAD_UP:KEY_UP,
			JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,
			JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_LEFT_SHOULDER:KEY_Q,
			JOY_BUTTON_RIGHT_SHOULDER:KEY_E}.get(e.button_index,0)
	if e is InputEventJoypadMotion and e.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var axis: int = e.axis
		if absf(e.axis_value) < .39:
			stick[axis] = 0
		elif absf(e.axis_value) > .68 and stick[axis] == 0:
			stick[axis] = signf(e.axis_value)
			using_pad = true
			if not axis:
				return KEY_RIGHT if e.axis_value>0 else KEY_LEFT
			return KEY_DOWN if e.axis_value>0 else KEY_UP
	return 0


func handle(event: InputEvent) -> void:
	if blocked:
		return
	if event is InputEventScreenDrag:
		# Keep the original finger until lift, but never re-arm after leaving.
		if event.index==pointer_owner and not pressed.is_empty() and hit(event.position)!=pressed:
			pressed = ""
			queue_redraw()
		return
	if event is InputEventMouseMotion:
		if event.relative.length_squared() > 0:
			using_pad = false
			select(hit(event.position))
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		using_pad = false
		var id := hit(event.position)
		if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
			if event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				activate("back")
			elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
				keypress(KEY_DOWN if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else KEY_UP,event)
			return
		var owner: int = event.index if event is InputEventScreenTouch else -1
		if event.pressed and not event.canceled:
			if pointer_owner!=-2:
				return
			pointer_owner = owner
			pressed = id
			select(id)
		elif pointer_owner==owner:
			var fire: bool = not pressed.is_empty() and pressed == id and not event.canceled
			pressed = ""
			pointer_owner = -2
			if fire:
				activate(id)
		queue_redraw()
	else:
		var code := key_for(event)
		if code:
			keypress(code, event)


# True on phones, tablets and the shared touch build, before there is a game to ask.
static func fingers() -> bool:
	return Front.touch or OS.has_feature("mobile") or OS.get_environment("LONESTAR_TOUCH")!="" \
		or (OS.has_feature("web") and OS.has_feature("owner_preview") and OS.has_feature("owner_web"))


# Say how in the player's own terms. Nobody with a touch screen has arrow keys.
func way(tapping: String, keys: String, pad: String) -> String:
	return pad if using_pad else tapping if fingers() else keys
