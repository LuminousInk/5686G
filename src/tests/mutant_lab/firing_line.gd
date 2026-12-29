extends Node3D
## Private NPC drill. No player weapon, map bindings, inventory or save writes.

const Volley = preload("res://tests/mutant_lab/volley.gd")
const View = preload("res://tests/mutant_lab/lineup_view.gd")
const PanelUI = preload("res://tests/mutant_lab/volley_panel.gd")
const KEYS := {
	KEY_LEFT: "previous", KEY_RIGHT: "next", KEY_TAB: "camera",
	KEY_SPACE: "fire", KEY_R: "reset", KEY_H: "panel", KEY_P: "pause",
}
var team := Volley.new()
var panel: PanelUI
var view := View.new()
var anchor: Node3D
var selected := -1
var eye := false
var available := false
var paused := false
var contacts := {}
var shift := 0.0


func _placement() -> Vector3:
	return View.MARK


func _controls() -> PanelUI:
	return PanelUI.new()


func _ready() -> void:
	# A preview may be instantiated and released without entering a tree.
	panel = _controls()
	anchor = Node3D.new()
	var overlay := CanvasLayer.new()
	add_child(overlay)
	overlay.add_child(panel)
	anchor.position = _placement()
	add_child(anchor)
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not team.open(anchor, args[0], args[1]):
		_fail()
		return
	view.prepare(self)
	team.shot.connect(_shot)
	panel.count = team.guns.size()
	available = true
	get_viewport().size_changed.connect(_frame)
	_frame()
	_refresh()


func _fail() -> void:
	available = false
	anchor.hide()
	panel.problem = team.issue if team.issue else "Use a private arsenal file and its verified digest."
	panel.show()
	panel.queue_redraw()


func _shot(_row: int, _start: Vector3, _end: Vector3, _kind: String, hit: bool) -> void:
	panel.shots += 1
	panel.hits_taken += int(hit)


func _focus() -> Vector3:
	if selected < 0:
		return anchor.global_position + Vector3(0, 1.85, 0.0)
	return team.arsenal.items[selected].wearer.body.global_position + Vector3(0, 1.73, 0.45)


func _frame() -> void:
	if not available:
		return
	var aspect := maxf(get_viewport().get_visible_rect().size.aspect(), 0.35)
	var aim := _focus()
	if eye:
		var visor := team.player.camera
		visor.make_current()
		visor.look_at(aim)
		visor.fov = clampf(78.0 / minf(aspect, 1.65), 55.0, 124.0) if selected < 0 else 44.0
		return
	var camera := view.camera
	camera.make_current()
	var subject := selected >= 0
	var length := 5.85 if subject else 11.4
	var width := 3.5 if subject else team.guns.size() * Volley.Arsenal.Roster.GAP + 1.6
	var span := maxf(5.9, width / aspect)
	var offset := Vector3(-2.72, 0.28, length)
	if subject:
		var forward := team.arsenal.items[selected].wearer.visual.global_basis.z.normalized()
		offset = forward.rotated(Vector3.UP, -0.4 if aspect < 1.0 else -0.59) * length
		offset.y = 0.25
		if aspect < 1.0:
			span = maxf(span, 6.2)
	else:
		offset.x = -1.4
		offset.y = 0.58
	camera.global_position = aim + offset
	camera.look_at(aim)
	camera.fov = clampf(rad_to_deg(2.0 * atan(span * 0.5 / length)), 20.0, 145.0)


func _refresh() -> void:
	panel.paused = paused
	panel.hp = team.game.hp
	panel.health = float(panel.hp) / team.game.progress.max_hp()
	panel.lane = team.player.position.x / Volley.SIDES
	panel.move = shift
	panel.armed = team.can_order(selected) and not paused
	panel.selected = selected
	panel.title = "All %d" % team.guns.size() if selected < 0 else team.arsenal.items[selected].wearer.label
	panel.eye = eye
	panel.status = "Ready"
	panel.aiming = false
	for gun in team.guns:
		if gun.state == &"windup":
			panel.aiming = true
			panel.progress = float(gun.elapsed + 1) / gun.windup
			panel.status = "Dodge now"
			break
		if gun.state == &"burst":
			panel.status = "Firing"
		elif gun.state == &"reload" and panel.status != "Firing":
			panel.status = "Reloading"
		elif gun.state == &"recover" and panel.status == "Ready":
			panel.status = "Recovering"
	if paused or panel.hp <= 0:
		panel.status = "Paused" if paused else "Down"
		panel.aiming = false
	panel.queue_redraw()


func act(command: String) -> void:
	if not available:
		return
	match command:
		"fire":
			if team.game.hp <= 0:
				act("reset")
				return
			if not paused:
				team.order(selected)
		"previous", "next":
			var delta := -1 if command == "previous" else 1
			selected = wrapi(selected + delta, -1, team.guns.size())
		"camera":
			eye = not eye
		"pause":
			paused = not paused
			team.pool.hold_particles(paused)
			contacts.clear()
		"panel":
			panel.visible = not panel.visible
			contacts.clear()
		"reset":
			if not team.reset():
				_fail()
				return
			panel.shots = 0
			panel.hits_taken = 0
			contacts.clear()
			paused = false
		_:
			return
	_frame()
	_refresh()


func _physics_process(_delta: float) -> void:
	if not available or paused:
		return
	shift = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	for value in contacts.values():
		shift += value
	shift = clampf(shift, -1.0, 1.0)
	if not team.step(shift):
		_fail()
		return
	if eye:
		_frame()
	_refresh()


func _press(index: int, point: Vector2, down: bool) -> void:
	contacts.erase(index)
	if not down:
		return
	if not panel.visible:
		act("panel")
		return
	var command := panel.hit(point)
	if command in ["left", "right"]:
		contacts[index] = 1.0 if command == "right" else -1.0
	else:
		act(command)


func _unhandled_input(event: InputEvent) -> void:
	if not available:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		act(KEYS.get(event.keycode, ""))
	elif event is InputEventScreenTouch:
		_press(event.index, event.position, event.pressed and not event.canceled)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and \
			event.device != InputEvent.DEVICE_ID_EMULATION:
		_press(-1, event.position, event.pressed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		contacts.clear()
	elif what == NOTIFICATION_PREDELETE:
		team.close()
