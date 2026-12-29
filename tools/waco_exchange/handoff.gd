extends "res://tests/brazos_cutout.gd"

# Follow the press spur through the first two Ironhides. Return from the
# Crucible by the opposite gap and strip the engine awaiting the furnace.
const SITE := "dealey"
const MOTOR := "dealey_handoff_motor"
const PARTS := {
	"motor":["LS-26C5A7AA69","9492830542",.68],
	"steel":["LS-BA2C716539","9492830542",.32],
	"can":["LS-24BD0985C8","13337984511",.53],
	"case":["LS-5FD0FA4436","5676809254",.23]
}
var mounted:=OS.get_environment("NORTH_MODELS")=="1"
var world
var player
var sector:Node3D
var triangles:=0
var contacts:=0
var grade_gap:=0.
var physics_gap:=0.
var terrain_gap:=0.
var road_margin:=INF
var rail_margin:=INF
var max_texture:=0
var panels:={}


func spot(x:float,z:float) -> Vector3:
	return world.sectors.location(SITE,[x,0,z])


func part(key:String) -> StaticBody3D:
	return sector.get_node_or_null("handoff_"+key) as StaticBody3D


func stream() -> bool:
	world.refresh(player.position)
	for tick in 6400:
		await physics_frame
		if tick>80 and world.sectors.loaded.has(SITE) and not world.sectors.busy() and player.is_on_floor():
			sector=world.sectors.loaded[SITE]
			return not world.sectors.failed
	return false


func visual(body:StaticBody3D) -> PackedVector3Array:
	var points:=PackedVector3Array()
	for node:MeshInstance3D in body.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false):
		if not node.is_visible_in_tree() or not node.mesh or node.visibility_range_end<=0:
			return PackedVector3Array()
		if mounted:
			for i in node.mesh.get_surface_count():
				var mat:=node.get_active_material(i) as BaseMaterial3D
				if not mat or not mat.albedo_texture or node.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV]==null:
					return PackedVector3Array()
				for slot in BaseMaterial3D.TEXTURE_MAX:
					var tex:=mat.get_texture(slot)
					if tex:max_texture=maxi(max_texture,maxi(tex.get_width(),tex.get_height()))
		var xf:=body.global_transform.affine_inverse()*node.global_transform
		points.append_array(xf*node.mesh.get_faces())
	return points


func clear(body:StaticBody3D,size:Vector3) -> bool:
	var shapes:=body.find_children("*","CollisionShape3D",true,false)
	if shapes.size()!=1 or (body.collision_layer&1)==0:return false
	var shape:=shapes[0] as CollisionShape3D
	if shape.disabled or not shape.shape is BoxShape3D or not shape.shape.size.is_equal_approx(size):return false
	if not shape.transform.is_equal_approx(Transform3D(Basis.IDENTITY,Vector3.UP*size.y*.5)):return false
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape.shape
	query.transform=shape.global_transform
	query.exclude=[body.get_rid()]
	for hit in body.get_world_3d().direct_space_state.intersect_shape(query):
		if hit.collider==world.terrain:continue
		printerr("Overlap ",body," with ",hit.collider)
		return false
	return true


func grounded(body:StaticBody3D,point:Vector3) -> bool:
	var at:=body.to_global(point)
	var hit=game.ray(at+Vector3.UP*.08,at-Vector3.UP*.08,[body.get_rid()])
	if hit.get("collider")!=world.terrain:return false
	var local:Vector3=at-world.position
	grade_gap=maxf(grade_gap,absf(at.y-world.relief.grade(local.x,local.z)))
	physics_gap=maxf(physics_gap,absf(at.y-hit.position.y))
	# get_height reads a raw 8 m lattice vertex. Sample the interpolated surface here.
	var terrain_y:float=world.terrain.data.get_surface_height(at)
	if not is_finite(terrain_y):return false
	terrain_gap=maxf(terrain_gap,absf(at.y-terrain_y))
	contacts+=1
	if maxf(terrain_gap,maxf(grade_gap,physics_gap))>.025:
		printerr("Unsupported ",body," at ",at," grade ",grade_gap," terrain ",terrain_gap," physics ",physics_gap)
		return false
	return true


