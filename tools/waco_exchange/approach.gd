extends "records.gd"

# The records transfer stopped beside the vault ramp. Walk the side aisle and
# return past the bike without moving the curb, the original door or the loot.
const PARTS := {
	"bike":["LS-EA82C9F67B","18251532246"],
	"barricade":["LS-C6550D30F0","9528430690"], "drawer":["LS-325DA9C28D","10492677716"],
	"returns":["LS-C46CC1B681","10492677716"], "slips":["LS-CFB45F6E79","10492677716"],
	"carton":["LS-9A32BBCAED","10492677716"]
}
var return_top:=PackedVector3Array()
var road_clearance:=INF
var max_texture:=0
var wheel_gap:=0.
var panels:={}


func body(key:String) -> StaticBody3D:
	return sector.get_node_or_null("approach_"+key) as StaticBody3D


func mounted(key:String) -> bool:
	var part:=body(key)
	var code:String=PARTS[key][0]
	var path:="res://assets/archive/"+code+".glb"
	if not part or part.get_meta("instance_id","")!="dealey_approach_"+key or part.has_meta("resource_id"):
		return false
	if part.get_meta("placeholder_pending",true) or part.get_meta("resolved_path","")!=path or part.get_meta("mesh_path","")!=path:
		return false
	return part.scale==Vector3.ONE and part.get_meta("ls_tag","")==code and part.get_meta("provider_id","")=="roblox:"+PARTS[key][1]


func geometry(part:StaticBody3D) -> PackedVector3Array:
	var vertices:=PackedVector3Array()
	for geo:MeshInstance3D in part.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false):
		if not geo.is_visible_in_tree() or not geo.mesh or geo.visibility_range_end<=0:
			return PackedVector3Array()
		for i in geo.mesh.get_surface_count():
			var mat:=geo.get_active_material(i) as BaseMaterial3D
			if not mat or not mat.albedo_texture or geo.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV]==null:
				return PackedVector3Array()
			if part==body("bike") and (not mat.normal_enabled or not mat.normal_texture):
				return PackedVector3Array()
			for slot in BaseMaterial3D.TEXTURE_MAX:
				var tex:=mat.get_texture(slot)
				if tex:max_texture=maxi(max_texture,maxi(tex.get_width(),tex.get_height()))
		var xf:=part.global_transform.affine_inverse()*geo.global_transform
		vertices.append_array(xf*geo.mesh.get_faces())
	return vertices


func fits(part:StaticBody3D,size:Vector3,paper:bool) -> bool:
	var shapes:=part.find_children("*","CollisionShape3D",true,false)
	if shapes.size()!=(0 if paper else 1):
		return false
	if not paper:
		var shape:=shapes[0] as CollisionShape3D
		if shape.disabled or not shape.shape is BoxShape3D or (part.collision_layer&1)==0:
			return false
		if not shape.shape.size.is_equal_approx(size) or not shape.transform.is_equal_approx(Transform3D(Basis.IDENTITY,Vector3.UP*size.y*.5)):
			return false
	var q:=PhysicsShapeQueryParameters3D.new()
	var box:=BoxShape3D.new()
	box.size=size-Vector3.ONE*.001
	q.shape=box
	q.transform=Transform3D(part.global_basis,part.global_position+Vector3.UP*size.y*.5)
	q.exclude=[part.get_rid()]
	for hit in part.get_world_3d().direct_space_state.intersect_shape(q):
		# Grade contact is measured separately, including both tire patches.
		if paper or hit.collider!=world.terrain:
			printerr("Overlap ",part," and ",hit.collider)
			return false
	return true


func paper_gap(p:Vector3) -> float:
	for i in range(0,return_top.size(),3):
		var hit=Geometry3D.segment_intersects_triangle(p+Vector3.UP*.01,p-Vector3.UP*.01,return_top[i],return_top[i+1],return_top[i+2])
		if hit!=null:return absf(hit.y-p.y)
	return INF


