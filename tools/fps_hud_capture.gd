extends SceneTree

# Actual game HUD proof: live gameplay camera and actual Field Pad verb.
var folder := OS.get_environment("FPS_QA_DIR")


func _initialize() -> void:
	capture.call_deferred()


func capture() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		push_error("FPS capture needs Forward+ display")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var mode := args[0] if not args.is_empty() else "desktop"
	var expected := Vector2i(390,844) if mode == "compact" else Vector2i(1280,720)
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	var game = zone.get_node("Game")
	var player: FPSController = game.player
	player.process_mode = Node.PROCESS_MODE_DISABLED
	for child in player.get_children():
		if child.get_script() == preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	player.position = Vector3(4,.003,15)
	player.rotation.y = 0
	player.camera.rotation.x = 0
	player.camera.make_current()
	# State changes use live game methods; no fake HUD text or copied screenshots.
	await physics_frame
	game.hud.update_info(game)
	for frame in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	if not save_frame(mode+"_fps",expected):
		quit(2)
		return
	game.pad.open(0)
	game.hud.update_info(game)
	for frame in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	if not save_frame(mode+"_field_pad",expected):
		quit(3)
		return
	quit(0)


func save_frame(id: String, expected: Vector2i) -> bool:
	var image := root.get_texture().get_image()
	if image == null or image.get_size()!=expected or image.save_png(folder.path_join(id+".png"))!=OK:
		push_error("FPS capture size or file failure: "+id)
		return false
	print("FPS HUD CAPTURE PASS ",id," ",image.get_size())
	return true
