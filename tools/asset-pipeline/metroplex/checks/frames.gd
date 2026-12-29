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
		"court":[[98.15,1.65,-145.9],[98.,-19.2,-158.57],64.,true],
		"bend":[[136.7,1.65,-120.],[125.,-19.5,-144.15],62.,true],
		"shops":[[116.,1.65,-135.9],[86.,-19.,-144.78],60.,true],
		"dispensary":[[99.21,1.65,-137.95],[92.7,-19.71,-144.3],62.,true],
		"ward":[[130.,-2.,-123.],[89.,-19.,-144.52],54.],
		"beacon":[[77.5,-.71,-130.61],[85.7,-.24,-130.67],57.],
		"exit":[[84.28,-.71,-116.43],[100.,-8.34,-116.43],64.],
		"console":[[103.16,-20.99,-104.84],[100.9,-21.31,-106.],67.],
		"bunker":[[95.,1.66,-96.26],[101.,-20.37,-104.86],61.,true],
		"transfer":[[109.,1.65,-96.26],[95.,-11.,-116.43],67.,true],
		"east":[[144.,-3.,-84.],[93.,-13.,-121.],55.],
		"control":[[98.23,-21.,-104.86],[101.3,-20.9,-107.],69.],
		"supper":[[77.12,-12.99,-152.1],[75.1,-13.9,-151.2],58.],
		"rooms":[[41.,1.65,-136.5],[72.,-16.8,-148.14],63.,true],
		"lodgings":[[70.7,1.65,-139.65],[71.3,-18.2,-147.],67.,true],
		"underpass":[[33.,1.65,-116.2],[65.,-13.,-133.],65.,true],
		"station_wide":[[104.,4.,-108.8],[64.,-11.5,-143.],66.],
		"register":[[71.7,-19.16,-150.95],[74.65,-19.53,-153.56],62.],
		"triage":[[70.45,-19.16,-153.37],[67.17,-19.74,-154.69],59.],
		"bedroom":[[70.57,-16.08,-153.6],[67.74,-16.64,-154.7],59.],
		"window":[[74.,-16.04,-150.46],[69.5,-16.12,-150.48],72.],
		"lodging_hall":[[70.66,-19.17,-150.4],[71.8,-19.,-154.4],76.],
		"loft":[[77.,-16.08,-154.9],[76.,-16.2,-150.1],75.],
		"balcony":[[67.43,-16.34,-148.65],[67.,-14.,-140.],69.],
		"attic":[[76.87,-12.98,-155.5],[71.,-13.,-151.4],74.],
		"signal":[[51.23,-8.,-142.],[63.,-3.8,-128.],60.],
		"platform":[[84.28,-.71,-130.28],[68.,-2.,-130.2],63.],
		"roof":[[84.28,-.71,-116.43],[82.,-12.,-78.3],62.],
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
