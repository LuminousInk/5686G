extends RefCounted

const Provider = preload("res://world/south/suburbs/provider.gd")
const Houses = Provider.Houses
const Blocks = Provider.Blocks
const FloresTerrain = preload("res://world/south/antone/review/flores_terrain.gd")


static func sources(world,owner: bool,check: Callable) -> void:
	var refs: Dictionary = world.resolver.references
	check.call(Houses.matches_catalog(refs),"original standalone reference identities")
	var changed := refs.duplicate(true)
	changed[Blocks.EMPTY] = refs["LS-DEB49093C9"]
	check.call(not Houses.matches_catalog(changed),"whole Sanctuary package accepted")
	changed[Blocks.EMPTY] = refs["LS-FAE6C4C2BA"]
	check.call(not Houses.matches_catalog(changed),"unqualified destroyed collection accepted")
	changed[Blocks.EMPTY] = refs[Blocks.EMPTY]
	changed[Blocks.CABIN] = refs["LS-5F2A12410E"]
	check.call(not Houses.matches_catalog(changed),"unqualified shop accepted")
	for tag in Houses.REFERENCES:
		check.call(Houses.prepare(tag,refs[tag]).is_empty(),"catalog alone counted as imported "+tag)
	var cm := Transform3D(Basis.from_scale(Vector3.ONE*.01),Vector3.ZERO)
	check.call(Houses.usable(cm),"centimetre-scale architectural part rejected")
	cm.basis.y = cm.basis.x
	check.call(not Houses.usable(cm),"singular basis accepted")
	for tag in Houses.PATHS:
		check.call(not Provider.Native.authentic(tag,Houses.PATHS[tag],tag.to_utf8_buffer()),"unverified GLB accepted "+tag)
	check.call(Provider.Native.read("LS-FAE6C4C2BA").is_empty(),"destroyed collection lookup")
	var reject := func(): return false
	var read_forbidden := func(_tag):
		check.call(false,"unreviewed assembly read")
		return {}
	check.call(Houses.qualify(refs,reject,read_forbidden).is_empty(),"unreviewed architecture accepted")
	if owner:
		check.call(world.sectors.get_meta(Provider.BOUND,false)==true and
			world.sectors.get_meta(Provider.PREPARE_US,-1)>=0,"HOLD owner-selected native structural meshes unavailable")
		for tag: String in Houses.PATHS:
			var path: String = Houses.PATHS[tag]
			check.call(Provider.Native.current_import(path) and FileAccess.get_sha256(path)==Houses.DIGESTS[tag],
				"HOLD missing or stale native import "+tag)
	else:
		check.call(not world.sectors.has_meta(Provider.BOUND),"source-only activation")
		check.call(not world.sectors.has_meta(Provider.PREPARE_US),"unqualified timing")
		if not Provider.Native.ready():
			check.call(not Provider.install(world),"incomplete files installed")
			check.call(not Provider.install(world,Callable(),read_forbidden),"unreviewed reader accepted")
		if not world.relief.austin and not world.relief.antone:
			verify_flores(world,check)


# The existing isolated V2 terrain fixture applies the authored streets and
# blast depressions without activating an owner model in the running game.
static func verify_flores(world,check: Callable) -> void:
	var profile = FloresTerrain.profile()
	if not profile:
		check.call(false,"missing independent Flores terrain profile")
		return
	profile.prepare_pads(world.stops)
	var active := Blocks.survey(world.relief,"river_walk")
	var alternate := Blocks.survey(profile,"river_walk")
	if alternate.size()!=20 or active.size()!=20:
		check.call(false,"missing San Antonio sites on V2 terrain")
		return
	for i in active.size():
		check.call(active[i].pose.is_equal_approx(alternate[i].pose),"lot moved by Flores grade "+str(i))
	if not world.relief.antone:
		print("South | compared 20 sites with the isolated Flores V2 terrain fixture")


