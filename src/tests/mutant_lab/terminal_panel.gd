extends "res://tests/mutant_lab/volley_panel.gd"
## Target information stays inside the lab selector, away from hit tests.

var remaining := 0
var subject_hp := 0
var maximum := 1
var retired := false
var subject := ""
var group := true
var cooldown := 0.0


func _scale_ui(compact: bool) -> float:
	# Preserve the vertical clearance for both the helmet and the loose gun.
	return minf(super._scale_ui(compact), size.y / (1200.0 if compact else 630.0))


func _action_label() -> String:
	if paused:
		return "Resume"
	if hp <= 0 or remaining == 0:
		return "Restart"
	if retired:
		return "Next shooter"
	if not armed:
		return "In progress"
	return "Squad burst" if selected < 0 else "NPC burst"


func _selector(at: Vector2, span: float) -> void:
	_plate(Rect2(at, Vector2(span, 78)), BASE)
	_key("previous", "", at + Vector2(7, 9), 71)
	_key("next", "", at + Vector2(span - 78, 9), 71)
	var width := span - 170
	var center := at + Vector2(85, 0)
	var heading := "%d / %d STANDING" % [remaining, count]
	if not group:
		heading = "%d HP    /    %d STANDING" % [subject_hp, remaining] if subject_hp else "DOWN"
	_text(center + Vector2(0, 22), heading, width, 13, AMBER, true)
	_text(center + Vector2(0, 49), subject, width, 20, IVORY, true)
	var fraction := float(remaining) / maxi(count, 1) if group else float(subject_hp) / maximum
	draw_rect(Rect2(center + Vector2(0, 60), Vector2(width, 4)), FAINT)
	draw_rect(Rect2(center + Vector2(0, 60), Vector2(width * fraction, 4)), AMBER)
	if cooldown > 0:
		draw_rect(Rect2(center + Vector2(0, 68), Vector2(width * (1.0 - cooldown), 2)), IVORY)