func seated(key:String,part:StaticBody3D,size:Vector3,vertices:PackedVector3Array) -> bool:
	var paper:=key=="slips"
	var bike:=key=="bike"
	var lowest:={}
	var patches:={}
	var samples:={}
	for v in vertices:
		var group=signf(v.x) if bike and absf(v.x)>.35 else 0.
		lowest[group]=minf(lowest.get(group,INF),v.y)
	for v in vertices:
		var group=signf(v.x) if bike and absf(v.x)>.35 else 0.
		if v.y<=lowest[group]+.0015:
			patches[group]=true
			samples[v]=true
	if samples.is_empty() or (bike and patches.size()!=3):
		return false
	# Full collision footprint, as well as the actual lowest imported vertices.
	for i in 5:
		for j in 5:
			var local:=Vector3((i*.25-.5)*size.x,0,(j*.25-.5)*size.z)
			var at:Vector3=part.to_global(local)-world.position
			if (i==0 or i==4) and (j==0 or j==4):
				for road in world.roads:
					var near:Vector3=road.curve.get_closest_point(Vector3(at.x,0,at.z))
					road_clearance=minf(road_clearance,Vector2(at.x-near.x,at.z-near.z).length()-road.half)
			if not samples.has(local):samples[local]=false
	var expected=body("returns") if paper else world.terrain
	var gap:=0.
	for v in samples:
		var p:=part.to_global(v)
		var hit=game.ray(p+Vector3.UP*.08,p-Vector3.UP*.08,[part.get_rid()])
		if hit.get("collider")!=expected:
			printerr("Missing support ",key," at ",p," hit ",hit.get("collider"))
			return false
		var delta:=absf(hit.position.y-p.y)
		if paper:delta=maxf(delta,paper_gap(p))
		if bike and samples[v] and absf(v.x)>.35:wheel_gap=maxf(wheel_gap,delta)
		if not paper:
			# Jolt and the authored grade can split this rim on different diagonals.
			# A good fit has to pass both surfaces.
			var local:Vector3=p-world.position
			delta=maxf(delta,absf(p.y-world.relief.grade(local.x,local.z)))
		gap=maxf(gap,delta)
		contacts+=1
	max_gap=maxf(max_gap,gap)
	print("Support ",key," samples ",samples.size()," gap ",gap," m")
	return gap<=(.002 if paper else .025)


func inspect(key:String) -> bool:
	if not mounted(key):return false
	var part:=body(key)
	var dims:Array=part.get_meta("fallback_greybox").size
	var size:=Vector3(dims[0],dims[1],dims[2])
	var vertices:=geometry(part)
	if vertices.is_empty() or not fits(part,size,key=="slips"):return false
	panels[part]=vertices
	triangles+=vertices.size()/3
	var bounds:=AABB(vertices[0],Vector3.ZERO)
	for v in vertices:bounds=bounds.expand(v)
	if bounds.size.distance_to(size)>.002 or bounds.position.distance_to(Vector3(-size.x*.5,0,-size.z*.5))>.001:
		return false
	if key=="returns":
		for i in range(0,vertices.size(),3):
			if minf(vertices[i].y,minf(vertices[i+1].y,vertices[i+2].y))>bounds.end.y-.001:
				for j in 3:return_top.append(part.to_global(vertices[i+j]))
	return seated(key,part,size,vertices)


func alignment() -> bool:
	# The front wheel points back toward the exit. Drawer pulls face the aisle.
	if body("bike").global_basis.x.dot(Vector3(-.875,0,.485))<.99:return false
	if body("barricade").global_basis.z.dot(Vector3.BACK)<.9:return false
	for key in ["drawer","returns"]:
		var to_aisle:=body(key).global_position.direction_to(spot(78.21,-56.1))
		if -body(key).global_basis.z.dot(to_aisle)<.8:return false
	return true


# A ray to a collision box can pass through the empty space above a tire.
# Also require clear sight to a front-facing triangle of the imported mesh.
func exposed(part:StaticBody3D,origin:Vector3,height:float) -> bool:
	var faces:PackedVector3Array=panels[part]
	var local:=part.to_local(origin)
	var best:=INF
	var target:=Vector3.ZERO
	for i in range(0,faces.size(),3):
		var a:=faces[i]
		var b:=faces[i+1]
		var c:=faces[i+2]
		if (c-a).cross(b-a).dot(local-a)<=0:continue
		var center:=(a+b+c)/3.
		var distance:=center.distance_squared_to(Vector3.UP*height)
		if distance<best:
			target=center
			best=distance
	if not is_finite(best):return false
	var hit=game.ray(origin,part.to_global(target),[game.player.get_rid(),part.get_rid()])
	if not hit.is_empty():printerr("Hidden mesh ",part," behind ",hit.collider)
	return hit.is_empty()


func sight(part:StaticBody3D,height:float,near:=false) -> bool:
	var eye:Camera3D=game.player.camera
	var target:=part.global_position+Vector3.UP*height
	eye.look_at(target)
	var hit=game.ray(eye.global_position,target,[game.player.get_rid()])
	var ok:bool=hit.get("collider")==part and (not near or game.aim(3.5)==part)
	eye.rotation=Vector3.ZERO
	if not ok:printerr("Sightline from ",eye.global_position," to ",part," hit ",hit.get("collider"))
	return ok and (not panels.has(part) or exposed(part,eye.global_position,height))


