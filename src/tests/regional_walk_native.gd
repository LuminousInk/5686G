extends "res://tests/terrain_verge_native.gd"

# Grounded highway crossing on the nearest approach to the first edited Hill Country window.
# Compare the same script and key sequence on both source revisions.
const STATION := 6518.74
const GOAL := Vector3(400,0,-5799)
const TICKS := 3570
var steps := 0
var folder := OS.get_environment("QA_DIR")


func _initialize() -> void:
	seed(5686)
	super()


# Finish the title draw required by beta/start, then render only
# selected frames through the active player camera. Input, clocks,
# collision, HUD and all foreground bodies remain in the live scene.
func selective_draw() -> void:
	if is_instance_valid(current_scene) and is_instance_valid(current_scene.game):
		RenderingServer.render_loop_enabled = false
		process_frame.disconnect(selective_draw)


func picture(tick: int) -> bool:
	var camera := root.get_camera_3d()
	if camera!=game.player.camera:
		return fail("player camera inactive")
	RenderingServer.force_draw(true,1./60.)
	var image := root.get_texture().get_image()
	print("WALK_VIEW ",tick," ",camera.global_transform," fov=",camera.fov)
	return image.save_png(folder.path_join("walk_%d.png"%tick))==OK


func on_step(pace: float) -> void:
	if pace>0:
		steps += 1


func support() -> String:
	var player: FPSController = game.player
	var p := player.position
	var hit: Dictionary = game.ray(p+Vector3.UP*.32,p-Vector3.UP*.5,[player.get_rid()])
	if not hit:
		return "none"
	return "Terrain3D" if hit.collider==world.terrain else str(hit.collider.name)


func approach() -> bool:
	var player: FPSController = game.player
	var lane = world.roads[0]
	var road: Vector3 = lane.curve.sample_baked(STATION)
	var walk_dir := road.direction_to(GOAL)
	var deck: Vector3 = world.position+lane.drape(road)
	world.terrain.prefetch(deck)
	await world.terrain.wait_for_tiles(func(): return false)
	player.position = deck+Vector3.UP*.5
	player.rotation = Vector3(0,atan2(-walk_dir.x,-walk_dir.z),0)
	player.velocity = Vector3.ZERO
	world.refresh(player.position)
	for tick in 48:
		await physics_frame
	if not player.is_on_floor() or support()!="i35Pavement" or player.collider.disabled or not player.collision_mask:
		return fail("I-35 start "+support()+" "+str(player.position-world.position))
	var start := player.position
	var last := start
	var peak := 0.
	var slope := 0.
	var air := 0
	var ground := 0
	var source := support()
	var trace := FileAccess.open("user://shoulder.tsv",FileAccess.WRITE)
	print("WALK_START ",start-world.position," heading=",walk_dir," step=",FPSController.STEP," angle=",rad_to_deg(player.floor_max_angle)," trace=",trace.get_path_absolute())
	player.footfall.connect(on_step)
	key(KEY_W,true)
	for tick in TICKS+30:
		# Walk left around the existing rock face while holding W.
		if tick==1200:
			key(KEY_A,true)
		if tick==2011:
			key(KEY_A,false)
		if tick==TICKS:
			key(KEY_W,false)
		await physics_frame
		var now := player.position
		var contact := support()
		var progress := (now-start).dot(walk_dir)
		if not folder.is_empty() and tick in [0,120,640,2450,3230,TICKS+28]:
			if not picture(tick):
				key(KEY_W,false)
				key(KEY_A,false)
				return fail("capture")
		if contact!=source or tick%500==0:
			print("WALK ",tick," ",now-world.position," ",progress," ",contact," grounded=",player.is_on_floor())
			source = contact
		if not player.is_on_floor():
			air += 1
			if air<10:
				print("AIR ",tick," ",now-world.position," ",contact)
		else:
			slope = maxf(slope,player.get_floor_angle())
			if contact=="Terrain3D":
				ground += 1
		peak = maxf(peak,absf(now.y-last.y))
		trace.store_line("%d\t%.9f\t%.9f\t%.9f\t%s\t%d" % [tick,now.x,now.y,now.z,contact,int(player.is_on_floor())])
		last = now
		if not now.is_finite() or peak>FPSController.STEP or slope>player.floor_max_angle or player.sprinting:
			key(KEY_W,false)
			key(KEY_A,false)
			return fail("step or slope at "+str(now)+" peak="+str(peak)+" angle="+str(slope))
	trace.close()
	player.footfall.disconnect(on_step)
	var distance := (last-start).dot(walk_dir)
	print("WALK_END ",last-world.position," m=",distance," peak_change=",peak," max_angle=",rad_to_deg(slope)," steps=",steps," terrain_ticks=",ground," air=",air)
	return (distance>240. and air==0 and ground>3000 and steps>100 and source=="Terrain3D") or fail("I-35 traverse")


func run() -> void:
	if not folder.is_empty():
		if DisplayServer.get_name()=="headless" or not DirAccess.dir_exists_absolute(folder):
			fail("capture needs a display and existing QA_DIR")
			quit(2)
			return
		process_frame.connect(selective_draw)
	if not await launch() or not await walk() or not await approach():
		quit(1)
		return
	print("REGIONAL_WALK_PASS")
	await current_scene.shutdown()
