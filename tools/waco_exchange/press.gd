extends "res://tests/brazos_cutout.gd"

# Make one real approach from I-35, recover the news camera, loop behind
# the cordon, then check the saved sector after it has streamed back in.
const SITE := "dealey"
const PRESS := ["cone","concrete","fragment","cordon","table","copy","camera","seat"]
const RECEIPT := "dealey_press_camera"
const DESKTOP := ["copy","camera"]
var mounted := OS.get_environment("NORTH_MODELS")=="1"
var world
var player
var sector: Node3D
var table_top := PackedVector3Array()
var triangles := 0
var contacts := 0
var gap := 0.
var min_road := INF
var min_rail := INF
var max_texture := 0


func spot(x: float, z: float) -> Vector3:
	return world.sectors.location(SITE,[x,0,z])


func stream() -> bool:
	world.refresh(player.position)
	for tick in 6400:
		await physics_frame
		if tick>80 and world.sectors.loaded.has(SITE) and not world.sectors.busy() and player.is_on_floor():
			sector=world.sectors.loaded[SITE]
			return not world.sectors.failed
	return false


func grounded(at: Vector3, body: StaticBody3D, desktop: bool) -> bool:
	var a:=at+Vector3.UP*.07
	var b:=at-Vector3.UP*.07
	var hit:Dictionary=game.ray(a,b,[body.get_rid()])
	var support=sector.get_node("press_table") if desktop else world.terrain
	if hit.get("collider")!=support:
		printerr("Wrong support ",body.name," at ",at," on ",hit.get("collider"))
		return false
	var offset:=absf(hit.position.y-at.y)
	gap=maxf(gap,offset)
	contacts+=1
	if not desktop:
		return offset<=.025
	if offset>.001:
		return false
	for i in range(0,table_top.size(),3):
		var surface=Geometry3D.segment_intersects_triangle(a,b,table_top[i],table_top[i+1],table_top[i+2])
		if surface!=null and absf(surface.y-at.y)<=.001:
			return true
	printerr("Missed the actual desktop ",body.name," at ",at)
	return false


func check_part(id: String) -> bool:
	var body:=sector.get_node_or_null("press_"+id) as StaticBody3D
	if not body or body.get_meta("instance_id","")!="dealey_press_"+id or not body.scale.is_equal_approx(Vector3.ONE):
		return false
	if body.get_meta("resource_id","")!=("circuitry" if id=="camera" else ""):
		return false
	var code:String=body.get_meta("ls_tag","")
	var expected_path:="res://assets/archive/"+code+".glb"
	if body.get_meta("placeholder_pending")==mounted or body.get_meta("mesh_path")!=expected_path:
		return false
	if body.get_meta("resolved_path")!=(expected_path if mounted else ""):
		return false
	if not String(body.get_meta("provider_id","")).begins_with("roblox:"):
		return false
	var dims:Array=body.get_meta("fallback_greybox").size
	var size:=Vector3(dims[0],dims[1],dims[2])
	var shapes:=body.find_children("*","CollisionShape3D",true,false)
	if shapes.size()!=(0 if id=="copy" else 1):
		return false
	if not shapes.is_empty() and (shapes[0].shape.size!=size or shapes[0].position!=Vector3.UP*size.y*.5):
		return false
	var vertices:=PackedVector3Array()
	for mesh:MeshInstance3D in body.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false):
		var xf:=body.global_transform.affine_inverse()*mesh.global_transform
		vertices.append_array(xf*mesh.mesh.get_faces())
		if not mounted:
			continue
		for i in mesh.mesh.get_surface_count():
			var mat:=mesh.get_active_material(i) as BaseMaterial3D
			if not mat or not mat.albedo_texture or mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV]==null:
				return false
			for tex in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture]:
				if tex:
					max_texture=maxi(max_texture,maxi(tex.get_width(),tex.get_height()))
	if vertices.is_empty():
		return false
	triangles+=vertices.size()/3
	var bounds:=AABB(vertices[0],Vector3.ZERO)
	var feet:={}
	for v in vertices:
		bounds=bounds.expand(v)
		if absf(v.y)<.00055:
			feet[v]=true
	if feet.is_empty() or bounds.size.distance_to(size)>.002 or absf(bounds.position.y)>.001:
		printerr("Bounds ",bounds," vs ",size)
		return false
	if id=="table":
		for i in range(0,vertices.size(),3):
			if minf(vertices[i].y,minf(vertices[i+1].y,vertices[i+2].y))>=bounds.end.y-.001:
				for j in 3:
					table_top.append(body.to_global(vertices[i+j]))
	var desktop:=id in DESKTOP
	# Keep the overlap check inside the box. The separate support rays sample
	# the complete footprint, including all the feet of the original mesh.
	var query:=PhysicsShapeQueryParameters3D.new()
	var box:=BoxShape3D.new()
	box.size=size-Vector3(.002,.001 if desktop else .04,.002)
	query.shape=box
	query.transform=Transform3D(body.global_basis,body.global_position+Vector3.UP*size.y*.5)
	query.exclude=[body.get_rid()]
	for hit in body.get_world_3d().direct_space_state.intersect_shape(query):
		printerr("Overlap ",body.name," with ",hit.collider)
		return false
	for v in feet:
		if not grounded(body.to_global(v),body,desktop):
			return false
	for x in [-.5,0.,.5]:
		for z in [-.5,0.,.5]:
			var at:=body.to_global(Vector3(size.x*x,0,size.z*z))
			if not grounded(at,body,desktop):
				return false
			var local:Vector3=at-world.position
			for lane in world.roads:
				var near:Vector3=lane.curve.get_closest_point(local*Vector3(1,0,1))
				var clear:float=Vector2(near.x-local.x,near.z-local.z).length()-lane.half
				if String(lane.name).begins_with("rail"):
					min_rail=minf(min_rail,clear)
				else:
					min_road=minf(min_road,clear)
	print(body.name," ",code," at ",body.global_position," feet ",feet.size())
	return true


