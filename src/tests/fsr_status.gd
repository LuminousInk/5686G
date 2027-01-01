extends SceneTree

# Actual Compatibility settings presentation; other renderer rows are pure matrix.
# godot --headless --rendering-method gl_compatibility --path src -s res://tests/fsr_status.gd
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("FSR_STATUS ", "PASS " if ok else "FAIL ", label)
	if ok:
		passed += 1
	else:
		failed += 1


func run() -> void:
	var prior := GameSettings.book.duplicate(true)
	check(RenderingServer.get_current_rendering_method()=="gl_compatibility","actual Compatibility renderer")
	GameSettings.book.fsr = 1.
	GameSettings.book.fsr_scale = .7
	var options := GameSettings.book.duplicate(true)
	check(GameSettings.text("fsr")=="Forward+ only" and GameSettings.text("fsr_scale")=="Forward+ only","both unavailable rows report Forward+ requirement when preference enabled")
	check(GameSettings.book==options,"reading unavailable labels does not alter saved preferences")
	GameSettings.book.fsr = 0.
	GameSettings.book.fsr_scale = .77
	options = GameSettings.book.duplicate(true)
	check(GameSettings.text("fsr")=="Forward+ only" and GameSettings.text("fsr_scale")=="Forward+ only" and GameSettings.book==options,"unavailable rows and held off/scale preferences remain stable")
	check(GameSettings.fsr_availability("mobile","Android")=="Forward+ only" and GameSettings.fsr_availability("gl_compatibility","Windows")=="Forward+ only","policy: Mobile and Compatibility are unsupported")
	check(GameSettings.fsr_availability("forward_plus","headless")=="N/A" and GameSettings.fsr_availability("forward_plus","Windows").is_empty(),"policy: Forward+ headless unavailable, actual graphical branch keeps existing format")
	GameSettings.book.quality = 1.
	GameSettings.book.fov = 78.
	GameSettings.book.visual_preset = 0.
	check(GameSettings.text("quality")=="Medium" and GameSettings.text("fov")=="78" and GameSettings.text("visual_preset").begins_with("Claude"),"other actual settings labels unchanged")
	GameSettings.book = prior.duplicate(true)
	check(GameSettings.book==prior,"original in-memory settings restored; no save call")
	print("FSR_STATUS_RESULT passed=%d failed=%d" % [passed,failed])
	quit(1 if failed else 0)
