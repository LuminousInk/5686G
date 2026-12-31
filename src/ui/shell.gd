class_name GameShell
extends CanvasLayer

# Title, pause, load and settings. One column of words on the left, the world behind it.
# Only the real game scene shows it by itself; captures and other hosts stay clear.
const THEME := preload("res://ui/themes/lone_star_amber.tres")
const WIDE := 430.0
static var greeted := false
var game
var page := ""
var root := Control.new()
var shade := ColorRect.new()
var lines := Control.new()
var column := VBoxContainer.new()
var values := {}
var setting_scroll: ScrollContainer
var setting_status: Label
var back := ""
var feel_panel: FeelPanel


func _init(session) -> void:
	game = session
	name = "GameShell"
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	root.theme = THEME
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.hide()
	add_child(root)
	shade.color = Color("141612")
	shade.color.a = .88
	root.add_child(shade)
	lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.draw.connect(func():
		for y in range(0,int(shade.size.y),4):
			lines.draw_rect(Rect2(0,y,shade.size.x,1),Color(0,0,0,.2))
		lines.draw_rect(Rect2(shade.size.x,0,2,shade.size.y),HudArt.INK))
	root.add_child(lines)
	root.add_child(column)
	column.add_theme_constant_override("separation",4)
	root.resized.connect(arrange)
	feel_panel = FeelPanel.new(game)
	add_child(feel_panel)
	begin.call_deferred()


func begin() -> void:
	GameSettings.restore(game)
	if not greeted and owns_scene():
		open("title")


func owns_scene() -> bool:
	return DisplayServer.get_name()!="headless" and get_tree().current_scene==game.get_parent()


func opened() -> bool:
	return page!="" or (feel_panel and feel_panel.visible)


# Text and rows grow with the window, and the column fills a narrow one.
func arrange() -> void:
	var unit := clampf(minf(root.size.y/720,root.size.x/760),.7,2.4)
	root.theme = THEME if is_equal_approx(unit,1) else scaled(unit)
	var wide := minf((WIDE if page!="settings" else 620)*unit,root.size.x-40*unit)
	shade.size = Vector2(minf(wide+96*unit,root.size.x),root.size.y)
	lines.queue_redraw()
	column.position = Vector2(48*unit if root.size.x>wide+96*unit else 20*unit,0)
	column.size = Vector2(wide,0)
	if is_instance_valid(setting_scroll):
		setting_scroll.custom_minimum_size.y = maxf(100.,root.size.y-196.*unit)
	place.call_deferred()


func place() -> void:
	column.size.y = 0
	column.position.y = maxf(16,(root.size.y-column.get_combined_minimum_size().y)*.5)


func scaled(unit: float) -> Theme:
	var copy: Theme = THEME.duplicate()
	copy.default_font_size = roundi(20*unit)
	return copy


func open(id: String) -> void:
	page = id
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	values.clear()
	setting_scroll = null
	setting_status = null
	match id:
		"title":
			back = "title"
			heading("FALLOUT","LONE STAR",46)
			entry("Continue",resume_save,has_save())
			entry("New Game",new_game)
			entry("Load",open.bind("load"),has_save())
			entry("Settings",open.bind("settings"))
			entry("Quit",func(): get_tree().quit())
		"pause":
			back = "pause"
			heading("Brazos Boneyard","PAUSED",34)
			entry("Resume",close)
			entry("Save",save)
			entry("Load",open.bind("load"),has_save())
			entry("Settings",open.bind("settings"))
			entry("Return to Title",to_title)
		"load":
			heading("Unsaved progress is lost","LOAD",34)
			entry(describe(),resume_save,has_save())
			entry("Back",open.bind(back))
		"settings":
			heading("","SETTINGS",34)
			setting_scroll = ScrollContainer.new()
			setting_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			setting_scroll.follow_focus = true
			column.add_child(setting_scroll)
			var options := VBoxContainer.new()
			options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			options.add_theme_constant_override("separation",4)
			setting_scroll.add_child(options)
			for option in GameSettings.ROWS:
				option_row(option,options)
			setting_status = Label.new()
			setting_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			column.add_child(setting_status)
			refresh()
			entry("Back",open.bind(back))
	root.show()
	arrange()
	game.hud.hide()
	if back=="title":
		game.armory.view.hide()
	if id=="settings" and is_instance_valid(setting_scroll):
		setting_scroll.get_child(0).get_child(0).get_child(1).grab_focus()
		return
	for child in column.get_children():
		var first: Control = child if child is Button else null
		if child is HBoxContainer:
			first = child.get_child(1)
		if first and not (first is Button and first.disabled):
			first.grab_focus()
			break