static func live_shapes(group: Marker3D,plots: Array,check: Callable) -> Array[RID]:
	var skip: Array[RID] = []
	if not group:
		check.call(false,"HOLD missing original house group")
		return skip
	check.call(group.get_child_count()==Houses.REFERENCES.size(),"one body per selected variant")
	check.call(group.get_meta(Provider.VISIT_US,-1)>=0,"missing synchronous sector timing")
	var cover := {}
	for tag: String in Houses.REFERENCES:
		var body := group.get_node_or_null(tag) as StaticBody3D
		if not body or body.get_meta("provider_id","")!=Houses.REFERENCES[tag]:
			check.call(false,"wrong original "+tag)
			continue
		check.call(body.get_meta("resolved_path","")==Houses.PATHS[tag] and
			body.get_meta("source_sha256","")==Houses.DIGESTS[tag],"wrong derived bytes "+tag)
		check.call(body.get_meta("source_nodes",[]).size()==Houses.FITS[tag][2],"architecture census "+tag)
		skip.append(body.get_rid())
		cover[tag] = body.get_meta("upper_cover",-1.)
		var count := 0
		for plot in plots:
			if plot.tag!=tag:
				continue
			var hit := body.get_child(count) as CollisionShape3D if count<body.get_child_count() else null
			var valid: bool = hit and hit.shape is ConcavePolygonShape3D and not hit.disabled and (
				hit.shape.get_faces().size()==3*Houses.FITS[tag][1] and
				hit.global_transform.is_equal_approx(plot.pose) and hit.global_position.distance_to(plot.pose.origin)<.002)
			check.call(valid,"actual structural collision "+tag)
			if valid:
				plot.collision = hit
			count += 1
		var views := body.find_children("*","MultiMeshInstance3D",false,false)
		check.call(body.get_shape_owners().size()==count and not views.is_empty(),"missing original batches "+tag)
		if tag==Blocks.EMPTY:
			check.call(views.size()==Provider.streets(body.get_meta("placements")).size(),"shell draw count")
		var vertices := 0
		for view in views:
			var batch: MultiMesh = view.multimesh
			if not view.is_visible_in_tree() or not batch or not batch.mesh is ArrayMesh or count==0:
				check.call(false,"missing visible mesh "+tag)
				continue
			check.call(batch.instance_count>0,"empty mesh batch "+tag)
			vertices += batch.mesh.get_faces().size()*batch.instance_count
		check.call(vertices==count*3*Houses.FITS[tag][1],"triangle census "+tag)
	check.call(cover.get(Blocks.EMPTY,-1.)>=0. and cover.get(Blocks.EMPTY,1.)<cover.get(Blocks.CABIN,0.),"upper surface loss")
	return skip


# Multiple addresses share both the body RID and the same shape resource.
# The engine's shape index must resolve back to this exact child node.
static func same_shape(result: Dictionary,expected: CollisionShape3D) -> bool:
	var body := expected.get_parent() as StaticBody3D
	if not body or result.get("collider")!=body or result.get("rid")!=body.get_rid():
		return false
	var index: int = result.get("shape",-1)
	if index<0 or index>=PhysicsServer3D.body_get_shape_count(body.get_rid()):
		return false
	var frame: Transform3D = PhysicsServer3D.body_get_state(body.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM)
	var world := frame*PhysicsServer3D.body_get_shape_transform(body.get_rid(),index)
	if world.origin.distance_to(expected.global_position)>=.002 or not world.basis.is_equal_approx(expected.global_basis):
		return false
	var owner_id := body.shape_find_owner(index)
	return body.shape_owner_get_owner(owner_id)==expected and body.shape_owner_get_shape_count(owner_id)==1 and (
		body.shape_owner_get_shape_index(owner_id,0)==index and body.shape_owner_get_shape(owner_id,0)==expected.shape)


static func owner_lot(game,plot: Dictionary,road: Vector2,query: PhysicsShapeQueryParameters3D,skip: Array[RID]) -> bool:
	var expected := plot.get("collision") as CollisionShape3D
	if not expected or expected.get_parent().get_meta("ls_tag","")!=plot.tag:
		return false
	if not expected.global_transform.is_equal_approx(plot.pose) or expected.global_position.distance_to(plot.pose.origin)>=.002:
		return false
	query.exclude = []
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var results := space.intersect_shape(query,4)
	if results.size()!=1 or not same_shape(results[0],expected):
		return false
	# Use the qualified source triangles. Tilt can change which vertex is
	# lowest in world space. The actual front extent also varies by role.
	var shape := expected.shape as ConcavePolygonShape3D
	var pose := expected.global_transform
	var foot := Vector3.INF
	var front := -INF
	var forward := Vector2(pose.origin.x,pose.origin.z).direction_to(road)
	for local: Vector3 in shape.get_faces():
		var v := pose*local
		if v.y<foot.y:
			foot = v
		front = maxf(front,forward.dot(Vector2(v.x-pose.origin.x,v.z-pose.origin.z)))
	var ground: Dictionary = game.ray(foot+Vector3.UP*.9,foot-Vector3.UP,skip)
	if not ground or not ground.collider is Terrain3D:
		return false
	var embed: float = ground.position.y-foot.y
	return embed>=0. and embed<.25 and frontage(game,pose,road,front)>0


