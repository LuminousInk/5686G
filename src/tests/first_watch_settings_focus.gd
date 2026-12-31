extends SceneTree

# XDG_DATA_HOME=$(mktemp -d) godot --headless --path src -s res://tests/first_watch_settings_focus.gd
# Drive the shipped title, including switching from touch to a physical control.
const Prefs = preload("res://first_watch/ui/preferences.gd")
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failed += 1


func press(code: int) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)
	await process_frame


func pad(button: JoyButton) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		root.push_input(event,true)
	await process_frame


func tap(at: Vector2, cancel := false) -> void:
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.index = 1
		event.pressed = down
		event.canceled = cancel and not down
		root.push_input(event,true)
	await process_frame


func run() -> void:
	if DisplayServer.get_name()!="headless" or FileAccess.file_exists(ConvoyState.SLOT):
		print("Requires a fresh headless profile")
		quit(2)
		return
	OS.set_environment("LONESTAR_FIRST_WATCH","1")
	OS.set_environment("LONESTAR_FRONT","1")
	OS.set_environment("LONESTAR_TOUCH","1")
	root.size = Vector2i(480,320)
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		quit(2)
		return
	await scene_changed
	var beta = current_scene
	for i in 3:
		await process_frame
	if not is_instance_valid(beta.startup):
		print("FAIL First Watch startup")
		quit(2)
		return
	var title = beta.startup.title
	for i in 5:
		if title.cursor=="settings":
			break
		await press(KEY_DOWN)
	if not title.visible or title.cursor!="settings" or not title.compact_layout:
		print("FAIL compact title Settings entry ",title.cursor," ",title.size)
		quit(2)
		return
	await press(KEY_ENTER)
	await process_frame
	var panel = title.options
	if not panel.visible or not panel.targets.has("+contrast"):
		print("FAIL opening compact Settings")
		quit(2)
		return
	check(panel.cursor=="motion" and panel.cursor in panel.links,"Camera movement has initial focus")
	await pad(JOY_BUTTON_A)
	check(Prefs.value("motion")=="Reduced" and panel.cursor=="motion","A adjusts the focused setting")
	await pad(JOY_BUTTON_DPAD_LEFT)
	check(Prefs.value("motion")=="Full" and panel.cursor=="motion","Left restores Camera movement")
	var canvas: Transform2D = panel.get_global_transform_with_canvas()
	await tap(canvas * panel.targets["+contrast"].get_center())
	check(Prefs.value("contrast")=="High" and panel.cursor=="contrast","tap + Display contrast")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(panel.cursor=="text","Down after touch reaches Caption size, got "+panel.cursor)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(Prefs.value("text")=="Large" and Prefs.value("motion")=="Full","Right adjusts only Caption size")
	var minus: Vector2 = panel.targets["-text"].get_center()
	var plus: Vector2 = panel.targets["+text"].get_center()
	await tap(canvas * minus.lerp(plus,.5))
	check(Prefs.value("text")=="Large","tapping the label does not adjust the setting")
	await tap(canvas * minus)
	check(Prefs.value("text")=="Regular","minus still decreases Caption size")
	await tap(canvas * plus,true)
	await press(KEY_UP)
	check(Prefs.value("text")=="Regular" and panel.cursor=="contrast","Up after a canceled tap keeps row order")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(panel.cursor=="sensitivity" and panel.cursor in panel.links,"Controls opens on Mouse sensitivity")
	var fov := GameSettings.fov
	var sensitivity := GameSettings.sensitivity
	await press(KEY_DOWN)
	await press(KEY_RIGHT)
	check(GameSettings.fov==fov+1 and GameSettings.sensitivity==sensitivity,"keyboard adjusts Field of view")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(panel.cursor=="vibration","Down after adjustment reaches Controller vibration, got "+panel.cursor)
	root.size = Vector2i(390,844)
	for i in 3:
		await process_frame
	await press(KEY_TAB)
	await process_frame
	check(panel.size==Vector2(390,844) and panel.cursor=="master","portrait Audio opens on Master volume")
	await pad(JOY_BUTTON_DPAD_UP)
	check(panel.cursor=="back","Up wraps to Done")
	await pad(JOY_BUTTON_A)
	check(not panel.visible,"Done closes compact Settings")
	root.size = Vector2i(1280,720)
	for i in 3:
		await process_frame
	await press(KEY_ENTER)
	await process_frame
	await press(KEY_DOWN)
	check(not title.compact_layout and panel.visible and panel.cursor=="contrast","desktop still advances one setting")
	await pad(JOY_BUTTON_B)
	check(not panel.visible and title.cursor=="settings","Back returns to Settings on the title")
	print("FIRST_WATCH_SETTINGS_FOCUS failed=",failed)
	await beta.shutdown()
	if failed:
		quit(2)
