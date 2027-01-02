extends "res://tests/first_watch_intro_handoff_continue_native.gd"

# Detached actual get-up ONLY software draw/PNG witness. No route, Bell,
# combat or signed campaign claim; same real source rendering metrics.
func v3(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func draw_sample(label: String) -> bool:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="gl_compatibility" or paused or Engine.time_scale!=1.0:
		return false
	var game = watch.game
	var camera: Camera3D = game.player.camera
	if not is_instance_valid(camera) or not camera.current or root.size!=Vector2i(915,412):
		return false
	var tr: Transform3D=camera.global_transform
	var view: Array=[v3(tr.origin),v3(tr.basis.x),v3(tr.basis.y),v3(tr.basis.z)]
	var initial_player: Vector3=game.player.global_position
	var initial_fov: float=camera.fov
	for i in 12:
		await RenderingServer.frame_post_draw
		var count: int=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		if count<=0 or watch.game!=game or camera.global_transform.origin.distance_to(tr.origin)>.03 or camera.global_transform.basis.x.distance_to(tr.basis.x)>.001 or camera.global_transform.basis.y.distance_to(tr.basis.y)>.001 or camera.global_transform.basis.z.distance_to(tr.basis.z)>.001 or game.player.global_position.distance_to(initial_player)>.03 or absf(camera.fov-initial_fov)>.001:
			return false
		print("CAMP_COST_FRAME ",JSON.stringify({"checkpoint":label,"frame":i,"draws":count,"visible":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"shadow":root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"canvas":root.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),"triangles":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"memory_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),"camera":view,"actual_camera":[v3(camera.global_transform.origin),v3(camera.global_transform.basis.x),v3(camera.global_transform.basis.y),v3(camera.global_transform.basis.z)],"player":v3(game.player.global_position),"fov":camera.fov,"physical":[root.size.x,root.size.y],"logical":[root.get_visible_rect().size.x,root.get_visible_rect().size.y],"quality":GameSettings.value("quality"),"day":game.convoy.day,"phase":watch.opening.phase,"active":game.yard.defense.active,"armed":game.director.opening_armed}))
		if i==0:
			var capture_dir: String=OS.get_environment("CAMP_RENDER_CAPTURE_DIR")
			var png: String=capture_dir.path_join(label+".png")
			if capture_dir.is_empty() or not capture_dir.is_absolute_path() or not DirAccess.dir_exists_absolute(capture_dir) or FileAccess.file_exists(png):
				return false
			var shot: Image=root.get_texture().get_image()
			if shot==null or shot.get_width()!=915 or shot.get_height()!=412 or shot.get_format() not in [Image.FORMAT_RGB8,Image.FORMAT_RGBA8] or shot.save_png(png)!=OK:
				return false
			print("CAMP_COST_PNG ",JSON.stringify({"checkpoint":label,"frame":0,"width":shot.get_width(),"height":shot.get_height(),"format":shot.get_format(),"sha256":FileAccess.get_sha256(png)}))
		await process_frame
	return true


func partial_opening(host) -> bool:
	panel = host.startup.title
	await tap("new")
	if not expect(await wait_for(func():return is_instance_valid(host.game) and is_instance_valid(host.game.watch),5000),"ordinary New arrives in real Watch"):
		return false
	watch = host.game.watch
	var o = watch.opening
	if not expect(o.phase=="treatment" and o.intro==null and o.ward!=null and watch.camp.treating and watch.sub.visible and watch.sub.cue=="Skip treatment" and no_campaign_write(),"ordinary Doc starts, exact skip prompt and unsigned state"):
		return false
	key(KEY_F1)
	await frames(2)
	var paused_time: float=o.time
	if not expect(watch.pause.visible and watch.sub.visible and watch.pause.list.has("resume") and not watch.pause.list.has("save") and not watch.pause.list.has("load"),"unsigned treatment Pause does not expose checkpoint actions"):
		return false
	await frames(12)
	if not expect(is_equal_approx(o.time,paused_time) and o.phase=="treatment" and no_campaign_write(),"Pause holds exact medical phase and no checkpoint"):
		return false
	panel=watch.pause
	await tap("resume")
	if not expect(not watch.pause.visible and o.phase=="treatment" and watch.sub.cue=="Skip treatment","ordinary Resume returns to Doc"):
		return false
	await subtitle_tap("advance")
	if not expect(o.phase=="treatment" and o.time>=20.49 and watch.sub.cue=="Get up" and o.ward!=null and no_campaign_write(),"Skip treatment leaves separate Get up cue"):
		return false
	await subtitle_tap("advance")
	if not expect(await wait_for(func():return o.phase.is_empty() and o.ward==null,240),"Get up completes separate rise"):
		return false
	if not expect(not watch.camp.treating and not watch.busy() and no_campaign_write(),"physical ward released with unsigned ordinary player"):
		return false
	return true

func run() -> void:
	var scratch:=OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if not expect(not scratch.is_empty() and ProjectSettings.globalize_path("user://").begins_with(scratch+"/") and not FileAccess.file_exists(ConvoyState.SLOT) and archive_names().is_empty() and not Intro.requested() and not FileAccess.file_exists(Intro.PATH) and DisplayServer.get_name()!="headless","fresh actual public graphics partial opening"):
		quit(2)
		return
	root.size=Vector2i(1280,720)
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		quit(2)
		return
	await scene_changed
	await frames(4)
	if not await partial_opening(current_scene):
		quit(2)
		return
	root.size=Vector2i(915,412)
	await frames(12)
	var game=watch.game
	if not expect(not game.convoy.active() and not watch.busy() and not game.yard.defense.active and not game.director.opening_armed and no_campaign_write(),"actual ordinary get-up only, no signed state or defense"):
		quit(2)
		return
	if not await draw_sample("get_up"):
		print("CAMP_COST_HOLD getup_partial_capture")
		quit(2)
		return
	print("CAMP_COST_GET_UP_PARTIAL_COMPLETE no_gate_or_signed_route_claim=true")
	await current_scene.shutdown()
