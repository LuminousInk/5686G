extends "res://afterstorm/current_service_access.gd"

# Ordinary desktop First Watch, or explicit gameplay review. No legacy mount,
# private asset namespace, or second Weather authority is activated here.
const GameplayBridge := preload("res://afterstorm/current_gameplay_service_bridge.gd")
const Profile := preload("res://afterstorm/gameplay_service_profile.gd")
var public_source := PublicRaw.new()
var partial_routes: Array[PackedVector3Array]=[]
var partial_retry_at := Vector3.INF

func _init(session) -> void:
	super(session)

func _physics_process(delta: float) -> void:
	if not Profile.wants_gameplay():
		return
	if not signed_dawn():
		if is_instance_valid(bridge):
			bridge.queue_free()
			bridge=null
		route_verified=false
		return
	if is_instance_valid(bridge):return
	wait=maxf(0.,wait-delta)
	if wait>0. or not open_moment():return
	wait=3.
	if not assets_checked:
		assets_checked=true
		assets_ok=exact_assets(public_source)
		if not assets_ok:push_warning("Afterstorm gameplay service: original source resources not available.")
	if not assets_ok or not current_support() or not current_route_clear():return
	var node := GameplayBridge.new()
	add_child(node)
	if not node.setup_gameplay_only(game,true,true,true,public_source):
		node.queue_free()
		print("AFTERSTORM_GAMEPLAY_SERVICE_HOLD exact Grid streams or active source profile unavailable")
		return
	bridge=node
	route_verified=true
	bridge.allow_after_intro(true)
	game.watch.notice("Storm line ready. Ground both amber posts beside the turntable.")
	print("AFTERSTORM_GAMEPLAY_SERVICE_READY original two posts, nine light points, actual cleared approaches")

# The normal camp guide may use only actual verified ring coordinates. It
# still recasts every edge itself, so later clutter cannot grant a shortcut.
func guidance_points() -> PackedVector2Array:
	var points:=PackedVector2Array()
	if not route_verified or not is_instance_valid(bridge):return points
	for path in partial_routes:
		for point in path:
			var at:=Vector2(point.x,point.z)
			if at.is_finite() and not points.has(at):points.append(at)
	return points

