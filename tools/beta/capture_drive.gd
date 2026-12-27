extends SceneTree
# Private trailer capture; actual R3 Mobile renderer and existing touch input route.
# The source-tested highway bookmark is a setup relocation BEFORE captured frame 0.
# This is not continuous travel from the Roundhouse or an Android-device recording.
var game
var player
var touch
var car
var world
var out := OS.get_environment("LONESTAR_DRIVE_CAPTURE_DIR")
var fps := 12
var frame_id := 0
var samples: Array = []
var max_steering := 0.
var max_speed := 0.
var controls: Array = []

func _initialize() -> void:
	run.call_deferred()

func hold(reason: String) -> void:
	push_error("DRIVE_TRAILER_HOLD "+reason)
	quit(1)

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func settle(n: int) -> void:
	for i in n:
		await process_frame

func press(index: int, point: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index=index
	e.position=point
	e.pressed=down
	touch._input(e)

func drag(index: int, point: Vector2, relative: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index=index
	e.position=point
	e.relative=relative
	touch._input(e)

func button(id: String) -> Vector2:
	for b in touch.buttons:
		if b.id==id: return b.rect.get_center()
	return Vector2(-1,-1)

func tap(id: String) -> bool:
	var point := button(id)
	if point.x<0:
		push_error("Missing touch button "+id)
		return false
	press(5,point,true)
	press(5,point,false)
	return true

func aim_at(point: Vector3) -> void:
	var diff: Vector3 = point-player.camera.global_position
	player.rotation.y = atan2(-diff.x,-diff.z)
	player.camera.rotation.x = atan2(diff.y,Vector2(diff.x,diff.z).length())
	player.force_update_transform()
	player.camera.force_update_transform()

func vec(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func frames(seconds: float, phase: String) -> bool:
	for i in roundi(seconds*fps):
		await process_frame
		await RenderingServer.frame_post_draw
		if game.hp<=0 or car.hp<=0 or not car.driving:
			hold("driver or hull not alive/driving")
			return false
		var image := root.get_texture().get_image()
		if image==null or image.is_empty():
			hold("empty actual viewport")
			return false
		if image.save_png(out.path_join("frame_%05d.png" % frame_id))!=OK:
			hold("frame output failure")
			return false
		max_steering=maxf(max_steering,absf(car.steering))
		max_speed=maxf(max_speed,car.linear_velocity.length())
		if i==0 or i==roundi(seconds*fps)-1:
			samples.append({"phase":phase,"frame":frame_id,"physics_frame":Engine.get_physics_frames(),"position":vec(car.position),"velocity":vec(car.linear_velocity),"steering":car.steering,"hood":car.hood,"camera_current":game.conversation.camera.current,"touch_axis":[touch.axis.x,touch.axis.y],"drive_axis":[car.drive_axis.x,car.drive_axis.y],"player_hp":game.hp,"hull_hp":car.hp,"atlas_visible":world.atlas.visible,"viewport":[image.get_width(),image.get_height()]})
		frame_id+=1
	return true

func run() -> void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="mobile":
		hold("real Mobile renderer/display required")
		return
	if not OS.get_environment("LONESTAR_DRIVE_CAPTURE_FPS").is_empty():
		fps = int(OS.get_environment("LONESTAR_DRIVE_CAPTURE_FPS"))
	if fps<12 or fps>24 or out.is_empty() or DirAccess.dir_exists_absolute(out) or DirAccess.make_dir_recursive_absolute(out)!=OK:
		hold("fresh output path and 12–24 fps required")
		return
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	current_scene=zone
	game=zone.get_node("Game")
	player=zone.get_node("Player")
	car=game.car
	world=game.corridor
	touch=game.get_node_or_null("TouchControls")
	await settle(10)
	if not is_instance_valid(touch) or not touch.enabled or touch.mode!="walk" or not is_instance_valid(touch.route):
		hold("actual R3 touch route not enabled")
		return
	# Existing highway bookmark setup starts beside the actual buggy at Home.
	player.position=Vector3(14.65,.003,15)
	aim_at(car.global_position+Vector3.UP*.32)
	await ticks(2)
	if game.aim(3.5)!=car or not game.focus().begins_with("Drive") or not tap("interact"):
		hold("actual contextual touch Use cannot see buggy")
		return
	await settle(3)
	if not car.driving or touch.mode!="drive" or not game.conversation.camera.current:
		hold("actual enter vehicle/camera failed")
		return
	# Exact Gate7 tools/capture_bookmarks.gd:126–131 road setup (civilian buggy only).
	var station: Dictionary = world.plan.stations[1]
	var road_start: Vector3 = world.position+world.roads[0].at_north(station.north-133)
	car.position=road_start+Vector3(2.2,.67,0)
	car.rotation=Vector3(0,PI,0)
	car.linear_velocity=Vector3.ZERO
	car.angular_velocity=Vector3.ZERO
	world.refresh(car.position)
	await settle(12)
	await ticks(2)
	var pavement: Dictionary = game.ray(car.position+Vector3.UP*2.,car.position-Vector3.UP*2.,[car.get_rid()])
	if not world.active or not world.terrain is Terrain3D or pavement.is_empty() or not String(pavement.collider.name).ends_with("Pavement"):
		hold("actual streamed road support unavailable")
		return
	if world.atlas.catalog.places.size()!=341 or world.atlas.catalog.poi.size()!=58:
		hold("actual source atlas counts changed")
		return
	var start: Vector3 = car.position
	var start_hp: int = game.hp
	var start_hull: int = car.hp
	var start_hood: bool = car.hood
	var start_physics := Engine.get_physics_frames()
	var stick: Vector2 = touch.stick_center
	var forward: Vector2 = stick+Vector2(0,-39)
	var left: Vector2 = forward+Vector2(-4,0)
	var right: Vector2 = forward+Vector2(4,0)
	press(1,forward,true)
	controls.append("touch joystick forward")
	if touch.stick_owner!=1 or touch.axis.y>-.5:
		hold("touch stick not accepted")
		return
	if not await frames(1.8,"chase accelerate"): return
	drag(1,left,left-forward)
	controls.append("touch joystick small left")
	if not await frames(.35,"left steering"): return
	drag(1,right,right-left)
	controls.append("touch joystick small right")
	if not await frames(.35,"right steering"): return
	drag(1,forward,forward-right)
	if not await frames(1.4,"chase follow road"): return
	if not tap("camera") or car.hood==start_hood:
		hold("touch Camera cannot toggle to secondary view")
		return
	controls.append("touch Camera toggle #1")
	if not await frames(1.1,"hood view"): return
	if not tap("camera") or car.hood!=start_hood:
		hold("touch Camera cannot return to chase")
		return
	controls.append("touch Camera toggle #2")
	if not await frames(1.8,"chase return"): return
	press(1,forward,false)
	if not await frames(.6,"stick released"): return
	var end_drive: Vector3 = car.position
	var displacement: float = start.distance_to(end_drive)
	var northward: float = start.z-end_drive.z
	if touch.axis!=Vector2.ZERO or touch.stick_owner!=-1 or car.drive_axis!=Vector2.ZERO:
		hold("release did not reach actual drive route")
		return
	if displacement<10. or northward<8. or max_steering<.003 or max_speed<2. or game.hp!=start_hp or car.hp!=start_hull:
		hold("insufficient actual travel/steering or HP changed: "+str([displacement,northward,max_steering,max_speed,game.hp,car.hp]))
		return
	var end_pavement: Dictionary=game.ray(car.position+Vector3.UP*2.,car.position-Vector3.UP*2.,[car.get_rid()])
	if end_pavement.is_empty() or not String(end_pavement.collider.name).ends_with("Pavement"):
		hold("actual vehicle no longer supported on pavement")
		return
	if not tap("atlas"):
		hold("actual Atlas button missing")
		return
	controls.append("touch Atlas")
	if not world.atlas.visible:
		hold("actual atlas did not open")
		return
	if not await frames(1.0,"actual atlas"): return
	if game.hp!=start_hp or car.hp!=start_hull or not world.atlas.visible or touch.mode!="atlas":
		hold("atlas final state or HP changed")
		return
	var report := {"result":"PASS_REAL_R3_MOBILE_RENDER_TRAILER","scope":"Desktop graphical Mobile renderer with scripted actual touch events. Source-tested highway setup relocation prior to frame 0; not continuous departure or Android hardware.","fps":fps,"frames":frame_id,"duration":float(frame_id)/fps,"source_bookmark":"tools/capture_bookmarks.gd i35_drive station[1].north-133; offset [2.2,.67,0] yaw PI","station":station.id,"start":vec(start),"end_drive":vec(end_drive),"displacement_m":displacement,"northward_m":northward,"max_native_steering":max_steering,"max_speed_mps":max_speed,"player_hp_before":start_hp,"player_hp_after":game.hp,"hull_hp_before":start_hull,"hull_hp_after":car.hp,"map_source":"res://world/texas.json via actual atlas.setup; res://world/texas.png via atlas.toggle","places":world.atlas.catalog.places.size(),"poi":world.atlas.catalog.poi.size(),"atlas_visible":world.atlas.visible,"physics_ticks":Engine.get_physics_frames()-start_physics,"controls":controls,"samples":samples,"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name()}
	var file := FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE)
	if file==null:
		hold("receipt write")
		return
	file.store_string(JSON.stringify(report,"  ",true,true))
	file.close()
	print(JSON.stringify(report))
	quit(0)

