extends SceneTree

# Drive the survey through the sloping streets with real steering, wheel
# contacts and suspension. A separate truck start for each entry road.
const Depot = preload("res://world/south/antone/depot.gd")
const City = preload("res://world/south/austin_stock.gd")
const ROUTES := {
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
	if not (City.ready() and Depot.ready()):
		var required := "--owner" in OS.get_cmdline_user_args()
		print("FAIL" if required else "SKIP"," South Flores | requires San Antonio companion")
		quit(1 if required else 0)
		return
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	world = game.corridor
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
		for wheel in car.wheels:
			if not wheel.grounded:
				continue
			contacts += 1
			var body = wheel.ground
			if body is Node and body.get_meta("module","") in ["cut","stub","asphalt","cracked","alley","bay","four_way"]:
				paved = true
		contact_min = mini(contact_min,contacts)
		if contacts==car.wheels.size():
			contact_ticks += 1
		gap = 0 if contacts else gap+1
		longest_gap = maxi(gap,longest_gap)
		if paved:
			pavement += 1
		if gap>5 or car.hp!=hull or impacts or not car.driving or car.global_basis.y.y<.84 or drift>1.65:
			printerr("Lost lane ",drift," air ",gap," wheels ",contacts)
			return false
		if stopped and car.linear_velocity.length()<.22:
			print("Stop ",id," distance ",roundi(distance)," peak ",speed," lane error ",drift,
				" ticks touching paving ",pavement," longest gap ",longest_gap,
				" min wheels ",contact_min," all wheels ",contact_ticks," of ",i+1)
			return remaining<=2. and pavement>300 and contact_min>=2 and car.exit_vehicle()
	return false
