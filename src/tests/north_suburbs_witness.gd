extends RefCounted

const Provider = preload("res://world/north/suburbs/provider.gd")
const Plan = preload("res://world/north/suburbs/plan.gd")
const Lanes = preload("res://world/north/suburbs/lanes.gd")
const DELTA := .04
var seams := 0
var joins := 0
var worst_step := 0.
var supports := {}
var sampled := 0
var gaps := Vector2(INF,-INF)
var walks := 0
var openings := 0


class Sections extends Node3D:
	var chunks := {}


# Time the synchronous call on a clean, in-tree section per district.
# Only qualified imported architecture can reach this path.
static func profile_publication(root: Window, position: Vector3, provider: Provider, stock: Dictionary) -> bool:
	var ok := true
	var world := Sections.new()
	world.position = position
	root.add_child(world)
	world.add_child(provider)
	provider.stock = stock
	for cell in provider.districts:
		var part := Node3D.new()
		world.add_child(part)
		world.chunks[cell] = part
		var started := Time.get_ticks_usec()
		provider.publish(cell)
		var usec := Time.get_ticks_usec()-started
		var group := part.get_node_or_null(NodePath(Provider.ROOT))
		if not group or group.get_child_count()!=Plan.layout(provider.districts[cell].id).lots.size()+3:
			ok = false
			break
		print("NORTH_PROFILE isolated ",provider.districts[cell].id," bodies=",group.get_child_count()-3," publish_usec=",usec)
		world.chunks.erase(cell)
		part.free()
	world.remove_child(provider)
	world.free()
	return ok


static func soil(world, hit: Dictionary) -> bool:
	return not hit.is_empty() and (hit.get("collider")==world.terrain or hit.rid==world.terrain.collision.get_rid())


# Trace the transition into the atlas at the lane centre and both wheel
# tracks. The open edge itself may belong to either physics triangle.
func entrance(world, approach: Dictionary, road: StaticBody3D, ray: Callable, cache: Dictionary) -> bool:
	var forward: Vector2 = approach.start.direction_to(approach.end)
	for offset: float in [-2.8,0.,2.8]:
		var previous := INF
		for i in [-1,0,1]:
			var p: Vector2 = approach.start+forward.orthogonal()*offset+forward*i*DELTA
			var h := Plan.heights(world.relief,p,cache)
			var top := maxf(h.x,h.y)+Lanes.LIFT
			var hit: Dictionary = ray.call(Vector3(p.x,top,p.y))
			var deck: bool = hit.get("collider")==road and absf(hit.position.y-top)<.003
			var ground := soil(world,hit) and absf(hit.position.y-h.y)<.01
			if not ((i>=0 and deck) or (i<=0 and ground)):
				printerr("Atlas transition ",p," offset=",i," hit=",hit.get("collider"),
					" y=",hit.get("position")," predicted=",h)
				return false
			if is_finite(previous):
				worst_step = maxf(worst_step,absf(previous-hit.position.y))
			previous = hit.position.y
			joins += 1
	return worst_step<Lanes.LIP


# Cross the entry and exit of every overlap, including zero-area drive
# joins. Only request the deck on a side that actually continues past it.
static func overlaps(a: Rect2, b: Rect2, points: Dictionary) -> void:
	var lo := a.position.max(b.position)
	var hi := a.end.min(b.end)
	if lo.x>hi.x or lo.y>hi.y:
		return
	var mid := (lo+hi)*.5
	for axis in [0,1]:
		if hi[1-axis]-lo[1-axis]<.1:
			continue
		for edge in [lo[axis],hi[axis]]:
			# Equal authored extents can differ by a float ULP at world scale.
			if edge-DELTA<=minf(a.position[axis],b.position[axis]) or edge+DELTA>=maxf(a.end[axis],b.end[axis]):
				continue
			for sign_value in [-1,0,1]:
				var point := mid
				point[axis] = edge+sign_value*DELTA
				points[point] = true


func streets(world, district: Dictionary, road: StaticBody3D, ray: Callable, cache: Dictionary) -> bool:
	if not entrance(world,district.paths[0],road,ray,cache):
		return false
	var points := {}
	var strips: Array[Rect2] = []
	for route in district.paths:
		var strip := Lanes.rect(route)
		for other in strips:
			overlaps(strip,other,points)
		strips.append(strip)
		var axis: Vector2 = route.start.direction_to(route.end)
		var side: Vector2 = axis.orthogonal()*(route.width*.5-DELTA)
		for point in [route.start+axis*DELTA,route.start.lerp(route.end,.5),route.end-axis*DELTA]:
			points[point-side] = true
			points[point+side] = true
	for p: Vector2 in points:
		var h := Plan.heights(world.relief,p,cache)
		var top := maxf(h.x,h.y)+Lanes.LIFT
		var hit: Dictionary = ray.call(Vector3(p.x,top,p.y))
		if hit.get("collider")!=road or absf(hit.position.y-top)>.003:
			printerr("Street seam ",p," ",hit.get("collider")," ",hit.get("position")," expected ",top)
			return false
		seams += 1
	return true


