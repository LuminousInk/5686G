extends SceneTree

# Drive the survey through the sloping streets with real steering, wheel
# contacts and suspension. A separate truck start for each entry road.
const Depot = preload("res://world/south/antone/v2/depot.gd")
const City = preload("res://world/south/austin_stock.gd")
const ROUTES := {
	"InterstateIn":[[-836.70,7485.42],[-831.03,7520.96],[-826.45,7553.58],[-823.98,7576.41],[-820.13,7626.71],
		[-816.82,7672.60],[-816.80,7676.13],[-817.93,7679.61],[-819.91,7681.85],[-823.77,7682.42],
		[-827.94,7682.53],[-865.03,7683.54],[-923.17,7685.12],[-936.49,7685.48],[-940.70,7685.35],
		[-943.83,7684.35],[-945.82,7680.65],[-946.37,7677.44],[-947.59,7637.42],[-949.06,7583.54]],
	"InterstateOut":[[-999.79,7690.38],[-932.82,7688.56],[-888.83,7687.32],[-869.84,7686.80],[-826.54,7685.75],
		[-821.85,7685.45],[-817.10,7684.08],[-814.46,7681.10],[-813.05,7677.52],[-813.34,7672.14],
		[-814.28,7659.86],[-818.01,7606.51],[-821.37,7565.88],[-824.11,7543.50],[-827.16,7521.89],
		[-831.62,7492.84]],
	"RedRocket":[[-895.07,7579.97],[-894.11,7615.07],[-892.82,7662.56],[-892.91,7683.21],[-893.20,7697.84]],
	"ScaleHouse":[[-1001.06,7690.49],[-905.70,7687.90],[-897.47,7687.46],[-893.34,7686.41],[-890.67,7683.87],
		[-889.23,7680.84],[-889.12,7675.61],[-891.26,7596.98],[-891.70,7581.46]],
	"DeckApproach":[[-951.1,7585.67],[-948.3,7675.28],[-947.19,7680.22],[-944.97,7683.04],
		[-941.06,7685.89],[-936.31,7687.05],[-878.56,7685.56],[-872.98,7684.47],
		[-868.75,7681.59],[-866.36,7678.19],[-865.99,7673.26],[-866.24,7670.63],
		[-870.39,7616.25],[-874.73,7557.26],[-878.91,7501.1]],
	"DeckReturn":[[-882.03,7501.2],[-877.83,7557.62],[-873.52,7616.13],[-869.54,7669.97],
		[-869.04,7676.26],[-869.84,7680.44],[-872.39,7683.42],[-876.23,7684.55],
		[-881.8,7684.62],[-885.11,7683.88],[-887.91,7681.44],[-889.18,7678.87],
		[-890.51,7660.71],[-891.56,7656.67],[-894.19,7653.43],[-898.79,7651.6],
		[-931.62,7652.39],[-1001.43,7654.26],[-1053.04,7655.65]],
	"Poseidon":[[-1005.6,7508.],[-1005.63,7559.16],[-1006,7570.58],[-1005.29,7574.68],
		[-1003.37,7577.53],[-995.47,7581.75],[-992.94,7584.2],[-991.91,7586.82],
		[-991.51,7595.19],[-991.49,7599.89],[-992.18,7602.67],[-994.58,7605.32],
		[-997.4,7606.12],[-1000.3,7605.83],[-1007.83,7601.05],[-1012.91,7599.32],
		[-1016.18,7599.88],[-1019.38,7601.7],[-1022.,7605.1],[-1026.6,7613.39],
		[-1053.,7642.37]],
	"SouthFlores":[[-1213,7659.6],[-1114,7609],[-1097,7597],[-1083.7,7578.2]],
	"StockRoad":[[-1212,7655],[-1064,7656],[-915,7652],[-899,7652.77]],
	"StationReturn":[[-1208,7655],[-1075,7656],[-1069,7655.5],[-1064,7653.8],[-1059.5,7650],
		[-1053.6,7643.4],[-1027,7614],
		[-1023,7607],[-1018,7596],[-1012,7571],[-1005.78,7534],[-1005.78,7509]],
	"Navarro":[[-947.76,7690],[-948.79,7652.86],[-950.58,7586.3]],
	"Lavaca":[[-951.04,7582.03],[-949.14,7639],[-948,7645],[-945.73,7649],
		[-939.69,7651.93],[-930,7652.4],[-901,7651.6]]
}
var game
var car
var world
var impacts := 0
var ticks := 0
var hull: int
var failed := false


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	# This candidate must never consume old V1 results or activate a private pack.
	if not preload("res://world/south/antone/dispatch.gd").v2_source_receipt() and not preload("res://world/south/antone/dispatch.gd").v2_review_source_receipt():
		print("HOLD Lavaca V2 | exact activation receipt and companions required")
		quit(1 if "--owner" in OS.get_cmdline_user_args() else 0)
		return
	if not (City.ready() and Depot.ready()):
		var required := "--owner" in OS.get_cmdline_user_args()
		print("FAIL" if required else "SKIP"," South Flores | requires San Antonio companion")
		quit(1 if required else 0)
		return
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	world = game.corridor
	if world.relief.antone_generation!=preload("res://world/south/antone/dispatch.gd").v2_expected_generation():
		printerr("HOLD Lavaca V2 | current world selected another generation")
		zone.queue_free()
		await process_frame
		quit(1)
		return
	car = game.car
	for child in game.player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 12:
		await physics_frame
	car.crashed.connect(bump)
	hull = car.hp
	for id: String in ROUTES:
		var route := Curve2D.new()
		for node: Array in ROUTES[id]:
			route.add_point(Vector2(node[0],node[1]))
		if not await trip(id,route):
			failed = true
			printerr("FAIL ",id," near ",car.position," speed ",car.pace()," hp ",car.hp," impacts ",impacts)
			break
	print("FAIL" if failed else "PASS"," South Flores drive | trips=",ROUTES.size()," ticks=",ticks," hp=",car.hp)
	zone.queue_free()
	await process_frame
	quit(1 if failed else 0)


