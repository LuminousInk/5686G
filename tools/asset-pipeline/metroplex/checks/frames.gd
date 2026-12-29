extends SceneTree

# Real streamed game root with a spectator camera, no HUD or weapon model.
# The same camera list can run against the public project for comparison.
var zone
var world
var player
var eye := Camera3D.new()
var folder := OS.get_environment("DFW_FRAMES")
var failed := false
const VIEWS := {
	"dealey": {
		"cutover":[[-24.,2.,-1.6],[-50.,-23.,-5.],64.,true],
		"crossing":[[-33.,-9.,-20.],[-23.,-25.7,-5.],54.],
		"coach_apron":[[-46.3,1.8,-4.55],[-55.,-24.5,-10.5],53.,true],
		"service":[[-94.,1.66,-7.],[-105.,-20.54,13.4],58.,true],
		"bay":[[-106.01,-21.31,11.5],[-107.93,-21.22,18.],53.],
		"terminal":[[-57.,1.68,-3.],[-63.,-20.24,-14.],64.,true],
		"lobby":[[-61.,-22.78,-15.8],[-64.2,-23.,-19.6],68.],
		"dispatch":[[-67.13,-20.19,-15.],[-63.81,-20.82,-18.44],63.],
		"bridge":[[-61.8,-20.19,-21.7],[-52.,-17.9,-22.],68.],
		"frontage":[[-39.,1.69,-3.3],[-67.,-21.,-14.],51.,true],
		"bays":[[-53.,-4.,28.],[-69.,-22.,-15.],53.],
		"hotel":[[-99.,1.69,-2.7],[-116.,-20.,-13.],52.,true],
		"coach_lane":[[-44.68,-9.88,86.],[-42.,-11.4,51.],52.],
		"station":[[-5.,1.65,-92.],[43.,-9.3,-123.5],55.,true],
		"train":[[37.,2.,-87.],[70.,-9.,-123.5],56.],
		"north":[[13.,1.8,-157.],[8.,-14.,-115.],65.,true],
		"core":[[-127.,22.,-173.],[-16.,-14.,-55.],65.]
	}
}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not folder.is_absolute_path() or folder.begins_with(ProjectSettings.globalize_path("res://")):
		push_error("Use an absolute DFW_FRAMES output folder outside the game")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(1)
		return
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true
	zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 14:
		await physics_frame
	var game = zone.get_node("Game")
	world = game.corridor
	player = game.player
	player.set_physics_process(false)
	player.hide()
	world.set_physics_process(false)
	for layer in zone.find_children("*","CanvasLayer",true,false):
		layer.hide()
	zone.add_child(eye)
	eye.far = 1500.
	eye.make_current()
	var count := 0
	for key in VIEWS:
		for id in VIEWS[key]:
			if args.is_empty() or id in args:
				if await capture(key,id,VIEWS[key][id]):
					count += 1
				else:
					failed = true
					break
	zone.queue_free()
	await process_frame
	print("CAPTURES ",count)
	quit(int(failed or count==0 or args.size()>count))


func capture(key: String, id: String, shot: Array) -> bool:
	var s = world.sectors
	var base: Vector3 = s.location(key,[0,0,0])
	base.y = 0.
	var at := base+Vector3(shot[0][0],shot[0][1],shot[0][2])
	if shot.size()==4 and shot[3]:
		at = s.location(key,shot[0])
	var look := base+Vector3(shot[1][0],shot[1][1],shot[1][2])
	player.position = s.location(key,[shot[0][0],.2,shot[0][2]])
	world.refresh(player.position)
	world.director.update(player.position,7.)
	for tick in 9000:
		await process_frame
		if not world.cities.busy() and not s.busy():
			break
	for tick in 4:
		await physics_frame
	if s.failed or s.busy() or world.cities.busy() or not s.loaded.has(key):
		return false
	var site = s.loaded[key].get_node_or_null("District_"+key)
	var staged := OS.get_environment("DFW_SOURCE_ONLY")!="1"
	if staged!=is_instance_valid(site) or (site and not site.done):
		return false
	eye.global_position = at
	eye.look_at(look)
	eye.fov = shot[2]
	eye.reset_physics_interpolation()
	root.disable_3d = false
	for i in 4:
		RenderingServer.force_draw(true,1./60.)
		await process_frame
	var count := clampi(int(OS.get_environment("DFW_PROFILE_SAMPLES")),0,120)
	if count>0:
		await profile(id,count)
	var img = root.get_texture().get_image()
	var path := folder.path_join(key+"_"+id+".png")
	print("FRAME ",id," pack=",staged," eye=",at," look=",look," fov=",shot[2],
		" calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		" graphics_bytes=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	root.disable_3d = true
	return img.save_png(path)==OK


# Synchronous diagnostic for like-for-like camera comparisons only. Reading
# the viewport serializes the driver. Exclude PNG encoding and file I/O.
func profile(id: String, count: int) -> void:
	var samples: Array[int] = []
	for i in count:
		var start := Time.get_ticks_usec()
		RenderingServer.force_draw(true,1./60.)
		var image := root.get_texture().get_image()
		var elapsed := Time.get_ticks_usec()-start
		if image==null or image.is_empty():
			failed = true
			return
		samples.append(elapsed)
		await process_frame
	print("SAMPLES ",id," us=",samples)
	samples.sort()
	var median := (samples[(count-1)/2]+samples[count/2])*.5
	print("SYNC ",id," frames=",count," median_us=",median,
		" p95_us=",samples[ceili(.95*count)-1]," max_us=",samples.back())
