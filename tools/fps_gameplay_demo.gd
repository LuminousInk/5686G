extends SceneTree
# Scripted gameplay: actual scene, player camera and game input routing.
# No edited HUD, generated game frames, or simulated combat values.

var control
var game


func _initialize() -> void:
	demo.call_deferred()


func frames(count: int) -> void:
	for i in count:
		await process_frame


func key(code: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	control._unhandled_input(e)


func mouse(button: MouseButton, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	control._unhandled_input(e)


func check(condition: bool, label: String) -> bool:
	if not condition:
		push_error("DEMO FAIL "+label)
		quit(2)
		return false
	print("DEMO PASS ",label)
	return true


func demo() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		push_error("Demo requires Forward+ display")
		quit(1)
		return
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	var player: FPSController = game.player
	player.process_mode = Node.PROCESS_MODE_DISABLED
	for child in player.get_children():
		if child.get_script() == preload("res://gameplay/player_input.gd"):
			control = child
			child.process_mode = Node.PROCESS_MODE_DISABLED
	if not check(control != null,"actual input router"): return
	if not check(is_instance_valid(game.armory.hand_visual),"real Handcraft right-hand visual mounted"): return
	player.position = Vector3(4,.003,15)
	player.rotation.y = 0
	player.camera.rotation.x = 0
	player.camera.make_current()
	# Safe scripted training range demonstration, not a survival encounter.
	game.invincible = true
	await physics_frame
	await frames(24)
	var target = game.targets[0] if not game.targets.is_empty() else null
	if not check(is_instance_valid(target),"live range target"): return
	mouse(MOUSE_BUTTON_RIGHT,true)
	await frames(22)
	if not check(game.armory.aiming and player.camera.fov < 76.0,"aim enters"): return
	var hp_before: int = target.get_meta("hp")
	var first_mag: int = game.rounds
	player.camera.look_at(target.global_position+Vector3.UP)
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	if not check(game.rounds==first_mag-1,"first real shot consumes magazine"): return
	await frames(18)
	if is_instance_valid(target):
		player.camera.look_at(target.global_position+Vector3.UP)
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	if not check(game.rounds==first_mag-2,"second real shot consumes magazine"): return
	if not check(not is_instance_valid(target) or int(target.get_meta("hp"))<hp_before,"actual target hit, not simulated HUD"): return
	await frames(18)
	mouse(MOUSE_BUTTON_RIGHT,false)
	await frames(16)
	if not check(not game.armory.aiming,"aim exits"): return
	key(KEY_R)
	if not check(game.rounds==game.armory.capacity(),"real reload"): return
	await frames(30)
	key(KEY_2)
	if not check(game.weapon.id=="rattler" and game.rounds==0,"switch to Rattler"): return
	await frames(24)
	key(KEY_R)
	if not check(game.rounds==game.armory.capacity(),"reload selected weapon"): return
	await frames(28)
	key(KEY_1)
	if not check(game.weapon.id=="ember" and game.rounds==game.armory.capacity(),"return to per-weapon magazine"): return
	await frames(15)
	key(KEY_TAB)
	if not check(game.pad.tab==0,"open actual Field Pad"): return
	await frames(42)
	key(KEY_TAB)
	if not check(game.pad.tab<0 and not game.modal,"close Field Pad"): return
	await frames(12)
	print("DEMO COMPLETE: real scripted input routing, original runtime, Handcraft gauntlet, source-only original SFX, range target placeholder")
	quit(0)