func route() -> bool:
	var player=game.player
	player.position=spot(90,-1)+Vector3.UP*.9
	player.move(Vector2.ZERO)
	player.velocity=Vector3.ZERO
	if not await stream():return false
	var mail
	for child in root.get_children():
		if child.get_script()==preload("res://beta/dispatch.gd"):mail=child
	if not mail or not await through([[90,-5],[92,-9.55]]):return false
	# The shared records fixture does not read the mail. Bind its live ledger here.
	mail.ledger.mail=mail
	var box=mail.boxes.get("dealey")
	if not box:return false
	var caps:int=game.bag.count("caps")
	player.camera.look_at(box.global_position+Vector3.UP*.68)
	if mail.available()!=box or not mail.read_mail() or not mail.mail_open:return false
	mail.close_mail()
	player.camera.rotation=Vector3.ZERO
	if not mail.recovered("dealey") or game.bag.count("caps")!=caps+10:return false
	if not await through([[90,-5],[78,-5],[78,-38],[74.5,-39],[74.5,-44]]):return false
	for key in PARTS:
		if not inspect(key):
			printerr("Approach check ",key)
			return false
	print("Dealey transfer ",PARTS.size()," placements ",triangles," triangles ",max_texture," px ",contacts," supports max ",max_gap," m tires ",wheel_gap," m road margin ",road_clearance," m")
	if road_clearance<4. or max_texture>2048 or not alignment():return false
	var door:=sector.get_node("corporate_vault_18") as StaticBody3D
	if not sight(door,1.7) or not sight(body("bike"),1.10):return false
	if not await through([[76.72,-48.1]]):return false
	if not sight(body("barricade"),1.0) or not sight(body("bike"),1.0):return false
	if not await through([[77.05,-50.9],[77.03,-52.1]]):return false
	if not sight(body("bike"),.78,true) or not sight(body("drawer"),1.42):return false
	if not await through([[77.02,-54.12],[77.5,-55.49],[78.21,-56.1]]):return false
	if not sight(body("returns"),.59,true) or not sight(body("drawer"),1.13,true) or not sight(body("carton"),.21,true):return false
	if not exposed(body("slips"),player.camera.global_position,.004):return false
	if not await through([[79.6,-55.93],[80.42,-56.19],[81.71,-55.85],[81.8,-53.81],[80.8,-52.11]]):
		return false
	if not sight(body("barricade"),1.01,true):return false
	if not await through([[79.64,-50.33],[77.12,-48.85],[74.5,-47.16],[74.5,-56.1]]):return false
	player.camera.look_at(door.global_position+Vector3.UP*1.20)
	if game.focus()!="Open vault" or not game.interact():return false
	player.camera.rotation=Vector3.ZERO
	await physics_frame
	if not await through([[74.5,-60],[71,-69]]):return false
	for key in ["phone","typewriter"]:
		var reward=sector.get_node("payroll_"+key)
		var item:String=LOOT[key]
		var before:int=game.bag.count(item)
		if not await walk(Vector2(reward.global_position.x,spot(69,-74).z),null,true):return false
		player.camera.look_at(reward.global_position+Vector3.UP*.1)
		if game.focus()!="Salvage "+item or not game.interact() or game.bag.count(item)!=before+1:return false
		player.camera.rotation=Vector3.ZERO
		await physics_frame
	if not await through([[67.06,-74],[64,-73],[64,-64],[74.5,-61],[74.5,-48],[74.5,-38],[78,-38],[78,-5],[90,-5]]):return false
	var old_sector:=sector.get_instance_id()
	var before_save:Dictionary=game.saves.deltas.changes()
	var rows:Dictionary=before_save.get("dealey",{})
	if rows.get("dealey_corporate_vault_18",{}).get("kind")!="opened":return false
	for token in ["night_mail","dealey_payroll_phone","dealey_payroll_typewriter"]:
		if rows.get(token,{}).get("kind")!="looted":return false
	panels.clear()
	if not game.saves.restore(JSON.stringify(game.saves.snapshot(),"",true,true)) or not await stream():return false
	if old_sector==sector.get_instance_id() or game.bag.count("caps")!=caps+10:return false
	if before_save!=game.saves.deltas.changes() or sector.has_node("corporate_vault_18") or not mail.recovered("dealey"):return false
	for key in LOOT:
		if sector.has_node("payroll_"+key):return false
	for key in PARTS:
		if not mounted(key):return false
	print("PASS Night Mail, transfer yard, vault ramp and saved receipts")
	return true
