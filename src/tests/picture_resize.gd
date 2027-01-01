extends SceneTree

# Godot 4.6.3, headless Compatibility. No campaign, owner assets or save.
# godot --headless --rendering-method gl_compatibility --path src -s res://tests/picture_resize.gd
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PICTURE_RESIZE ", "PASS " if ok else "FAIL ", label)
	if ok:
		passed += 1
	else:
		failed += 1


func run() -> void:
	if not Picture.simple():
		check(false,"Compatibility renderer required")
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(1080,2400)
	root.add_child(view)
	view.msaa_3d = Viewport.MSAA_2X
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	view.mesh_lod_threshold = 3.0
	var front := Front.new()
	# The production Front owns this binding; no game/session is needed for it.
	front.tuned = true
	front.process_mode = Node.PROCESS_MODE_DISABLED
	view.add_child(front)
	var connections := view.size_changed.get_connections().size()
	var fps := Engine.max_fps
	var options := GameSettings.book.duplicate(true)
	front.bind_picture_view()
	front.bind_picture_view()
	check(view.size_changed.is_connected(front.resize_picture) and view.size_changed.get_connections().size()==connections+1,"exactly one production resize connection")
	var sizes := [Vector2i(1080,2400),Vector2i(2400,1080),Vector2i(844,390),Vector2i(390,844),Vector2i(1920,1080)]
	var expected := [[.35,.5,1.,540./844.,.5],
		[.35,2./3.,1.,720./844.,2./3.],
		[5./12.,25./27.,1.,1.,25./27.]]
	for level in 3:
		front.level = level
		front.resize_picture()
		for i in sizes.size():
			view.size = sizes[i]
			await process_frame
			check(is_equal_approx(view.scaling_3d_scale,expected[level][i]),"level %d viewport %s scale %.4f" % [level,sizes[i],view.scaling_3d_scale])
		check(front.level==level and view.msaa_3d==Viewport.MSAA_2X and view.scaling_3d_mode==Viewport.SCALING_3D_MODE_BILINEAR and is_equal_approx(view.mesh_lod_threshold,3.) and Engine.max_fps==fps and GameSettings.book==options,"resize leaves quality, AA, LOD, FPS and preferences unchanged")
	front.queue_free()
	await process_frame
	check(view.size_changed.get_connections().size()==connections,"disposed Front releases its resize connection")
	view.queue_free()
	await process_frame
	print("PICTURE_RESIZE_RESULT passed=%d failed=%d" % [passed,failed])
	quit(1 if failed else 0)
