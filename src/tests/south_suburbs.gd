extends SceneTree

# Source run: First Watch → Travel desk → River Walk → Capitol → Boneyard.
# --owner requires an installed, qualified palette. The player is repositioned
# at each frontage for local physics checks, not driven across the corridor.
const Provider = preload("res://world/south/suburbs/provider.gd")
const Houses = Provider.Houses
const Blocks = Provider.Blocks
const Driver = preload("res://beta/check.gd")
const Trip = preload("res://tests/desktop_trip.gd")
var host
var failed := 0
var owner := false
var tested := 0
var rays := 0
var low := INF
var high := -INF


func _initialize() -> void:
	OS.set_environment("LONESTAR_FRONT","1")
	OS.set_environment("LONESTAR_FIRST_WATCH","1")
	owner = "--owner" in OS.get_cmdline_user_args()
	run.call_deferred()


func check(ok: bool,detail: String) -> void:
	if not ok:
		failed += 1
		if failed<=12:
			printerr("FAIL South suburbs | ",detail)


func start_trip() -> bool:
	var driver := Driver.new()
	var title = host.startup.title
	for i in 12:
		if "travel" in title.links:
			break
		await process_frame
	for i in title.links.size():
		if title.cursor=="travel":
			break
		driver.press(host,KEY_DOWN)
	if title.cursor!="travel":
		return false
	driver.press(host,KEY_ENTER)
	var river: int = host.IDS.find("river_walk")
	for i in host.IDS.size():
		if host.menu.selected==river:
			break
		driver.press(host,KEY_DOWN)
	if not host.menu.exploring or host.menu.selected!=river:
		return false
	driver.press(host,KEY_ENTER)
	var until := Time.get_ticks_msec()+90000
	while host.menu.loading and Time.get_ticks_msec()<until:
		await process_frame
	return not paused and is_instance_valid(host.game) and host.current==river


func sources(world) -> void:
	var refs: Dictionary = world.resolver.references
	check(Houses.matches_catalog(refs),"original standalone reference identities")
	var changed := refs.duplicate(true)
	changed[Blocks.EMPTY] = refs["LS-DEB49093C9"]
	check(not Houses.matches_catalog(changed),"whole Sanctuary package accepted")
	changed[Blocks.EMPTY] = refs["LS-FAE6C4C2BA"]
	check(not Houses.matches_catalog(changed),"unqualified destroyed collection accepted")
	changed[Blocks.EMPTY] = refs[Blocks.EMPTY]
	changed[Blocks.CABIN] = refs["LS-5F2A12410E"]
	check(not Houses.matches_catalog(changed),"unqualified shop accepted")
	for tag in Houses.REFERENCES:
		check(Houses.prepare(tag,refs[tag]).is_empty(),"catalog alone counted as imported "+tag)
	var reject := func(): return false
	var read_forbidden := func(_tag):
		check(false,"unreviewed assembly read")
		return {}
	check(Houses.qualify(refs,reject,read_forbidden).is_empty(),"unreviewed architecture accepted")
	if owner:
		check(world.sectors.has_meta(Provider.BOUND),"HOLD owner-selected native structural meshes unavailable")
	else:
		check(not Provider.install(world) and not world.sectors.has_meta(Provider.BOUND),"source-only activation")


func street_distance(world,id: String,p: Vector2) -> float:
	var best := INF
	if id=="river_walk":
		for line: Array in world.relief.urban.antone.roads:
			for i in range(2,line.size(),2):
				var a := Vector2(line[i-2],line[i-1])
				var b := Vector2(line[i],line[i+1])
				best = minf(best,p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b)))
	else:
		for lane in world.roads:
			if String(lane.name)==Blocks.ROADS[id]:
				for sample: Vector3 in lane.samples:
					var centre: Vector3 = sample+world.position
					best = minf(best,p.distance_to(Vector2(centre.x,centre.z)))
	return best