func tower_visible(at: Vector3, ignore: RID) -> bool:
	var crown:=sector.get_node("shattered_crown_01") as StaticBody3D
	# Cast to the 32 glazing posts of Metroplex.globe. The shaft can
	# legitimately obscure the centre of the globe from below.
	var posts:=0
	for i in 32:
		var post:=crown.to_global(Vector3(0,7,10.6).rotated(Vector3.UP,i*PI/16.))
		var hit:Dictionary=game.ray(at,post,[ignore])
		if hit.get("collider")==crown:
			posts+=1
	print("Crown sightline from ",at," clear post rays ",posts)
	return posts>0


func press_visible(eye: Vector3) -> bool:
	for id in ["cone","camera"]:
		var target:=sector.get_node("press_"+id) as StaticBody3D
		var hit:Dictionary=game.ray(eye,target.global_position+Vector3.UP*.32,[player.get_rid()])
		if hit.get("collider")!=target:
			printerr("Sightline to ",id," from ",eye," blocked by ",hit.get("collider"))
			return false
	print("Clear view to cone and camera from ",eye)
	return true


func viewpoints() -> bool:
	var base:Vector3=sector.get_node("press_table").global_position
	for delta in [Vector3(-7.075,2.21854,6.325),Vector3(2.615,1.81516,2.825),Vector3(2.025,1.70905,-1.335)]:
		var eye:Vector3=base+delta
		var hit:Dictionary=game.ray(eye,eye-Vector3.UP*2,[player.get_rid()])
		if hit.get("collider")!=world.terrain or absf(eye.y-hit.position.y-1.65)>.003:
			printerr("Wrong eye height ",eye," ",hit)
			return false
		if not press_visible(eye):
			return false
	return tower_visible(base+Vector3(-7.075,2.21854,6.325),player.get_rid())


func walk_to(x: float, z: float) -> bool:
	var at:=spot(x,z)
	return await walk(Vector2(at.x,at.z),null,true) and game.hp>0


func encounter() -> bool:
	var shots:=0
	if world.encounters.threats.get(SITE,[]).size()!=2:
		return false
	for tick in 1800:
		await physics_frame
		var nearest=null
		var distance:=INF
		for enemy in world.encounters.threats.get(SITE,[]):
			if is_instance_valid(enemy) and game.targets.has(enemy):
				var d:float=player.position.distance_to(enemy.position)
				if d<distance:
					nearest=enemy
					distance=d
		if not nearest:
			print("Glowing Ones cleared, shots ",shots," HP ",game.hp)
			player.camera.rotation=Vector3.ZERO
			return shots>0 and game.hp>0
		if distance<25:
			player.camera.look_at(nearest.global_position+Vector3.UP*1.1)
			if game.rounds<=0:
				game.reload_weapon()
			elif game.aim(26.)==nearest and game.shoot():
				shots+=1
	return false


