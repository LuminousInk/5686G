extends "res://tests/brazos_cutout.gd"
var good=true
var vehicle_hits=[]
var zone_id="nukees"
var world
var sector
var player
var count=0
var expected=0
var total=0
var selected={}
var min_highway=1e6
var grounded=0
var max_gap=0.
var min_gap=0.
var overlaps=0
var misroots=0
var max_dimension_error=0.
var plateau=0
var meshes={}
var mats={}
var shapes={}
var file
var max_foot=0.
var min_foot=0.
var road_clear=1e6
func run():
	var zone=load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 15:await physics_frame
	game=zone.get_node("Game")
	player=game.player
	for child in player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	world=game.corridor
	var output := OS.get_environment("BRAZOS_TRACE")
	if output.is_empty():
		output="user://islands.csv"
	trace = FileAccess.open(output,FileAccess.WRITE)
	trace.store_line("physics_tick,mode,x,y,z")
	file = FileAccess.open(output+".fit.csv",FileAccess.WRITE)
	file.store_line("id,x,z,grade_y,overlaps,min_box,max_box,min_foot,max_foot")
	var current:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://../content/zones/nukees.json"))
	for row in current.objects:
		if row.get("ls_tag","")=="LS-5921009A8D":
			selected[row.id]=true
	expected=selected.size()
	if expected!=120:good=false
	player.position=world.sectors.location(zone_id,[-18,.9,15.3])
	player.move(Vector2.ZERO)
	player.velocity=Vector3.ZERO
	world.refresh(player.position)
	for i in 6400:
		await physics_frame
		if i>80 and world.sectors.loaded.has(zone_id) and not world.sectors.busy() and player.is_on_floor():
			print("Ready ",zone_id," at tick ",i)
			break
	if not world.sectors.loaded.has(zone_id) or world.sectors.busy() or not player.is_on_floor():
		printerr("Not loaded")
		quit(1)
		return
	sector=world.sectors.loaded[zone_id]
	for item in sector.get_children():
		if item.get_meta("asset_tag","")=="prop.fuel_pump_row":
			total+=1
			if selected.has(str(item.name)):
				check(item)
				file.flush()
			elif not item.get_meta("placeholder_pending") or item.get_meta("ls_tag")!="LS-0FEAD66547":
				printerr("Wrong untouched slot ",item.name)
				good=false
	file.flush()
	print("Bodies ",count," mesh resources ",meshes.size()," material resources ",mats.size()," shapes ",shapes.size()," max size error ",max_dimension_error," min road clearance ",road_clear)
	print("Overlaps ",overlaps," root offsets ",misroots," box gap [",min_gap,", ",max_gap,"] base vertices gap [",min_foot,", ",max_foot,"] <= 25mm ",plateau)
	print("Total pumps ",total," expected real ",expected," physics-grounded ",grounded," highway distance ",min_highway)
	if total!=120 or road_clear<2. or overlaps or count!=expected or misroots or max_dimension_error>.001 or mats.size()!=1 or meshes.size()!=1 or shapes.size()!=1: good=false
	var part=sector.get_node("rubber")
	var old=game.bag.count("rubber")
	player.camera.look_at(part.global_position+Vector3.UP*.1)
	print("Travel plaza interaction ",game.focus())
	if not game.interact() or game.bag.count("rubber")!=old+1 or game.saves.deltas.changes().get(zone_id,{}).get("nukees_rubber",{}).get("kind","")!="looted":
		printerr("Rubber salvage failed")
		good=false
	player.camera.rotation=Vector3.ZERO
	check_bike(sector.get_node("bike_129"))
	for pt in [[-5,14],[30,14],[42,12],[45.5,12],[45.5,6],[52.5,6],[52.5,-2],[56,0],[59.5,-2],[59.5,-10],[66.5,-10],[66.5,-26],[38,-26],[36,-28],[36,-32],[36,-34.5],[33,-34.5],[30.6,-34.5],[30.6,-29.9],[33,-29.9],[36,-29.9],[36,-45],[31.5,-45],[26.5,-45],[13.5,-45],[13.5,-36],[15,-29],[25,-27]]:
		var at=world.sectors.location(zone_id,[pt[0],0,pt[1]])
		if not await walk(Vector2(at.x,at.z),null,true):
			printerr("Walk stopped ",pt)
			good=false
			break
		if pt in [[36,-32],[33,-34.5],[33,-29.9]]:
			var bike=sector.get_node("bike_129")
			player.camera.look_at(bike.global_position+Vector3.UP*.7)
			print("Motorcycle aim ",pt," ",game.aim(3.5)==bike," focus '",game.focus(),"'")
			if game.aim(3.5)!=bike or game.focus()!="":good=false
			player.camera.rotation=Vector3.ZERO
		if pt[0]==56:
			var pump=sector.get_node("fuel_pump_row_27")
			player.camera.look_at(pump.global_position+Vector3.UP*1.1)
			print("Pump aim ",game.aim(3.5)==pump," focus '",game.focus(),"'")
			if game.aim(3.5)!=pump or game.focus()!="" or pump.has_meta("resource_id"):good=false
			player.camera.rotation=Vector3.ZERO
	if not await drive_lane():
		printerr("Drive failed")
		good=false
	var before=game.saves.deltas.changes()
	var snap=JSON.stringify(game.saves.snapshot(),"",true,true)
	var restore=game.saves.restore(snap) and game.saves.deltas.changes()==before and game.bag.count("rubber")==old+1
	print("Save round trip ",restore)
	if not restore:good=false
	print("Geometry and route QA ",good," ground QA ",grounded==expected and plateau==expected)
	quit(0 if good and plateau==expected and grounded==expected else (2 if good else 1))

