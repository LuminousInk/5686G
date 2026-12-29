extends "res://tests/brazos_cutout.gd"

# Drive an actual player through the stalls, bench, shelter and service lane.
# Teleport only between the four independent start fixtures.
var strict := OS.get_environment("NORTH_MODELS")=="1"
var shelf_lots := {}
var checked := {}
var rewards := {}
var good := true
var actor
var world
var sector
var anchor

func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 15:
		await physics_frame
	game = zone.get_node("Game")
	actor = game.player
	world = game.corridor
	for child in actor.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	if OS.has_environment("BRAZOS_TRACE"):
		trace = FileAccess.open(OS.get_environment("BRAZOS_TRACE"),FileAccess.WRITE)
		trace.store_line("physics_tick,mode,x,y,z")
	for stop in [16,-1,18,19]:
		if not await visit(stop):
			good=false
		print("Stop ",stop," cumulative walk ticks ",steps)
	if checked.size()!=65 or rewards.size()!=6 or shelf_lots.size()!=22:
		printerr("Records ",checked.size()," salvage ",rewards.size())
		good=false
	var expected: Dictionary=game.saves.deltas.changes()
	var state:=JSON.stringify(game.saves.snapshot(),"",true,true)
	if not game.saves.restore(state) or game.saves.deltas.changes()!=expected:
		printerr("Save round trip failed")
		good=false
	else:
		print("Restored ",rewards)
		if not await revisit():
			printerr("Loot respawned or a support object vanished")
			good=false
	print("North route result ",good," checked ",checked.size()," strict ",strict)
	quit(0 if good else 1)


func visit(stop: int) -> bool:
	var id := "waco_bridge" if stop==16 else ("fort_hood" if stop==-1 else "nukees")
	var prefix: String={16:"exchange_", -1:"relay_", 18:"cotton_", 19:"pump_"}[stop]
	if stop==-1:
		actor.position=world.sectors.location(id,[0,.9,20])
	else:
		var site: Dictionary=world.stops[stop]
		var base:=Vector3(site.x,world.relief.grade(site.x,site.z),site.z)
		actor.position=world.position+base+Vector3(0,1,5.5).rotated(Vector3.UP,site.yaw)
	actor.move(Vector2.ZERO)
	actor.velocity=Vector3.ZERO
	world.refresh(actor.position)
	for i in 6400:
		await physics_frame
		if i>80 and world.sectors.loaded.has(id) and not world.sectors.busy() and actor.is_on_floor():
			print("Ready ",id," at tick ",i)
			break
	if not world.sectors.loaded.has(id) or world.sectors.busy() or not actor.is_on_floor():
		printerr("Unsettled ",id," at ",actor.position)
		return false
	sector=world.sectors.loaded[id]
	anchor=sector if stop==-1 else world.wayside.active[stop]
	for body in sector.get_children():
		if str(body.name).begins_with(prefix):
			check_body(body)
	var route: Array
	match stop:
		16:
			route=[[-2.35,2.48],[2.35,2.48],[4,2.48],[4,-.9],[-4,-.9,"returns"],[-4,2.48,"jack_box"],[0,5]]
		-1:
			route=[[13,14],[17,-8],[26,-8],[26,-3.4,"spare"],[26,-7.5],[33,-8],[48,-8],[53,3],[53,14],[51,16.7],[48,20],[20,21],[0,20]]
		18:
			route=[[0,2.2],[-2.3,1.64,"canteen"],[0,1.7],[2.4,1.64,"ration"],[0,1.7],[0,5]]
		19:
			route=[[0,2.1],[-1.5,1.35],[-2.95,1.07,"spare"],[0,1.1],[1.75,1],[0,5.5]]
	for point in route:
		var at: Vector3=anchor.to_global(Vector3(point[0],0,point[1]))
		if not await walk(Vector2(at.x,at.z),null,true):
			printerr("Blocked ",id," ",point," at ",actor.position)
			return false
		if point.size()==3 and not collect(prefix+point[2]):
			good=false
	return true


func collect(key: String) -> bool:
	var part=sector.get_node(key)
	var resource: String=part.get_meta("resource_id","")
	var before: int=game.bag.count(resource)
	var label: String=part.get_meta("instance_id")
	var goal: Vector3=part.global_position+Vector3.UP*part.get_meta("fallback_greybox").size[1]*.5
	actor.camera.look_at(goal)
	var focus: String=game.focus()
	var ok: bool=focus=="Salvage "+resource and game.interact() and game.bag.count(resource)==before+1
	actor.camera.rotation=Vector3.ZERO
	if not ok or game.saves.deltas.changes().get(part.get_meta("sector_id"),{}).get(label,{}).get("kind")!="looted":
		printerr("Missed ",key," at ",actor.position," focus ",focus)
		return false
	rewards[label]=resource
	return true