# Only the signed, mounted mesh reaches here. Take the lowest original
# vertex in each occupied 25 cm patch of the bottom 2 cm. A ruin may have
# no remaining structure in a corner. Never fill in the missing corners.
func foundation(game, body: StaticBody3D, mesh: Mesh) -> bool:
	if not supports.has(mesh):
		var vertices := mesh.get_faces()
		var low := INF
		for v: Vector3 in vertices:
			low = minf(low,v.y)
		var patches := {}
		for v: Vector3 in vertices:
			if v.y>low+.02:
				continue
			var key := Vector2i(floori(v.x*4.),floori(v.z*4.))
			if not patches.has(key) or v.y<patches[key].y:
				patches[key] = v
		supports[mesh] = patches.values()
	var bounds := Vector2(INF,-INF)
	var exclude := [body.get_rid(),game.player.get_rid(),game.car.get_rid()]
	for local: Vector3 in supports[mesh]:
		var point := body.global_transform*local
		var hit: Dictionary = game.ray(point+Vector3.UP*.45,point-Vector3.UP*.45,exclude)
		if not soil(game.corridor,hit):
			printerr("Missing terrain under ",body.name," at ",point)
			return false
		var gap: float = point.y-hit.position.y
		bounds = Vector2(minf(bounds.x,gap),maxf(bounds.y,gap))
		sampled += 1
	gaps = Vector2(minf(gaps.x,bounds.x),maxf(gaps.y,bounds.y))
	if not bounds.is_finite() or bounds.x<-.25 or bounds.x>.005 or bounds.y>.025:
		printerr("Signed foundation gaps ",body.name," ",bounds)
		return false
	return true


# Check the player's real standing capsule against this scene. A sweep
# alone misses initial overlaps. Test both endpoints and the path between.
static func sweep(game, a: Vector3, b: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = game.player.capsule
	query.collision_mask = game.player.collision_mask
	query.exclude = [game.player.get_rid(),game.car.get_rid()]
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for p: Vector3 in [b,a]:
		query.transform = Transform3D(Basis.IDENTITY,p+game.player.collider.position)
		if not space.intersect_shape(query,1).is_empty():
			return false
	query.motion = b-a
	var cast := space.cast_motion(query)
	return cast.size()==2 and cast[0]>=.999


static func clear_path(game, a: Vector3, b: Vector3, road: StaticBody3D, body: StaticBody3D) -> bool:
	var count := maxi(1,ceili(a.distance_to(b)/.22))
	var previous := Vector3.INF
	for i in count+1:
		var p := a.lerp(b,float(i)/count)
		var up := Vector3.UP*FPSController.STEP
		var floor_hit: Dictionary = game.ray(p+up,p-up,[game.player.get_rid(),game.car.get_rid()])
		if floor_hit.is_empty() or floor_hit.normal.y<cos(game.player.floor_max_angle):
			return false
		if not soil(game.corridor,floor_hit) and floor_hit.collider!=road and (not body or floor_hit.collider!=body):
			return false
		var foot: Vector3 = floor_hit.position+Vector3.UP*.035
		if i>0:
			if absf(foot.y-previous.y)>FPSController.STEP or not sweep(game,previous,foot):
				return false
		previous = foot
	return true


# An actual passage must cross the facade between two structural returns.
# A clear path around a missing side wall is not an entrance. A closed
# door remains a negative result; no authored door marker is assumed.
static func opening(game, body: StaticBody3D, road: StaticBody3D, start: Vector3) -> bool:
	var pose := body.global_transform
	var exclude := [game.player.get_rid(),game.car.get_rid()]
	for i in 19:
		var x := float((i+1)/2)*(.32 if i%2 else -.32)
		var limit := Vector2(INF,-INF)
		var flanked := true
		for side: float in [-.8,.8]:
			var from := pose*Vector3(x+side,1.,5.6)
			var to := pose*Vector3(x+side,1.,.1)
			var wall: Dictionary = game.ray(from,to,exclude)
			if wall.get("collider")!=body:
				flanked = false
				break
			var depth := body.to_local(wall.position).z
			limit = Vector2(minf(limit.x,depth),maxf(limit.y,depth))
		if not flanked or limit.y-limit.x>.35:
			continue
		var outside := pose*Vector3(x,0,5.6)
		var inside := pose*Vector3(x,0,limit.x-.65)
		if clear_path(game,start,outside,road,body) and clear_path(game,outside,inside,road,body):
			return true
	return false


func frontage(game, district: Dictionary, road: StaticBody3D, group: Node3D, cache: Dictionary) -> bool:
	for lot in district.lots:
		var pose: Transform3D = Plan.support(game.corridor.relief,lot,cache).pose
		var from := pose*Vector3(0,0,lot.xz.distance_to(lot.curb)-4.5)
		var end := pose*Vector3(0,0,5.6)
		var body: StaticBody3D = group.get_node(NodePath(lot.instance_id)) if group else null
		if not clear_path(game,from,end,road,body):
			printerr("Walk obstructed ",lot.instance_id)
			return false
		walks += 1
		if body and lot.ls_tag==Plan.CABIN:
			if opening(game,body,road,end):
				openings += 1
			elif "--require-openings" in OS.get_cmdline_user_args():
				printerr("No clear standing entrance ",lot.instance_id)
				return false
	return true