func inspect(key:String) -> bool:
	var body:=part(key)
	var code:String=PARTS[key][0]
	var path:="res://assets/archive/"+code+".glb"
	if not body or body.get_meta("instance_id","")!="dealey_handoff_"+key or body.scale!=Vector3.ONE:return false
	if body.get_meta("resource_id","")!=("metal_scrap" if key=="motor" else ""):return false
	if body.get_meta("ls_tag","")!=code or body.get_meta("provider_id","")!="roblox:"+PARTS[key][1]:return false
	if body.get_meta("mesh_path","")!=path or body.get_meta("resolved_path","")!=(path if mounted else ""):return false
	if body.get_meta("placeholder_pending",mounted)==mounted:return false
	var dims:Array=body.get_meta("fallback_greybox").size
	var size:=Vector3(dims[0],dims[1],dims[2])
	var points:=visual(body)
	if points.is_empty() or not clear(body,size):return false
	var bounds:=AABB(points[0],Vector3.ZERO)
	var feet:={}
	for v in points:
		bounds=bounds.expand(v)
		if absf(v.y)<.0015:feet[v]=true
	if feet.is_empty() or bounds.size.distance_to(size)>.002 or bounds.position.distance_to(Vector3(-size.x*.5,0,-size.z*.5))>.001:
		return false
	for v in feet:
		if not grounded(body,v):return false
	# Include edges and centre. Grade and Jolt split this slope on different diagonals.
	for x in 9:
		for z in 9:
			var p:=Vector3((x*.125-.5)*size.x,0,(z*.125-.5)*size.z)
			if not grounded(body,p):return false
			if x in [0,8] and z in [0,8]:
				var at:Vector3=body.to_global(p)-world.position
				for lane in world.roads:
					var near:Vector3=lane.curve.get_closest_point(Vector3(at.x,0,at.z))
					var margin:float=Vector2(at.x-near.x,at.z-near.z).length()-lane.half
					if String(lane.name).begins_with("rail"):rail_margin=minf(rail_margin,margin)
					else:road_margin=minf(road_margin,margin)
	triangles+=points.size()/3
	panels[key]=points
	print("Handoff ",key," ",code," at ",body.global_position," feet ",feet.size())
	return true


func visible_from(eye:Vector3,key:String) -> bool:
	var body:=part(key)
	var local:=body.to_local(eye)
	var target:Vector3=Vector3.UP*PARTS[key][2]
	var hit=game.ray(eye,body.to_global(target),[player.get_rid()])
	if hit.get("collider")!=body:return false
	# Check a facing mesh triangle too. A collider hit alone may be empty space.
	var faces:PackedVector3Array=panels[key]
	var closest:=INF
	var center:=Vector3.ZERO
	for i in range(0,faces.size(),3):
		var a:=faces[i]
		var b:=faces[i+1]
		var c:=faces[i+2]
		if (c-a).cross(b-a).dot(local-a)<=0:continue
		var face:=(a+b+c)/3.
		var d:=face.distance_squared_to(target)
		if d<closest:
			closest=d
			center=face
	return is_finite(closest) and game.ray(eye,body.to_global(center),[player.get_rid(),body.get_rid()]).is_empty()


func viewpoints() -> bool:
	for view in [[39.95,25.1],[46.2,23.8],[47.65,22.45]]:
		var base:=spot(view[0],view[1])
		var ground=game.ray(base+Vector3.UP,base-Vector3.UP,[player.get_rid()])
		if ground.get("collider")!=world.terrain:return false
		var eye:Vector3=ground.position+Vector3.UP*1.65
		var seen:=[]
		for key in PARTS:
			if visible_from(eye,key):seen.append(key)
		print("Eye ",eye," sees ",seen)
		if seen.size()!=PARTS.size():return false
	return true


func through(points:Array) -> bool:
	for p in points:
		var at:=spot(p[0],p[1])
		if not await walk(Vector2(at.x,at.z),null,true) or game.hp<=0:return false
	return true