# Verify original post contact and the actual current roof/bay envelope.
# This checks visible physical geometry, not a legacy accessory attachment.
func current_support() -> bool:
	var zone: Node3D=game.get_parent()
	for i in ANCHORS.size():
		var frame := pose(i)
		# Actual original housing base and four interior floor-support samples;
		# the fixed stand itself is never shifted or floated to pass this gate.
		for offset: Vector3 in [Vector3.ZERO,Vector3(-.25,0,-.17),Vector3(.25,0,-.17),Vector3(-.25,0,.17),Vector3(.25,0,.17)]:
			var point := frame*offset
			var ground := floor_at(point)
			if ground.is_empty() or ground.normal.y<.75 or absf(ground.position.y-point.y)>.05:
				print("AFTERSTORM_PARTIAL_SUPPORT_HOLD post=",i," point=",point," hit=",ground)
				return false
		# Original breaker visible housing bounds, not a new gameplay collider.
		if not free_box(Vector3(.80,3.98,.53),frame*Transform3D(Basis.IDENTITY,Vector3(0,1.99,-.012))):
			print("AFTERSTORM_PARTIAL_SUPPORT_HOLD original breaker housing collision ",i)
			return false
	var roof=zone.get_node_or_null("Roof") as StaticBody3D
	var bays=zone.get_node_or_null("RoundhouseBays") as StaticBody3D
	if not roof or not bays:return false
	var view=roof.get_node_or_null("Mesh") as MeshInstance3D
	var shape=roof.get_node_or_null("Collider") as CollisionShape3D
	if not view or not view.mesh or not view.is_visible_in_tree() or not shape or not shape.shape or shape.disabled:return false
	var bays_view=bays.get_node_or_null("Mesh") as MeshInstance3D
	var bays_shape=bays.get_node_or_null("Collider") as CollisionShape3D
	if not bays_view or not bays_view.mesh or not bays_view.is_visible_in_tree() or not bays_shape or not bays_shape.shape or bays_shape.disabled:return false
	var roof_box: AABB=view.get_aabb()
	var bay_box: AABB=bays_view.get_aabb()
	var yard: Dictionary=game.data("zones/roundhouse_greybox").yard
	if yard.angles.size()!=9:return false
	var order := [2,3,1,4,0,5,6,7,8]
	var ray_hits := 0
	for i in yard.angles.size():
		var slot := order.find(i)
		if slot<0:return false
		var axis := Vector3.FORWARD.rotated(Vector3.UP,-deg_to_rad(float(yard.angles[i])))
		var apex := axis*(float(yard.front)-.75)+Vector3.UP*6.09
		var shade := apex-Vector3.UP*(1.06+.16*sin(4.2*slot))
		var light_point := shade-Vector3.UP*(.14+.105+.17)
		var world_point: Vector3=game.to_global(light_point)
		var roof_local := view.to_local(world_point)
		var bay_local := bays_view.to_local(world_point)
		# These are the original light-only bay points, not physical fixtures.
		# Require real current roof/bay envelope and colliders; ray visibility
		# is reported but a gap between actual trusses is not a floating mesh.
		var inside_roof := roof_local.x>=roof_box.position.x-.1 and roof_local.x<=roof_box.end.x+.1 and roof_local.z>=roof_box.position.z-.1 and roof_local.z<=roof_box.end.z+.1 and roof_local.y<roof_box.end.y
		var inside_bay := bay_local.x>=bay_box.position.x-.1 and bay_local.x<=bay_box.end.x+.1 and bay_local.z>=bay_box.position.z-.1 and bay_local.z<=bay_box.end.z+.1 and bay_local.y<bay_box.end.y
		if not inside_roof and not inside_bay:
			print("AFTERSTORM_PARTIAL_SUPPORT_HOLD bay light envelope ",slot," at=",world_point)
			return false
		var above: Dictionary=game.ray(world_point,world_point+Vector3.UP*3.,[game.player.get_rid()])
		if above.get("collider")==roof or above.get("collider")==bays:ray_hits+=1
	print("AFTERSTORM_PARTIAL_SUPPORT_READY original posts=2 current bay lights=9 roof/bay ray hits=",ray_hits," no legacy physical mounts")
	return true


