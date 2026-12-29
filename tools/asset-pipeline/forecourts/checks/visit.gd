extends SceneTree

# In a private, staged checkout. Run --headless or supply --resolution and
# --disable-render-loop for real game captures via FORECOURT_VIEWS.
const Apron = preload("apron.gd")
const Tours = preload("stops.gd")
const WALK := {
	"wattz":[[14,27],[43,20],[74,10],[79,21],
		[86,26],[86,33],[93,33],[86,33],[86,26],[103,25],[102.8,31],[102.8,25],
		[89,20],[89,18],[93,17],[93,12],[103,12],[102.9,5],[103,-6],
		[106,-8],[112,-9],[112,-21],[112,-9],[117,-4],[121,0],[127,0],
		[127,-12],[127,-17],[125,-18],[127,-18],[127,-22],[128,-18],[127,0]],
	"capitol":[[13,50.5],[17,50.5],[21,50.5],[25,50.5],[26.4,50.6],[26.8,52],[26.8,50],
		[31,50],[38.65,50],[38.72,45.5],[33,45.5],[32,45.4],[32,42],
		[38.6,42],[38.6,37.9],[35,37.9],[29.5,37.9],[29.4,39.9],[24.9,39.9],
		[19,39.9],[15,39.9],
		[15,23],[23,23],[32,23],[36,23],[36,26.3],[42,25.95],[36,26.3],[36,23],[24,23]]
}
var world
var game
var player
var camera
var frames := 0
var directory := OS.get_environment("FORECOURT_VIEWS")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for tick in 12:
		await physics_frame
	game = zone.get_node("Game")
	player = game.player
	world = game.corridor
	world.set_physics_process(false)
	player.set_physics_process(false)
	for n in player.get_children():
		if n.get_script()==preload("res://gameplay/player_input.gd"):
			n.process_mode = Node.PROCESS_MODE_DISABLED
	camera = Camera3D.new()
	zone.add_child(camera)
	camera.make_current()
	camera.far = 1600.
	zone.get_node("Player/Eyes/WeaponView").hide()
	for n in zone.find_children("*","CanvasLayer",true,false):
		n.hide()
	for id in OS.get_cmdline_user_args():
		if (id not in WALK and id not in Tours.DATA) or not await visit(id):
			push_error("Failed visit "+id)
			failures += 1
	await process_frame
	zone.free()
	await process_frame
	print("FORECOURTS failures=",failures," movement_ticks=",frames)
	quit(int(failures>0 or frames==0))


func visit(stop: String) -> bool:
	var stream = world.sectors
	var extra: Dictionary = Tours.DATA.get(stop,{})
	var id: String = extra.get("sector",stop)
	var points: Array = extra.get("path",WALK[id])
	var first: Vector3 = stream.location(id,[points[0][0],.22,points[0][1]])
	player.position = first
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	camera.position = first+Vector3.UP*1.65
	world.refresh(first)
	world.director.update(first,6.)
	for i in 6000:
		if not stream.busy() and not world.cities.busy():
			break
		await process_frame
	if stream.failed or not stream.loaded.has(id) or stream.busy():
		return false
	var sector = stream.loaded[id]
	var site = sector.get_node_or_null(extra.get("root","TaylorReceiving" if id=="wattz" else "AustinSuperDuper"))
	if not site or not site.done:
		return false
	var base: Vector3 = sector.global_position
	base.y = 0
	for i in 10:
		await physics_frame
	if not measure(site,stop,extra.get("count",91 if id=="wattz" else 80)):
		return false
	var ok := check_bases(site)
	if extra.is_empty() and not Apron.check(site,id):
		ok = false
	if not truck_access(id,extra):
		ok = false
	for at in points:
		if not await walk(base,Vector2(at[0],at[1])):
			ok = false
			break
		if at==[127,-22] or at==[32,45.4]:
			const Drop = preload("res://world/drop_placement.gd")
			var drop = Drop.snap(game,player.global_position+Vector3.FORWARD*1.2)
			if drop==null or not Drop.can_place(game,drop):
				print("DROP BLOCKED ",at)
				ok = false
			else:
				print("DROP CLEAR ",drop)
	if not directory.is_empty():
		root.disable_3d = false
		for shot in views(id) if extra.is_empty() else Tours.views(stop):
			if not await capture(base,shot):
				ok = false
		root.disable_3d = true
	stream.request(Vector3(0,0,-9000))
	await process_frame
	await process_frame
	return ok and not is_instance_valid(site) and stream.loaded.is_empty()


