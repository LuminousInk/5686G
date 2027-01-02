extends RefCounted

# Survey markers are a sparse graph of approaches, not navigation for actors.
# Only connect points a standing player can actually walk between. The
# locomotive and tank car leave a narrow crossing at either end of No. 6.
const START := 0
const FINISH := 1
const HEIGHT := .963
const RANGE_SQ := 6.2*6.2
enum RouteKind { NONE, DIRECT, DETOUR, FAR, BLOCKED }
var w
var graph := AStar2D.new()
var shape := PhysicsShapeQueryParameters3D.new()
var space: PhysicsDirectSpaceState3D
var signature := []
var survey := {}
var source := Vector2.INF
var checked_from := Vector2.INF
var nearest := ""
var last := PackedVector2Array()
var route_kind := RouteKind.NONE
var tire_coverage_bearing := false


func setup(watch) -> void:
	w = watch
	shape.shape = CapsuleShape3D.new()
	shape.shape.height = 1.697
	shape.shape.radius = .332
	shape.collision_mask = w.game.player.collision_mask
	shape.exclude = [w.game.player.get_rid()]
	space = w.game.player.get_world_3d().direct_space_state


func _point(spot: Vector2) -> Vector3:
	return Vector3(spot.x,HEIGHT,spot.y)


func _clear(a: Vector2, b: Vector2, stop := 0.) -> bool:
	var dist := a.distance_to(b)
	if dist<=stop+.01:
		return true
	var origin := _point(a)
	var motion := (_point(b)-origin)*(1.-stop/dist)
	shape.transform = Transform3D(Basis.IDENTITY,origin)
	shape.motion = Vector3.ZERO
	# cast_motion deliberately ignores bodies already overlapping the query.
	# A guide capsule slightly wider than the player can start at contact.
	# Accept only a short outward escape, never a shortcut through that body.
	var initial := space.intersect_shape(shape,16)
	if not initial.is_empty():
		if initial.size()!=1:
			return false
		var direction := motion.normalized()
		var contact := space.get_rest_info(shape)
		if not _outward(contact,initial[0],direction):
			return false
		var limit := minf(.18,motion.length())
		var escaped := false
		var step := 0.
		for i in range(1,ceili(limit/.02)+1):
			step = minf(float(i)*.02,limit)
			shape.transform = Transform3D(Basis.IDENTITY,origin+direction*step)
			var overlaps := space.intersect_shape(shape,16)
			if overlaps.is_empty():
				escaped = true
				break
			if overlaps.size()!=1 or overlaps[0].rid!=initial[0].rid or overlaps[0].shape!=initial[0].shape:
				return false
			if not _outward(space.get_rest_info(shape),initial[0],direction):
				return false
		if not escaped:
			return false
		motion -= direction*step
		if motion.length_squared()<.0000001:
			return true
	shape.motion = motion
	var fraction := space.cast_motion(shape)
	return fraction.size()>=1 and fraction[0]>.998


func _outward(contact: Dictionary, initial: Dictionary, direction: Vector3) -> bool:
	return not contact.is_empty() and contact.get("rid") == initial.rid and contact.get("shape") == initial.shape and direction.dot(contact.normal)>.025

func _graph(extra := PackedVector2Array()) -> void:
	graph.clear()
	survey.clear()
	var next := 2
	var spots: Array=w.book.aisles.duplicate()
	for at in extra:
		if not spots.any(func(row):return Vector2(row[0],row[1]).distance_squared_to(at)<.01):
			spots.append([at.x,at.y])
	for coords in spots:
		var pos := Vector2(coords[0],coords[1])
		shape.transform = Transform3D(Basis.IDENTITY,_point(pos))
		shape.motion = Vector3.ZERO
		if space.intersect_shape(shape,1):
			continue
		graph.add_point(next,pos)
		for earlier in survey:
			var p: Vector2 = survey[earlier]
			if pos.distance_squared_to(p)<RANGE_SQ and _clear(p,pos):
				graph.connect_points(earlier,next)
		survey[next] = pos
		next += 1


func _approach(a: Vector2, b: Vector2, id: String) -> bool:
	var eye := _point(a)+Vector3.UP*.687
	var end: Vector3 = w.camp.aim_at(id)
	var hit: Dictionary = w.game.ray(eye,end,shape.exclude)
	if hit:
		if hit.collider.get_meta("camp","")==id:
			# Use the body panel a player can reach. A centre point can be
			# over two metres behind the bumper of a disabled truck.
			var contact: Vector3 = hit.position
			return _clear(a,Vector2(contact.x,contact.z),1.36)
		if hit.position.distance_squared_to(end)>.1:
			return false
	return _clear(a,b,1.93 if id in ConvoyState.CREW else 1.562)


