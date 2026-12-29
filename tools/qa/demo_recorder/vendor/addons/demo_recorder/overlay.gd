extends CanvasLayer
## Small REC / PLAY status line in the top-left corner.

var _label: Label


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(2, 2)
	_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 2)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.6)
	back.set_content_margin_all(2)
	_label.add_theme_stylebox_override("normal", back)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	get_viewport().size_changed.connect(_fit)
	_fit()
	visible = false


func show_text(text: String) -> void:
	visible = not text.is_empty()
	if _label.text != text:
		_label.text = text
		_fit()


func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var font_size := maxi(10, int(view.y / 40.0))
	_label.add_theme_font_size_override("font_size", font_size)
	# Size the box to the text; wraps only when it would run off the right edge.
	var font := _label.get_theme_font("font")
	var pad := 4.0 + 2.0 * _label.get_theme_constant("outline_size")
	var max_width := view.x - 4.0
	var one_line := font.get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + pad
	var wraps := one_line > max_width
	_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY if wraps else TextServer.AUTOWRAP_OFF
	var width := max_width if wraps else one_line
	var text_size := font.get_multiline_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, width - pad, font_size,
		-1, TextServer.BREAK_MANDATORY | TextServer.BREAK_GRAPHEME_BOUND if wraps else TextServer.BREAK_MANDATORY)
	_label.custom_minimum_size = Vector2.ZERO
	_label.size = Vector2(width, text_size.y + 4.0)