# Original direct nav is preferred. If an actual capsule-safe route requires
# avoiding the turntable pit, survey live ground and bidirectional sweeps.
# No collision ignores or movement state changes.
func current_route_clear() -> bool:
	partial_routes.clear()
	if route_clear():return true
	var origin:Vector3=game.player.global_position
	var local:Vector3=game.to_local(origin)
	if Vector2(local.x,local.z).length()>17.:
		return false
	# A failed sweep is not repeated while the actual player stands in the
	# same area. Cheap direct nav still retries; the ring only resamples
	# after the player has genuinely moved.
	if partial_retry_at.is_finite() and origin.distance_to(partial_retry_at)<1.2:
		return false
	partial_retry_at=origin
	last_approaches.clear()
	var map:RID=get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map)==0:return false
	var start_hit:=floor_at(origin)
	if start_hit.is_empty() or start_hit.normal.y<.75 or not free_capsule(start_hit.position):return false
	var points:Array[Vector3]=[start_hit.position]
	var graph:=AStar2D.new()
	graph.add_point(0,Vector2(points[0].x,points[0].z))
	# Post radius is 8.271m and original Apron measured pit floor -.16
	# inside the rim. These are read-only samples, not added geometry.
	# Six bands from 8.7 to 14.7m, 48 bearings, bounded at 288 samples.
	for ring in 6:
		var radius:=8.7+1.2*ring
		for bearing in 48:
			var angle:=TAU*float(bearing)/48.
			var q:Vector3=game.to_global(Vector3(cos(angle)*radius,0.,sin(angle)*radius))
			var hit:=floor_at(q)
			if hit.is_empty() or hit.normal.y<.8 or absf(hit.position.y-q.y)>.13 or not free_capsule(hit.position):
				continue
			var at:Vector3=hit.position
			graph.add_point(points.size(),Vector2(at.x,at.z))
			points.append(at)
	var targets:Array[Array]=[[],[]]
	for i in ANCHORS.size():
		var frame:=pose(i)
		var floor_hit:=floor_at(frame.origin)
		if floor_hit.is_empty() or floor_hit.normal.y<.75 or absf(floor_hit.position.y-frame.origin.y)>.13:return false
		for row in CASES:
			if not free_box(row[0],frame*Transform3D(Basis.IDENTITY,row[1])):return false
		var target:=frame*Vector3(0.,1.30,.25)
		for n in 8:
			var angle:=TAU*float(n)/8.
			var near:=frame*Vector3(sin(angle)*1.8,0.,cos(angle)*1.8)
			var ground:=floor_at(near)
			if ground.is_empty() or ground.normal.y<.8 or not free_capsule(ground.position):continue
			var p:Vector3=ground.position
			if not game.ray(p+Vector3.UP*1.6,target,[game.player.get_rid()]).is_empty():continue
			var id:=points.size()
			graph.add_point(id,Vector2(p.x,p.z))
			points.append(p)
			targets[i].append(id)
	if targets[0].is_empty() or targets[1].is_empty():
		print("AFTERSTORM_PARTIAL_RING_HOLD no original live sight stand counts=",targets[0].size(),",",targets[1].size())
		return false
	var linked:=0
	var tested:=0
	for i in points.size():
		for j in range(i+1,points.size()):
			var gap:=Vector2(points[i].x-points[j].x,points[i].z-points[j].z).length()
			if gap<.02 or gap>2.65:continue
			tested+=1
			if ring_edge(points[i],points[j]):
				graph.connect_points(i,j)
				linked+=1
	var chosen:Array[PackedVector3Array]=[]
	for i in targets.size():
		var best:=INF
		var path:=PackedVector3Array()
		for id:int in targets[i]:
			var ids:=graph.get_id_path(0,id)
			if ids.size()<2:continue
			var length:=0.
			var possible:=PackedVector3Array()
			for j in ids.size():
				possible.append(points[ids[j]])
				if j>0:length+=points[ids[j]].distance_to(points[ids[j-1]])
			if length<best:
				best=length
				path=possible
		if path.size()<2:
			print("AFTERSTORM_PARTIAL_RING_HOLD disconnected post=",i," points=",points.size()," tested=",tested," linked=",linked," sight_stands=",targets[i].size())
			return false
		chosen.append(path)
	partial_routes=chosen
	for path in partial_routes:last_approaches.append(path[-1])
	print("AFTERSTORM_PARTIAL_RING_ROUTE_READY points=",points.size()," tested=",tested," linked=",linked," actual west=",partial_routes[0]," actual east=",partial_routes[1])
	return last_approaches.size()==2

# Same exact standing capsule and collision mask as the original gate.
# No rail ignores, floor stepping shortcut, collider changes or state writes.
func ring_sweep(a:Vector3,b:Vector3)->bool:
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.32
	capsule.height=1.80
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=capsule
	query.transform=Transform3D(Basis.IDENTITY,a+Vector3.UP*.935)
	query.collision_mask=1
	query.exclude=[game.player.get_rid()]
	query.margin=.006
	query.motion=b-a
	var motion:PackedFloat32Array=get_world_3d().direct_space_state.cast_motion(query)
	return motion.size()>0 and motion[0]>.998

func ring_edge(a:Vector3,b:Vector3)->bool:
	var flat:=Vector2(a.x-b.x,a.z-b.z).length()
	if flat<.02 or flat>2.65 or absf(a.y-b.y)>.15:return false
	if not free_capsule(a) or not free_capsule(b):return false
	if not ring_sweep(a,b) or not ring_sweep(b,a):return false
	var count:=maxi(1,ceili(flat/.25))
	for i in range(1,count):
		var expected:=a.lerp(b,float(i)/count)
		var floor_hit:=floor_at(expected)
		if floor_hit.is_empty() or floor_hit.normal.y<.75 or absf(floor_hit.position.y-expected.y)>.12 or not free_capsule(floor_hit.position):
			return false
	return true