func check(body:StaticBody3D):
	count+=1
	if body.get_meta('placeholder_pending') or body.get_meta("resolved_path")!="res://assets/archive/LS-5921009A8D.glb" or body.get_meta('provider_id')!="roblox:7924004700":
		printerr("Resolution ",body.name)
		good=false
		return
	var art=body.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false)
	var cs=body.find_children("*","CollisionShape3D",true,false)
	if art.size()!=1 or cs.size()!=1:
		good=false
		return
	var vis=art[0]
	var mat=vis.get_active_material(0)
	if mat.albedo_texture==null or vis.mesh.get_surface_count()!=1 or vis.visibility_range_end!=380:
		good=false
	meshes[vis.mesh]=true
	mats[mat]=true
	shapes[cs[0].shape]=true
	var shape=cs[0].shape
	var size:Vector3=shape.size
	var level:Vector3=body.global_position
	var xf:Transform3D=body.global_transform.affine_inverse()*vis.global_transform
	var box:AABB=xf*vis.mesh.get_aabb()
	max_dimension_error=max(max_dimension_error,(size-box.size).length())
	if abs(box.position.y)>.001 or abs(box.get_center().x)>.001 or abs(box.get_center().z)>.001:misroots+=1
	var state=player.get_world_3d().direct_space_state
	var q=PhysicsShapeQueryParameters3D.new()
	var bx=BoxShape3D.new()
	bx.size=size-Vector3(.01,.03,.01)
	q.shape=bx
	q.transform=cs[0].global_transform
	q.exclude=[body.get_rid()]
	var hits=state.intersect_shape(q)
	var blocked=0
	for hit in hits:
		if hit.collider is StaticBody3D:
			blocked+=1
			if overlaps<5:print("Contact ",body.name," ",hit.collider)
	overlaps+=blocked
	var lo=1e6
	var hi=-1e6
	for dx in [-.5,0.,.5]:
		for dz in [-.5,0.,.5]:
			var pt=level+Vector3(dx*size.x,0,dz*size.z)
			var gap=measure(body,pt)
			lo=min(lo,gap)
			hi=max(hi,gap)
			if dx and dz:
				var loc=pt-world.position
				for road in world.roads:
					var near=road.curve.get_closest_point(Vector3(loc.x,0,loc.z))
					var dist=Vector2(loc.x-near.x,loc.z-near.z).length()-road.half
					road_clear=min(road_clear,dist)
					if road==world.roads[0]:min_highway=min(min_highway,dist)
	if lo>=-.025 and hi<=.025:grounded+=1
	max_gap=max(max_gap,hi)
	min_gap=min(min_gap,lo)
	var vlo=1e6
	var vhi=-1e6
	var pts=vis.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var base={}
	for v in pts:
		var local=xf*v
		if local.y>.001:continue
		var vertex=local.snapped(Vector3.ONE*.0001)
		if base.has(vertex):continue
		base[vertex]=true
		var gap=measure(body,level+local)
		vlo=min(vlo,gap)
		vhi=max(vhi,gap)
	if base.is_empty():good=false
	max_foot=max(max_foot,vhi)
	min_foot=min(min_foot,vlo)
	if vhi<=.025 and vlo>=-.025:plateau+=1
	file.store_csv_line([str(body.name),str(body.position.x),str(body.position.z),str(level.y),str(blocked),str(lo),str(hi),str(vlo),str(vhi)])