func close() -> void:
	page = ""
	greeted = true
	root.hide()
	game.hud.show()
	get_tree().paused = false


func heading(small: String, large: String, size: int) -> void:
	for spec in [[small,20],[large,size]]:
		if spec[0]:
			var label := Label.new()
			label.text = spec[0]
			label.add_theme_font_size_override("font_size",roundi(spec[1]*clampf(minf(root.size.y/720,root.size.x/760),.7,2.4)))
			label.add_theme_color_override("font_color",HudArt.GAUGE if spec[0]==large else HudArt.INK)
			column.add_child(label)
	column.add_child(HSeparator.new())


func entry(text: String, action: Callable, enabled := true) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.disabled = not enabled
	button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	button.pressed.connect(func():
		game.sounds.cue("click")
		action.call())
	button.focus_entered.connect(func(): game.sounds.cue("move"))
	button.mouse_entered.connect(func():
		if enabled:
			button.grab_focus())
	column.add_child(button)


func option_row(option: Array, options: VBoxContainer) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",14)
	var label := Label.new()
	label.text = option[1]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_stretch_ratio = 1.15
	line.add_child(label)
	var id: String = option[0]
	if option[6]:
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func():
			GameSettings.nudge(game,id,1)
			game.sounds.cue("click")
			refresh())
		line.add_child(button)
		values[id] = button
	else:
		var slide := HSlider.new()
		slide.min_value = option[3]
		slide.max_value = option[4]
		slide.step = option[5]
		slide.value = GameSettings.value(id)
		slide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slide.size_flags_stretch_ratio = .72
		slide.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slide.value_changed.connect(func(to: float):
			GameSettings.change(game,id,to)
			refresh())
		slide.drag_ended.connect(func(_moved): game.sounds.cue("click"))
		line.add_child(slide)
		var figure := Label.new()
		figure.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		figure.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		figure.size_flags_stretch_ratio = .22
		line.add_child(figure)
		values[id] = figure
	options.add_child(line)
	refresh()


func refresh() -> void:
	for id in values:
		values[id].text = GameSettings.text(id)
	if is_instance_valid(setting_status):
		setting_status.text = "Preset saved; applies after the storm clears." if GameSettings.visual_pending else "Alternate preset unavailable." if GameSettings.visual_unavailable else ""
		setting_status.visible = not setting_status.text.is_empty()


func has_save() -> bool:
	return FileAccess.file_exists(game.saves.slot)


func describe() -> String:
	if not has_save():
		return "No save yet"
	var zone := int(Time.get_time_zone_from_system().bias)*60
	var stamp := Time.get_datetime_dict_from_unix_time(FileAccess.get_modified_time(game.saves.slot)+zone)
	return "Randy   %04d-%02d-%02d  %02d:%02d" % [stamp.year,stamp.month,stamp.day,stamp.hour,stamp.minute]


func new_game() -> void:
	if greeted:
		greeted = true
		get_tree().paused = false
		get_tree().reload_current_scene()
		return
	close()


func resume_save() -> void:
	close()
	game.notify("Loaded" if game.saves.load_game() else "No valid save")


func save() -> void:
	var done: bool = game.saves.save_game()
	close()
	game.notify("Saved" if done else "Cannot save now")


func to_title() -> void:
	greeted = false
	get_tree().paused = false
	get_tree().reload_current_scene()


func _input(event: InputEvent) -> void:
	if game.watch and (game.watch.busy() or not game.convoy.active()):
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F8:
		feel_panel.toggle()
		get_viewport().set_input_as_handled()
	elif feel_panel.visible and event.is_action_pressed("ui_cancel"):
		feel_panel.toggle()
		get_viewport().set_input_as_handled()
	elif page and event.is_action_pressed("ui_cancel"):
		if page=="pause":
			close()
		elif page!="title":
			open(back)
		get_viewport().set_input_as_handled()
