class_name FeelPanel
extends PanelContainer

# F8: live sliders for every weapon feel value. The game keeps running so each change can be tried at once.
var game
var list := VBoxContainer.new()
var figures := {}


func _init(session) -> void:
	game = session
	name = "FeelPanel"
	theme = GameShell.THEME
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_right = -24
	offset_left = -24
	add_child(list)


func toggle() -> void:
	visible = not visible
	if visible:
		build()
	elif not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	game.sounds.cue("click")


func build() -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var title := Label.new()
	title.text = "FEEL"
	list.add_child(title)
	for row in Feel.sliders():
		var line := HBoxContainer.new()
		var label := Label.new()
		label.text = String(row[0]).capitalize().replace("Ads","ADS").replace("Fov","FOV").replace("Sfx","SFX")
		label.custom_minimum_size.x = 150
		line.add_child(label)
		var slide := HSlider.new()
		slide.min_value = row[1]
		slide.max_value = row[2]
		slide.step = row[3]
		slide.value = Feel.live.get(row[0])
		slide.custom_minimum_size.x = 170
		slide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(slide)
		var figure := Label.new()
		figure.custom_minimum_size.x = 64
		figure.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		figure.text = str(snappedf(slide.value,.01))
		line.add_child(figure)
		slide.value_changed.connect(func(to: float):
			Feel.live.set(row[0],to)
			figure.text = str(snappedf(to,.01)))
		list.add_child(line)
	var foot := HBoxContainer.new()
	for spec in [["Save",keep],["Defaults",reset],["Close",toggle]]:
		var button := Button.new()
		button.text = spec[0]
		button.pressed.connect(spec[1])
		foot.add_child(button)
	list.add_child(foot)


func keep() -> void:
	game.notify("Feel saved" if Feel.live.save() else "Could not save")
	game.sounds.cue("click")


func reset() -> void:
	Feel.live.adopt(Feel.shipped)
	game.sounds.cue("click")
	build()
