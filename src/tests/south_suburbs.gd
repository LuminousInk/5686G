extends SceneTree

# Source run: First Watch → Travel desk → River Walk → Capitol → Boneyard.
# --owner requires an installed, qualified palette. The player is repositioned
# at each frontage for local physics checks, not driven across the corridor.
# --corridor-only samples existing approaches without surveying house lots.
const Provider = preload("res://world/south/suburbs/provider.gd")
const Audit = preload("res://tests/south_suburbs_houses.gd")
const Blocks = Provider.Blocks
const Driver = preload("res://beta/check.gd")
const Trip = preload("res://tests/desktop_trip.gd")
var host
var failed := 0
var owner := false
var corridor_only := false
var tested := 0
var rays := 0
var low := INF
var high := -INF


func _initialize() -> void:
	OS.set_environment("LONESTAR_FRONT","1")
	OS.set_environment("LONESTAR_FIRST_WATCH","1")
	owner = "--owner" in OS.get_cmdline_user_args()
	corridor_only = not owner and "--corridor-only" in OS.get_cmdline_user_args()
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


func inspect_lot(game,plot: Dictionary,road: Vector2,skip: Array[RID]) -> void:
	var pose: Transform3D = plot.pose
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
	if owner:
		check(Audit.owner_lot(game,plot,road,q,skip),"live collision, support or frontage "+plot.tag+" "+str(pose.origin))
	# Dense probes include the near-interior low spot on the SH 130 bend.
	for i in 21:
		var x := lerpf(-4.4,4.4,i/20.)
		for j in 25:
			var z := lerpf(-5.5,5.5,j/24.)
			var foot := pose*Vector3(x,0,z)
			var hit: Dictionary = game.ray(foot+Vector3.UP*.9,foot-Vector3.UP,skip)
			if not hit or not hit.collider is Terrain3D:
				check(false,"missing ground "+str(foot))
				continue
			var delta: float = hit.position.y-foot.y
			low = minf(low,delta)
			high = maxf(high,delta)
			check(delta>=0. and delta<.25,"unsupported footprint "+str(foot))
			rays += 1


# From each setback to its road, keep a metre clear of all other houses.
# Work against the full padded envelopes, including the rear Austin lot.
func open_frontage(p: Vector2,road: Vector2,plots: Array,index: int) -> bool:
	for i in plots.size():
		if i==index:
			continue
		var t: Transform3D = plots[i].pose
		var c := Vector2(t.origin.x,t.origin.z)
		var side := Vector2(t.basis.x.x,t.basis.x.z)*4.4
		var front := Vector2(t.basis.z.x,t.basis.z.z)*5.5
		var corners := [c-side-front,c-side+front,c+side+front,c+side-front]
		for j in 4:
			var near := Geometry2D.get_closest_points_between_segments(p,road,corners[j-1],corners[j])
			if near[0].distance_to(near[1])<1.:
				return false
	return true


func view_ranges(plots: Array,id: String) -> void:
	for tag: String in Provider.Houses.REFERENCES:
		var poses := []
		for lot in plots:
			if lot.tag==tag:
				poses.append(lot.pose)
		var rows := Provider.streets(poses)
		check(rows.size()==(2 if id=="river_walk" else 1),"frontage batches "+id)
		var total := 0
		for row: Array in rows:
			var box := AABB(row[0].origin,Vector3.ZERO)
			for pose: Transform3D in row:
				box = box.expand(pose.origin)
			for pose: Transform3D in row:
				check(pose.origin.distance_to(box.get_center())<120.,"late visibility "+id)
				total += 1
		check(total==poses.size(),"incomplete frontage "+id)


func block(id: String) -> void:
	var world = host.game.corridor
	var stream = world.sectors
	if not stream.loaded.has(id) or stream.failed or stream.busy():
		check(false,"unsettled sector "+id)
		return
	if corridor_only:
		check(await Audit.approach(self,host.game,id),"existing corridor "+id)
		return
	var plots := Blocks.survey(world.relief,id)
	if plots.size()!=20:
		check(false,"terrain rejected "+id)
		return
	view_ranges(plots,id)
	var group := stream.loaded[id].get_node_or_null(Provider.ROOT) as Marker3D
	var skip: Array[RID] = []
	if owner:
		skip = Audit.live_shapes(group,plots,check)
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
		check(open_frontage(p,frontage,plots,i),"blocked frontage "+str(p))
		for previous: Vector2 in seen:
			check(previous.distance_to(p)>12.5,"overlap with neighbour "+str(p))
		seen.append(p)
		if plot.tag==Blocks.EMPTY:
			damaged += 1
		else:
			check(plot.tag==Blocks.CABIN,"unapproved house role")
		await inspect_lot(host.game,plot,frontage,skip)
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
			Audit.live_shapes(group,Blocks.survey(game.corridor.relief,"river_walk"),check)
		else:
			check(not group,"unexpected activation on reload")


func run() -> void:
	host = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(host)
	await process_frame
	check(await start_trip(),"First Watch → Travel desk → River Walk")
	if not failed and not corridor_only:
		Audit.sources(host.game.corridor,owner,check)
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
		if not corridor_only:
			check(tested==60 and rays==31500,"incomplete address or support census")
	if not failed and not corridor_only:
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
	print("PASS" if not failed else "FAIL"," South suburbs | owner=",owner," corridor_only=",corridor_only," tested=",tested," issues=",failed)
	quit(0 if not failed else 1)
