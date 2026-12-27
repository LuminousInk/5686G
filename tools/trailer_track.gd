extends RefCounted


static func track(camera: Camera3D, id: String, aim: Vector3) -> bool:
	var start := camera.position
	var offset := aim-start
	var side := camera.basis.x*offset.length()*.14
	if id in ["paluxy","walk"]:
		side = Vector3.ZERO
	var push := offset*.085 if id!="relief" else offset*.045
	for frame in 30:
		var t := float(frame)/29.
		camera.position = start+(push+side)*t
		camera.look_at(aim+side*t*.35)
		await camera.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var file := OS.get_environment("TRAILER_DIR").path_join("%s%02d.png"%[id,frame])
		if camera.get_viewport().get_texture().get_image().save_png(file)!=OK:
			return false
	return true