func route() -> bool:
	player.position=spot(38,110)+Vector3.UP*.9
	player.velocity=Vector3.ZERO
	player.move(Vector2.ZERO)
	if not await stream():
		return false
	for id in PRESS:
		if not check_part(id):
			printerr("Press geometry failed ",id)
			return false
	print("Mounted ",mounted," triangles ",triangles," max texture ",max_texture," contacts ",contacts," gap ",gap," road ",min_road," rail ",min_rail)
	if max_texture>2048 or minf(min_road,min_rail)<6:
		return false
	var camera:=sector.get_node("press_camera") as StaticBody3D
	var lens:=camera.to_global(Vector3(-.077,.127,.201))
	var target:Vector3=sector.get_node("shattered_crown_01").global_position
	var bearing:=rad_to_deg((target-lens).slide(Vector3.UP).angle_to(camera.global_basis.z))
	print("Reunion Tower bearing error degrees ",bearing)
	if bearing>.1 or not tower_visible(lens,camera.get_rid()) or not viewpoints():
		return false
	if not await walk_to(33,77) or not tower_visible(player.camera.global_position,player.get_rid()):
		return false
	if not await walk_to(24,52) or not await encounter():
		printerr("Live encounter failed")
		return false
	if not press_visible(player.camera.global_position):
		return false
	# Follow the spur from the shoulder. The fractured slab leaves a gap
	# south of the chair. The second route passes through the cordon.
	for p in [[19,36],[26,32],[34.25,33.1],[36,29],[38.3,29.8],[40.8,28.15]]:
		if not await walk_to(p[0],p[1]):
			return false
	if not tower_visible(player.camera.global_position,player.get_rid()):
		return false
	if not await walk_to(43.94,29.6) or not await walk_to(43.35,25.44):
		return false
	var before:int=game.bag.count("circuitry")
	player.camera.look_at(camera.global_position+Vector3.UP*.25)
	print("Camera ",game.aim(3.5)," focus ",game.focus()," eye ",player.camera.global_position)
	if game.aim(3.5)!=camera or game.focus()!="Salvage circuitry" or not game.interact():
		return false
	player.camera.rotation=Vector3.ZERO
	await physics_frame
	if sector.has_node("press_camera") or game.bag.count("circuitry")!=before+1:
		return false
	for p in [[43.2,25],[40.35,24.9],[38.2,25.15],[36,24],[34,22],[30,21],[23,25],[19,36]]:
		if not await walk_to(p[0],p[1]):
			return false
	var changes:Dictionary=game.saves.deltas.changes()
	if changes.get(SITE,{}).get(RECEIPT,{}).get("kind","")!="looted":
		return false
	for slot in ["nest_member_0","nest_member_1"]:
		if changes[SITE].get(slot,{}).get("kind","")!="killed":
			return false
	var old_sector:=sector.get_instance_id()
	var state:=JSON.stringify(game.saves.snapshot(),"",true,true)
	if not game.saves.restore(state) or not await stream() or old_sector==sector.get_instance_id():
		return false
	for enemy in world.encounters.threats.get(SITE,[]):
		if is_instance_valid(enemy) and game.targets.has(enemy):
			return false
	for id in PRESS:
		if sector.has_node("press_"+id)!=(id!="camera"):
			return false
	return game.saves.deltas.changes()==changes and game.bag.count("circuitry")==before+1


func run() -> void:
	if OS.has_environment("BRAZOS_TRACE"):
		trace=FileAccess.open(OS.get_environment("BRAZOS_TRACE"),FileAccess.WRITE)
		trace.store_line("physics_tick,mode,x,y,z")
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	for i in 15:
		await physics_frame
	game=scene.get_node("Game")
	player=game.player
	world=game.corridor
	for child in player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode=Node.PROCESS_MODE_DISABLED
	var ok:=await route()
	print("PASS Dealey camera recovery and restream" if ok else "FAIL Dealey press line"," steps ",steps," HP ",game.hp," at ",player.position)
	quit(0 if ok else 1)
