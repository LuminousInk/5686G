extends "res://tests/brazos_cutout.gd"

# The pool and the guard used to share a catalog row. Only the frame
# receives the measured component. The marker must keep its binding.
const MODEL := "res://assets/archive/LS-7771C79345.glb"
var installed := OS.get_environment("NORTH_MODELS")=="1"
var world
var actor
var sector: Node3D

func settle() -> bool:
	world.refresh(actor.position)
	for tick in 6400:
		await physics_frame
		if tick<90 or world.sectors.busy() or world.cities.busy() or not actor.is_on_floor():
			continue
		if world.sectors.failed or not world.sectors.loaded.has("fort_hood"):
			return false
		sector=world.sectors.loaded.fort_hood
		return sector.has_node("t51_pool_05") and sector.has_node("bos_paladin_08")
	return false


func contact(body: StaticBody3D) -> bool:
	var soles:={}
	var low:=INF
	var high:=-INF
	var triangles:=0
	var seen:={}
	for mesh in body.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var mat=mesh.get_active_material(i)
			if not mat or not mat.albedo_texture:
				return false
		var faces:PackedVector3Array=mesh.mesh.get_faces()
		triangles+=faces.size()/3
		for pt in mesh.global_transform*faces:
			# Check the complete 12 mm contact band of both boots against
			# the terrain triangles and the physical surface independently.
			var local=body.to_local(pt)
			if local.y>.01861 or seen.has(local):
				continue
			seen[local]=true
			var hit=game.ray(pt+Vector3.UP*.4,pt-Vector3.UP*.4,[body.get_rid()])
			if hit.get("collider")!=world.terrain:
				return false
			var at=pt-world.position
			var physical=pt.y-hit.position.y
			var visual=at.y-world.relief.grade(at.x,at.z)
			var foot=signf(local.z)
			soles[foot]=minf(soles.get(foot,INF),physical)
			low=minf(low,minf(physical,visual))
			high=maxf(high,maxf(physical,visual))
	print("Pool ",triangles," triangles, support points ",seen.size()," soles ",soles," range ",low," to ",high)
	return triangles==22955 and seen.size()>=48 and soles.size()==2 and low>=-.025 and high<=.025 and soles.values().max()<=.002


func pool() -> bool:
	var guard=sector.get_node("bos_paladin_08")
	if guard.get_meta("ls_tag")!="LS-FA3265F9F9" or guard.get_meta("resolved_path")==MODEL:
		return false
	var body=sector.get_node("t51_pool_05")
	if body.get_meta("instance_id")!="fort_hood_t51_pool_05" or body.get_meta("provider_id")!="roblox:17626551053":
		return false
	if body.get_meta("resolved_path")!=(MODEL if installed else "") or body.get_meta("placeholder_pending")==installed:
		return false
	if not body.global_position.is_equal_approx(world.sectors.location("fort_hood",[66,0,17])) or not body.global_basis.is_equal_approx(Basis.IDENTITY):
		return false
	var cs=body.find_children("*","CollisionShape3D",true,false)[0]
	var size:Vector3=cs.shape.size
	if not size.is_equal_approx(Vector3(.56146,1.67934,.97804)) or absf(cs.position.y-size.y*.5)>.00001:
		return false
	var query=PhysicsShapeQueryParameters3D.new()
	query.transform=cs.global_transform
	query.shape=cs.shape
	query.exclude=[body.get_rid()]
	for hit in actor.get_world_3d().direct_space_state.intersect_shape(query):
		if hit.collider!=world.terrain:
			printerr("Pool overlaps ",hit.collider)
			return false
	# On this cross slope the uphill bottom edge intersects the soil.
	# The whole footprint must meet terrain within 40 mm. The real feet
	# have their own tighter, two-surface check above.
	var gap:=0.
	for x in [-.5,0.,.5]:
		for z in [-.5,0.,.5]:
			var v=body.to_global(Vector3(size.x*x,0,size.z*z))
			var hit=game.ray(v+Vector3.UP*.4,v-Vector3.UP*.4,[body.get_rid()])
			if hit.get("collider")!=world.terrain:
				return false
			gap=maxf(gap,absf(v.y-hit.position.y))
	print("Pool collision base on slope ",gap)
	return gap<.04 and (not installed or contact(body))


func circuit() -> bool:
	if not await settle() or not pool():
		return false
	for pt in [[56,20],[61,18],[64,17],[66,15.1],[67.8,17],[67.8,21.8],[56,23]]:
		var dest=sector.to_global(Vector3(pt[0],0,pt[1]))
		if not await walk(Vector2(dest.x,dest.z),null,true):
			return false
		if pt[0]==64:
			var body=sector.get_node("t51_pool_05")
			actor.camera.look_at(body.global_position+Vector3.UP*1.2)
			if game.aim(3.5)!=body or game.focus()!="":
				return false
			actor.camera.rotation=Vector3.ZERO
	var previous=sector.get_instance_id()
	var state:=JSON.stringify(game.saves.snapshot(),"",true,true)
	return game.saves.restore(state) and await settle() and previous!=sector.get_instance_id() and pool()


func run() -> void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	for i in 15:
		await physics_frame
	game=scene.get_node("Game")
	world=game.corridor
	actor=game.player
	for child in actor.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode=Node.PROCESS_MODE_DISABLED
	if OS.has_environment("BRAZOS_TRACE"):
		trace=FileAccess.open(OS.get_environment("BRAZOS_TRACE"),FileAccess.WRITE)
		trace.store_line("physics_tick,mode,x,y,z")
	actor.position=world.sectors.location("fort_hood",[57,.8,26])
	actor.velocity=Vector3.ZERO
	var ok=await circuit()
	print("Pool restored ",ok," ticks ",steps)
	quit(0 if ok else 1)
