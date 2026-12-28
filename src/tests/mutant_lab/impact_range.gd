extends "res://tests/mutant_lab/approach_range.gd"
## Private incoming-hit rehearsal. A pointer must reach a visible NPC capsule
## through the active camera. Keyboard controls can rehearse the entire row.

const Reactive = preload("res://tests/mutant_lab/reactive_line.gd")
var drill := Reactive.new()
var requests: Array[Dictionary] = []


func _init() -> void:
	line = drill
	team = drill


func _refresh() -> void:
	super._refresh()
	if paused or panel.hp <= 0 or line._moving() or panel.aiming:
		return
	for i in drill.responses.size():
		if selected >= 0 and selected != i:
			continue
		var response := drill.responses[i]
		if response.current:
			panel.status = "Stagger" if response.current == response.long else "Flinch"
			if panel.status == "Stagger":
				break
	if line.mode == &"ready":
		panel.choose_motion = drill.guns.all(func(g): return g.state == &"idle")


func act(command: String) -> void:
	if command in ["pause", "reset", "camera", "panel", "next", "previous"]:
		requests.clear()
	if command in ["flinch", "stagger"]:
		if available and not paused and drill.game.hp > 0:
			for i in drill.guns.size():
				if selected < 0 or i == selected:
					drill.respond(i, command == "stagger")
			_refresh()
		return
	super.act(command)


func _point(at: Vector2, strong: bool) -> bool:
	if not available or paused or not panel.visible or not panel.hit(at).is_empty():
		return false
	if drill.game.hp <= 0 or drill.mode not in [&"ready", &"arrived"] or requests.size() >= 8:
		return false
	var camera := get_viewport().get_camera_3d()
	if not camera or not at.is_finite() or not get_viewport().get_visible_rect().has_point(at):
		return false
	var origin := camera.project_ray_origin(at)
	var end := origin + camera.project_ray_normal(at) * 60.0
	requests.append({"origin": origin, "end": end, "strong": strong})
	return true


func _physics_process(delta: float) -> void:
	if available and not paused:
		for request in requests:
			var hit := drill.game.ray(request.origin, request.end, [drill.player.get_rid()])
			var target: Object = hit.get("collider")
			if target is CharacterBody3D:
				var index := drill.shooters.find(target)
				if index >= 0 and target.is_visible_in_tree():
					var strong := bool(request.strong) or drill.responses[index].current != null
					drill.respond(index, strong)
	requests.clear()
	super._physics_process(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_J, KEY_K]:
		act("stagger" if event.keycode == KEY_K else "flinch")
		return
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		if _point(event.position, event.double_tap):
			return
	if event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if _point(event.position, event.button_index == MOUSE_BUTTON_RIGHT or event.double_click):
				return
	super._unhandled_input(event)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		requests.clear()
