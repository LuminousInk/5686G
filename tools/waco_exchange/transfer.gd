extends "north_route.gd"

# Enter once at the wreck. The painted street heads into Connally's radar.
# Peel right along the cones, then take the ramp to the recovery aisle.
const WATER := "waco_bridge_evac_canteen"
const ROOM := "Room_fort_hood_blast_bunker_03/PermanentShell"
const STREET := [[16,-2101.5],[4,-2103],[.2,-2108],[-9,-2119],[-11,-2128],[-12,-2137],
	[-7,-2154],[5,-2179],[15,-2200],[24,-2218],[26,-2222],[34,-2240],[39.8,-2253]]
const APRON := [[42,-2258],[50,-2264],[59,-2270],[59,-2276]]
const TURN := {"triage_split":"LS-C6550D30F0","triage_lane":"LS-FA98E22007","triage_apron":"LS-FA98E22007"}
var ward: Node3D
var shell: Node3D


func arrive() -> bool:
	actor.position=world.sectors.location("waco_bridge",[76.5,.72,-157.25])
	actor.velocity=Vector3.ZERO
	actor.move(Vector2.ZERO)
	world.refresh(actor.position)
	for frame in 6400:
		await physics_frame
		if frame<90 or world.sectors.busy() or world.cities.busy() or not actor.is_on_floor():
			continue
		if world.sectors.failed or not world.cities.active.has("waco"):
			return false
		sector=world.sectors.loaded.get("waco_bridge")
		ward=world.sectors.loaded.get("fort_hood")
		if not sector or not ward:
			return false
		shell=ward.get_node_or_null(ROOM)
		var glass:=sector.get_node_or_null("evac_canteen") as StaticBody3D
		return shell and glass and glass.get_meta("placeholder_pending")!=strict and glass.get_meta("instance_id")==WATER
	return false


func sight(key: String, height: float) -> bool:
	var subject:=ward.get_node_or_null(key) as StaticBody3D
	if not subject or subject.get_meta("placeholder_pending")==strict:
		return false
	var target:=subject.global_position+Vector3.UP*height
	var eye: Vector3=actor.camera.global_position
	var hit: Dictionary=game.ray(eye,target,[actor.get_rid()])
	print("Sight ",key," from ",eye," m ",eye.distance_to(target)," hit ",hit.get("collider"))
	return hit.get("collider")==subject


func grounded(key: String) -> bool:
	var part:=ward.get_node_or_null(key) as StaticBody3D
	if not part or part.get_meta("instance_id")!="fort_hood_"+key or part.get_meta("ls_tag")!=TURN[key]:
		return false
	if part.get_meta("placeholder_pending")==strict or part.scale!=Vector3.ONE:
		return false
	var dims: Array=part.get_meta("fallback_greybox").size
	var size:=Vector3(dims[0],dims[1],dims[2])
	var shapes:=part.find_children("*","CollisionShape3D",true,false)
	if shapes.size()!=1 or shapes[0].shape.size.distance_to(size)>.001:
		return false
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shapes[0].shape
	query.transform=shapes[0].global_transform
	query.exclude=[part.get_rid()]
	for hit in part.get_world_3d().direct_space_state.intersect_shape(query):
		if hit.collider!=world.terrain:
			printerr("Obstruction ",key," ",hit.collider)
			return false
	var feet:={}
	for mesh: MeshInstance3D in part.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false):
		var pose:=part.global_transform.affine_inverse()*mesh.global_transform
		for v in pose*mesh.mesh.get_faces():
			if v.y<.0005:feet[v]=true
	var worst:=0.
	var gap:=INF
	var line:=STREET+APRON
	for foot in feet:
		var p:=part.to_global(foot)
		var hit: Dictionary=game.ray(p+Vector3.UP*.05,p-Vector3.UP*.05,[part.get_rid()])
		if hit.get("collider")!=world.terrain:
			return false
		var local: Vector3=p-world.position
		worst=maxf(worst,maxf(absf(p.y-hit.position.y),absf(p.y-world.relief.grade(local.x,local.z))))
		for i in range(1,line.size()):
			var a:=Vector2(line[i-1][0],line[i-1][1])
			var b:=Vector2(line[i][0],line[i][1])
			var at:=Vector2(p.x,p.z)
			gap=minf(gap,at.distance_to(Geometry2D.get_closest_point_to_segment(at,a,b)))
	print("Grounded ",key," support samples ",feet.size()," max offset ",worst," route gap ",gap)
	return feet.size()>=4 and worst<.025 and gap>4.


func walk_leg(p: Array, base: Object) -> bool:
	if not await walk(Vector2(p[0],p[1]),null,true) or game.hp<=0:
		printerr("Stopped en route to ",p," at ",actor.position)
		return false
	var hit: Dictionary=game.ray(actor.camera.global_position,actor.position-Vector3.UP*.12,[actor.get_rid()])
	if hit.get("collider")!=base:
		printerr("Wrong floor at ",p," hit ",hit.get("collider")," expected ",base)
		return false
	return true


func trip() -> bool:
	if not await arrive():
		printerr("Unable to stream Waco and Connally")
		return false
	var before:int=game.bag.count("water")
	if not collect("evac_canteen"):
		return false
	await physics_frame
	if sector.has_node("evac_canteen") or rewards.get(WATER)!="water":
		return false
	for p in STREET:
		if not await walk_leg(p,world.terrain):
			return false
		if p[1]==-2240 and not sight("triage_split",1.):
			return false
	for key in TURN:
		if not grounded(key) or not sight(key,1. if key=="triage_split" else .43):
			printerr("Turn failed ",key)
			return false
	for p in APRON:
		if not await walk_leg(p,world.terrain):
			return false
	if not await walk_leg([59,-2284],shell.get_node("EntryRamp")):
		return false
	var foundation:=shell.get_node("Foundation")
	if not await walk_leg([59,-2286.4],foundation) or not sight("triage_transfer",.96) or not sight("triage_cot",.17):
		return false
	if not await walk_leg([59,-2292],foundation) or not sight("triage_effects",.18):
		return false
	return game.bag.count("water")==before+1 and game.saves.deltas.changes().get("waco_bridge",{}).get(WATER,{}).get("kind")=="looted"


func run() -> void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	for frame in 15:await physics_frame
	game=scene.get_node("Game")
	actor=game.player
	world=game.corridor
	for child in actor.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode=Node.PROCESS_MODE_DISABLED
	if OS.has_environment("BRAZOS_TRACE"):
		trace=FileAccess.open(OS.get_environment("BRAZOS_TRACE"),FileAccess.WRITE)
		trace.store_line("physics_tick,mode,x,y,z")
	var ok:=await trip()
	if trace:trace.close()
	print("Waco transfer ",ok," models ",strict," ticks ",steps," rewards ",rewards," arrival ",actor.position)
	quit(0 if ok else 1)
