extends Control

const AMBER := Color("ffc16d")
const PAPER := Color("fff4db")
var title := ""
var status := ""
var help := ""
var progress := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func describe(clip: String, at: float, duration: float, rate: float, paused: bool) -> void:
	title = clip
	status = "PRIVATE REVIEW     /     %06.3f s    of    %.3f s      •      " % [at, duration]
	status += "PAUSED" if paused else "%.2f×" % rate
	progress = at / duration
	help = "P  Pause     ← / →  Step     T  Speed     Q / E  Turn     Wheel  Zoom     R  Reset     H  Hide"
	if visible:
		queue_redraw()


func error(reason: String) -> void:
	status = "LONE STAR     /     MUTANT LAB"
	title = "Private source required"
	help = reason
	queue_redraw()


func _draw() -> void:
	var k := clampf(minf(size.x / 1280.0, size.y / 720.0), 0.5, 1.5)
	var w := size.x / k
	draw_set_transform(Vector2(0, size.y - 158 * k), 0, Vector2.ONE * k)
	var bottom := Color(0.027, 0.043, 0.038, 0.93)
	var clear := Color(bottom, 0)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, 158), Vector2(0, 158)]),
		PackedColorArray([clear, clear, bottom, bottom]))
	draw_rect(Rect2(38, 61, 3, 56), AMBER)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(55, 75), status, HORIZONTAL_ALIGNMENT_LEFT, w - 70, 15, AMBER)
	draw_string(font, Vector2(54, 111), title, HORIZONTAL_ALIGNMENT_LEFT, w - 70, 30, PAPER)
	draw_string(font, Vector2(55, 138), help, HORIZONTAL_ALIGNMENT_LEFT, w - 70, 14, PAPER)
	draw_rect(Rect2(0, 155, w * progress, 3), AMBER)