# Check parking on the forecourts. The descending grade is driven in drive.gd.
func truck_access(id: String, extra: Dictionary) -> bool:
	var clear := 0
	var tested := 0
	var lanes := [[62,13,73,9.1],[73,9.1,92,8],[79,24,104,24]]
	if id=="capitol":
		lanes = [[15,22,15,34],[15,34,15,60],[15,60,21,60],[17,21.84,36,21.84]]
	var space: TruckSpace = game.car.space
	for lane in extra.get("lanes",lanes):
		var start := Vector2(lane[0],lane[1])
		var section := Vector2(lane[2],lane[3])-start
		var yaw := atan2(section.x,section.y)
		var n := ceili(section.length())
		for i in n+1:
			var p := start+section*float(i)/n
			var at: Vector3 = world.sectors.location(id,[p.x,0,p.y])
			var pose = space.footing(at,yaw)
			tested += 1
			if pose!=null and space.open(pose):
				clear += 1
			else:
				print("TRUCK BLOCKED ",p," footing=",pose!=null)
	print("TRUCK ",id," ",clear,"/",tested)
	return tested==clear


func check_bases(site) -> bool:
	# Query the supporting surface, never the tested object's own triangles.
	# Lamp and barrier pivots lie away from their posts. Screens hang on the wall.
	var physics := root.get_world_3d().direct_space_state
	var offsets := {"lamp":Vector3(0,0,.82),"bar":Vector3(-.09,0,1.05),
		"glasshouse":Vector3(7.52,1.25,1.09),"eats":Vector3(-1.4,0,4.44)}
	var count := 0
	var ok := true
	for role in site.batches:
		if role in ["screen","hood"]:
			continue
		var skip := []
		for collider in site.support.get_children():
			if collider.name.begins_with(role+"_"):
				skip.append(collider)
				collider.disabled = true
		if not Tours.bearing(site,role):
			ok = false
		for pose in site.batches[role]:
			var p: Vector3 = site.to_global(pose*offsets.get(role,Vector3.ZERO))
			var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*.13,p-Vector3.UP*.22)
			var hit := physics.intersect_ray(ray)
			var gap: float = p.y-hit.position.y if not hit.is_empty() else INF
			if gap>.022 or gap<-.08:
				print("BAD SUPPORT ",role," ",pose.origin," gap=",gap)
				ok = false
			count += 1
		for collider in skip:
			collider.disabled = false
	print("SUPPORT ",count," ok=",ok)
	return ok


func measure(site, id: String, count_expected: int) -> bool:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://archive/forecourts/index.json"))
	var count := 0
	var tris := 0
	var surfaces := 0
	var biggest := 0
	var roles := {}
	for key in site.placements:
		var mesh: Mesh = site.meshes[key]
		var spec: Dictionary = data[key]
		var lo := Vector3(spec.bounds[0][0],spec.bounds[0][1],spec.bounds[0][2])
		var hi := Vector3(spec.bounds[1][0],spec.bounds[1][1],spec.bounds[1][2])
		var n: int = site.placements[key]
		var batch = site.get_node(key)
		if not batch or batch.multimesh.instance_count!=n or mesh.get_faces().size()!=3*spec.triangles:
			print("Geometry mismatch ",key)
			return false
		if mesh.get_aabb().position.distance_to(lo)>.006 or mesh.get_aabb().end.distance_to(hi)>.006:
			print("Imported bounds mismatch ",key," ",mesh.get_aabb()," expected ",lo," ",hi)
			return false
		if not Tours.materials(key,spec,mesh):
			print("Material mismatch ",key)
			return false
		biggest = maxi(biggest,int(spec.texture_edge))
		count += n
		tris += n*int(spec.triangles)
		surfaces += mesh.get_surface_count()
		var tag: String = spec.ls_tag
		roles[tag] = roles.get(tag,0)+n
	print("SITE ",id," models=",count," source_triangles=",tris," surfaces=",surfaces,
		" max_texture=",biggest," placements=",roles," real_colliders=",site.support.get_child_count())
	if count!=count_expected or biggest==0 or biggest>2048 or site.models.size()!=site.placements.size():
		return false
	return Tours.ledger(site,id,data)


