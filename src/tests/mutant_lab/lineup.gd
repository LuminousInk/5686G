extends Node3D
## A private, optional review scene. One pose clock for the entire group.
## No writes, input map changes, time scaling or changes to the game scene.

const Roster = preload("res://tests/mutant_lab/lineup_roster.gd")
const LineupPanel = preload("res://tests/mutant_lab/lineup_panel.gd")
const View = preload("res://tests/mutant_lab/lineup_view.gd")
const Heat = preload("res://tests/mutant_lab/heat_rig.gd")
const KEYS := {
	KEY_LEFT: "previous", KEY_RIGHT: "next", KEY_TAB: "focus", KEY_P: "pause",
	KEY_H: "panel", KEY_F: "heat", KEY_G: "gear", KEY_SPACE: "react", KEY_L: "light",
	KEY_R: "reset", KEY_ENTER: "restart", KEY_PERIOD: "step", KEY_COMMA: "back",
}
var roster := Roster.new()
var view := View.new()
var panel := LineupPanel.new()
var stage := Node3D.new()
var clock := 0.0
var paused := false
var available := false
var touches := {}
var held := false


func _ready() -> void:
	var overlay := CanvasLayer.new()
	add_child(overlay)
	overlay.add_child(panel)
	add_child(stage)
	stage.position = View.MARK
	stage.hide()
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not roster.attach(stage, args[0], args[1]):
		_error(roster.issue if roster.issue else "Use the external lineup file and digest.")
		return
	view.prepare(self)
	if get_viewport().get_visible_rect().size.aspect() < 1.0:
		roster.arrange(0, true)
	available = true
	get_viewport().size_changed.connect(_frame)
	_frame()
	if available:
		stage.show()
		_describe()


func _error(reason: String) -> void:
	stage.hide()
	available = false
	panel.problem = reason
	panel.show()
	panel.queue_redraw()


func _describe() -> void:
	if not available:
		return
	var wearer := roster.members[roster.selected]
	panel.count = roster.members.size()
	panel.selected = roster.selected
	panel.title = wearer.label
	panel.dusk = view.dusk
	panel.paused = paused
	panel.quality = wearer.heat.quality
	panel.equipped = wearer.fit.dressed
	panel.solo = roster.solo
	panel.queue_redraw()


func _frame() -> void:
	if not available:
		return
	view.frame(roster, get_viewport().get_visible_rect().size)
	_sample()


func _sample() -> void:
	if not roster.sample(clock, view.camera.global_position):
		_error("Lost an equipped pose. Inspect the verified inputs.")


func _process(delta: float) -> void:
	if available and not paused:
		clock += delta
		_sample()


func choose(index: int, solo: bool) -> void:
	if not available or not roster.arrange(index, solo):
		return
	view.reset()
	_frame()
	_describe()


func act(action: String) -> void:
	if not available:
		return
	var member := roster.members[roster.selected]
	match action:
		"previous", "next":
			var offset := -1 if action == "previous" else 1
			choose(wrapi(roster.selected + offset, 0, roster.members.size()), true)
			return
		"focus":
			choose(roster.selected, not roster.solo)
			return
		"light":
			view.lighting(not view.dusk)
		"pause":
			paused = not paused
		"react":
			member.react(clock)
			paused = false
		"panel":
			panel.visible = not panel.visible
		"gear":
			if not member.fit.compare():
				_error("Cannot compare this garment.")
				return
		"heat":
			member.heat.quality = wrapi(member.heat.quality - 1, 0, 3) as Heat.Quality
		"step", "back":
			paused = true
			clock = maxf(0, clock + (1.0 if action == "step" else -1.0) / 120.0)
		"restart":
			clock = 0.0
			for actor in roster.members:
				actor.impact = -1.0
		"reset":
			view.reset()
		_:
			return
	_frame()
	_describe()


func _zoom(amount: float) -> void:
	if not roster.solo:
		choose(roster.selected, true)
	view.zoom = clampf(view.zoom + amount, 0.0, 1.0)
	_frame()


func _drag(delta: Vector2) -> void:
	if not roster.solo:
		choose(roster.selected, true)
	var ratio := 1.0 / maxf(250, panel.size.y)
	view.turn = wrapf(view.turn + delta.x * TAU * ratio, -PI, PI)
	view.height = clampf(view.height + delta.y * lerpf(2.5, 0.87, view.zoom) * ratio, -2.7, 1.4)
	_frame()


func _press(where: Vector2) -> bool:
	if not panel.visible:
		act("panel")
		return false
	var command := panel.hit(where)
	if command:
		act(command)
		return false
	if not roster.solo:
		for i in roster.members.size():
			var point := roster.members[i].body.global_position + Vector3.UP * 1.76
			var screen := view.camera.unproject_position(point)
			var scale := view.camera.unproject_position(point + Vector3.RIGHT) - screen
			if absf(where.x - screen.x) < absf(scale.x) and absf(where.y - screen.y) < absf(scale.x) * 1.75:
				choose(i, true)
				break
	return true


func _touch_move(id: int, pos: Vector2) -> void:
	if not touches.has(id):
		return
	var from: Vector2 = touches[id]
	touches[id] = pos
	if touches.size() == 1:
		_drag(pos - from)
	elif touches.size() == 2:
		for other in touches:
			if other != id:
				var p: Vector2 = touches[other]
				_zoom((pos.distance_to(p) - from.distance_to(p)) * 1.6 / maxf(panel.size.y, 250))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		touches.clear()
		held = false


func _unhandled_input(event: InputEvent) -> void:
	if not available:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_8:
			choose(int(event.keycode) - KEY_1, true)
		else:
			act(KEYS.get(event.keycode, ""))
	elif event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			if touches.size() == 1 or (touches.is_empty() and _press(event.position)):
				touches[event.index] = event.position
		else:
			touches.erase(event.index)
	elif event is InputEventScreenDrag:
		_touch_move(event.index, event.position)
	elif event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			held = event.pressed and _press(event.position)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(0.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.12)
	elif event is InputEventMouseMotion and held:
		_drag(event.relative)
