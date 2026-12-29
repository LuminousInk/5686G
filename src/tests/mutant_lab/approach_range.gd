extends "res://tests/mutant_lab/firing_line.gd"
## Reuse the firing drill's touch and keyboard controls after a walk or rush.
## Space selects rush at the start. W selects walk. Both lead into a burst.

const Approach = preload("res://tests/mutant_lab/approach.gd")
var line := Approach.new()


func _init() -> void:
	team = line


func _frame() -> void:
	if not available:
		return
	if selected >= 0:
		super._frame()
		return
	var aspect := maxf(get_viewport().get_visible_rect().size.aspect(), 0.35)
	var origin := anchor.global_position
	var aim := origin + Vector3(0, 1.75, 2)
	if eye:
		team.player.camera.make_current()
		team.player.camera.look_at(aim)
		team.player.camera.fov = clampf(rad_to_deg(2 * atan(1.62 / aspect)), 79, 133)
		return
	var camera := view.camera
	camera.make_current()
	# Looking down the arc uses the long axis of a portrait screen.
	if aspect < 0.9 and team.guns.size() >= 4:
		camera.global_position = origin + Vector3(-19, 17, 6)
		camera.look_at(origin + Vector3(-2.4, 1.5, 2.25))
		camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(31)) * maxf(1.0, 0.54 / aspect)))
		return
	var width := absf(line.lanes[0].start.x - origin.x) if not line.lanes.is_empty() else absf(
			team.guns[0].gear.wearer.body.position.x)
	var span := maxf(6.8, (2.0 * width + 4.8) / aspect)
	camera.global_position = origin + Vector3(0, 1.94, 16.5)
	camera.look_at(aim)
	camera.fov = clampf(rad_to_deg(2 * atan(span * 0.5 / 12.6)), 24, 163)


func _refresh() -> void:
	super._refresh()
	panel.choose_motion = line.mode == &"ready" and not paused
	if paused or panel.hp <= 0:
		return
	if line.blocked:
		panel.status = "Path blocked"
	elif line.mode == &"ready":
		panel.status = "Choose approach"
	elif line.mode == &"aim":
		panel.status = "Taking aim"
	elif line._moving():
		panel.status = "Walking" if line.mode == &"patrol" else "Rushing"


func act(command: String) -> void:
	if available and not paused and line.mode == &"ready" and command in ["rush", "fire", "patrol"]:
		var action := &"patrol" if command == "patrol" else &"rush"
		if not line.start(action, selected) and not line.active:
			_fail()
			return
		_refresh()
		return
	super.act(command)


func _physics_process(delta: float) -> void:
	var moving := line._moving()
	super._physics_process(delta)
	if moving and not eye and selected >= 0:
		_frame()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_W and event.pressed and not event.echo:
		act("patrol")
		return
	super._unhandled_input(event)