func clear_parcels(world,p: Vector2) -> bool:
	for city in world.cities.active.values():
		for body in city.get_children():
			for lot: Transform3D in body.get_meta("parcels").values():
				var other: Vector3 = body.to_global(lot.origin)
				if p.distance_to(Vector2(other.x,other.z))<21.:
					return false
	for road in world.roads:
		if road.nearby(Vector3(p.x,0,p.y)-world.position,7.):
			return false
	return true


func live_shapes(group: Marker3D,plots: Array) -> Array[RID]:
	var skip: Array[RID] = []
	if not group:
		check(false,"HOLD missing original house group")
		return skip
	check(group.get_child_count()==Houses.REFERENCES.size(),"one body per selected variant")
	var cover := {}
	for tag: String in Houses.REFERENCES:
		var body := group.get_node_or_null(tag) as StaticBody3D
		if not body or body.get_meta("provider_id","")!=Houses.REFERENCES[tag]:
			check(false,"wrong original "+tag)
			continue
		skip.append(body.get_rid())
		cover[tag] = body.get_meta("upper_cover",-1.)
		var count := 0
		for plot in plots:
			if plot.tag!=tag:
				continue
			var hit := body.get_child(count) as CollisionShape3D if count<body.get_child_count() else null
			check(hit and hit.shape is ConcavePolygonShape3D and not hit.disabled and
				hit.shape.get_faces().size()==3*Houses.FITS[tag][1] and
				hit.global_transform.is_equal_approx(plot.pose),"actual structural collision "+tag)
			count += 1
		var views := body.find_children("*","MultiMeshInstance3D",false,false)
		check(body.get_shape_owners().size()==count and not views.is_empty(),"missing original batches "+tag)
		for view in views:
			check(view.visible and view.multimesh.mesh is ArrayMesh and view.multimesh.instance_count%count==0,"mesh batch "+tag)
	check(cover.get(Blocks.EMPTY,-1.)>=0. and cover.get(Blocks.EMPTY,1.)<cover.get(Blocks.CABIN,0.),"upper surface loss")
	return skip


func inspect_lot(game,pose: Transform3D,skip: Array[RID]) -> void:
	# Move the collision target into range even on a headless terrain server.
	game.player.position = pose.origin+pose.basis.z*8.+Vector3.UP*.62
	game.player.velocity = Vector3.ZERO
	game.corridor.refresh(game.player.position)
	for i in 6:
		await physics_frame
	# This is a space query only. No test geometry is added to the game.
	var envelope := BoxShape3D.new()
	envelope.size = Vector3(8.8,4.6,11.)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = envelope
	q.transform = pose.translated_local(Vector3.UP*2.68)
	q.exclude = skip
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	check(space.intersect_shape(q,1).is_empty(),"obstructed address "+str(pose.origin))
	for x in [-4.4,0.,4.4]:
		for z in [-5.5,0.,5.5]:
			var foot := pose*Vector3(x,0,z)
			var hit: Dictionary = game.ray(foot+Vector3.UP*.9,foot-Vector3.UP,skip)
			if not hit or not hit.collider is Terrain3D:
				check(false,"missing ground "+str(foot))
				continue
			var delta: float = hit.position.y-foot.y
			low = minf(low,delta)
			high = maxf(high,delta)
			check(delta>=-.01 and delta<.25,"unsupported footprint "+str(foot))
			rays += 1