func measure(body,pt):
	var ray=game.ray(pt+Vector3.UP*.45,pt-Vector3.UP*.45,[body.get_rid()])
	return pt.y-ray.position.y if ray else 1.

func drive_lane():
	var car=game.car
	player.position=car.position+Vector3(1.6,-.52,0)
	if not car.enter_vehicle():return false
	car.position=world.sectors.location(zone_id,[45.5,.68,-53])
	car.rotation=Vector3.ZERO
	car.linear_velocity=Vector3.ZERO
	car.angular_velocity=Vector3.ZERO
	var hp=car.hp
	car.body_entered.connect(func(obstacle):
		if obstacle.get_meta("asset_tag","")=="prop.fuel_pump_row":vehicle_hits.append(obstacle.name))
	var origin=sector.global_position
	var drift=0.
	for tick in 1050:
		await physics_frame
		sample_route("drive",car.position)
		var x=car.position.x-origin.x
		var z=car.position.z-origin.z
		drift=max(drift,abs(x-45.5))
		if z>27:break
		var vec=car.global_basis.inverse()*Vector3(45.5-x,0,7)
		var heading=clamp(atan2(vec.x,vec.z)*2.5,-1.,1.)
		car.drive(Vector2(heading,clamp((10.-car.pace())*.2,-.5,.8)))
	car.drive(Vector2.ZERO,true)
	for tick in 220:
		await physics_frame
		sample_route("brake",car.position)
		if car.linear_velocity.length()<.5:break
	var stop=car.position-origin
	var exited=car.exit_vehicle()
	print("Vehicle drive ",stop.z+53," m, drift ",drift," hp loss ",hp-car.hp," pump contacts ",vehicle_hits," dismount ",exited)
	return stop.z>=27 and drift<1.8 and hp==car.hp and vehicle_hits.is_empty() and exited

# The motorcycle stands on two tire patches, not the corners of its bounding box.
func check_bike(body: StaticBody3D) -> void:
	var vis=body.get_node("VisualRoot")
	if body.get_meta("placeholder_pending") or body.get_meta("resolved_path")!="res://assets/archive/LS-EA82C9F67B.glb":
		good=false
		return
	var shape: CollisionShape3D=body.find_children("*","CollisionShape3D",true,false)[0]
	var q:=PhysicsShapeQueryParameters3D.new()
	q.exclude=[body.get_rid()]
	q.transform=shape.global_transform
	var box:=BoxShape3D.new()
	box.size=shape.shape.size-Vector3(.01,.04,.01)
	q.shape=box
	if not player.get_world_3d().direct_space_state.intersect_shape(q).is_empty():
		printerr("Bike collision overlap")
		good=false
	var contacts=[[],[]]
	for model in vis.find_children("*","MeshInstance3D",true,false):
		for i in model.mesh.get_surface_count():
			var mat=model.get_active_material(i)
			if not mat.albedo_texture or not mat.normal_texture:
				good=false
		var xform:Transform3D=body.global_transform.affine_inverse()*model.global_transform
		for vertex in xform*model.mesh.get_faces():
			if vertex.y<.1:
				contacts[int(vertex.x>0)].append(vertex)
	for tire in contacts:
		if tire.is_empty():
			good=false
			continue
		var low:=INF
		for v in tire:low=minf(low,v.y)
		var gap:=0.
		for v in tire:
			if v.y>low+.001:continue
			var at:Vector3=body.to_global(v)
			var ray=game.ray(at+Vector3.UP*.25,at-Vector3.UP*.25,[body.get_rid()])
			gap=maxf(gap,absf(at.y-ray.position.y) if ray else 1.)
		print("Tire contact gap ",gap)
		if gap>.025:good=false
