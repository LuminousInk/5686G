extends SceneTree
var game
var player
var touch
var out := OS.get_environment("BETA_MOBILE_CAPTURE")
func _initialize() -> void:
	run.call_deferred()
func frame(n: int = 5) -> void:
	for i in range(n):
		await process_frame
		await RenderingServer.frame_post_draw
func shot(id: String) -> bool:
	var im := root.get_texture().get_image()
	return not im.is_empty() and im.save_png(out.path_join(id+".png"))==OK
func tap(id: String) -> bool:
	for b in touch.buttons:
		if b.id==id:
			var p: Vector2=b.rect.get_center()
			var e := InputEventScreenTouch.new()
			e.index=21
			e.position=p
			e.pressed=true
			touch._input(e)
			e.pressed=false
			touch._input(e)
			await frame()
			return true
	return false
func run() -> void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="mobile" or out.is_empty():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var scene := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene=scene
	game=scene.get_node("Game")
	player=scene.get_node("Player")
	touch=game.get_node("TouchControls")
	await frame(10)
	if not touch.enabled or not shot("01-mobile-spawn"):
		quit(2)
		return
	player.position=Vector3(-8,.003,-15)
	player.rotation.y=0
	player.camera.rotation.x=-.36
	await frame()
	if not shot("02-mobile-ticket-human"):
		quit(5)
		return
	if game.focus()!="Talk to Ticket" or not await tap("interact") or not shot("02-mobile-dialogue"):
		quit(3)
		return
	if not await tap("close") or not await tap("pad") or not shot("03-mobile-field-pad"):
		quit(4)
		return
	print("MOBILE_VISUAL_RECEIPT real Mobile renderer, ", root.size, " 3 touch layout frames, desktop software Vulkan; no Android device claim")
	quit(0)
