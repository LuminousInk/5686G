extends SceneTree

# Controller traversal with real Jolt sweeps and stair logic. Only the start
# of each itinerary is a set-down. No jumps, clipping or per-corner teleports.
const City = preload("res://world/south/austin_stock.gd")
const Depot = preload("res://world/south/antone/depot.gd")
const WALKS := {
	"Tenement":[[-1089.02,7586.89],[-1084.02,7590.46],[-1081.94,7591.93],[-1079.77,7593.48],[-1077.65,7594.34],
		[-1077.03,7593.11],[-1072.84,7596.06],[-1074.48,7598.34],[-1077.82,7603.02,3.50],[-1079.91,7601.85],
		[-1080.56,7601.12],[-1078.85,7598.73],[-1077.56,7597.19],[-1076.56,7597.64],[-1075.29,7595.89],
		[-1077.45,7594.08],[-1076.96,7593.39],[-1076.22,7592.35],[-1075.82,7591.79],[-1076.71,7591.15],
		[-1078.06,7590.19],[-1079.01,7589.51,3.21],[-1078.06,7590.19],[-1076.71,7591.15],[-1075.82,7591.79],
		[-1076.22,7592.35],[-1076.96,7593.39],[-1077.45,7594.08],[-1075.29,7595.89],[-1076.56,7597.64],
		[-1077.56,7597.19],[-1078.85,7598.73],[-1080.56,7601.12],[-1079.91,7601.85],[-1077.82,7603.02,3.50],
		[-1074.48,7598.34],[-1072.84,7596.06],[-1077.03,7593.11],[-1077.65,7594.34],[-1079.77,7593.48],
		[-1081.94,7591.93],[-1084.02,7590.46],[-1089.02,7586.89]],
	"LunchRun":[[-1193.3,7655],[-1195.12,7648.21],[-1199.07,7646.74],[-1201.8,7643.61],
		[-1203.65,7640.77],[-1205.67,7637.09],[-1208.25,7636.66],[-1209.07,7633.2],[-1210.37,7628.19],
		[-1209.42,7624.83],[-1191.27,7624.19],[-1183,7619.81],[-1183,7581]],
	"FloresArcade":[[-1195.12,7648.21],[-1192,7641.41],[-1187.46,7639.02],[-1175.93,7633.02],
		[-1160.75,7625.37],[-1144.92,7617.3],[-1133.01,7611.53],[-1120.59,7605.07],[-1106.05,7604.94],[-1095,7594.31]],
	"LateDelivery":[[-1205.67,7637.09],[-1203.65,7640.77],[-1201.8,7643.61],[-1199.07,7646.74],
		[-1193.3,7655],[-1064,7656],[-1037.03,7622.25],[-1041.59,7617.4],[-1039.87,7614.21],
		[-1037.99,7611.22],[-1034.97,7607.39],[-1032.1,7605.49],[-1030.09,7605.72],
		[-1028.81,7602.96],[-1029.76,7601.95],[-1032.65,7599.64],[-1033.99,7598.43],
		[-1036.07,7597.24],[-1036.91,7597.23],[-1033.99,7598.43],[-1029.76,7601.95],[-1022.76,7605.9]],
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
	var snap: float = hero.floor_snap_length
	var longest := 0
	for waypoint: Array in points.slice(1):
		var target := Vector2(waypoint[0],waypoint[1])
		for i in 4200:
			var at := Vector2(hero.position.x,hero.position.z)
			var remaining := at.distance_to(target)
			if remaining<.16:
				break
			# Climb and descend the entire covered flight at walking speed.
			# Sprint the separate climb. Walk the longer interior flight both ways.
			hero.move(at.direction_to(target),id not in ["BoardingStair","Tenement"])
			await physics_frame
			steps += 1
			var p := Vector2(hero.position.x,hero.position.z)
			length += at.distance_to(p)
			air = 0 if hero.is_on_floor() else air+1
			longest = maxi(longest,air)
			stall = stall+1 if p.distance_to(target)>remaining-.008 else 0
			if air>37 or stall>23 or i==4199:
				return fail(id,"path to "+str(target)+" stalled="+str(stall)+" air="+str(air))
		if waypoint.size()==3 and absf(hero.position.y-floor_y-waypoint[2])>.18:
			return fail(id,"missed upper landing")
	hero.move(Vector2.ZERO)
	if id=="Tenement" and (longest>12 or not is_equal_approx(hero.floor_snap_length,snap)):
		return fail(id,"stair transition, longest air interval "+str(longest))
	return true


func fail(id: String, reason: String) -> bool:
	hero.move(Vector2.ZERO)
	var hits := []
	for i in hero.get_slide_collision_count():
		var contact := hero.get_slide_collision(i)
		hits.append([contact.get_collider().name,contact.get_position(),contact.get_normal()])
	printerr("FAIL Walk ",id," ",reason," at ",hero.position," slides ",hits)
	return false
