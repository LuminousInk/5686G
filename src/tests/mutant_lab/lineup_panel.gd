extends Control
## Pointer regions use the same layout as the visible controls. The overlay
## leaves the floor clear, even with the widest fitted footwear.

const AMBER := Color("ffb655")
const IVORY := Color("fff3dc")
const DIM := Color("c2c7bf")
const BASE := Color("101617f1")
const FAINT := Color("cecfbb40")
const SHADOW := Color("00000035")

var hits := {}
var count := 0
var selected := 0
var title := ""
var paused := false
var solo := false
var dusk := true
var equipped := true
var quality := 2
var problem := ""
var magnification := 1.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func hit(where: Vector2) -> String:
	if visible:
		for id in hits:
			if hits[id].has_point(where):
				return id
	return ""


func _text(at: Vector2, label: String, width: float, height: int, color: Color, centered := false) -> void:
	var align := HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	var font := ThemeDB.fallback_font
	# Set the font size in canvas units instead of magnifying small glyphs.
	if magnification != 1.0:
		draw_set_transform(Vector2.ZERO)
		at *= magnification
		width *= magnification
		height = roundi(height * magnification)
	while height > 13 and font.get_string_size(label, align, -1, height).x > width:
		height -= 1
	draw_string(font, at, label, align, width, height, color)
	if magnification != 1.0:
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * magnification)


func _plate(box: Rect2, color: Color, bevel := 10.0) -> void:
	var a := box.position
	var b := box.end
	var points := PackedVector2Array([a, Vector2(b.x - bevel, a.y), Vector2(b.x, a.y + bevel),
			b, Vector2(a.x + bevel, b.y), Vector2(a.x, b.y - bevel)])
	draw_colored_polygon(points, color)


func _key(id: String, label: String, point: Vector2, width: float, accent := false) -> void:
	var box := Rect2(point, Vector2(width, 60))
	# Round shared boundaries once in canvas space. Scaling origins and
	# widths separately can make adjacent keys intersect on portrait screens.
	var top := (box.position * magnification).round()
	hits[id] = Rect2(top, (box.end * magnification).round() - top)
	if accent:
		_plate(box.grow(-3), AMBER, 8)
	else:
		draw_line(point + Vector2(0, 12), point + Vector2(0, 48), FAINT, 1.0)
	var ink := BASE if accent else IVORY
	if id in ["next", "previous"]:
		var s := 1 if id == "next" else -1
		var center := box.get_center()
		var arrow := PackedVector2Array([center + Vector2(-5 * s, -10),
				center + Vector2(5 * s, 0), center + Vector2(-5 * s, 10)])
		draw_polyline(arrow, ink, 2.6, true)
	elif id == "panel":
		for offset in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var p: Vector2 = box.get_center() + offset * 12
			draw_line(p, p - offset * Vector2(8, 0), IVORY, 2)
			draw_line(p, p - offset * Vector2(0, 8), IVORY, 2)
		draw_circle(box.get_center(), 4, AMBER)
	else:
		_text(point + Vector2(6, 37), label, width - 12, 18, ink, true)


func _portrait(extent: Vector2) -> void:
	var width := extent.x - 56.0
	var bar := Vector2(28, extent.y - 164)
	_plate(Rect2(bar + Vector2(0, 4), Vector2(width, 142)), SHADOW, 15)
	_plate(Rect2(bar, Vector2(width, 142)), BASE, 14)
	draw_rect(Rect2(bar + Vector2(18, 0), Vector2(84, 3)), AMBER)
	_key("previous", "", bar + Vector2(7, 7), 76)
	_key("next", "", bar + Vector2(width - 83, 7), 76)
	_text(bar + Vector2(101, 45), "%02d" % (selected + 1), 50, 24, AMBER)
	_text(bar + Vector2(154, 45), title, width - 254, 24, IVORY)
	draw_line(bar + Vector2(8, 71), bar + Vector2(width - 8, 71), FAINT, 1)
	var third := (width - 16) / 3.0
	var row := bar + Vector2(8, 76)
	_key("focus", "Lineup" if solo else "Inspect", row, third, true)
	_key("react", "Reaction", row + Vector2(third, 0), third)
	_key("pause", "Play" if paused else "Pause", row + Vector2(2 * third, 0), third)


func _draw() -> void:
	hits.clear()
	magnification = 1.0
	if not problem.is_empty():
		var at := size * 0.5
		_plate(Rect2(at - Vector2(394, 83), Vector2(788, 166)), BASE)
		_text(at + Vector2(-358, -19), "Lineup unavailable", 716, 25, AMBER)
		_text(at + Vector2(-358, 27), problem, 716, 19, IVORY)
		return
	if count < 2:
		return
	var compact := size.aspect() < 1.0
	magnification = minf(1.72, size.x / 766.0) if compact else 1.0
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * magnification)
	var extent := size / magnification
	var brand := Rect2(28, 22, 250, 62)
	_plate(brand, BASE)
	for i in 3:
		var x := 47.0 + 10 * i
		var y := 50.0 - (i % 2) * 11
		draw_colored_polygon(PackedVector2Array([Vector2(x, 66), Vector2(x, y),
				Vector2(x + 7, y - 5), Vector2(x + 7, 66)]), AMBER)
	_text(Vector2(91, 48), "FOUNDRY", 174, 19, IVORY)
	_text(Vector2(91, 69), "PRIVATE  /  %02d OUTFITS" % count, 178, 13, AMBER)
	var bar := Vector2(extent.x - 473, 22)
	_plate(Rect2(bar, Vector2(445, 60)), BASE)
	_key("gear", "Gear on" if equipped else "Gear off", bar + Vector2(8, 0), 110)
	_key("heat", ["Heat off", "Low heat", "Full heat"][quality], bar + Vector2(118, 0), 135)
	_key("light", "Daylight" if dusk else "Dusk", bar + Vector2(253, 0), 116)
	_key("panel", "", bar + Vector2(369, 0), 70)
	if compact:
		_portrait(extent)
		return
	var width := minf(1168.0, size.x - 60)
	bar = Vector2((size.x - width) * 0.5, size.y - 92)
	_plate(Rect2(bar + Vector2(0, 4), Vector2(width, 74)), SHADOW, 15)
	_plate(Rect2(bar, Vector2(width, 74)), BASE, 14)
	draw_rect(Rect2(bar + Vector2(18, 0), Vector2(84, 3)), AMBER)
	var controls := width - 575
	var origin := bar + Vector2(7, 7)
	_key("previous", "", origin, 74)
	_text(bar + Vector2(94, 35), "%02d" % (selected + 1), 46, 21, AMBER)
	_text(bar + Vector2(145, 35), title, controls - 165, 21, IVORY)
	var help := "Drag to turn     /     Pinch or scroll to zoom" if solo else "Select a wearer to inspect the fit"
	_text(bar + Vector2(95, 58), help, controls - 112, 15, DIM)
	var next := bar + Vector2(controls, 7)
	_key("next", "", next, 74)
	_key("focus", "Lineup" if solo else "Inspect", next + Vector2(90, 0), 164, true)
	_key("react", "Reaction", next + Vector2(266, 0), 157)
	_key("pause", "Play" if paused else "Pause", next + Vector2(423, 0), 139)
