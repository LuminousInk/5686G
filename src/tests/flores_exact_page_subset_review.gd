extends SceneTree
# Source-identity bounded actual gameplay physics fixture. Never activates
# the full city, never asserts production completion of missing V2 roles.
const Pages = preload("res://world/south/antone/review/flores_exact_pages.gd")
const District = preload("res://world/south/antone/review/flores_district.gd")
const Terrain = preload("res://world/south/antone/review/flores_terrain.gd")
const Content = preload("res://content_path.gd")
var failures:=0
var checks:=0
var scene:=Node3D.new()
var profile

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks+=1
	if not ok:
		failures+=1
	print("PASS " if ok else "FAIL ",label)
	return ok

func run() -> void:
	var pages:=Pages.new()
	if not check(pages.open_exact_subset(),"exact original V1 ZIP, selected source book/pages/BC3 and UV2 remap"):
		quit(1)
		return
	profile=Terrain.profile()
	if not check(profile!=null,"isolated current relief plus original V2 grade"):
		quit(1)
		return
	root.add_child(scene)
	var ground:=Terrain.build(scene,profile)
	var district:=District.new()
	district.layout_subset(profile,pages)
	var steps: Array[Callable]=[]
	district.schedule_subset(scene,steps)
	for step: Callable in steps:
		step.call()
		while district.strips!=null:
			district.finish_page()
			await process_frame
		await process_frame
	var count:=0
	var colliders:=0
	var keys:={}
	for body: Node in district.area.get_children():
		if not body is StaticBody3D:
			continue
		if body.has_meta("placements"):
			count+=body.get_meta("placements").size()
			keys[body.get_meta("module")]=true
			colliders+=body.get_shape_owners().size()
		if body.collision_layer!=1:
			district.failed=true
	check(not district.failed and count==66 and keys.size()==27 and colliders==66,"66 exact owner placements,27 source roles,66 collider owners")
	check(pages.payloads.is_empty() and pages.remapped_layers.size()==33,"all 27 selected source pages published; exact 33 layer map")
	for i in 5:
		await physics_frame
	check(await walk(pages.proof.walk_route),"actual FPSController FloresArcade authored prefix")
	for id: String in pages.proof.drive_routes:
		check(await drive(id,pages.proof.drive_routes[id]),"actual TruckChassis "+id+" authored prefix")
	district.area.queue_free()
	ground.queue_free()
	await process_frame
	check(scene.get_child_count()==0,"local subset actor/terrain/geometry lifecycle cleared")
	print("FLORES EXACT PAGE SUBSET | ",checks," checks | ",failures," failures | 66 source placements only")
	scene.free()
	quit(0 if failures==0 else 1)

func walk(points: Array) -> bool:
	var hero:=FPSController.new()
	var start:=Vector2(points[0][0],points[0][1])
	hero.position=Vector3(start.x,Terrain.grade(profile,start.x,start.y)+.56,start.y)
	scene.add_child(hero)
	for i in 48:
		await physics_frame
	var passed:=hero.is_on_floor()
	var steps:=0
	var air:=0
	var stall:=0
	var longest:=0
	for waypoint: Array in points.slice(1):
		if not passed:
			break
		var target:=Vector2(waypoint[0],waypoint[1])
		for i in 4200:
			var at:=Vector2(hero.position.x,hero.position.z)
			var remaining:=at.distance_to(target)
			if remaining<.16:
				break
			hero.move(at.direction_to(target),true)
			await physics_frame
			steps+=1
			var next:=Vector2(hero.position.x,hero.position.z)
			air=0 if hero.is_on_floor() else air+1
			longest=maxi(longest,air)
			stall=stall+1 if next.distance_to(target)>remaining-.008 else 0
			if air>37 or stall>23 or i==4199:
				printerr("Flores walk HOLD at ",hero.position," air ",air," stalled ",stall)
				passed=false
				break
	hero.move(Vector2.ZERO)
	print("FloresArcade prefix actual steps ",steps," longest air ",longest)
	hero.queue_free()
	await process_frame
	return passed and steps>0

