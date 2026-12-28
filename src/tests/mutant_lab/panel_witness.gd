extends SceneTree
## Exercise native Control redraw, resize and hit routing without private assets.

const Volley = preload("res://tests/mutant_lab/volley_panel.gd")
const TerminalPanel = preload("res://tests/mutant_lab/terminal_panel.gd")
const Solo = preload("res://tests/mutant_lab/clash_panel.gd")
const SIZES := [
	Vector2(1280, 720), Vector2(720, 1280), Vector2(360, 800), Vector2(800, 360),
	Vector2(1024, 768), Vector2(1013, 768), Vector2(940, 940), Vector2(2560, 1080),
	Vector2(1280, 2773), Vector2(1280, 720),
]
var states := 0
var keys := 0


func _initialize() -> void:
	call_deferred("_run")


func _show(panel: Volley, state: String) -> Array:
	panel.count = 6
	panel.paused = state == "pause"
	panel.aiming = state == "windup"
	panel.progress = 0.4
	panel.hp = 0 if state == "down" else 100
	panel.problem = "Unavailable" if state == "blocked" else ""
	panel.choose_motion = panel is TerminalPanel and state == "ready"
	panel.queue_redraw()
	if state == "blocked":
		return []
	var expected := ["camera", "reset", "panel", "left", "right"]
	if panel is Solo:
		panel.selecting = state == "ready"
		panel.finished = state == "down"
		if panel.finished or panel.selecting:
			expected.append_array(["previous", "next"])
	else:
		expected.append_array(["previous", "next", "pause"])
	if panel.choose_motion:
		expected.append_array(["patrol", "rush"])
	else:
		expected.append("fire")
	return expected


func _valid(panel: Volley, expected: Array) -> bool:
	var bounds := Rect2(Vector2.ZERO, panel.size)
	if panel.hits.size() != expected.size() or panel.hit(bounds.get_center()) != "":
		return false
	if panel.paused and panel is TerminalPanel and panel._action_label() != "Resume":
		return false
	for id in expected:
		var box: Rect2 = panel.hits.get(id, Rect2())
		if not box.has_area() or not bounds.encloses(box) or panel.hit(box.get_center()) != id:
			return false
		for other in expected:
			if id != other and box.intersects(panel.hits[other]):
				return false
		keys += 1
	panel.hide()
	for box in panel.hits.values():
		if panel.hit(box.get_center()) != "":
			return false
	panel.show()
	states += 1
	return true


func _run() -> void:
	var parent := Control.new()
	root.add_child(parent)
	for script in [Volley, TerminalPanel, Solo]:
		var panel: Volley = script.new()
		parent.add_child(panel)
		for extent in SIZES:
			parent.size = extent
			for state in ["ready", "windup", "pause", "down", "blocked"]:
				var expected := _show(panel, state)
				await process_frame
				await process_frame
				if panel.size != extent or not _valid(panel, expected):
					printerr("FAIL controls ", script.resource_path, " ", extent, " ", state, " ", panel.hits)
					parent.free()
					quit(1)
					return
		panel.free()
	parent.free()
	print("PASS controls | panels=3 states=", states, " keys=", keys)
	quit(0)
