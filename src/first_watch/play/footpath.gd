extends RefCounted

# Survey markers are a sparse graph of approaches, not navigation for actors.
# Only connect points a standing player can actually walk between. The
# locomotive and tank car leave a narrow crossing at either end of No. 6.
const START := 0
const FINISH := 1
const HEIGHT := .963
const RANGE_SQ := 6.2*6.2
var w
var graph := AStar2D.new()
var shape := PhysicsShapeQueryParameters3D.new()
var space: PhysicsDirectSpaceState3D
var signature := []
var survey := {}
var source := Vector2.INF
var nearest := ""
var last := PackedVector2Array()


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
	shape.transform = Transform3D(Basis.IDENTITY,_point(a))
	shape.motion = (_point(b)-_point(a))*(1.-stop/dist)
	var fraction := space.cast_motion(shape)
	return fraction.size()>=1 and fraction[0]>.998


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


func route(id: String) -> PackedVector2Array:
	if not id or not w.camp.usable(id):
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
	var change := [state.day,state.fixed.size(),state.found.size(),w.camp.packed,w.game.yard.placed.size(),hash(extra)]
	if change!=signature:
		signature = change
		graph.clear()
		source = Vector2.INF
	if from.distance_squared_to(source)<.179 and nearest==id:
		var path := last.duplicate()
		path[0] = from
		return path
	nearest = id
	source = from
	var aim: Vector3 = w.camp.aim_at(id)
	var goal := Vector2(aim.x,aim.z)
	last = PackedVector2Array([from,goal])
	if from.distance_squared_to(goal)>33.*33. or _approach(from,goal,id):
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
		last = result
	return last
