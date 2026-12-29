extends "res://tests/brazos_cutout.gd"

# Paluxy emergency feed. Test with the supplied private models installed.
const SITE := "paluxy"
const RADIO := "lookout_vintage_radio_transceiver"
const WATER := "lookout_plastic_bottle_gallon"
const CAMERA := "lookout_field_camera"
const CRATE := "military_crate_15"
const STACK := {RADIO:"lookout_watch_desk", CAMERA:"lookout_watch_desk"}
var world
var actor
var sector
var triangles := 0
var contact_count := 0
var supports := {}
var measured := {}
var max_gap := 0.
var min_road := INF
var strict := OS.get_environment("NORTH_MODELS")=="1"

func spot(x, z) -> Vector3:
	return world.sectors.location(SITE,[x,0,z])


func settle() -> bool:
	world.refresh(actor.position)
	for i in 6400:
		await physics_frame
		if i>80 and world.sectors.loaded.has(SITE) and not world.sectors.busy() and actor.is_on_floor():
			sector=world.sectors.loaded[SITE]
			return not world.sectors.failed
	return false


func mesh_points(part: StaticBody3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	var textured := false
	for geo: MeshInstance3D in part.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false):
		for i in geo.mesh.get_surface_count():
			var mat := geo.get_active_material(i) as BaseMaterial3D
			if mat and mat.albedo_texture:
				textured=true
				for tex in [mat.albedo_texture, mat.normal_texture, mat.roughness_texture]:
					if tex and maxi(tex.get_width(),tex.get_height())>2048:
						return PackedVector3Array()
		var xform := part.global_transform.affine_inverse()*geo.global_transform
		# Match check_world_model.gd's transformed primitive bounds. The
		# rotated toolbox lid has a conservative bounding box.
		var bounds:=xform*geo.get_aabb()
		measured[part]=measured[part].merge(bounds) if measured.has(part) else bounds
		points.append_array(xform*geo.mesh.get_faces())
	if strict and (not textured or part.get_meta("placeholder_pending") or part.get_meta("resolved_path")!=part.get_meta("mesh_path")):
		return PackedVector3Array()
	triangles+=points.size()/3
	return points


