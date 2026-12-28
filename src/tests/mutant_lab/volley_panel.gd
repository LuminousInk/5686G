extends "res://tests/mutant_lab/lineup_panel.gd"
## Local keyboard and touch controls for the timed dodge drill.

var hp := 100
var health := 1.0
var status := "Ready"
var progress := 0.0
var eye := false
var move := 0.0
var lane := 0.0
var armed := false
var aiming := false
var shots := 0
var hits_taken := 0
var choose_motion := false


func _top(extent: Vector2, portrait: bool) -> void:
	var face := Rect2(22, 20, 242, 70)
	_plate(face, BASE)
	_text(Vector2(41, 48), "PLAYER", 128, 18, IVORY)
	_text(Vector2(176, 48), "%d HP" % hp, 78, 17, AMBER)
	draw_rect(Rect2(41, 61, 202, 8), FAINT)
	draw_rect(Rect2(41, 61, 202 * health, 8), Color("ec7653") if health < 0.4 else AMBER)
	var tools := Vector2(extent.x - 318, 20)
	_plate(Rect2(tools, Vector2(296, 70)), BASE)
	_key("camera", "Wide" if eye else "Eyes", tools + Vector2(5, 5), 70)
	_key("pause", "Play" if paused else "Pause", tools + Vector2(75, 5), 78, paused)
	_key("reset", "Reset", tools + Vector2(153, 5), 78)
	_key("panel", "", tools + Vector2(231, 5), 60)
	var cue := Vector2((extent.x - 286) * 0.5, 108 if portrait else 20)
	_plate(Rect2(cue, Vector2(286, 70)), BASE)
	_text(cue + Vector2(12, 29), status.to_upper(), 262, 20, AMBER if aiming or hp == 0 else IVORY, true)
	if aiming:
		draw_rect(Rect2(cue + Vector2(16, 44), Vector2(254, 7)), FAINT)
		draw_rect(Rect2(cue + Vector2(16, 44), Vector2(254 * progress, 7)), AMBER)
	else:
		var stats := "HITS   %02d      /      SHOTS   %02d" % [hits_taken, shots]
		_text(cue + Vector2(8, 53), stats, 270, 14, DIM, true)


func _selector(at: Vector2, span: float) -> void:
	_plate(Rect2(at, Vector2(span, 78)), BASE)
	_key("previous", "", at + Vector2(7, 9), 71)
	_key("next", "", at + Vector2(span - 78, 9), 71)
	_text(at + Vector2(82, 27), "SHOOTER", span - 164, 13, AMBER, true)
	_text(at + Vector2(82, 55), title, span - 164, 20, IVORY, true)


func _sidestep(at: Vector2, span: float) -> void:
	_plate(Rect2(at, Vector2(span, 78)), BASE)
	var half := (span - 16) * 0.5
	_key("left", "A   Left", at + Vector2(8, 9), half, move < 0)
	_key("right", "D   Right", at + Vector2(8 + half, 9), half, move > 0)
	var x := at.x + 19 + (span - 38) * (lane + 1.0) * 0.5
	draw_line(at + Vector2(18, 67), at + Vector2(span - 18, 67), DIM, 2.0)
	draw_circle(Vector2(x, at.y + 67), 4.0, AMBER)


func _action_label() -> String:
	if hp <= 0:
		return "Restart"
	if not armed:
		return "In progress"
	return "Volley" if selected < 0 else "Fire"


func _scale_ui(compact: bool) -> float:
	return minf(size.x / (610.0 if compact else 1012.0), 2.1 if compact else 1.0)


func _draw() -> void:
	hits.clear()
	if not problem.is_empty():
		super._draw()
		return
	var compact := size.aspect() < 1.32
	magnification = _scale_ui(compact)
	if magnification <= 0.0:
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * magnification)
	var extent := size / magnification
	_top(extent, compact)
	var bottom := extent.y - 98
	if compact:
		_selector(Vector2(22, bottom - 91), extent.x - 44)
		_sidestep(Vector2(22, bottom), extent.x - 303)
	else:
		_selector(Vector2((extent.x - 400) * 0.5, bottom), 400)
		_sidestep(Vector2(22, bottom), 258)
	var at := Vector2(extent.x - 266, bottom)
	_plate(Rect2(at, Vector2(244, 78)), BASE)
	if choose_motion and hp > 0:
		_key("patrol", "Walk", at + Vector2(9, 9), 110)
		_key("rush", "Rush", at + Vector2(125, 9), 110, true)
		return
	_key("fire", _action_label(), at + Vector2(9, 9), 226, armed or hp <= 0)
