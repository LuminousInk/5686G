extends Control

const Stride = preload("res://tests/mutant_lab/stride.gd")
const AMBER := Color("ffc16d")
const PAPER := Color("fff4db")
var title := ""
var status := ""
var help := ""
var walking := false
var frame := 0.0
var travelled := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func describe(actor: Dictionary, index: int, action: String, paused: bool, travelling: bool) -> void:
	walking = travelling
	title = actor.name
	status = "%02d    /    %s     •     %s" % [index + 1, actor.faction.to_upper(), action.to_upper()]
	if paused:
		status += "    II"
	help = "1–8  Select     Space  Motion     Q / E  Turn     G  Ground pass     P  Pause     R  Reset     H  Hide"
	if paused:
		help = "← / →  Step     P  Pause / play     T  Speed     G  Ground pass     R  Reset     H  Hide"
	if travelling:
		help = "← / →  Step     B  Boots     T  Speed     P  Pause / play     G  Restart     R  Reset     H  Hide"
	queue_redraw()


func track(seconds: float, metres: float) -> void:
	frame = seconds * Stride.FRAME_RATE
	travelled = metres
	if visible:
		queue_redraw()


func error(reason: String) -> void:
	walking = false
	visible = true
	status = "LONE STAR     /     MUTANT LAB"
	title = "Private uniform required"
	help = reason
	queue_redraw()


func _draw() -> void:
	var scale_factor := clampf(minf(size.x / 1280.0, size.y / 720.0), 0.6, 1.5)
	var origin := Vector2(0, size.y - 158 * scale_factor)
	draw_set_transform(origin, 0, Vector2.ONE * scale_factor)
	var w := size.x / scale_factor
	for y in 80:
		draw_rect(Rect2(0, y * 2, w, 2), Color(0.033, 0.045, 0.039, 0.88 * smoothstep(0, 70, y)))
	draw_rect(Rect2(38, 61, 3, 56), AMBER)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(55, 75), status, HORIZONTAL_ALIGNMENT_LEFT, w - 70, 15, AMBER)
	draw_string(font, Vector2(54, 111), title, HORIZONTAL_ALIGNMENT_LEFT, w - 70, 30, PAPER)
	draw_string(font, Vector2(55, 138), help, HORIZONTAL_ALIGNMENT_LEFT, w - 70, 14, PAPER)
	if walking and w >= 1060:
		_timeline(font, w - 334)


func _timeline(font: Font, x: float) -> void:
	const DX := 8
	var message := "MARCH     /     %.2f m" % travelled
	draw_string(font, Vector2(x, 78), message, HORIZONTAL_ALIGNMENT_LEFT, 290, 15, PAPER)
	for i in 2 * Stride.HALF_FRAMES + 1:
		var p := x + i * DX
		var landing := i % Stride.HALF_FRAMES == Stride.LANDING_FRAME
		var tall := landing or i % Stride.HALF_FRAMES == 0
		var length := 15 if tall else 7
		var ink := AMBER if landing else Color(PAPER, 0.66)
		draw_rect(Rect2(p, 108 - length, 2, length), ink)
		if landing:
			var step := "L 08" if i < Stride.HALF_FRAMES else "R 26"
			draw_string(font, Vector2(p - 14, 132), step, HORIZONTAL_ALIGNMENT_LEFT, 60, 14, AMBER)
	draw_rect(Rect2(x + frame * DX - 1, 89, 4, 23), PAPER)
