extends "play.gd"

# Use a fresh XDG_DATA_HOME. No synthetic house sources, test doubles or
# manifest changes. Run the same test against the optional private project.
const Frontage = preload("frontage.gd")
const Store = preload("res://world/taylor/store.gd")
const Stock = preload("res://world/taylor/stock.gd")
const Plat = preload("res://world/taylor/plat.gd")
const Streets = preload("res://world/taylor/streets.gd")
var errors := 0
var game
var world
var stream
var plat
var probes := 0
var frames := 0
var parking := 0
var exclusions: Array[RID] = []
var max_gap := 0.


func _initialize() -> void:
	run.call_deferred()


func expect(ok: bool, reason: String) -> void:
	if not ok:
		errors += 1
		if errors<=12:
			push_error(reason)


func run() -> void:
	root.disable_3d = true
	start()
	await scene_changed
	var desk = current_scene
	await process_frame
	# Use the Capitol free-travel stop. The campaign arrival opens a modal.
	await desk.launch(1)
	game = desk.game
	if not is_instance_valid(game):
		push_error("The desk did not enter gameplay")
		quit(1)
		return
	world = game.corridor
	stream = world.sectors
	plat = Plat.new(stream)
	expect(stream.sector_started.is_connected(Town.begin.bind(stream)),"Missing Taylor listener")
	var before: int = stream.sector_started.get_connections().size()
	Town.bind_site(world)
	expect(stream.sector_started.get_connections().size()==before,"Duplicate Taylor listener")
	var live := Plat.approved(Plat.candidates(world.resolver))
	var views := "views" in OS.get_cmdline_user_args()
	if views or "owner" in OS.get_cmdline_user_args():
		expect(live,"Owner check requires both original imported house scenes")
		expect(stream.forecourts.has("wattz"),"Owner check requires the original Taylor forecourts")
	var drive := "drive" in OS.get_cmdline_user_args()
	var player = game.player
	exclusions.append(player.get_rid())
	player.position = stream.location("wattz",[112.7 if drive else 115.,.5,33])
	player.reset_physics_interpolation()
	world.refresh(player.position)
	for frame in 1200:
		await physics_frame
		if frame>45 and not stream.busy() and not world.cities.busy() and player.is_on_floor():
			break
	expect(stream.loaded.has("wattz") and not stream.failed,"Wattz failed to stream")
	expect(player.is_on_floor() and "wattz" in game.progress.beacons,"Discovery or floor contact failed")
	if errors:
		quit(1)
		return
	var sector: Node3D = stream.loaded.wattz
	var site_live = sector.get_node_or_null(Town.SITE)
	var original := sector.get_child_count()
	var preview: Marker3D
	var existing := {"TaylorReceiving":91,"BlacklandSeed":52,"RelayHill":24}
	for key in existing:
		var neighbor = sector.get_node_or_null(key)
		if stream.forecourts.has("wattz"):
			var count := 0
			if neighbor:
				for n in neighbor.placements.values():
					count += n
			expect(count==existing[key],"Changed original site "+key)
	if live:
		for i in 1200:
			if not is_instance_valid(site_live) or site_live.done:
				break
			await physics_frame
		if not is_instance_valid(site_live) or not site_live.done:
			push_error("Exact homes failed native inspection")
			quit(1)
			return
		await physics_frame
		print("TAYLOR peak_step_us=",site_live.peak_step_us)
		var counts := {Plat.EMPTY:0,Plat.CABIN:0}
		expect(site_live.find_children("taylor_*","StaticBody3D",false,false).size()==10,"Extra or missing houses")
		for lot in Plat.HOMES:
			var home := site_live.get_node_or_null("taylor_"+lot[0]) as StaticBody3D
			if not home:
				expect(false,"Missing house "+lot[0])
				continue
			var visual := home.get_node_or_null("VisualRoot") as MeshInstance3D
			expect(visual and visual.is_visible_in_tree() and visual.mesh==site_live.stock[lot[1]].mesh,
				"Incorrect visible mesh at "+lot[0])
			var tag: String = home.get_meta("ls_tag","")
			if counts.has(tag):
				counts[tag] += 1
			expect(tag==lot[1] and not home.get_meta("placeholder_pending")
				and home.get_meta("fit_sha256")==Plat.SHA256[lot[1]]
				and home.get_meta("resolved_path")==Plat.MODELS[lot[1]],"Bad source")
			expect(contact(home,site_live.stock[lot[1]]),"Missing model collision at "+lot[0])
			exclusions.append(home.get_rid())
		for code: String in Plat.SOURCES:
			var cover := Stock.upper_cover(site_live.stock[code])
			print("TAYLOR ",code," upper_cover=",cover)
			expect(cover>=0. and (cover<.65 if code==Plat.EMPTY else cover>.45),"Review roof condition for "+code)
		expect(counts[Plat.EMPTY]==7 and counts[Plat.CABIN]==3,"Wrong mounted housing mix")
		if errors==0:
			print("TAYLOR mounted_shells=",counts[Plat.EMPTY]," mounted_cabins=",counts[Plat.CABIN])
		check_roads(site_live)
	else:
		expect(not site_live,"Absent or partial source activated housing")
		preview = Marker3D.new()
		sector.add_child(preview)
		Streets.build(preview,plat)
		check_roads(preview)
	preload("controls.gd").verify(get_script().resource_path.get_base_dir(),world.resolver,expect)
	check_lots()
	expect(Store.poses(plat).size()==Store.MEMBERS.size(),"Store fixtures do not fit this terrain")
	if live and stream.forecourts.has("wattz"):
		expect(site_live.has_node("CompanyStore"),"Store source receipt or import missing")
	if views and errors==0:
		expect(await preload("review.gd").capture(self,game,site_live),"Private views failed")
	if drive:
		var trial = preload("drive.gd").new()
		expect(await trial.run(game),"Powered gate-to-Shift trip failed")
		world.set_physics_process(false)
	else:
		await walk_loop(sector.global_position)
	if preview:
		preview.free()
		expect(sector.get_child_count()==original,"Probe leaked into Wattz")
	stream.request(Vector3(0,0,-9000))
	await process_frame
	await process_frame
	expect(not is_instance_valid(sector) and stream.loaded.is_empty(),"Wattz unload")
	stream.request(player.position)
	for i in 1200:
		await process_frame
		if not stream.busy() and stream.loaded.has("wattz"):
			break
	expect(stream.loaded.has("wattz") and not stream.failed,"Wattz re-entry")
	if stream.loaded.has("wattz"):
		var sites := stream.loaded.wattz.find_children(Town.SITE+"*","Marker3D",false,false) as Array
		expect(sites.size()==int(live),"Repeated or missing visit")
		if live and sites.size()==1:
			for i in 1200:
				if not is_instance_valid(sites[0]) or sites[0].done:
					break
				await physics_frame
			expect(is_instance_valid(sites[0]) and sites[0].done,"Incomplete housing after return")
	print("TAYLOR homes=",Plat.HOMES.size()," probes=",probes," max_sill_delta=",max_gap,
		" parking=",parking," walk_ticks=",frames," live=",live," errors=",errors)
	quit(int(errors>0))


