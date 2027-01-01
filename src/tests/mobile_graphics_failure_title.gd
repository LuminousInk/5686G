# Held source-only failure injection; never stage in APK. Requires qualified renderer source.
extends SceneTree
const FailedShell = preload("res://tests/mobile_graphics_failure_shell.gd")
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("GRAPHICS_REFUSAL ", "PASS " if ok else "FAIL ",label)
	if not ok:
		failed += 1

func press_enter() -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode=KEY_ENTER
		e.physical_keycode=KEY_ENTER
		e.pressed=down
		root.push_input(e,true)
		await process_frame

func run() -> void:
	var scratch: String = OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/"):
		quit(2)
		return
	var continuing: bool = OS.get_cmdline_user_args().has("--continue")
	var existed: bool = FileAccess.file_exists(ConvoyState.SLOT)
	var before: PackedByteArray = FileAccess.get_file_as_bytes(ConvoyState.SLOT) if existed else PackedByteArray()
	if continuing!=existed or (continuing and before.is_empty()):
		quit(2)
		return
	# Explicit test-only injection of the pre-Game compatibility HOLD.
	# No original asset, shader or production file is changed.
	var original: PackedScene = load("res://main.tscn") as PackedScene
	var shell: Node3D = FailedShell.new()
	var injected := PackedScene.new()
	if injected.pack(shell)!=OK:
		shell.free()
		quit(2)
		return
	shell.free()
	injected.take_over_path("res://main.tscn")
	if load("res://main.tscn")!=injected:
		quit(2)
		return
	if change_scene_to_file("res://beta/start.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	await process_frame
	var host = current_scene
	var host_id: int = host.get_instance_id()
	var expected: String = "continue" if continuing else "new"
	check(not host.owner_profile_requested() and host.startup.title.visible and host.startup.title.cursor==expected,"actual title accepts selected ordinary entry")
	await press_enter()
	for i in 240:
		if current_scene and current_scene.get_instance_id()!=host_id:
			break
		await process_frame
	var after = current_scene
	var returned: bool = after!=null and after.get_instance_id()!=host_id
	check(returned and is_instance_valid(after.startup) and after.startup.title.visible and not after.menu.loading,"actual title returned without live loading")
	check(returned and "Graphics setup" in after.startup.title.status and "checkpoint is unchanged" in after.startup.title.status,"truthful graphics refusal explains preserved checkpoint")
	check(not paused and not root.disable_3d,"viewport and pause restored")
	check(after!=null and not is_instance_valid(after.game),"failed world never admitted")
	check(FileAccess.file_exists(ConvoyState.SLOT)==existed and (not existed or FileAccess.get_file_as_bytes(ConvoyState.SLOT)==before),"checkpoint bytes unchanged")
	original.take_over_path("res://main.tscn")
	print("GRAPHICS_REFUSAL_RESULT ",failed)
	quit(1 if failed else 0)