func check(part: StaticBody3D) -> bool:
	var key := String(part.name)
	var vertices := mesh_points(part)
	if vertices.is_empty():
		printerr("Missing mesh or texture: ",key)
		return false
	var dims: Array=part.get_meta("fallback_greybox").size
	var size := Vector3(dims[0],dims[1],dims[2])
	var local := AABB(vertices[0],Vector3.ZERO)
	for v in vertices:
		local=local.expand(v)
	var envelope: AABB=measured[part]
	var anchor:=envelope.get_center()
	anchor.y=envelope.position.y
	var error:=(envelope.size/size-Vector3.ONE).abs()
	if absf(local.position.y)>.001 or error[error.max_axis_index()]>.10001 or anchor.abs()[anchor.abs().max_axis_index()]>.02001:
		printerr("Bounds mismatch ",key," ",local," vs ",size)
		return false
	var top_level := STACK.has(key)
	# The original sleeping bag has a corner seam 15.74 mm below its
	# cloth underside. Seat the broad underside rather than one vertex.
	var bedding := key=="lookout_operator_bed"
	var underside := .01574 if bedding else .0
	var shape := BoxShape3D.new()
	shape.size=size-Vector3(.005,.035 if bedding else .03,.005)
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=shape
	q.exclude=[part.get_rid()]
	q.transform=Transform3D(part.global_basis,part.global_position+Vector3.UP*size.y*.5)
	for hit in actor.get_world_3d().direct_space_state.intersect_shape(q):
		if hit.collider!=null:
			printerr("Overlap ",key," ",hit.collider)
			return false
	if key in STACK.values():
		var top := PackedVector3Array()
		for i in range(0,vertices.size(),3):
			if minf(vertices[i].y,minf(vertices[i+1].y,vertices[i+2].y))>local.end.y-.001:
				for j in 3:
					top.append(part.global_transform*vertices[i+j])
		supports[key]=top
	var d:=INF
	var footprint_error:=0.
	for x in [-.44,0.,.44]:
		for z in [-.44,0.,.44]:
			var p:=part.global_transform*Vector3(size.x*x,underside,size.z*z)
			var at: Vector3=p-world.position
			for lane in world.roads:
				var near=lane.curve.get_closest_point(Vector3(at.x,0,at.z))
				d=minf(d,Vector2(near.x-at.x,near.z-at.z).length()-lane.half)
			if not top_level:
				var hit=game.ray(p+Vector3.UP*.07,p-Vector3.UP*.08,[part.get_rid()])
				if hit.get("collider")!=sector.get_node("chalk_ledge_04"):
					printerr("No ground under ",key," ",p)
					return false
				footprint_error=maxf(footprint_error,absf(p.y-hit.position.y))
	min_road=minf(min_road,d)
	if d<4.0 or footprint_error>.001:
		printerr("Bad footprint ",key," error ",footprint_error," road ",d)
		return false
	var distinct:={}
	for v in vertices:
		if absf(v.y-underside)<.0005:
			distinct[v]=true
	var gap:=0.
	var quadrants:={}
	for v in distinct:
		var p: Vector3=part.global_transform*v
		var above:=p+Vector3.UP*.07
		var below:=p-Vector3.UP*.08
		var hit=game.ray(above,below,[part.get_rid()])
		if not hit:
			printerr("Unsupported ",key," ",p)
			return false
		gap=maxf(gap,absf(hit.position.y-p.y))
		if top_level:
			if hit.collider.name!=STACK[key]:
				printerr("Wrong support ",key," ",hit.collider)
				return false
			var found:=false
			var top: PackedVector3Array=supports[STACK[key]]
			for i in range(0,top.size(),3):
				var contact=Geometry3D.segment_intersects_triangle(above,below,top[i],top[i+1],top[i+2])
				if contact!=null and absf(p.y-contact.y)<.001:
					found=true
					break
			if not found:
				printerr("Top mesh missed ",key," at ",v)
				return false
		elif hit.collider!=sector.get_node("chalk_ledge_04"):
			printerr("Foreign ground ",key)
			return false
		quadrants[Vector2i(signf(v.x),signf(v.z))]=true
		contact_count+=1
	max_gap=maxf(max_gap,gap)
	print("Checked ",key," at ",part.global_position," bottom ",distinct.size()," gap ",gap," footprint ",footprint_error," road ",d)
	if bedding:print("Padded seam inset m ",underside," quadrants ",quadrants.size())
	return gap<.001 and not distinct.is_empty() and (not bedding or quadrants.size()==4)


func go(points: Array) -> bool:
	for p in points:
		var v:=spot(p[0],p[1])
		if not await walk(Vector2(v.x,v.z),null,true) or game.hp<=0:
			return false
	return true


func salvage(id: String,item: String) -> bool:
	var part=sector.get_node_or_null(id)
	if not part:
		return false
	var n: int=game.bag.count(item)
	actor.camera.look_at(part.global_position+Vector3.UP*(.065 if id==RADIO else .14))
	print("Focused ",game.focus()," on ",game.aim(3.5))
	var ok:bool=game.focus()=="Salvage "+item and game.interact() and game.bag.count(item)==n+1
	actor.camera.rotation=Vector3.ZERO
	return ok


func cross_nest() -> bool:
	# Let the existing Deathclaw close from the bend, then use the equipped
	# weapon and ordinary inventory. Never suppress AI or modify combat state.
	var shots:=0
	for tick in 900:
		await physics_frame
		var closest=null
		var range_m:=INF
		for enemy in world.encounters.threats.get(SITE,[]):
			if is_instance_valid(enemy) and game.targets.has(enemy):
				var distance:float=actor.position.distance_to(enemy.position)
				if distance<range_m:
					range_m=distance
					closest=enemy
		if closest==null:
			print("Cleared active nest in ",shots," shots, hp ",game.hp)
			actor.camera.rotation=Vector3.ZERO
			return shots>0 and game.hp>0
		if range_m<26:
			actor.camera.look_at(closest.global_position+Vector3.UP*1.14)
			if game.rounds<=0:
				game.reload_weapon()
			elif game.aim(27.)==closest and game.shoot():
				shots+=1
	return false