# Query the standing player's real capsule at short intervals from the
# front edge to the road. Only the player is excluded. Keep existing city
# buildings, furniture, vehicles, road surfaces and houses in the query.
static func frontage(game,pose: Transform3D,road: Vector2,front: float) -> int:
	var player = game.player
	var capsule: CapsuleShape3D = player.capsule
	if not is_equal_approx(capsule.height,player.TALL):
		print("South frontage HOLD | player not standing")
		return 0
	var centre := Vector2(pose.origin.x,pose.origin.z)
	var start := centre.move_toward(road,front+capsule.radius+.15)
	var steps := ceili(start.distance_to(road)/capsule.radius)
	if steps<=0:
		return 0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.collision_mask = player.collision_mask
	q.exclude = [player.get_rid()]
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var cache := {}
	var last := Vector3.ZERO
	for i in steps+1:
		var at := start.lerp(road,float(i)/steps)
		var h := Blocks.grade(game.corridor.relief,at,cache)
		var p := Vector3(at.x,h,at.y)
		var floor_hit: Dictionary = game.ray(p+Vector3.UP,p-Vector3.UP,q.exclude)
		if not floor_hit or floor_hit.normal.y<cos(player.floor_max_angle):
			print("South frontage HOLD | missing or steep ground at ",at)
			return 0
		var support = floor_hit.collider
		if not support is Terrain3D and not (support is StaticBody3D and String(support.name).ends_with("Pavement")):
			print("South frontage HOLD | unexpected support ",support.name," at ",at)
			return 0
		if i>0 and absf(floor_hit.position.y-last.y)>player.STEP:
			print("South frontage HOLD | step exceeds player limit at ",at)
			return 0
		q.transform.origin = floor_hit.position+Vector3.UP*(capsule.height*.5+.04)
		var hits := space.intersect_shape(q,1)
		if not hits.is_empty():
			if i==0 or not pavement_step(player,last,floor_hit.position,hits[0].collider):
				print("South frontage HOLD | blocked by ",hits[0].collider.name," at ",at)
				return 0
		last = floor_hit.position
	return steps+1


# The capsule can touch the raised road edge before the centre ray reaches
# the deck. Mirror the FPS controller's step test without moving the player.
static func pavement_step(player,previous: Vector3,at: Vector3,blocker: Object) -> bool:
	if not blocker is StaticBody3D or not String(blocker.name).ends_with("Pavement"):
		return false
	var start := Transform3D(player.global_basis,previous+Vector3.UP*player.safe_margin)
	var lift := Vector3.UP*float(player.STEP+player.safe_margin)
	var probe := Vector3(at.x-previous.x,0.,at.z-previous.z).normalized()*.34
	var raised := start.translated(lift)
	if player.test_move(start,lift) or player.test_move(raised,probe):
		return false
	var landing := KinematicCollision3D.new()
	if not player.test_move(raised.translated(probe),-lift,landing) or landing.get_collider()!=blocker:
		return false
	var rise := lift.y+landing.get_travel().y
	return rise>player.safe_margin and rise<=lift.y and landing.get_normal().y>=cos(player.floor_max_angle)


# Small independent corridor sample. No provider is installed by the test.
# The rear SH 130 lot has the narrowest approach between planned neighbours.
static func approach(tree: SceneTree,game,id: String) -> bool:
	if id=="river_walk":
		# Exercise the import guard on a real, public, already imported road
		# scene. It must never serve as either role.
		var road_file := "res://addons/road-generator/custom_containers/3way_1x1.glb"
		if not Provider.Native.current_import(road_file) or not Provider.Native.read(road_file).is_empty():
			return false
	var index: int = {"river_walk":1,"capitol":19,"boneyard":15}[id]
	var row: Array = Blocks.LOTS[id][index]
	var plot := Blocks.foundation(game.corridor.relief,row,{})
	if plot.is_empty():
		return false
	var pose: Transform3D = plot.pose
	game.player.position = pose.origin+pose.basis.z*8.+Vector3.UP*.62
	game.player.velocity = Vector3.ZERO
	game.corridor.refresh(game.player.position)
	for i in 6:
		await tree.physics_frame
	var samples := frontage(game,pose,Vector2(row[3],row[4]),5.5)
	print("South corridor | ",id," index=",index," capsule samples=",samples," owner houses untested")
	return samples>0 and game.corridor.sectors.loaded.has(id)
