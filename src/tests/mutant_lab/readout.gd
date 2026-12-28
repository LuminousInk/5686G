extends Control

const AMBER := Color("ffc16d")
const PAPER := Color("fff4db")
var title := ""
var status := ""
var help := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func describe(actor: Dictionary, index: int, action: String, paused: bool) -> void:
	title = actor.name
	status = "%02d    /    %s     •     %s" % [index + 1, actor.faction.to_upper(), action.to_upper()]
	if paused:
		status += "    II"
	help = "1–8  Select     Space  Motion     Q / E  Turn     P  Pause     R  Reset     H  Hide"
	queue_redraw()


func error(reason: String) -> void:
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