func check_body(body: StaticBody3D) -> void:
	var key: String=body.name
	checked[key]=true
	var dims: Array=body.get_meta("fallback_greybox").size
	var size:=Vector3(dims[0],dims[1],dims[2])
	var level: Vector3=body.global_position
	var art=body.get_node("VisualRoot")
	var triangles:=0
	var mapped:=false
	if strict:
		if body.get_meta("placeholder_pending") or body.get_meta("resolved_path")!=body.get_meta("mesh_path"):
			printerr("Unresolved ",key)
			good=false
		for mesh in art.find_children("*","MeshInstance3D",true,false):
			triangles+=mesh.mesh.get_faces().size()/3
			for i in mesh.mesh.get_surface_count():
				var mat=mesh.get_active_material(i)
				if mat is BaseMaterial3D and mat.albedo_texture:
					mapped=true
					for tex in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture]:
						if tex and maxi(tex.get_width(),tex.get_height())>2048:
							printerr("Texture limit ",key)
							good=false
		if not mapped or triangles==0:
			printerr("Missing textured mesh ",key)
			good=false
	# The display shelves use a single built-in collision volume.
	if key.begins_with("exchange_shelf_") or key.begins_with("exchange_inventory_"):
		var local: Vector3=anchor.to_local(level)
		var relative: Basis=anchor.global_basis.inverse()*body.global_basis
		var span: Vector3=relative.x.abs()*size.x+relative.y.abs()*size.y+relative.z.abs()*size.z
		var bounds=AABB(local-Vector3(span.x,0,span.z)*.5,span)
		var deck=Rect2(signf(local.x)*2.6-2.,-2.725,4.,.87)
		var base=Rect2(bounds.position.x,bounds.position.z,span.x,span.z)
		var index=[.95,1.78,2.62].find_custom(func(y): return absf(local.y-y)<.005)
		if index<0 or not deck.encloses(base) or bounds.end.y>[1.66,2.5,3.2][index]:
			printerr("Outside shelf ",key," ",bounds)
			good=false
		for other in shelf_lots:
			if bounds.intersects(shelf_lots[other]):
				printerr("Overlapping stock ",key," and ",other)
				good=false
		shelf_lots[key]=bounds
		return
	var state=actor.get_world_3d().direct_space_state
	var box:=BoxShape3D.new()
	box.size=size-Vector3(.01,.03,.01)
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=box
	q.exclude=[body.get_rid()]
	q.transform=Transform3D(body.global_basis,level+Vector3.UP*size.y*.5)
	for hit in state.intersect_shape(q):
		if key=="relay_apc" and hit.collider==world.terrain:
			continue
		printerr("Overlap ",key," ",hit.collider)
		good=false
	var max_gap:=0.
	for u in [-.44,0.,.44]:
		for v in [-.44,0.,.44]:
			var pt: Vector3=level+body.global_basis*Vector3(size.x*u,0,size.z*v)
			var hit=game.ray(pt+Vector3.UP*.05,pt-Vector3.UP*.12,[body.get_rid()])
			max_gap=maxf(max_gap,absf(hit.position.y-pt.y) if hit else 1.)
	if key=="relay_apc" and strict:
		if not check_tracks(body):
			printerr("Unseated tracks ",key)
			good=false
	elif max_gap>(.05 if key=="relay_apc" else .025):
		printerr("Gap ",key," ",max_gap)
		good=false
	print("Checked ",key," at ",level," gap ",max_gap," triangles ",triangles)


func revisit() -> bool:
	# A snapshot alone does not prove the loader suppresses previously taken props.
	for id in ["nukees","waco_bridge","fort_hood"]:
		var point: Vector3=world.sectors.location(id,[0,.9,20])
		actor.position=point
		actor.velocity=Vector3.ZERO
		world.refresh(point)
		for frame in 6400:
			await physics_frame
			if not world.sectors.busy() and world.sectors.loaded.has(id):
				break
		if not world.sectors.loaded.has(id) or world.sectors.busy():
			return false
		var root_node=world.sectors.loaded[id]
		for part in root_node.get_children():
			if part.get_meta("instance_id","") in rewards and not part.is_queued_for_deletion():
				return false
		var support: String={"nukees":"pump_cart","fort_hood":"relay_bench","waco_bridge":"exchange_inbound"}[id]
		if not root_node.has_node(support):
			return false
		print("Revisited ",id," after restore")
	return true


# This vehicle sits on two tracks. Its tow bar and bumper overhang the ground.
# Probe the lowest band of actual imported tracks, independently on both sides.
func check_tracks(body: StaticBody3D) -> bool:
	var bounds := Vector2(INF,-INF)
	var patches := {}
	for node in body.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false):
		var transform: Transform3D=body.global_transform.affine_inverse()*node.global_transform
		for local in transform*node.mesh.get_faces():
			if local.y>.02:
				continue
			var pt: Vector3=body.global_transform*local
			# Physics intersects each triangle of the terrain grid. Sample the
			# surface at every tread vertex, not the nearest control point.
			var support: Dictionary=game.ray(pt+Vector3.UP*.45,pt-Vector3.UP*.45,[body.get_rid()])
			if not support or support.collider!=world.terrain:
				printerr("Track support missing ",support)
				return false
			var gap: float=pt.y-support.position.y
			bounds.x=minf(bounds.x,gap)
			bounds.y=maxf(bounds.y,gap)
			var quadrant:=Vector2i(signi(roundi(local.x)),signi(roundi(local.z)))
			if quadrant.x and quadrant.y:
				patches[quadrant]=minf(patches.get(quadrant,INF),gap)
	print("Tread samples ",bounds," patches ",patches)
	return bounds.x>=-.04 and patches.size()==4 and patches.values().max()<=.015
