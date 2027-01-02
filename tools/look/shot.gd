extends SceneTree
# Pictures of a place from fixed cameras, with its look off and then on.
# PLACE=capitol OUT=folder VIEWS=front,walk NATIVE=1 godot --path src --rendering-method forward_plus|gl_compatibility -s ../tools/look/shot.gd
const PLACES := {
	"stockyards":{
		"gate":[Vector3(-2611,-9.7,-5898),Vector3(-2614,-5.7,-5923),45.],
		"wall":[Vector3(-2625.5,-10.8,-5917),Vector3(-2633,-9.6,-5927),60.],
		"post":[Vector3(-2620.5,-10.9,-5905),Vector3(-2628,-10.9,-5923),60.],
		"street":[Vector3(-2614,-10.6,-5932),Vector3(-2612,-9.6,-5960),65.]},
	"capitol":{
		"front":[Vector3(13,-3.8,3356),Vector3(8,8,3289),42.],
		"walk":[Vector3(6,-5.3,3338),Vector3(-4,-2,3300),65.],
		"line":[Vector3(20,-5.3,3343),Vector3(-10,-6,3331),60.]},
	"mission":{
		"front":[Vector3(-765,-1.5,7577),Vector3(-769,4.5,7519),45.],
		"yard":[Vector3(-764,-2.8,7552),Vector3(-775,-1.5,7528),65.],
		"clinic":[Vector3(-769,-2.8,7541),Vector3(-779,-3.3,7532),62.],
		"sister":[Vector3(-770.9,-2.9,7539.2),Vector3(-772,-3.5,7536),45.],
		"door":[Vector3(-771,-2.8,7537),Vector3(-770.5,2.,7519),62.]},
	"dealey":{
		"guard":[Vector3(-944,-24.6,-6588),Vector3(-934,-21,-6625),65.],
		"front":[Vector3(-934,-18.3,-6548),Vector3(-934,-10.1,-6640),60.],
		"far":[Vector3(-975,-7,-6520),Vector3(-915,11.5,-6640),60.],
		"vault":[Vector3(-924,-21.3,-6650),Vector3(-924,-16.3,-6687),65.]},
	"nukees":{
		"main":[Vector3(-682.5,2.83,-3553.5),Vector3(-678.3,4.16,-3573),62.],
		"sign":[Vector3(-697,.28,-3488),Vector3(-686.3,4.84,-3504.3),62.],
		"arena":[Vector3(-562.5,2.83,-3486),Vector3(-562.5,5.71,-3505.8),75.],
		"store":[Vector3(-605,2.81,-3562),Vector3(-588.1,4.74,-3572.6),65.]},
	"robco":{
		"main":[Vector3(-1811,-2.28,-6137),Vector3(-1827.4,3.87,-6172.9),62.],
		"far":[Vector3(-1775,-2.55,-6070),Vector3(-1787.8,2.01,-6107.6),55.],
		"relay":[Vector3(-1809,-.87,-6196),Vector3(-1809,4.69,-6235.6),65.],
		"robot":[Vector3(-1821,-1.18,-6131),Vector3(-1849.2,1.89,-6159.2),65.]},
	"waco_bridge":{
		"main":[Vector3(-57.5,-17.98,-1849),Vector3(-61,-17.16,-1872),60.],
		"guard":[Vector3(-59.5,-18.34,-1863.5),Vector3(-61,-18.57,-1867),42.],
		"deck":[Vector3(-54,-18.18,-1880),Vector3(-56,-16.7,-1950),65.],
		"store":[Vector3(-47,-19.59,-2150),Vector3(-30,-20.14,-2157),65.]},
	"fort_hood":{
		"main":[Vector3(6,-28.79,-2304),Vector3(34,-26.87,-2322),68.],
		"apron":[Vector3(34,-29.45,-2266),Vector3(32,-28.2,-2284),65.],
		"shelter":[Vector3(44,-29.91,-2262),Vector3(62,-31.37,-2290),68.],
		"plane":[Vector3(-6,-28.83,-2316),Vector3(-16,-28.08,-2335),65.]},
	"belton":{
		"main":[Vector3(-400,-11.05,133),Vector3(-403,-15.,92),68.],
		"pump":[Vector3(-412,-12.44,126),Vector3(-429,-16.6,112),65.],
		"weir":[Vector3(-401,-15.14,104),Vector3(-403.5,-16.,91),72.],
		"crest":[Vector3(-380,-11.4,118),Vector3(-416,-17.,92),65.]},
	"poseidon":{
		"main":[Vector3(1446,-40.73,7024),Vector3(1405,-31.,6945),68.],
		"odessa":[Vector3(1441,-38.6,6987),Vector3(1439,-39.2,6981),48.],
		"door":[Vector3(1446,-40.19,6992),Vector3(1438,-39.7,6979),62.],
		"field":[Vector3(1444,-39.43,7050),Vector3(1410,-31.,7055),68.],
		"tanker":[Vector3(1436,-39.8,7008),Vector3(1424,-40.8,6996),65.]},
	"river_walk":{"main":[Vector3(-972,-5.25,7399),Vector3(-972.5,-4.6,7350),75.],"back":[Vector3(-1018,6.4,7340),Vector3(-990,-2.4,7360),75.]},
	"wattz":{"main":[Vector3(677,-13.9,1946),Vector3(685,-3.2,1878),72.],"boss":[Vector3(670.2,-12.5,1908.9),Vector3(667,-11.7,1893),62.]},
	"mart":{"main":[Vector3(-102,20.65,2661),Vector3(-101,25.4,2637),75.],"lot":[Vector3(-90,22.3,2679),Vector3(-103,24.4,2639),68.],"inside":[Vector3(-101,27.7,2635.5),Vector3(-105,27.6,2621),75.],"back":[Vector3(-98,27.7,2609),Vector3(-117,28.,2613),75.]},
	"carswell":{"main":[Vector3(-2850,-10.2,-5762),Vector3(-2872,-13.9,-5812),75.],"gate":[Vector3(-2858,-6.1,-5734),Vector3(-2866,-11.6,-5800),72.],"glass":[Vector3(-2862,-14.4,-5792),Vector3(-2880,-15.4,-5816),72.]},
	"cavern":{"main":[Vector3(-298,3.9,2170),Vector3(-305,10.4,2146),68.],"inside":[Vector3(-303.4,8.5,2146),Vector3(-304.6,12.4,2126),80.],"back":[Vector3(-302.4,12.1,2124),Vector3(-305.5,10.,2140),80.]},
	"gruene":{"main":[Vector3(-278,-1.6,5737),Vector3(-280,2.6,5702),74.],"road":[Vector3(-240,-5.1,5738),Vector3(-276,1.8,5706),68.],"porch":[Vector3(-262,-.9,5708),Vector3(-284,3.,5703),70.]},
	"cota":{"main":[Vector3(676,-14.5,3697),Vector3(716,-4.7,3690),72.],"gate":[Vector3(590,-22.6,3762),Vector3(625,-20.2,3758),72.],"chicane":[Vector3(652,-22.2,3788),Vector3(700,-11.6,3790),68.]},
	"paluxy":{"main":[Vector3(-3172,12.75,-3382),Vector3(-3176,9.4,-3460),75.],"wreck":[Vector3(-3170,5.1,-3424),Vector3(-3181,3.3,-3440),68.],"bridge":[Vector3(-3173,2.54,-3446),Vector3(-3178,16.3,-3480),78.]},
	"comanche_peak":{
		"main":[Vector3(-3160,6.69,-3644),Vector3(-3172,15.9,-3730),75.],
		"dome":[Vector3(-3172,3.07,-3678),Vector3(-3135,11,-3714),75.],
		"towers":[Vector3(-3178,1.81,-3722),Vector3(-3135,24,-3765),80.],
		"lake":[Vector3(-3160,11.,-3798),Vector3(-3196,7.,-3824),70.]}}