# The Claude long fuel drum sits beyond the real unrepaired truck. Only
# this known blocked approach gets additional survey candidates derived
# from that existing collider; no bodies or authored destinations move.
# Every candidate still passes the original live capsule graph and ray.
func _barrel_ring(id: String) -> PackedVector2Array:
	var points := PackedVector2Array()
	if id!="barrel" or "truck" in w.game.convoy.fixed or w.game.plots.plan.get("yard_layout","")!="claude_long":
		return points
	var truck = w.camp.pool.blocking.get("truck")
	if not is_instance_valid(truck) or truck.get_meta("camp","")!="truck" or (truck.collision_layer & shape.collision_mask)==0 or truck.get_child_count()!=1:
		return points
	var hit := truck.get_child(0) as CollisionShape3D
	if not hit or hit.disabled or not hit.shape is BoxShape3D:
		return points
	var half: Vector3 = hit.shape.size*.5
	var radius: float = shape.shape.radius
	for padding in [.22,.67]:
		var x: float = half.x+radius+padding
		var z: float = half.z+radius+padding
		for dx in [-x,0.,x]:
			for dz in [-z,0.,z]:
				if dx==0. and dz==0.:
					continue
				var spot: Vector3 = hit.global_transform*Vector3(dx,0.,dz)
				if spot.is_finite():
					points.append(Vector2(spot.x,spot.z))
	return points


# The actual exterior approach can be within the tire target's 33 m
# range while still outside every authored camp-aisle connection. That
# is unsurveyed approach, not proof of a blocked tire. Keep the existing
# bearing-only state until the player reaches the original aisle graph.
func _outside_authored_aisles(from: Vector2) -> bool:
	if w.book.aisles.is_empty():
		return false
	for row in w.book.aisles:
		if from.distance_squared_to(Vector2(row[0],row[1]))<=RANGE_SQ:
			return false
	return true


func route(id: String) -> PackedVector2Array:
	if not id or not w.camp.usable(id):
		route_kind = RouteKind.NONE
		tire_coverage_bearing = false
		nearest = ""
		return PackedVector2Array()
	var world: Vector3 = w.game.player.global_position
	var from := Vector2(world.x,world.z)
	var state: ConvoyState = w.game.convoy
	# Optional service has surveyed the physically reachable ring. Include its
	# real current points in the normal cast graph, never its collider bodies.
	var extra := PackedVector2Array()
	var service: Node=w.game.get_node_or_null("AfterstormServiceAccess")
	if is_instance_valid(service) and service.has_method("guidance_points"):
		extra=service.call("guidance_points")
	var ring := _barrel_ring(id)
	if not ring.is_empty():
		extra = extra.duplicate()
		extra.append_array(ring)
	var change := [state.day,state.fixed.size(),state.found.size(),w.camp.packed,w.game.yard.placed.size(),hash(extra)]
	if change!=signature:
		signature = change
		graph.clear()
		source = Vector2.INF
	var aim: Vector3 = w.camp.aim_at(id)
	var goal := Vector2(aim.x,aim.z)
	var far := from.distance_squared_to(goal)>33.*33.
	var tire_exterior := id=="tires" and state.day>1 and _outside_authored_aisles(from)
	var cache_mode_ok := (route_kind==RouteKind.FAR)==far
	# Don't reuse the ordinary distance-FAR when crossing into near range:
	# only a prior failed direct/graph exterior tire check owns this cache.
	if route_kind==RouteKind.FAR and tire_coverage_bearing:
		cache_mode_ok = not far and tire_exterior
	elif route_kind==RouteKind.BLOCKED and tire_exterior:
		cache_mode_ok = false
	if from.distance_squared_to(source)<.179 and nearest==id and cache_mode_ok:
		# A small step can put the original first leg behind a collider.
		# Recheck only after actual movement; retain the original graph
		# cache origin so successive tiny steps cannot postpone rebuilding.
		var cache_ok := true
		if route_kind in [RouteKind.DIRECT,RouteKind.DETOUR] and not from.is_equal_approx(checked_from):
			cache_ok = last.size()>=2 and (_approach(from,goal,id) if route_kind==RouteKind.DIRECT or last.size()==2 else _clear(from,last[1]))
		if cache_ok:
			checked_from = from
			var path := last.duplicate()
			if not path.is_empty():
				path[0] = from
			return path
	nearest = id
	source = from
	checked_from = from
	last = PackedVector2Array()
	tire_coverage_bearing = false
	if far:
		route_kind = RouteKind.FAR
		return last
	if _approach(from,goal,id):
		route_kind = RouteKind.DIRECT
		last = PackedVector2Array([from,goal])
		return last
	if graph.get_point_count()==0:
		_graph(extra)
	graph.add_point(START,from)
	graph.add_point(FINISH,goal)
	for key in survey:
		var p: Vector2 = survey[key]
		if p.distance_squared_to(from)<RANGE_SQ and _clear(from,p):
			graph.connect_points(START,key)
		if p.distance_squared_to(goal)<RANGE_SQ and _approach(p,goal,id):
			graph.connect_points(key,FINISH)
	var result := graph.get_point_path(START,FINISH)
	graph.remove_point(START)
	graph.remove_point(FINISH)
	if result.size()>=2:
		route_kind = RouteKind.DETOUR
		last = result
	else:
		# No direct or graph route was accepted. Only the observed Day2
		# tire approach outside the authored coverage gets a direction,
		# never a fabricated walkable path. Inside coverage, BLOCKED holds.
		tire_coverage_bearing = tire_exterior
		route_kind = RouteKind.FAR if tire_coverage_bearing else RouteKind.BLOCKED
	return last
