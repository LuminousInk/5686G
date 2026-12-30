extends SceneTree

# Run against the live play scene with a fresh user directory. Each walking
# camera is set 1.65 m above a physics hit after the real sectors are published.
# Anchor, focus and vertical field of view in Temple local axes.
const ROAD_SHOTS := {
	"i35":[0,6560.,2.8,1.65,10.],
	"overhead":[0,6552.,14.,14.,23.],
	"abutment":[0,9166.,6.,11.,29.],
	"sh130":[1,4676.,-1.32,1.65,10.]
}
# Survey centre lines in depot coordinates (Austin 421 and 326, San Antonio 700).
const CITY_SHOTS := {
	"austin":["austin",Vector2(289,3346),Vector2(246,3253)],
	"capitol-approach":["austin",Vector2(73,3469),Vector2(57,3427)],
	"san-antonio":["antone",Vector2(-1239,7463),Vector2(-1153,7468)]
}
const SHOTS := {
	"waterline":[Vector3(16,31,3566),Vector3(5,-6.5,3360),28],
	"congress-south":[Vector3(22,26,3575),Vector3(2,-5.5,3369),26],
	"lake-austin":[Vector3(13,24,3552),Vector3(4,-4.5,3376),30],
	"turnoff":[Vector3(59,-18,3459),Vector3(56,-19,3442),64],
	"skyline":[Vector3(22,20,3518),Vector3(6,.3,3360),35],
	"capital":[Vector3(17.5,23,3512),Vector3(6,-.5,3360),34],
	"landing":[Vector3(13,19,3511),Vector3(5,-.6,3378),36],
	"boardwalk":[Vector3(10,7,3488),Vector3(7,-2,3380),37],
	"inspection":[Vector3(7.9,-6,3434),Vector3(2,-7,3415),62],
	"warehouse":[Vector3(8.7,-5,3386),Vector3(16,-5.8,3371),66],
	"barracks":[Vector3(4.25,-6,3366),Vector3(-5,-3,3364),64],
	"vista":[Vector3(25,29,3536),Vector3(6,0,3377),32],
	"riverfront":[Vector3(17,24,3543),Vector3(7,-3.5,3371),29],
	"axis":[Vector3(10,30,3535),Vector3(8,-1.8,3365),30],
	"picket":[Vector3(7.5,-9.8,3434),Vector3(-8,-7.8,3424),59],
	"approach-austin":[Vector3(8.4,-8,3412),Vector3(8,-.7,3331),49],
	"lake":[Vector3(-28,28,3530),Vector3(5,-6,3378),34],
	"shore":[Vector3(-9,12,3512),Vector3(9,-4,3348),29],
	"walk-up":[Vector3(8.9,-7.6,3402),Vector3(7,0,3325),58],
	"bridge":[Vector3(8.65,-9.25,3471),Vector3(8,-5,3407),49],
	"check":[Vector3(4.75,-8.8,3415),Vector3(-5,-8.7,3425),62],
	"congress":[Vector3(-21,35,3490),Vector3(5,-7,3330),33],
	"plaza":[Vector3(8,2.1,3355),Vector3(8,3,3292),52],
	"river":[Vector3(-14,20,3445),Vector3(6,-6,3313),35],
	"down":[Vector3(19,154,3390),Vector3(20,-12,3384),65],
	"avenue":[Vector3(127.87,1.95,78.77),Vector3(142.12,.05,80.46),63],
	"main":[Vector3(149.27,1.98,72.72),Vector3(148.78,.19,60.76),62],
	"approach":[Vector3(119.14,1.98,37.35),Vector3(105.2,.29,34.72),62],
	"apron-edge":[Vector3(102.75,6.28,40.25),Vector3(93.,.14,35.),60],
	"crossroads":[Vector3(142.23,8.45,83.66),Vector3(151,.45,74.68),61],
	"countertop":[Vector3(134.7,1.85,102.24),Vector3(132.8,1.01,100.43),52],
	"alley_note":[Vector3(135.34,1.82,100.93),Vector3(134.97,1.41,99.57),52],
	"clinic":[Vector3(136.51,1.85,106.79),Vector3(134.14,0.92,100.44),50],
	"dressing":[Vector3(134.89,1.91,103.97),Vector3(137.017,1.426,100.64),48],
	"pharmacy":[Vector3(129.41,1.98,103.92),Vector3(132.46,1.25,100.78),53],
	"loading":[Vector3(142.16,7.01,110.76),Vector3(133.91,1.42,99.98),50],
	"alley":[Vector3(126.4,1.87,81.74),Vector3(130.37,1.57,91.54),53],
	"delivery":[Vector3(131.29,1.82,105.35),Vector3(134.32,1.054,100.33),54],
	"carhop":[Vector3(147.43,1.88,68.23),Vector3(142.79,1.86,65.71),58],
	"mill":[Vector3(94.12,1.88,74.98),Vector3(98.62,1.845,65.06),53],
	"pump":[Vector3(94.31,1.87,72.13),Vector3(98,1.63,66.44),59],
	"regulator":[Vector3(97.61,1.944,66.89),Vector3(98.33,1.45,63.65),61],
	"interchange":[Vector3(88.67,10.8,39.79),Vector3(109.86,1.37,65.66),53],
	"exchange":[Vector3(113.003,1.822,63),Vector3(111.21,1.3,60.12),58],
	"hardware":[Vector3(147.77,1.859,55.4),Vector3(143.45,1.89,52.47),58],
	"matinee":[Vector3(158.71,1.921,77.85),Vector3(167.61,2.06,86.89),53],
	"dispatch":[Vector3(109.04,1.9,37.23),Vector3(117.10,2.67,43.51),54],
	"intake_car":[Vector3(104.02,1.95,36.81),Vector3(111.82,2.52,42.661),54],
	"jack":[Vector3(107.5,1.949,73.98),Vector3(113.17,1.749,73.54),65],
	"engine":[Vector3(92,1.876,77.31),Vector3(99.843,1.538,68.83),52],
	"rack":[Vector3(95.39,1.98,68.04),Vector3(98.91,1.37,63.63),58],
	"west":[Vector3(91.19,1.942,73.75),Vector3(99.76,1.71,68.04),56],
	"forecourt":[Vector3(91.87,4.49,80.73),Vector3(98.17,1.4,68.92),53],
	"break":[Vector3(115.74,1.88,21.32),Vector3(120.68,1.6,17.92),59],
	"scrap":[Vector3(96.58,1.932,86.4),Vector3(99.91,1.72,96.85),55],
	"west_shop":[Vector3(105.51,1.95,78.44),Vector3(109.9,1.997,72.93),54],
	"street":[Vector3(150.04,1.88,54.62),Vector3(144.6,1.97,64.82),58],
	"courts":[Vector3(82.46,16.6,90.07),Vector3(109.56,1.37,58.),55],
	"garage":[Vector3(99.0,1.86,80.48),Vector3(97.8,1.7,65.54),52],
	"apron":[Vector3(93.93,1.913,76.51),Vector3(98.18,1.45,70.67),57],
	"hoist":[Vector3(98.74,1.81,69.08),Vector3(96.22,1.45,64.27),60],
	"wide":[Vector3(86.75,8.6,86.64),Vector3(103.81,1.21,63.69),49],
	"lane":[Vector3(93.97,1.87,81.61),Vector3(111.23,2.01,72.69),54],
	"counter":[Vector3(144.89,1.94,68.8),Vector3(142.8,1.67,65.7),58],
	"wildflower":[Vector3(151.92,1.955,71.76),Vector3(142.53,2.37,64.28),55],
	"hotel":[Vector3(145.2,1.935,73.06),Vector3(157.58,4.45,63.72),58],
	"depot":[Vector3(100.58,1.926,23.05),Vector3(116.8,2.49,16.99),53],
	"intake":[Vector3(128.47,1.989,31.67),Vector3(115,2.83,44.73),56],
	"transfer":[Vector3(104.59,1.862,61.47),Vector3(112.39,1.71,61.18),64],
	"press":[Vector3(98.35,1.892,77.46),Vector3(112.8,3.12,87.5),50]
}
var game
var world
var camera: Camera3D


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_absolute_path() or DirAccess.make_dir_recursive_absolute(args[0])!=OK:
		printerr("Expected an absolute output directory [optional view names]")
		quit(1)
		return
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	zone.garden.apply_quality(false)
	game = zone.get_node("Game")
	world = game.corridor
	game.hud.hide()
	game.news.hide()
	game.player.process_mode = Node.PROCESS_MODE_DISABLED
	for n in game.player.get_children():
		if n.get_script()==preload("res://gameplay/player_input.gd"):
			n.process_mode = Node.PROCESS_MODE_DISABLED
	game.player.get_node("Eyes/WeaponView").hide()
	world.set_physics_process(false)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var anchor: Node3D = game.town
	var names := Array(args).slice(1) if args.size()>1 else SHOTS.keys()
	if "clinic" in names or "delivery" in names:
		if not game.story.apply("triage_accept"):
			quit(1)
			return
		game.fixtures.refresh()
	for id: String in names:
		if id=="crossing-film":
			if not await crossing_film(anchor,args[0]):
				printerr("Austin flight requires the full owner crossing")
				quit(1)
				return
			continue
		var pose: Array = road_view(ROAD_SHOTS[id]) if ROAD_SHOTS.has(id) else SHOTS.get(id,[])
		if CITY_SHOTS.has(id):
			pose = city_view(CITY_SHOTS[id])
		if pose.is_empty() or not await shoot(id,anchor,pose,args[0]):
			printerr("Failed capture at ",id)
			quit(1)
			return
	# Release the scene while the renderer and its texture cache are live.
	await process_frame
	print("Saved ",names.size()," southern views")
	zone.queue_free()
	camera.queue_free()
	await process_frame
	preload("res://world/south/stock.gd").stock.clear()
	preload("res://world/south/temple.gd").shapes.clear()
	await process_frame
	quit(0)


