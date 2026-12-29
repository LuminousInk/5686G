extends SceneTree

# Controller traversal with real Jolt sweeps and stair logic. Only the start
# of each itinerary is a set-down. No jumps, clipping or per-corner teleports.
const City = preload("res://world/south/austin_stock.gd")
const Depot = preload("res://world/south/antone/depot.gd")
const WALKS := {
	"BoardingStair":[[-781.59,7020],[-781.75,7027.73],[-781.65,7032.86,2.12],[-781.68,7027.31],[-781.52,7022.72]],
	"BoardingRun":[[-781.68,7019.2],[-781.74,7027.73],[-781.65,7032.86,2.12]],
	"SchoolShelter":[[-754,7064],[-744.55,7064],[-744.55,7086.39],[-743.38,7088.96],[-741.33,7090.99],[-724.16,7090.66],[-714.06,7092.5],
		[-712.98,7093.63],[-712.98,7097.2],[-718.96,7097.11],[-719.25,7101.43],
		[-719.24,7096.96],[-712.97,7097.2],[-712.97,7092.8],[-712.52,7089.55]],
	"Waterworks":[[-794,7138],[-817.47,7138],[-817.43,7130.82],[-818.33,7125.39],
		[-822.8,7123.12],[-815.37,7122.07],[-810.09,7120.73],[-808.17,7118.44],[-803.94,7117.66],[-802.87,7115.37],
		[-802.95,7111.31],[-802.53,7106.31],[-799.14,7104.33],[-798.44,7090.14],[-798.,7064.49]],
	"UpperLoop":[[-1072,6999],[-1072,7064],[-1008,7064],[-975,7064],[-951,7063.7],[-947,7060],[-942,7058.27],[-942,7025]],
	"SchoolRun":[[-805.2,7072.41],[-805.2,7064],[-732.28,7064],[-732.28,7053.11],[-736.33,7048.11],
		[-741.65,7045.11],[-741.59,7034.9],[-746.55,7033.77],[-754,7033.81],[-754,7061.24]],
	"HomeFront":[[-797.08,7072.91],[-797.46,7089.77],[-798.14,7103.46],[-793.27,7110.39],
		[-782.42,7110.39],[-754.01,7110.39],[-754,7071.93],[-744.24,7071.35],[-735.68,7071.29]],
	"EveningLine":[[-1183,7462],[-1183,7510],[-1152.1,7509.3],[-1152.1,7503.96],
		[-1152,7509.4],[-1119.5,7509.4],[-1119.46,7504.31],[-1119.2,7510],[-1084,7510]],
	"Cleaners":[[-1016,7423],[-998.2,7423],[-998.92,7399.2],[-998.19,7394.96],[-995.02,7393.72],[-995.22,7390.66],
		[-995.22,7386.71],[-996.4,7382.4],[-998.85,7378],[-998.36,7365],[-995.7,7365.81]],
	"Bakery":[[-924,7423],[-948.44,7423],[-948.62,7409.48],[-947.33,7397.3],
		[-949.65,7391.72],[-951,7380.53],[-948.5,7376],[-946.35,7371]],
	"CoachToWalk":[[-1205,7510],[-913.7,7510],[-913.7,7471],[-921,7466],[-921,7423],[-921,7363]],
	"Produce":[[-1113,7275],[-1108,7283],[-1081,7295],[-1081,7408],[-1084,7422],[-1084,7510]],
	"WalkToCanal":[[-921,7391],[-921,7423],[-1016,7423],[-1016,7371],[-1007,7378]],
	"Procession":[[-834,7579],[-812,7579],[-801,7583],[-771,7580],[-771,7555],[-771,7532]],
	"Cinema":[[-768,7479],[-768,7423],[-765,7382],[-764,7363],[-772,7350],[-772,7306],[-765,7300],[-766,7290]],
	"Firehouse":[[-697,7446],[-697,7337.2],[-585,7337.2]],
	"Siding":[[-1028.1,7287],[-1028.1,7263],[-1028.1,7250],[-1028.1,7240]]
}
var game
var world
var hero: CharacterBody3D
var loader
var issues := 0
var length := 0.
var steps := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	if not (City.ready() and Depot.ready()):
		var required := "--owner" in OS.get_cmdline_user_args()
		print("FAIL" if required else "SKIP"," San Antonio walk | no owner library")
		quit(1 if required else 0)
		return
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	world = game.corridor
	hero = game.player
	for child in hero.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 12:
		await physics_frame
	var base := ProjectSettings.globalize_path("res://")
	loader = load(base.path_join("../tools/capture_load.gd").simplify_path())
	# Load the ordinary sector. Disable random encounters during the test
	# and leave terrain, controller and all posts active for every crossing.
	world.set_physics_process(false)
	game.player.camera.make_current()
	for trip: String in WALKS:
		var start := length
		if not await walk(trip):
			issues += 1
		else:
			print("walked ",trip," ",roundi(length-start),"m")
	print("PASS" if issues==0 else "FAIL"," San Antonio walk | trips=",WALKS.size(),
		" distance=",roundi(length),"m frames=",steps," issues=",issues)
	await process_frame
	quit(0 if issues==0 else 1)


func walk(id: String) -> bool:
	var points: Array = WALKS[id]
	var start := Vector3(points[0][0],0,points[0][1])
	world.refresh(start)
	if not loader.settle(world) or not world.sectors.loaded.get("river_walk"):
		return fail(id,"sector missing")
	var city = world.sectors.loaded.river_walk.get_node_or_null("SanAntonio")
	if not city:
		return fail(id,"owner installation did not publish")
	var floor_y: float = world.relief.grade(start.x-world.position.x,start.z-world.position.z)
	hero.velocity = Vector3.ZERO
	hero.rotation = Vector3.ZERO
	hero.move(Vector2.ZERO)
	hero.position = start+Vector3.UP*(floor_y+.56)
	world.terrain.collision_target = hero
	for i in 48:
		await physics_frame
	if not hero.is_on_floor() or absf(hero.position.y-floor_y)>.52:
		return fail(id,"unsupported start")
	var stall := 0
	var air := 0
	for waypoint: Array in points.slice(1):
		var target := Vector2(waypoint[0],waypoint[1])
		for i in 4200:
			var at := Vector2(hero.position.x,hero.position.z)
			var remaining := at.distance_to(target)
			if remaining<.16:
				break
			# Climb and descend the entire covered flight at walking speed.
			# Also charge it at full sprint on the separate uphill approach.
			hero.move(at.direction_to(target),id!="BoardingStair")
			await physics_frame
			steps += 1
			var p := Vector2(hero.position.x,hero.position.z)
			length += at.distance_to(p)
			air = 0 if hero.is_on_floor() else air+1
			stall = stall+1 if p.distance_to(target)>remaining-.008 else 0
			if air>37 or stall>23 or i==4199:
				return fail(id,"path to "+str(target)+" stalled="+str(stall)+" air="+str(air))
		if waypoint.size()==3 and absf(hero.position.y-floor_y-waypoint[2])>.18:
			return fail(id,"missed upper landing")
	hero.move(Vector2.ZERO)
	return true


func fail(id: String, reason: String) -> bool:
	hero.move(Vector2.ZERO)
	var hits := []
	for i in hero.get_slide_collision_count():
		var contact := hero.get_slide_collision(i)
		hits.append([contact.get_collider().name,contact.get_position(),contact.get_normal()])
	printerr("FAIL Walk ",id," ",reason," at ",hero.position," slides ",hits)
	return false
