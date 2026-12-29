extends "res://tests/brazos_cutout.gd"

const FURNITURE := {
	"recovery":[], "dose":[], "stool":[], "wash":["basin"], "locker":["light","water"]
}
var world
var sector: Node3D
var good := true
var count := 0
var triangles := 0
var max_texture := 0
var checks := 0
var clearance := INF
var max_gap := 0.
var tables := {}

func run() -> void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	for tick in 15:
		await physics_frame
	game=scene.get_node("Game")
	world=game.corridor
	var player=game.player
	for child in player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode=Node.PROCESS_MODE_DISABLED
	if OS.has_environment("BRAZOS_TRACE"):
		trace=FileAccess.open(OS.get_environment("BRAZOS_TRACE"),FileAccess.WRITE)
		trace.store_line("physics_tick,mode,x,y,z")
	player.position=world.sectors.location("stockyards",[-5,1,43])
	player.velocity=Vector3.ZERO
	player.move(Vector2.ZERO)
	if not await stream():
		printerr("Stream failed")
		quit(1)
		return
	for key in FURNITURE:
		var anchor=sector.get_node("clinic_"+key)
		check_part(anchor)
		for prop in FURNITURE[key]:
			check_part(sector.get_node("clinic_"+prop),anchor)
	print("Clinic stats ",count," bodies, ",triangles," triangles, ",checks," supports, ",max_gap," m max gap, ",max_texture," px, ",clearance," m clearance")
	if count!=8 or max_gap>.015 or clearance<12 or max_texture>2048:
		good=false
	# Enter from the arch, visit Mireles, loop around the station and return east to market.
	var route=[[-5,34],[-5,21,"clinic_recovery"],[-14,11,"clinic_recovery"],
		[-17.4,6,"mireles_07"],[-18,3.8],[-20.7,3.9],[-20.7,6,"mireles_07"],[-20.7,8.2],
		[-23.1,8.6],[-25.2,8.66],[-27.52,8.77],[-27.52,11.77],[-27.34,13.99],
		[-25,13.85],[-23.08,12.42,"clinic_recovery"],[-23.08,10.2,"clinic_basin"],
		[-20,10.8],[-5,12],[-5,39]]
	for p in route:
		var spot=sector.to_global(Vector3(p[0],0,p[1]))
		if not await walk(Vector2(spot.x,spot.z),null,true):
			printerr("Blocked ",p)
			good=false
			break
		if p.size()>2:
			var subject=sector.get_node(p[2])
			var target=subject.global_position+Vector3.UP*{"mireles_07":1.29,"clinic_recovery":.69,"clinic_basin":.125}[p[2]]
			player.camera.look_at(target)
			var hit=game.ray(player.camera.global_position,target,[player.get_rid()])
			if hit.get("collider")!=subject:
				printerr("Sightline ",p," hit ",hit.get("collider"))
				good=false
			elif p[2]=="mireles_07" and target.distance_to(player.camera.global_position)<3.4 and game.aim(3.5)!=subject:
				printerr("Actor targeting ",p)
				good=false
			else:
				print("Sightline ",p," ",subject.name)
			player.camera.rotation=Vector3.ZERO
	var old=game.saves.deltas.changes()
	var saved=JSON.stringify(game.saves.snapshot(),"",true,true)
	if not game.saves.restore(saved) or not await stream() or game.saves.deltas.changes()!=old:
		printerr("Restore failed")
		good=false
	for key in FURNITURE:
		for piece in [key]+FURNITURE[key]:
			var part=sector.get_node_or_null("clinic_"+piece)
			if not part or part.get_meta("placeholder_pending",true) or part.get_meta("instance_id")!="stockyards_clinic_"+piece:
				good=false
	print("Stockyards Mireles ",good," steps ",steps)
	quit(0 if good else 1)

func stream() -> bool:
	world.refresh(game.player.position)
	for tick in 6400:
		await physics_frame
		if tick>90 and world.sectors.loaded.has("stockyards") and not world.sectors.busy() and game.player.is_on_floor():
			sector=world.sectors.loaded.stockyards
			return not world.sectors.failed
	return false