var VIEWS := {}
var look
var camera := Camera3D.new()
var out := ""
var world


func _initialize() -> void:
	run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw


func shoot(tag: String) -> void:
	var views := OS.get_environment("VIEWS")
	# A conversation or a fight at the door stops the clock, and the ground's mesh with it.
	paused = false
	for id: String in (VIEWS.keys() if views.is_empty() else Array(views.split(","))):
		camera.position = VIEWS[id][0]
		camera.look_at(VIEWS[id][1])
		camera.fov = VIEWS[id][2]
		await frames(6 if Picture.simple() else 40)
		root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [out,id,"phone" if Picture.simple() else "desktop",tag])
		print("SHOT ",id," ",tag," draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," tris ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," video MB ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576)


# The publishers share one frame's allowance, so tick them by hand with the travel allowance.
func settle() -> void:
	world.budget.travel = true
	for tick in 10000:
		if not world.cities.busy() and not world.sectors.busy():
			break
		world.cities._process(.016)
		world.sectors._process(.016)
		OS.delay_msec(1)
	world.budget.travel = false


func run() -> void:
	out = OS.get_environment("OUT")
	if out.is_empty():
		out = OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out)
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	await frames(3)
	var game = zone.get_node("Game")
	world = game.corridor
	var id := OS.get_environment("PLACE") if OS.has_environment("PLACE") else "stockyards"
	VIEWS = PLACES[id]
	look = world.look.places[id]
	look.on = false
	Picture.apply(game,int(OS.get_environment("LEVEL")) if OS.has_environment("LEVEL") else (1 if Picture.simple() else 2))
	zone.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	zone.get_node("Player/Eyes/WeaponView").visible = false
	for layer in root.find_children("*","CanvasLayer",true,false):
		layer.visible = false
	root.add_child(camera)
	camera.make_current()
	if OS.get_environment("NATIVE")=="1":
		# Full-size frames instead of the game's default FSR 2 at 70%.
		zone.garden.apply_quality(false)
	world.set_physics_process(false)
	var at: Vector3 = VIEWS.values()[0][0]
	camera.position = at
	camera.look_at(VIEWS.values()[0][1])
	game.player.position = at
	world.refresh(at)
	world.terrain.set_camera(camera)
	await settle()
	print("SHOT settled ",Time.get_ticks_msec())
	for i in 40:
		world.director.update(at,5.)
	await shoot("before")
	look.on = true
	world.budget.travel = true
	for i in 2000:
		world.look.update(at)
		if look.dressed:
			break
		await physics_frame
	print("SHOT look on ",look.inside," grass ",look.cards.size()," stones ",look.stones.size()," ",Time.get_ticks_msec())
	await shoot("after")
	quit()
