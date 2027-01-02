extends "first_fifteen.gd"
# Separate bounded ordinary public source route, no replacement of existing
# first_fifteen.gd or first_watch checkpoints. Only pantry images are emitted.
const PantryIntro = preload("res://first_watch/play/convoy_intro.gd")

func capture(label: String) -> void:
	if label.begins_with("pantry_"):
		await super(label)

func track_only(id: String) -> bool:
	if watch.overlay.pin!=id or not watch.overlay.position_3d.is_finite():
		await press(KEY_TAB)
		var tab := 3 if id in Posts.FINDS else 2 if id in Posts.JOBS else 0
		for i in tab: await press(KEY_RIGHT)
		var book=watch.logbook
		if not check(book.visible and book.tab==tab and id in book.entries,"actual public pantry log entry"):return false
		for i in book.entries.size():
			if book.selected==id:break
			await press(KEY_DOWN)
		if not check(book.selected==id,"actual pantry selected in log"):return false
		await press(KEY_E)
		if not await wait_for(func():return watch.overlay.visible and watch.overlay.pin==id and watch.overlay.position_3d.is_finite(),10,"pantry marker unavailable"):return false
	return true

func hit_locker(body: StaticBody3D) -> Dictionary:
	var eye: Vector3=game.player.camera.global_position
	var hit: Dictionary=game.ray(eye,eye-game.player.camera.global_basis.z*3.28,[game.player.get_rid()])
	if hit and hit.collider==body:return hit
	return {}

func face_locker(body: StaticBody3D) -> bool:
	var end:=wall()+4.
	while wall()<end and not stopped:
		look(body.global_position)
		await physics_frame
		var delta: Vector3=body.global_position-game.player.camera.global_position
		if delta.normalized().dot(-game.player.camera.global_basis.z)>.995 and not hit_locker(body).is_empty():return true
	return false

func pantry_view(tag: String,body: StaticBody3D,near: bool) -> bool:
	if not check(await face_locker(body),"actual ordinary player input faces pantry "+tag):return false
	var hit:=hit_locker(body)
	var camera: Camera3D=game.player.camera
	var distance_to_face: float=camera.global_position.distance_to(hit.position) if hit else INF
	if not check(camera==root.get_camera_3d() and hit and (distance_to_face>=1.2 and distance_to_face<=2.0 if near else distance_to_face>=2.3 and distance_to_face<=3.28),"actual ordinary ray and near/far distance "+tag):return false
	var shape:=body.find_children("*","CollisionShape3D",true,false)[0] as CollisionShape3D
	var box:=shape.shape as BoxShape3D
	if not check(box!=null and box.size==Vector3(1.,1.8,.6),"actual original collider"):return false
	var bounds:=AABB(-box.size*.5,box.size)
	var screen:=Vector2(root.size)
	var gate:=Rect2(screen*.03,screen*.94)
	var roi:=Rect2()
	for i in 8:
		var point:=shape.global_transform*bounds.get_endpoint(i)
		var pixel:=camera.unproject_position(point)
		if not check(not camera.is_position_behind(point) and gate.has_point(pixel),"whole pantry collider framed with margin "+tag):return false
		roi=Rect2(pixel,Vector2.ZERO) if i==0 else roi.expand(pixel)
	await capture(tag)
	if not check(snaps.has(tag),"actual nonblank native framebuffer "+tag):return false
	print("PANTRY_GRAPHIC_VIEW ",JSON.stringify({"tag":tag,"distance":distance_to_face,"camera":str(camera.global_transform),"fov":camera.fov,"viewport":[root.size.x,root.size.y],"roi":[roi.position.x,roi.position.y,roi.end.x,roi.end.y],"sha256":snaps[tag],"body":str(body.global_transform),"scope":"ordinary public player camera, synthetic input only"}))
	return true

func run() -> void:
	var userdata:=ProjectSettings.globalize_path("user://").trim_suffix("/")
	if not check(rendered and mode=="continuous" and not sparse and out.is_absolute_path() and userdata==out.path_join("data/LoneStarPlaytest") and not FileAccess.file_exists(ConvoyState.SLOT) and not FileAccess.file_exists("user://first-watch.cfg") and not FileAccess.file_exists(out.path_join("trace.txt")) and OS.get_cmdline_user_args().is_empty() and Engine.time_scale==1.0,"fresh ordinary public graphical run"):return
	if not check(not PantryIntro.requested() and not FileAccess.file_exists(PantryIntro.PATH),"no owner-private movie or alternate media"):return
	root.size=Vector2i(1280,720)
	for i in 3:await process_frame
	trace=FileAccess.open(out.path_join("trace.txt"),FileAccess.WRITE)
	if not check(trace!=null,"actual fresh trace"):return
	root.focus_exited.connect(func():hold("Game window lost focus"))
	record("engine=%s display=%s renderer=%s adapter=%s" % [Engine.get_version_info().string,DisplayServer.get_name(),RenderingServer.get_current_rendering_method(),RenderingServer.get_video_adapter_name()])
	if not check(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))==OK,"project main scene"):return
	await scene_changed
	host=current_scene
	await process_frame
	if not check(host.startup!=null and host.startup.title.visible and host.startup.title.cursor=="new" and not host.startup.title.saved,"fresh actual New selected"):return
	new_game_at=wall()
	await press(KEY_ENTER)
	if not await wait_for(func():return is_instance_valid(host.game) and is_instance_valid(host.game.watch) and not host.menu.loading,120,"actual New failed"):return
	game=host.game
	watch=game.watch
	if not check(watch.opening.phase=="treatment" and watch.opening.time<1.0 and not watch.field_test and game.front!=null,"full actual medical opening without shortcuts"):return
	physics_frame.connect(sample)
	await opening()
	if stopped or not check(game.convoy.active() and not watch.busy() and game.convoy.day==1,"actual signed Day1"):return
	var before:=stock()
	if not await track_only("locker"):return
	await walk("locker")
	if stopped or not check(watch.overlay.action==Posts.action("locker",true),"ordinary pantry prompt"):return
	var body:=game.get_parent().get_node("SupplyLocker") as StaticBody3D
	if not check(body!=null,"actual original SupplyLocker body"):return
	var visual:=body.get_node_or_null("RationChest") as Node3D
	if not check(visual!=null and not body.get_node("Mesh").visible and visual.get_node_or_null("WaterJerrycan")!=null and visual.get_node_or_null("BighornerJerky")!=null and visual.find_children("BulgedFabric","MeshInstance3D",true,false).size()==4,"actual candidate pantry objects, old facade hidden"):return
	if not await pantry_view("pantry_ordinary_approach",body,false):return
	var start: Vector3=game.player.global_position
	var deadline:=wall()+10.
	while wall()<deadline and not stopped:
		look(body.global_position)
		var hit:=hit_locker(body)
		if hit and game.player.camera.global_position.distance_to(hit.position)<=1.8:break
		key_down(KEY_W,not hit.is_empty())
		await physics_frame
	key_down(KEY_W,false)
	await create_timer(.2).timeout
	if not check(start.distance_to(game.player.global_position)>.3,"actual physical close approach"):return
	if not await pantry_view("pantry_close_eye_level",body,true):return
	if not check(stock()==before and not game.looted.has("locker") and "locker" not in game.convoy.found,"no collection or reward in visual-only route"):return
	print("PANTRY_GRAPHIC_RESULT frames=2 scope=ordinary_public_input_route no_collection=true")
	stopped=true
	await host.shutdown()