func defend() -> bool:
	if world.encounters.threats.get(SITE,[]).size()!=2:return false
	var shots:=0
	for tick in 1800:
		await physics_frame
		var target=null
		var best:=INF
		for enemy in world.encounters.threats.get(SITE,[]):
			if is_instance_valid(enemy) and game.targets.has(enemy):
				var distance:float=enemy.position.distance_to(player.position)
				if distance<best:
					best=distance
					target=enemy
		if not target:
			player.camera.rotation=Vector3.ZERO
			print("Glowing Ones cleared in ",shots," shots, HP ",game.hp)
			return shots>0 and game.hp>0
		if best<25:
			player.camera.look_at(target.global_position+Vector3.UP*1.1)
			if game.rounds<=0:game.reload_weapon()
			elif game.aim(26.)==target and game.shoot():shots+=1
	return false


func aimed(body:StaticBody3D,height:float) -> bool:
	player.camera.look_at(body.global_position+Vector3.UP*height)
	return game.aim(3.5)==body


func route() -> bool:
	player.position=spot(38,110)+Vector3.UP*.9
	player.velocity=Vector3.ZERO
	player.move(Vector2.ZERO)
	if not await stream():return false
	for key in PARTS:
		if not inspect(key):
			printerr("Invalid placement ",key)
			return false
	print("Mounted ",mounted," tris ",triangles," max texture ",max_texture," contacts ",contacts,
		" grade ",grade_gap," terrain ",terrain_gap," Jolt ",physics_gap," road ",road_margin," rail ",rail_margin)
	if max_texture>2048 or minf(road_margin,rail_margin)<6 or not viewpoints():return false
	if not await through([[33,77],[24,52]]) or not await defend():return false
	if not await through([[19,36],[26,32],[34.25,33.1],[36,29],[38.3,29.8],[43.94,29.6],[43.35,25.44]]):return false
	if not aimed(sector.get_node("press_camera"),.25) or game.focus()!="Salvage circuitry":return false
	player.camera.rotation=Vector3.ZERO
	if not visible_from(player.camera.global_position,"motor"):return false
	# Both gaps must take the player before any material has been removed.
	if not await through([[44.91,22.4],[44.91,20.4],[44.91,17.65],[47.7,17]]):return false
	if not aimed(part("motor"),.65) or game.focus()!="Salvage metal_scrap":return false
	player.camera.rotation=Vector3.ZERO
	if not await through([[52,13],[55,8.1]]):return false
	if not aimed(sector.get_node("hephaestus_22"),1.1):return false
	player.camera.rotation=Vector3.ZERO
	if not await through([[52,6],[52,-8],[52,8],[49.06,17.4],[49.06,20.8],[48.45,21.91]]):return false
	var before:int=game.bag.count("metal_scrap")
	if not aimed(part("motor"),.65) or game.focus()!="Salvage metal_scrap" or not game.interact():return false
	player.camera.rotation=Vector3.ZERO
	await physics_frame
	if part("motor") or game.bag.count("metal_scrap")!=before+1:return false
	if not await through([[46.5,22.1],[43.35,25.44]]):return false
	var changes:Dictionary=game.saves.deltas.changes()
	if changes.get(SITE,{}).get(MOTOR,{}).get("kind","")!="looted":return false
	for slot in ["nest_member_0","nest_member_1"]:
		if changes[SITE].get(slot,{}).get("kind","")!="killed":return false
	print("Motor recovered, metal scrap ",before," to ",game.bag.count("metal_scrap")," with press camera still available")
	var old:=sector.get_instance_id()
	var state:=JSON.stringify(game.saves.snapshot(),"",true,true)
	if not game.saves.restore(state) or not await stream() or old==sector.get_instance_id():return false
	if part("motor") or not aimed(sector.get_node("press_camera"),.25) or game.focus()!="Salvage circuitry":return false
	for key in ["case","steel","can"]:
		if not inspect(key):return false
	return game.saves.deltas.changes()==changes and game.bag.count("metal_scrap")==before+1


func run() -> void:
	if OS.has_environment("BRAZOS_TRACE"):
		trace=FileAccess.open(OS.get_environment("BRAZOS_TRACE"),FileAccess.WRITE)
		trace.store_line("physics_tick,mode,x,y,z")
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	for tick in 15:await physics_frame
	game=scene.get_node("Game")
	player=game.player
	world=game.corridor
	for child in player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):child.process_mode=Node.PROCESS_MODE_DISABLED
	var ok:=await route()
	print("PASS Ironhide handoff and restream" if ok else "FAIL Ironhide handoff"," steps ",steps," HP ",game.hp," at ",player.position," focus ",game.focus())
	quit(0 if ok else 1)
