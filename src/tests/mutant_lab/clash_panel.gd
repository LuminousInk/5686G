extends "res://tests/mutant_lab/terminal_panel.gd"
## Touch controls and the warning clock belong only to this rehearsal.

const COOL := Color("a5d7d2")
const HURT := Color("ff805b")
var rounds := 0
var capacity := 0
var selecting := true
var finished := false
var close := false
var stepping := false
var recent := ""
var flash := 0.0
var escaped := false
var hit_marker := Vector2.INF
var hit_alpha := 0.0
var dealt := 0


func _top(extent: Vector2, portrait: bool) -> void:
	_plate(Rect2(22, 20, 224, 70), BASE)
	_text(Vector2(41, 48), "PLAYER", 100, 17, IVORY)
	_text(Vector2(146, 48), "%d HP" % hp, 88, 17, AMBER, true)
	draw_rect(Rect2(41, 60, 186, 8), FAINT)
	draw_rect(Rect2(41, 60, 186 * health, 8), HURT if health < 0.4 else AMBER)
	var point := Vector2(extent.x - 314, 20)
	_plate(Rect2(point, Vector2(292, 70)), BASE)
	_key("camera", "Wide" if eye else "Eyes", point + Vector2(6, 5), 95)
	_key("reset", "Reset", point + Vector2(103, 5), 108)
	_key("panel", "", point + Vector2(212, 5), 74)
	var span := 320
	var hint := Vector2((extent.x - span) * 0.5, 102 if portrait else 20)
	_plate(Rect2(hint, Vector2(span, 70)), BASE)
	var ink := HURT if hp <= 0 else AMBER if aiming else IVORY
	_text(hint + Vector2(10, 29), status.to_upper(), span - 20, 20, ink, true)
	if aiming:
		draw_rect(Rect2(hint + Vector2(19, 44), Vector2(span - 38, 7)), FAINT)
		draw_rect(Rect2(hint + Vector2(19, 44), Vector2((span - 38) * progress, 7)), AMBER)
		return
	var detail := "%02d HITS     /     %02d SHOTS" % [hits_taken, shots]
	if selecting:
		detail = "DODGE   /   TAP THE MUTANT TO HIT"
	elif flash > 0 and not finished:
		detail = recent
		ink = COOL if escaped else HURT
	elif hit_alpha > 0 and dealt > 0:
		detail = "MUTANT   −%d HP" % dealt
		ink = AMBER
	_text(hint + Vector2(8, 53), detail, span - 16, 14, ink if flash > 0 or hit_alpha > 0 else DIM, true)


func _selector(at: Vector2, span: float) -> void:
	_plate(Rect2(at, Vector2(span, 78)), BASE)
	var arrows := selecting or finished
	if arrows:
		_key("previous", "", at + Vector2(7, 9), 71)
		_key("next", "", at + Vector2(span - 78, 9), 71)
	var width := span - (170 if arrows else 48)
	var center := at + Vector2((span - width) * 0.5, 0)
	var heading := "%d HP    /    %02d OF %02d ROUNDS" % [subject_hp, rounds, capacity]
	if subject_hp <= 0:
		heading = "DOWN"
	_text(center + Vector2(0, 22), heading, width, 13, AMBER, true)
	_text(center + Vector2(0, 49), subject, width, 20, IVORY, true)
	var fraction := float(subject_hp) / maximum
	draw_rect(Rect2(center + Vector2(0, 60), Vector2(width, 4)), FAINT)
	draw_rect(Rect2(center + Vector2(0, 60), Vector2(width * fraction, 4)), AMBER)
	if cooldown > 0:
		draw_rect(Rect2(center + Vector2(0, 68), Vector2(width * (1.0 - cooldown), 2)), IVORY)


func _sidestep(at: Vector2, span: float) -> void:
	_plate(Rect2(at, Vector2(span, 78)), BASE)
	var half := (span - 16) * 0.5
	_key("left", "A   Return" if close else "A   Left", at + Vector2(8, 9), half, move < 0)
	_key("right", "D   Dodge" if close else "D   Right", at + Vector2(8 + half, 9), half, stepping or move > 0)
	var x := at.x + 19 + (span - 38) * (lane + 1.0) * 0.5
	draw_line(at + Vector2(18, 67), at + Vector2(span - 18, 67), DIM, 2.0)
	draw_circle(Vector2(x, at.y + 67), 4.0, AMBER)


func _action_label() -> String:
	if finished:
		return "Try again"
	return "Resume" if paused else "Pause"


func _draw() -> void:
	super._draw()
	if not problem.is_empty():
		return
	draw_set_transform(Vector2.ZERO)
	if flash > 0.0 and not escaped:
		var edge := Color(HURT, flash * 0.72)
		draw_rect(Rect2(0, 0, 5, size.y), edge)
		draw_rect(Rect2(size.x - 5, 0, 5, size.y), edge)
	if hit_marker.is_finite() and hit_alpha > 0:
		for x in [-1, 1]:
			for y in [-1, 1]:
				var step := Vector2(x, y) * magnification
				draw_line(hit_marker + step * 7, hit_marker + step * 15, Color(IVORY, hit_alpha), 2.0, true)