func floor_y(at: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*2.,at-Vector3.UP*2.)
	ray.exclude = exclusions
	var hit := root.world_3d.direct_space_state.intersect_ray(ray)
	probes += 1
	if hit.is_empty() or not hit.collider is Terrain3D:
		expect(false,"Expected open ground at "+str(at))
		return INF
	return hit.position.y


func check_roads(site: Marker3D) -> void:
	Frontage.verify(site,plat,expect)
	var streets: MeshInstance3D = site.get_node("TaylorStreets")
	var faces := streets.mesh.get_faces()
	var count := 0
	for lane: String in Plat.ROUTES:
		var points: Array = Plat.ROUTES[lane][1]
		for k in range(1,points.size()):
			var a := Vector2(points[k-1][0],points[k-1][1])
			var b := Vector2(points[k][0],points[k][1])
			var n := ceili(a.distance_to(b)/2)
			for i in n:
				var p := a.lerp(b,(i+.53)/n)+Vector2(.023,.011)
				var at: Vector3 = stream.location("wattz",[p.x,0,p.y])
				var y := floor_y(at)
				if lane in ["gate","shift"]:
					var pose = game.car.space.footing(at,atan2(b.x-a.x,b.y-a.y))
					expect(pose!=null and game.car.space.open(pose),"Truck blocked on "+lane+" at "+str(p))
					parking += 1
				expect(absf(y-plat.ground(p))<.008,"Wrong terrain triangle at "+str(p))
				# The first metre of the ridge is already on the original road.
				if lane=="ridge" and p.y>5.4:
					continue
				var start := streets.to_local(at+Vector3.UP)
				var top := -INF
				for j in range(0,faces.size(),3):
					var v = Geometry3D.ray_intersects_triangle(start,Vector3.DOWN,faces[j],faces[j+1],faces[j+2])
					if v!=null:
						top = maxf(top,streets.to_global(v).y)
				expect(top-y>.005 and top-y<.042,"Bad "+lane+" surface at "+str(p)+" gap "+str(top-y))
				count += 1
	print("TAYLOR streets=",count," pavement triangles=",faces.size()/3)