func drive(id: String,points: Array) -> bool:
	# Actual campaign driving-only chassis and its unmodified four wheels,
	# suspension and steering configuration. No vehicle gameplay/equipment.
	var car:=TruckChassis.new()
	var cfg=JSON.parse_string(FileAccess.get_file_as_string(Content.file("vehicles/truck.json")))
	car.build(cfg)
	var route:=Curve2D.new()
	for row: Array in points:
		route.add_point(Vector2(row[0],row[1]))
	var start:=route.get_point_position(0)
	var heading:=PI*.5-(route.get_point_position(1)-start).angle()
	car.position=Vector3(start.x,Terrain.grade(profile,start.x,start.y)+.53,start.y)
	car.rotation.y=heading
	car.running=true
	var impacts: Array=[]
	car.crashed.connect(func(severity: float,_way: Vector3,_struck: Node): impacts.append(severity))
	scene.add_child(car)
	car.settle()
	car.drive(Vector2.ZERO,true)
	for i in 56:
		await physics_frame
	var distance:=route.get_baked_length()
	var drift:=0.
	var speed:=0.
	var braking:=false
	var stopped:=false
	var pavement:=0
	var longest_gap:=0
	var contact_min:=4
	var gap:=0
	var ticks:=0
	var passed:=false
	for i in 6000:
		var at:=Vector2(car.position.x,car.position.z)
		var progress:=route.get_closest_offset(at)
		var ahead:=route.sample_baked(minf(distance,progress+5.8))
		var delta:=ahead-at
		var remaining:=distance-progress
		var pace:=car.pace()
		var target:=minf(10.,sqrt(maxf(0.,remaining*6.6)))
		var far:=route.sample_baked(minf(distance,progress+15.))
		var turn:=absf(delta.angle_to(far-ahead))
		target=minf(target,lerpf(10.,4.9,smoothstep(.18,.7,turn)))
		var pedal:=clampf((target-pace)*.44,-.7,.65)
		var axis:=Vector2(car.global_basis.x.x,car.global_basis.x.z)
		var ask:=atan(6.7*delta.dot(axis)/maxf(.25,delta.length_squared()))/.6
		var steering:=clampf(signf(ask)*pow(absf(ask),1./1.35),-1.,1.)
		if remaining<2.15:
			braking=true
		if braking:
			if pace<1.:
				stopped=true
			pedal=0. if stopped else -.77
		car.drive(Vector2(steering,pedal),stopped)
		await physics_frame
		ticks+=1
		speed=maxf(speed,car.pace())
		drift=maxf(drift,(at-route.sample_baked(progress)).length())
		var contacts:=0
		var paved:=false
		for wheel: TruckWheel in car.wheels:
			if not wheel.grounded:
				continue
			contacts+=1
			var body=wheel.ground
			if body is Node and body.get_meta("module","") in ["cut","stub","asphalt","cracked","alley","bay","four_way","parking","apron","paving"]:
				paved=true
		contact_min=mini(contact_min,contacts)
		gap=0 if contacts else gap+1
		longest_gap=maxi(gap,longest_gap)
		if paved:
			pavement+=1
		if gap>5 or not impacts.is_empty() or car.global_basis.y.y<.84 or drift>1.65:
			printerr("Flores chassis HOLD ",id," at ",car.position," drift ",drift," gap ",gap," impacts ",impacts)
			break
		if stopped and car.linear_velocity.length()<.22:
			passed=remaining<=2. and pavement>300 and contact_min>=2
			break
	print("Flores actual chassis ",id," ticks ",ticks," peak ",speed," lane error ",drift," pavement ticks ",pavement," longest gap ",longest_gap," min wheels ",contact_min," impacts ",impacts)
	car.running=false
	car.queue_free()
	await process_frame
	return passed
