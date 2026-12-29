extends "res://tests/brazos_cutout.gd"

# Walk from Night Mail through the repair bench, merchant and breaker yard.
var strict := OS.get_environment("NORTH_MODELS")=="1"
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
	var mail=preload("res://beta/dispatch.gd").new()
	root.add_child(mail)
	mail.add_child(mail.chime)
	root.add_child(mail.ledger)
	mail.ledger.mail=mail
	mail.setup(game)
	var id="stockyards"
	actor.position=world.sectors.location(id,[-5,.9,43])
	actor.move(Vector2.ZERO)
	actor.velocity=Vector3.ZERO
	world.refresh(actor.position)
	for i in 6400:
		await physics_frame
		if i>90 and world.sectors.loaded.has(id) and not world.sectors.busy() and actor.is_on_floor():
			break
	if not world.sectors.loaded.has(id) or world.sectors.busy() or not actor.is_on_floor():
		printerr("Unsettled ",id," at ",actor.position)
		quit(1)
		return
	sector=world.sectors.loaded[id]
	anchor=sector
	for body in sector.get_children():
		if str(body.name).begins_with("brass_"):
			check_body(body)
			var d=1e6
			var size=body.get_meta("fallback_greybox").size
			for x in [-.5,.5]:
				for z in [-.5,.5]:
					var point=body.global_position+body.global_basis*Vector3(x*size[0],0,z*size[2])-world.position
					for road in world.roads:
						var near=road.curve.get_closest_point(Vector3(point.x,0,point.z))
						d=minf(d,Vector2(point.x-near.x,point.z-near.z).length()-road.half)
			print("Road edge clearance ",body.name," ",d)
			if d<2.:good=false
	if checked.size()!=16:
		good=false
	var route=[[-5,32],[-2,27],[-4.25,27],[-4.25,22],[0,14],[6,8],[9,3],[13.9,-2.8,"receiver"],[13.9,-4.7],[18,-4.3],[23.9,-4.4],[24.5,3.3],[14.2,4.5],[22.64,7.53],[22.62,13.11],[21.19,14.62,"tire_iron"],[20.55,18.39],[20.66,20.22],[15.76,20.21],[10.22,19.64],[10.2,11.6],[5.43,9.5],[4,12],[-1,17],[-5,21],[-5,36]]
	for point in route:
		var at: Vector3=anchor.to_global(Vector3(point[0],0,point[1]))
		if not await walk(Vector2(at.x,at.z),null,true):
			printerr("Blocked ",id," ",point," at ",actor.position)
			good=false
			break
		if point[1]==27:
			var box=mail.boxes[id]
			actor.camera.look_at(box.global_position+Vector3.UP*.68)
			print("Night mail accessible ",mail.available()==box)
			if mail.available()!=box:good=false
			actor.camera.rotation=Vector3.ZERO
		if point[0]==14.2:
			var victor=sector.get_node("harkins_13")
			actor.camera.look_at(victor.global_position+Vector3.UP*1.23)
			print("Merchant focus ",game.focus())
			if game.aim(3.5)!=victor:good=false
			actor.camera.rotation=Vector3.ZERO
		if point.size()==3 and not collect("brass_"+point[2]):
			good=false
	var expected: Dictionary=game.saves.deltas.changes()
	var state:=JSON.stringify(game.saves.snapshot(),"",true,true)
	if not game.saves.restore(state) or game.saves.deltas.changes()!=expected:
		printerr("Save round trip failed")
		good=false
	else:
		print("Restored ",rewards)
	print("Stockyard result ",good," ticks ",steps," bodies ",checked.size())
	quit(0 if good else 1)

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
	var surfaces:=0
	var textured:=0
	if strict:
		if body.get_meta("placeholder_pending") or body.get_meta("resolved_path")!=body.get_meta("mesh_path"):
			printerr("Unresolved ",key)
			good=false
		for mesh in art.find_children("*","MeshInstance3D",true,false):
			triangles+=mesh.mesh.get_faces().size()/3
			for i in mesh.mesh.get_surface_count():
				surfaces+=1
				var mat=mesh.get_active_material(i)
				if mat is BaseMaterial3D and mat.albedo_texture:
					mapped=true
					if mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV]!=null:
						textured+=1
					for tex in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture]:
						if tex and maxi(tex.get_width(),tex.get_height())>2048:
							printerr("Texture limit ",key)
							good=false
		if key in ["brass_truck","brass_return","brass_fuel"]:
			print("UV + albedo ",key," ",textured," of ",surfaces)
			if textured!=surfaces or (key=="brass_truck" and textured!=4):good=false
		if not mapped or triangles==0:
			printerr("Missing textured mesh ",key)
			good=false
	var state=actor.get_world_3d().direct_space_state
	var box:=BoxShape3D.new()
	box.size=size-Vector3(.01,.03,.01)
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=box
	q.exclude=[body.get_rid()]
	q.transform=Transform3D(body.global_basis,level+Vector3.UP*size.y*.5)
	for hit in state.intersect_shape(q):
		printerr("Overlap ",key," ",hit.collider)
		good=false
	if key=="brass_sign":
		for u in [-.42,0.,.42]:
			for v in [.07,.5,.93]:
				var pt: Vector3=level+body.global_basis*Vector3(size.x*u,size.y*v,-size.z*.5)
				var hit=game.ray(pt+body.global_basis.z*.065,pt-body.global_basis.z*.08,[body.get_rid()])
				if not hit or hit.collider.name!="harkins_shop_09" or hit.position.distance_to(pt)>.01:
					printerr("Unbacked sign ",pt)
					good=false
		return
	var max_gap:=0.
	for u in [-.44,0.,.44]:
		for v in [-.44,0.,.44]:
			var pt: Vector3=level+body.global_basis*Vector3(size.x*u,0,size.z*v)
			var hit=game.ray(pt+Vector3.UP*.05,pt-Vector3.UP*.12,[body.get_rid()])
			max_gap=maxf(max_gap,absf(hit.position.y-pt.y) if hit else 1.)
	if max_gap>.025:
		printerr("Gap ",key," ",max_gap)
		good=false
	print("Checked ",key," at ",level," gap ",max_gap," triangles ",triangles)