func check_part(body: StaticBody3D, table: StaticBody3D = null) -> void:
	if not body or body.get_meta("placeholder_pending",true) or body.get_meta("resolved_path")!=body.get_meta("mesh_path") or body.has_meta("resource_id"):
		printerr("Missing ",body)
		good=false
		return
	count+=1
	var dims=body.get_meta("fallback_greybox").size
	var size=Vector3(dims[0],dims[1],dims[2])
	var meshes=body.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false)
	var vertices=PackedVector3Array()
	for mesh in meshes:
		var xf:Transform3D=body.global_transform.affine_inverse()*mesh.global_transform
		vertices.append_array(xf*mesh.mesh.get_faces())
		for i in mesh.mesh.get_surface_count():
			var mat=mesh.get_active_material(i)
			if not mat is BaseMaterial3D or not mat.albedo_texture or mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV]==null:
				printerr("No map ",body.name)
				good=false
				continue
			for tex in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture]:
				if tex:
					max_texture=maxi(max_texture,maxi(tex.get_width(),tex.get_height()))
	if vertices.is_empty():
		printerr("Empty ",body)
		good=false
		return
	triangles+=vertices.size()/3
	var bounds=AABB(vertices[0],Vector3.ZERO)
	for v in vertices:
		bounds=bounds.expand(v)
	if bounds.size.distance_to(size)>.002 or absf(bounds.position.y)>.001:
		printerr("Bounds ",body.name," ",bounds," expected ",size)
		good=false
	var q=PhysicsShapeQueryParameters3D.new()
	var shape=BoxShape3D.new()
	shape.size=size*.99
	q.shape=shape
	q.exclude=[body.get_rid()]
	q.transform=Transform3D(body.global_basis,body.global_position+Vector3.UP*size.y*.5)
	for contact in body.get_world_3d().direct_space_state.intersect_shape(q):
		printerr("Overlap ",body.name," ",contact.collider)
		good=false
	if not table:
		var top=PackedVector3Array()
		for index in range(0,vertices.size(),3):
			if minf(vertices[index].y,minf(vertices[index+1].y,vertices[index+2].y))>bounds.end.y-.01:
				for j in 3:
					top.append(body.global_transform*vertices[index+j])
		tables[body.name]=top
		var min_road=INF
		for u in [-.5,.5]:
			for v in [-.5,.5]:
				var pt:Vector3=body.global_transform*Vector3(size.x*u,0,size.z*v)-world.position
				for road in world.roads:
					var near:Vector3=road.curve.get_closest_point(Vector3(pt.x,0,pt.z))
					min_road=minf(min_road,Vector2(pt.x-near.x,pt.z-near.z).length()-road.half)
		clearance=minf(clearance,min_road)
		print("Road clearance ",body.name," ",min_road)
	var samples={}
	var feet={}
	for v in vertices:
		if v.y>bounds.position.y+.025:continue
		var k=Vector2(signf(v.x),signf(v.z))
		feet[k]=minf(feet.get(k,INF),v.y)
	for v in vertices:
		var k=Vector2(signf(v.x),signf(v.z))
		if v.y>feet.get(k,-INF)+.0005:continue
		samples[v]=true
	var local_gap:=0.
	var seated:=true
	for p in samples:
		var pt:Vector3=body.global_transform*p
		var a=pt+Vector3.UP*.125
		var b=pt-Vector3.UP*.125
		var hit=game.ray(a,b,[body.get_rid()])
		var gap=absf(hit.position.y-pt.y) if hit else 1.
		local_gap=maxf(local_gap,gap)
		if table and (not hit or hit.collider!=table or gap>.002 or not on_surface(pt,tables[table.name])):
			seated=false
		checks+=1
	max_gap=maxf(max_gap,local_gap)
	if not seated or local_gap>.015:
		printerr("Unseated ",body.name," ",local_gap)
		good=false
	print("Support ",body.name," samples ",samples.size()," gap ",local_gap)

func on_surface(at:Vector3,top:PackedVector3Array)->bool:
	for i in range(0,top.size(),3):
		var p=Geometry3D.segment_intersects_triangle(at+Vector3.UP*.01,at-Vector3.UP*.01,top[i],top[i+1],top[i+2])
		if p!=null and absf(p.y-at.y)<.002:return true
	return false
