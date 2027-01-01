extends "north_route.gd"

const Iron = preload("iron_roles.gd")

# Follow both routes in the main scene, using the player and active sector deltas.
const STOPS := {
	"evac_":["wagon","barrier","tip","basket","canteen","milk"],
	"strip_":["shell","parts_container","bumper","recovered_seat","motor","can","warning","loader","consign"]
}

func run() -> void:
	# Waco has no desk destination. Enter the game through Austin first,
	# then place the local walk at the existing Exchange approach.
	var desk := preload("../asset-pipeline/metroplex/checks/arrival.gd").new()
	if not await desk.open(self) or not await desk.land("capitol"):
		printerr("Travel desk unavailable")
		await desk.close()
		quit(1)
		return
	game=desk.host.game
	world=game.corridor
	actor=game.player
	for child in actor.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode=Node.PROCESS_MODE_DISABLED
	if OS.has_environment("BRAZOS_TRACE"):
		trace=FileAccess.open(OS.get_environment("BRAZOS_TRACE"),FileAccess.WRITE)
		trace.store_line("physics_tick,mode,x,y,z")
	actor.position=world.sectors.location("waco_bridge",[21.,1.2,-199.])
	actor.velocity=Vector3.ZERO
	actor.move(Vector2.ZERO)
	if not await settle() or not Iron.verify("waco_bridge",sector):
		printerr("Waco market or requested Iron bindings unavailable")
		await desk.close()
		quit(1)
		return
	for prefix in STOPS:
		for suffix in STOPS[prefix]:
			if not inspect(sector.get_node(prefix+suffix)):
				printerr("Fit failure ",prefix,suffix)
				good=false
	var expected:={"waco_bridge_evac_canteen":"water","waco_bridge_strip_motor":"metal_scrap"}
	var totals:={}
	for resource in expected.values():
		totals[resource]=game.bag.count(resource)+1
	if not await loop():
		printerr("Route failed")
		good=false
	var previous:int=sector.get_instance_id()
	var changes:Dictionary=game.saves.deltas.changes()
	if not game.saves.restore(JSON.stringify(game.saves.snapshot(),"",true,true)) or not await settle():
		good=false
	elif sector.get_instance_id()==previous or game.saves.deltas.changes()!=changes or rewards!=expected \
			or not Iron.verify("waco_bridge",sector,expected.keys()):
		printerr("Save delta mismatch")
		good=false
	else:
		for resource in totals:
			if game.bag.count(resource)!=totals[resource]:
				printerr("Wrong inventory after restore ",resource)
				good=false
		for prefix in STOPS:
			for suffix in STOPS[prefix]:
				var id=prefix+suffix
				var part=sector.get_node_or_null(id)
				if id in ["strip_motor","evac_canteen"]:
					if part:good=false
				elif not part or part.get_meta("placeholder_pending")==strict:good=false
	print("Waco recovery ",good," ticks ",steps," items ",rewards)
	await desk.close()
	quit(0 if good else 1)

func settle() -> bool:
	world.refresh(actor.position)
	for i in 6400:
		await physics_frame
		# Sector bodies can arrive before the surrounding Waco city pages.
		# Check the market only after both publishers have finished.
		if i>90 and not world.sectors.busy() and not world.cities.busy() and actor.is_on_floor() \
				and world.sectors.loaded.has("waco_bridge") and world.cities.active.has("waco") and world.wayside.active.has(16):
			sector=world.sectors.loaded.waco_bridge
			return not world.sectors.failed
	return false