func check_lots() -> void:
	var addresses := {}
	var lots := []
	var losses := 0
	for lot in Plat.HOMES:
		var spec := Plat.house_spec(world.resolver,lot[1])
		expect(not spec.is_empty(),"Unknown reference "+lot[1])
		expect(not addresses.has(lot[0]),"Repeated address")
		addresses[lot[0]] = true
		if lot[1]==Plat.EMPTY:
			losses += 1
		var p := Vector2(lot[2],lot[3])
		var half := Vector2(4.4,5.5) if lot[4]!=90 else Vector2(5.5,4.4)
		var rect := Rect2(p-half,2*half)
		for prior: Rect2 in lots:
			expect(not rect.grow(1).intersects(prior),"Overlapping homes at "+str(p))
		# Conservative bounds from the unmodified Wattz, Seed and Relay scripts.
		for keep in [Rect2(13,-69,164,107),Rect2(35,90,58,29),Rect2(-75,-46,43,38)]:
			expect(not rect.intersects(keep),"Original forecourt conflict "+lot[0])
		for lane: Array in Plat.ROUTES.values():
			var points: Array = lane[1]
			for j in range(1,points.size()):
				var a := Vector2(points[j-1][0],points[j-1][1])
				var b := Vector2(points[j][0],points[j][1])
				expect(not rect.intersects(Rect2(a,b-a).abs().grow(lane[0]*.5)),"Lane conflict "+lot[0])
		lots.append(rect)
		var frame: Transform3D = plat.home_pose(lot)
		expect(frame.is_finite() and is_equal_approx(frame.basis.determinant(),1.) and frame.basis.is_conformal(),"Poor grade at "+str(p))
		if not frame.is_finite():
			continue
		for road in world.roads:
			expect(not road.nearby(frame.origin-world.position,half.length()),"Road conflict at "+str(p))
		for x in [-4.4,0.,4.4]:
			for z in [-5.5,0.,5.5]:
				var foot := frame*Vector3(x,0,z)
				var delta := floor_y(foot)-foot.y
				max_gap = maxf(max_gap,absf(delta))
				expect(delta>=-.008 and delta<.20,"Sill outside grade "+lot[0]+" "+str(delta))
	expect(losses==7 and lots.size()==10,"Expected seven ruin references among ten homes")

# The same FPS controller used by the game. Only the initial spawn above
# is placed. No teleports, jumps, animation overrides or forced floor snap.
func walk_loop(base: Vector3) -> void:
	world.set_physics_process(false)
	var player = game.player
	player.set_physics_process(false)
	player.rotation = Vector3.ZERO
	for child in player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	for mark in Frontage.WALK:
		var goal := Vector2(mark[0],mark[1])
		var arrived := false
		for tick in 1000:
			await physics_frame
			var p: Vector3 = player.global_position-base
			var delta := goal-Vector2(p.x,p.z)
			player.move(delta.normalized() if delta.length()>.14 else Vector2.ZERO)
			player._physics_process(1./60.)
			frames += 1
			if delta.length()<=.14 and player.is_on_floor():
				arrived = true
				break
		if not arrived:
			expect(false,"Walk blocked to "+str(goal)+" at "+str(player.global_position-base))
			return

# The terrain checks deliberately exclude the new houses. Independently hit
# each original shell in Jolt, including open ruins with only pieces of roof.
func contact(home: StaticBody3D, stock: Dictionary) -> bool:
	var hit := home.get_node_or_null("ShellCollision") as CollisionShape3D
	if not hit or hit.disabled or hit.shape!=stock.shape or not stock.shape.backface_collision:
		return false
	var physics := home.get_world_3d().direct_space_state
	for x in range(-3,4):
		for z in range(-4,5):
			var top := home.to_global(Vector3(x,5,z))
			var end := home.to_global(Vector3(x,.25,z))
			var ray := PhysicsRayQueryParameters3D.create(top,end)
			if physics.intersect_ray(ray).get("collider")==home:
				return true
	return false