func walk(base: Vector3, goal: Vector2) -> bool:
	# Real FPSController on the Jolt floor, one move per physics tick. No
	# teleports between waypoints, manual ground snap, boost or jumps.
	var stuck := 0
	var best := INF
	for tick in 780:
		await physics_frame
		var p: Vector3 = player.global_position-base
		var delta := goal-Vector2(p.x,p.z)
		player.move(delta.normalized() if delta.length()>.14 else Vector2.ZERO)
		player._physics_process(1./60.)
		frames += 1
		if delta.length()<=.14 and player.is_on_floor():
			print("WALK ",goal," y=",snappedf(p.y,.001))
			return true
		if delta.length()<best-.02:
			best = delta.length()
			stuck = 0
		else:
			stuck += 1
		if stuck>50:
			print("BLOCKED at ",p," heading for ",goal)
			for i in player.get_slide_collision_count():
				print("hit ",player.get_slide_collision(i).get_collider())
			return false
	return false


func views(id: String) -> Array:
	if OS.get_environment("FORECOURT_DETAIL")=="1":
		if id=="wattz":
			return [
				["recovery-wide",Vector3(103,-7.15,15),Vector3(93,-13.79,31.9),56],
				["recovery-approach",Vector3(96,-14.119,20),Vector3(88,-13.48,31.56),58],
				["recovery-test",Vector3(86.71,-13.99,31.87),Vector3(87.25,-14.58,35.32),69],
				["recovery-shift",Vector3(103,-14.013,25),Vector3(95,-10.21,3),66]
			]
		return [
			["poseidon-wide",Vector3(12,-25.34,9.5),Vector3(30,-31.27,28.7),66],
			["poseidon-inlet",Vector3(23,-32.445,14),Vector3(36,-31.8,20.7),70],
			["poseidon-pumps",Vector3(28.94,-32.77,22.5),Vector3(36,-32.89,23),74],
			["poseidon-bay",Vector3(39.24,-32.77,26.26),Vector3(44,-33.05,26.42),74]
		]
	if id=="wattz":
		return [
			["wattz-wide",Vector3(88,-3,38),Vector3(120,-5.7,-18),55],
			["wattz-shift",Vector3(79,-13.87,21),Vector3(103,-9.6,-1),64],
			["wattz-walk",Vector3(103,-13.883,12),Vector3(121,-8.5,-21),63],
			["wattz-repair",Vector3(127,-9.31,-17),Vector3(125,-9.95,-19.71),69],
			["wattz-loading",Vector3(106,-11.853,-8),Vector3(97,-6,-25),67]
		]
	return [
		["austin-wide",Vector3(3,-23.2,21),Vector3(28,-29,44),55],
		["austin-approach",Vector3(13,-32.17,50.5),Vector3(25,-30.27,44),75],
		["austin-front",Vector3(20.9,-32.03,50.47),Vector3(33,-32,46),70],
		["austin-checkout",Vector3(24.83,-32.03,39.9),Vector3(29,-32.15,42.4),74],
		["austin-shelves",Vector3(38.5,-32.03,46),Vector3(29,-32,41),76],
		["austin-desk",Vector3(26,-32.03,49.5),Vector3(29,-32.39,52),72],
		["austin-stock",Vector3(31.8,-32.03,41.55),Vector3(32.3,-32.5,39.83),69]
	]


func capture(base: Vector3, pose: Array) -> bool:
	camera.position = base+pose[1]
	camera.look_at(base+pose[2])
	camera.fov = pose[3]
	camera.reset_physics_interpolation()
	await physics_frame
	for i in 4:
		RenderingServer.force_draw(true,1./30.)
		await process_frame
	var img := root.get_texture().get_image()
	var path := directory.path_join(pose[0]+".png")
	print("CAPTURE ",path," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	return img.save_png(path)==OK