func inspect(body:StaticBody3D) -> bool:
	if not body or body.get_meta("placeholder_pending")==strict:
		return false
	if body.get_meta("instance_id")!="waco_bridge_"+str(body.name):
		return false
	if body.get_meta("resolved_path")!=(body.get_meta("mesh_path") if strict else ""):
		return false
	var shapes=body.find_children("*","CollisionShape3D",true,false)
	if shapes.size()!=1:return false
	var size:Vector3=shapes[0].shape.size
	var full: Array=body.get_meta("fallback_greybox").size
	if size.distance_to(Vector3(full[0],full[1],full[2]))>.001 or body.scale!=Vector3.ONE:
		return false
	var verts={}
	for mesh in body.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false):
		var tx:Transform3D=body.global_transform.affine_inverse()*mesh.global_transform
		for v in tx*mesh.mesh.get_faces():
			verts[v]=true
	if verts.is_empty():return false
	var bounds=AABB(verts.keys()[0],Vector3.ZERO)
	var base={}
	for v in verts:
		bounds=bounds.expand(v)
		var k=Vector2i(int(v.x>=0),int(v.z>=0))
		base[k]=minf(base.get(k,INF),v.y)
	if bounds.position.distance_to(Vector3(-size.x*.5,0.,-size.z*.5))>.001 or bounds.size.distance_to(size)>.002:return false
	var q=PhysicsShapeQueryParameters3D.new()
	var box=BoxShape3D.new()
	box.size=size-Vector3.ONE*.001
	q.shape=box
	q.transform=shapes[0].global_transform
	q.exclude=[body.get_rid()]
	var hits=actor.get_world_3d().direct_space_state.intersect_shape(q).filter(func(hit):return hit.collider!=world.terrain)
	for hit in hits:printerr("Blocked ",body.name," vs ",hit.collider.name)
	if not strict:
		# Without files, verify the box and the playable route only.
		return hits.is_empty() and verts.size()==8
	# Test all four wheel or foot regions. The wreck itself is uneven,
	# so the bottom of the enclosing box can extend below the road bed.
	var ground={}
	var visual={}
	for v in verts:
		var k=Vector2i(int(v.x>=0),int(v.z>=0))
		if v.y>base[k]+.09:continue
		var p=body.to_global(v)
		var hit=game.ray(p+Vector3.UP*.45,p-Vector3.UP*.45,[body.get_rid()])
		if not hit or hit.collider!=world.terrain:
			printerr("No floor ",body.name," ",p," ",hit)
			return false
		var at=p-world.position
		ground[k]=minf(ground.get(k,INF),p.y-hit.position.y)
		visual[k]=minf(visual.get(k,INF),p.y-world.relief.grade(at.x,at.z))
	var worst:=0.
	for k in ground:
		worst=maxf(worst,maxf(absf(ground[k]),absf(visual[k])))
	var free:=INF
	for i in [-.5,.5]:
		for j in [-.5,.5]:
			var p=body.to_global(Vector3(i*size.x,0,j*size.z))-world.position
			for road in world.roads:
				var near=road.curve.get_closest_point(Vector3(p.x,0,p.z))
				free=minf(free,Vector2(p.x-near.x,p.z-near.z).length()-road.half)
	print("Fit ",body.name," physics ",ground.values()," visual ",visual.values()," worst ",worst," free ",free)
	return ground.size()==4 and worst<.025 and free>4.0 and hits.is_empty()

func loop() -> bool:
	var route=[
		[-25,-2139],[-18,-2131],[2,-2107,"evac_wagon"],[12.5,-2101],[16,-2101.5],
		[20.5,-2100.25,"evac_canteen"],[24,-2098],[24,-2093],[21,-2092],
		[15,-2096],[12,-2098],[4,-2102],[-18,-2131],[-35,-2142],[-39,-2144.5],[-57,-2179.1],
		[-78,-2219.55,"strip_parts_container"],[-98.85,-2255.7],[-98.92,-2259,"strip_shell"],[-99.04,-2263.3],
		[-99.6,-2265.05],[-104.52,-2264.91],[-104.77,-2264.65,"strip_motor"],
		[-105.45,-2262],[-105.41,-2256.5],[-97,-2256,"strip_loader"],[-74,-2216.1],
		[-49.42,-2173.5],[-36.5,-2151],[-36,-2151]]
	for point in route:
		if not await walk(Vector2(point[0],point[1]),null,true):
			printerr("Blocked on the way to ",point)
			return false
		if point.size()<3:continue
		if point[2] in ["evac_canteen","strip_motor"]:
			if not collect(point[2]):return false
		else:
			var subject=sector.get_node(point[2])
			var top=subject.global_position+Vector3.UP*subject.get_meta("fallback_greybox").size[1]*.85
			var hit=game.ray(actor.camera.global_position,top,[actor.get_rid()])
			if hit.get("collider")!=subject:
				printerr("Occluded ",point," by ",hit.get("collider"))
				return false
			print("Clear ",point[2]," from ",actor.camera.global_position.distance_to(top)," m")
	return true