func block(id: String) -> void:
	var world = host.game.corridor
	var stream = world.sectors
	if not stream.loaded.has(id) or stream.failed or stream.busy():
		check(false,"unsettled sector "+id)
		return
	var plots := Blocks.survey(world.relief,id)
	if plots.size()!=20:
		check(false,"terrain rejected "+id)
		return
	var group := stream.loaded[id].get_node_or_null(Provider.ROOT) as Marker3D
	var skip: Array[RID] = []
	if owner:
		skip = live_shapes(group,plots)
	else:
		check(not group,"unexpected source-only geometry "+id)
	var seen := []
	var damaged := 0
	for i in plots.size():
		var plot: Dictionary = plots[i]
		var row: Array = Blocks.LOTS[id][i]
		var p := Vector2(row[1],row[2])
		var frontage := Vector2(row[3],row[4])
		var face: Vector3 = plot.pose.basis.z
		check(street_distance(world,id,frontage)<.1,"missing street "+str(frontage))
		check(street_distance(world,id,p)>(12. if id=="river_walk" else 18.),"road setback "+str(p))
		check(Vector2(face.x,face.z).normalized().dot(p.direction_to(frontage))>.999,"door orientation "+str(p))
		check(clear_parcels(world,p),"overlap with city or highway "+str(p))
		for previous: Vector2 in seen:
			check(previous.distance_to(p)>12.5,"overlap with neighbour "+str(p))
		seen.append(p)
		if plot.tag==Blocks.EMPTY:
			damaged += 1
		else:
			check(plot.tag==Blocks.CABIN,"unapproved house role")
		await inspect_lot(host.game,plot.pose,skip)
		check(stream.loaded.has(id),"lost sector at "+str(p))
		tested += 1
	check(damaged==14,"condition split "+id)
	print("South | ",id," lots=",plots.size()," planned ruined=",damaged," owner=",owner)


func reload_river() -> void:
	var game = host.game
	var stream = game.corridor.sectors
	for i in 45:
		await physics_frame
	var slot := "user://south-lots-%d-%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	if FileAccess.file_exists(slot) or FileAccess.file_exists(slot+".tmp"):
		check(false,"occupied test slot")
		return
	var old := weakref(stream.loaded.river_walk) as WeakRef
	var original: String = game.saves.slot
	var driver := Driver.new()
	game.saves.slot = slot
	driver.press(host,KEY_F5)
	await process_frame
	var saved := FileAccess.file_exists(slot)
	if saved:
		driver.press(host,KEY_F9)
		await process_frame
	game.saves.slot = original
	for file in [slot,slot+".tmp"]:
		if FileAccess.file_exists(file):
			check(DirAccess.remove_absolute(ProjectSettings.globalize_path(file))==OK,"isolated save cleanup")
	if not saved:
		check(false,"F5 River Walk")
		return
	var until := Time.get_ticks_msec()+90000
	await process_frame
	while stream.busy() and Time.get_ticks_msec()<until:
		await process_frame
	await physics_frame
	check(not old.get_ref() and stream.loaded.has("river_walk"),"F9 River Walk replacement")
	if not failed:
		print("South | F5/F9 River Walk sector rebuilt")
		var group := stream.loaded.river_walk.get_node_or_null(Provider.ROOT) as Marker3D
		if owner:
			live_shapes(group,Blocks.survey(game.corridor.relief,"river_walk"))
		else:
			check(not group,"unexpected activation on reload")


func run() -> void:
	host = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(host)
	await process_frame
	check(await start_trip(),"First Watch → Travel desk → River Walk")
	if not failed:
		sources(host.game.corridor)
	if not failed:
		await block("river_walk")
		var previous := "river_walk"
		for id in ["capitol","boneyard"]:
			var old := weakref(host.game.corridor.sectors.loaded[previous]) as WeakRef
			var index: int = 0 if id=="boneyard" else host.IDS.find(id)
			check(await Trip.visit(self,host,index),"F1 travel "+id)
			await process_frame
			check(not old.get_ref(),"retained sector "+previous)
			if failed:
				break
			await block(id)
			previous = id
		check(tested==60 and rays==540,"incomplete address or support census")
	if not failed:
		check(await Trip.visit(self,host,host.IDS.find("river_walk")),"F1 return to River Walk")
		if not failed:
			await reload_river()
	paused = false
	for type: String in ["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"]:
		for player in host.find_children("*",type,true,false):
			player.stop()
	await create_timer(.18,true,false,true).timeout
	host.queue_free()
	await process_frame
	if rays:
		print("Jolt ground samples=",rays," terrain above foundation=",low,"..",high)
	print("PASS" if not failed else "FAIL"," South suburbs | owner=",owner," tested=",tested," issues=",failed)
	quit(0 if not failed else 1)