func route() -> bool:
	actor.position=spot(0,25)+Vector3.UP*.9
	actor.move(Vector2.ZERO)
	actor.velocity=Vector3.ZERO
	if not await settle():
		return false
	print("Start ",actor.global_position," base ",spot(0,0))
	var count:=0
	var valid:=true
	for part in sector.get_children():
		if String(part.name).begins_with("lookout_") and not STACK.has(String(part.name)):
			valid=check(part) and valid
			count+=1
	for id in STACK:
		valid=check(sector.get_node(id)) and valid
		count+=1
	print("Geometry ",count," placements ",triangles," triangles ",contact_count," contacts max gap m ",max_gap," min road m ",min_road)
	var camera:Node3D=sector.get_node(CAMERA)
	var lens:=camera.global_transform*Vector3(-.077,.127,.201)
	var crate:Node3D=sector.get_node(CRATE)
	var sight=game.ray(lens,crate.global_position+Vector3.UP*.49,[camera.get_rid()])
	print("Field camera sees ",sight.get("collider")," at ",sight.get("position"))
	print("Camera axis bearing error degrees ",rad_to_deg((Vector3(1,0,1)*(crate.global_position-lens)).angle_to(camera.global_basis.z)))
	if not valid or count!=8 or sight.get("collider")!=crate:
		return false
	for i in 180:
		if world.encounters.threats.get(SITE,[]).size()==1:
			break
		await physics_frame
	if world.encounters.threats.get(SITE,[]).size()!=1:
		printerr("Live nest did not publish")
		return false
	if not await cross_nest():
		return false
	if not await go([[-7.8,25.8],[-12,26.3],[-22.5,25.5],[-26.5,23.6],[-26.5,15],[-26.5,-15.95],[-28,-17.5],[-32,-18.6],[-33.91,-19.93]]):
		return false
	if not salvage(WATER,"water"):
		return false
	if not await go([[-35.38,-19.21],[-36.37,-18.2],[-36.6,-17.64]]):
		return false
	if not salvage(RADIO,"circuitry"):
		return false
	if not await go([[-36.43,-18.46],[-35.25,-19.43],[-34.25,-20.63],[-34.31,-24.64],[-50,-26],[-65,-26],[-81,-26],[-62,-26],[-55,-26],[-55,-38],[-55,-26],[-49,-26],[-49,-16],[-49,-26],[-27,-26],[-23,-26],[16.5,-26],[16.5,-17],[16.5,-13],[16.5,20],[16.5,25],[0,25]]):
		return false
	var delta:Dictionary=game.saves.deltas.changes()
	print("Delta ",delta)
	if delta.get(SITE,{}).get("paluxy_apex",{}).get("kind")!="killed":
		return false
	for key in [WATER,RADIO]:
		if delta.get(SITE,{}).get(SITE+"_"+key,{}).get("kind")!="looted":
			return false
	var state:=JSON.stringify(game.saves.snapshot(),"",true,true)
	if not game.saves.restore(state) or not await settle() or game.saves.deltas.changes()!=delta:
		return false
	return not world.encounters.threats.has(SITE) and not sector.has_node(RADIO) and not sector.has_node(WATER) and sector.has_node(CAMERA)


func run() -> void:
	if OS.has_environment("BRAZOS_TRACE"):
		trace=FileAccess.open(OS.get_environment("BRAZOS_TRACE"),FileAccess.WRITE)
		trace.store_line("physics_tick,mode,x,y,z")
	var zone=load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 15:
		await physics_frame
	game=zone.get_node("Game")
	actor=game.player
	world=game.corridor
	for child in actor.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode=Node.PROCESS_MODE_DISABLED
	var ok:=await route()
	print("PASS Paluxy live nest, salvage, return and restream" if ok else "FAIL Paluxy"," ticks ",steps," hp ",game.hp," at ",actor.position)
	quit(0 if ok else 1)