func road_view(row: Array) -> Array:
	var road = world.roads[row[0]]
	var start: Vector3 = world.position+road.at_north(row[1])
	var end: Vector3 = world.position+road.at_north(row[1]+row[4])
	var side := start.direction_to(end).cross(Vector3.UP).normalized()
	return [start+side*row[2]+Vector3.UP*row[3],end+Vector3.UP*.38,61.]


func city_view(row: Array) -> Array:
	var from: Vector2 = row[1]
	var direction := from.direction_to(row[2])
	var points := []
	for step in [8.,19.]:
		var p: Vector2 = from+direction*step
		var h: float = world.relief.grade(p.x-world.position.x,p.y-world.position.z)
		points.append(Vector3(p.x,h+(2.5 if points.is_empty() else .22),p.y))
	print(row[0]," survey ",points[0])
	return [points[0],points[1],62.]


func shoot(id: String, anchor: Node3D, pose: Array, folder: String) -> bool:
	camera.fov = pose[2]
	camera.position = anchor.to_global(pose[0])
	game.player.position = camera.position
	world.refresh(camera.position)
	world.director.update(camera.position,5)
	var loader = load(get_script().resource_path.get_base_dir().get_base_dir().path_join("capture_load.gd"))
	if not loader.settle(world):
		return false
	await physics_frame
	if CITY_SHOTS.has(id) or (ROAD_SHOTS.has(id) and ROAD_SHOTS[id][3]<2.) or (not ROAD_SHOTS.has(id) and pose[0].y<2.):
		var support: Dictionary = game.ray(camera.position,camera.position-Vector3.UP*6,[game.player.get_rid()])
		if not support:
			return false
		camera.position = support.position+Vector3.UP*1.65
		print(id," eye ",camera.position," over ",support.collider.name," ",support.position)
	camera.look_at(anchor.to_global(pose[1]))
	game.player.position = camera.position
	for f in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	print(id," whole frame: draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" primitives ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	return img.save_png(folder.path_join(id+".png"))==OK


# Eight seconds at 18 fps. A continuous in-engine camera path, starting over
# the south landing, passing above the centre of the bridge and up Congress.
func crossing_film(anchor: Node3D, folder: String) -> bool:
	if not world.relief.crossing:
		return false
	var loader = load(get_script().resource_path.get_base_dir().get_base_dir().path_join("capture_load.gd"))
	for i in range(-8,144):
		var time := maxf(0.,i/143.)
		var u := lerpf(time,smoothstep(0.,1.,time),.66)
		var high := 1.-smoothstep(0.,.72,u)
		var p := Vector3(8.+10.*high,-6.8+36.8*high+4.*smoothstep(.79,1.,u),lerpf(3572.,3357.,u))
		var pitch := lerpf(-10.8,4.4,smoothstep(.16,.75,u))+5.8*smoothstep(.78,1.,u)
		camera.position = anchor.to_global(p)
		camera.rotation_degrees = Vector3(pitch,3.4*high,0.)
		camera.fov = lerpf(28.,51.,smoothstep(.05,.8,u))
		game.player.position = camera.position
		if i==-8 or i==83:
			world.refresh(camera.position)
			if not loader.settle(world):
				return false
		world.director.update(camera.position,5. if i==-8 else 1./18.)
		await RenderingServer.frame_post_draw
		if i>=0:
			if root.get_texture().get_image().save_png(folder.path_join("frame-%03d.png"%i))!=OK:
				return false
			if i%24==0:
				print("Congress film ",i," at ",p)
	return true