func bump(severity: float,_way: Vector3,struck: Node) -> void:
	impacts += 1
	print("Truck impact ",struck.get_path() if struck else ""," severity ",severity," at ",car.position)


func trip(id: String,route: Curve2D) -> bool:
	var p := route.get_point_position(0)
	var start := Vector3(p.x,world.relief.grade(p.x-world.position.x,p.y-world.position.z)+.53,p.y)
	world.refresh(start)
	var base := ProjectSettings.globalize_path("res://")
	var loader = load(base.path_join("../tools/capture_load.gd").simplify_path())
	if not loader.settle(world) or not world.sectors.loaded.has("river_walk"):
		return false
	if not world.sectors.loaded.river_walk.has_node("SanAntonio"):
		return false
	if id=="DeckReturn":
		await physics_frame
		await physics_frame
		var deck: Dictionary = game.ray(start+Vector3.UP*35.,start,[car.get_rid()])
		if not deck or deck.collider.get_meta("module","") not in ["double","pier"]:
			printerr("Cannot start on southbound deck at ",start)
			return false
		start.y = deck.position.y+.53
	var heading: float = PI*.5-(route.get_point_position(1)-p).angle()
	car.position = start
	car.rotation = Vector3(0,heading,0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	game.player.position = start+car.basis.x*1.9
	if not car.enter_vehicle():
		return false
	world.terrain.collision_target = car
	car.drive(Vector2.ZERO,true)
	for i in 56:
		await physics_frame
	var distance := route.get_baked_length()
	var drift := 0.
	var speed := 0.
	var braking := false
	var stopped := false
	var pavement := 0
	var on_deck := 0
	var longest_gap := 0
	var contact_ticks := 0
	var contact_min := 4
	var gap := 0
	for i in 6000:
		var at := Vector2(car.position.x,car.position.z)
		var progress := route.get_closest_offset(at)
		var ahead := route.sample_baked(minf(distance,progress+5.8))
		var delta := ahead-at
		var remaining := distance-progress
		var pace: float = car.pace()
		var target := minf(10.,sqrt(maxf(0.,remaining*6.6)))
		# Brake on approach, using the change in direction ahead of the
		# front axle. Full throttle around the four-way overshoots the lane.
		var far := route.sample_baked(minf(distance,progress+15.))
		var turn := absf(delta.angle_to(far-ahead))
		target = minf(target,lerpf(10.,4.9,smoothstep(.18,.7,turn)))
		var pedal := clampf((target-pace)*.44,-.7,.65)
		var axis := Vector2(car.global_basis.x.x,car.global_basis.x.z)
		var ask := atan(6.7*delta.dot(axis)/maxf(.25,delta.length_squared()))/.6
		var steering := clampf(signf(ask)*pow(absf(ask),1./1.35),-1.,1.)
		if remaining<2.15:
			braking = true
		if braking:
			if pace<1.:
				stopped = true
			pedal = 0. if stopped else -.77
		car.drive(Vector2(steering,pedal),stopped)
		await physics_frame
		ticks += 1
		speed = maxf(speed,car.pace())
		drift = maxf(drift,(at-route.sample_baked(progress)).length())
		var contacts := 0
		var paved := false
		var elevated := false
		for wheel in car.wheels:
			if not wheel.grounded:
				continue
			contacts += 1
			var body = wheel.ground
			if body is Node and body.get_meta("module","") in ["double","pier","shear"]:
				elevated = true
			if body is Node and body.get_meta("module","") in ["cut","stub","asphalt","cracked","alley","bay","four_way","parking","apron","paving","double","pier","shear"]:
				paved = true
		contact_min = mini(contact_min,contacts)
		if contacts==car.wheels.size():
			contact_ticks += 1
		gap = 0 if contacts else gap+1
		longest_gap = maxi(gap,longest_gap)
		if elevated:
			on_deck += 1
		if paved:
			pavement += 1
		if gap>5 or car.hp!=hull or impacts or not car.driving or car.global_basis.y.y<.84 or drift>1.65:
			printerr("Lost lane ",drift," air ",gap," wheels ",contacts)
			return false
		if stopped and car.linear_velocity.length()<.22:
			print("Stop ",id," distance ",roundi(distance)," peak ",speed," lane error ",drift,
				" ticks touching paving ",pavement," deck ",on_deck," longest gap ",longest_gap,
				" min wheels ",contact_min," all wheels ",contact_ticks," of ",i+1)
			if id.begins_with("Deck") and on_deck<670:
				return false
			return remaining<=2. and pavement>300 and contact_min>=2 and car.exit_vehicle()
	return false
