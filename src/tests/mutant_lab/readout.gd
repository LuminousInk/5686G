extends Control

const AMBER := Color("ffc16d")
const PAPER := Color("fff4db")
const INK := Color(0.027, 0.043, 0.038, 0.91)
var material_label := ""
var title := ""
var status := ""
var help := ""
var progress := 0.0
var heading := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func describe(clip: String, at: float, duration: float, rate: float, paused: bool) -> void:
	heading = "PRIVATE REVIEW"
	if material_label:
		heading += "     /     " + material_label.to_upper()
	title = clip
	status = "%06.3f s    /    %.3f s       " % [at, duration]
	status += "PAUSED" if paused else "%.2f×" % rate
	progress = at / duration
	help = "P  Pause      ← / →  Step      T  Speed      Q / E  Turn      Wheel  Zoom"
	if material_label:
		help += "      M  Material"
	help += "      R  Reset      H  Hide"
	queue_redraw()


func error(reason: String) -> void:
	heading = "LONE STAR     /     MUTANT LAB"
	title = "Private source required"
	status = "Viewer inactive"
	help = reason
	queue_redraw()


func _draw() -> void:
	# Keep the ground plane around the feet clear for contact review.
	var k := clampf(minf(size.x / 1280.0, size.y / 720.0), 0.5, 1.5)
	var w := size.x / k
	draw_set_transform(Vector2(0, size.y - 174 * k), 0, Vector2.ONE * k)
	var clear := Color(INK, 0)
	draw_polygon(PackedVector2Array([Vector2(0, 130), Vector2(w, 130), Vector2(w, 174), Vector2(0, 174)]),
		PackedColorArray([clear, clear, INK, INK]))
	draw_rect(Rect2(30, 0, 348, 108), INK)
	draw_rect(Rect2(30, 0, 3, 108), AMBER)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(50, 27), heading, HORIZONTAL_ALIGNMENT_LEFT, 315, 13, AMBER)
	draw_string(font, Vector2(49, 63), title, HORIZONTAL_ALIGNMENT_LEFT, 315, 26, PAPER)
	draw_string(font, Vector2(50, 90), status, HORIZONTAL_ALIGNMENT_LEFT, 315, 16, PAPER)
	draw_string(font, Vector2(31, 160), help, HORIZONTAL_ALIGNMENT_LEFT, w - 62, 15, PAPER)
	draw_rect(Rect2(0, 171, w * progress, 3), AMBER)
