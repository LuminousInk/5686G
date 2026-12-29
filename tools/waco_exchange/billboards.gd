extends "plaza.gd"

const FACES := {
	"motor_ad_freight":["travel_store_125","LS-207B061ED6",-26.],
	"motor_ad_race":["thunderdome_126","LS-4224B02EB4",19.]
}

func inspect(id:String) -> bool:
	var row=FACES[id]
	var wall=plaza.get_node(row[0])
	var body=plaza.get_node(id)
	if absf(body.global_position.z-point(0,row[2]).z)>.002:
		printerr("Panel no longer aligned with the approach ",id)
		return false
	if body.get_meta("placeholder_pending",true) or body.get_meta("provider_id","")!="roblox:8596329272":
		return false
	if body.get_meta("resolved_path")!="res://assets/archive/"+row[1]+".glb":
		return false
	var shapes=body.find_children("*","CollisionShape3D",true,false)
	var parts=body.get_node("VisualRoot").find_children("*","MeshInstance3D",true,false)
	if shapes.size()!=1 or parts.size()!=1:
		return false
	var model=parts[0]
	var material=model.get_active_material(0)
	var tex=material.albedo_texture
	if not tex or tex.get_size()!=Vector2(512,256) or model.visibility_range_end!=380:
		return false
	var size:Vector3=shapes[0].shape.size
	var tx:Transform3D=body.global_transform.affine_inverse()*model.global_transform
	var vertices:PackedVector3Array=tx*model.mesh.get_faces()
	if vertices.size()!=645 or body.global_basis.z.dot(Vector3.RIGHT)<.999:
		return false
	var bounds=AABB(vertices[0],Vector3.ZERO)
	for v in vertices:
		bounds=bounds.expand(v)
	if not bounds.size.is_equal_approx(size) and bounds.size.distance_to(size)>.001:
		return false
	if bounds.position.distance_to(Vector3(-size.x*.5,0,-size.z*.5))>.001:
		return false
	var wall_shape=wall.find_children("*","CollisionShape3D",true,false)[0]
	var height:float=body.global_position.y-wall.global_position.y
	if height<2.5 or height+size.y>wall_shape.shape.size.y:
		return false
	var q=PhysicsShapeQueryParameters3D.new()
	var box=BoxShape3D.new()
	box.size=size-Vector3.ONE*.001
	q.shape=box
	q.transform=shapes[0].global_transform
	q.exclude=[body.get_rid()]
	if not player.get_world_3d().direct_space_state.intersect_shape(q).is_empty():
		return false
	# Bowed metal touches along an edge. Check real vertices independently
	# from the wall coverage behind the entire collision footprint.
	var backing:Transform3D=wall_shape.global_transform.affine_inverse()*body.global_transform
	var edge:Dictionary={}
	var nearest:=INF
	for vertex in vertices:
		var local:Vector3=backing*vertex
		var gap:float=-local.x-wall_shape.shape.size.x*.5
		nearest=minf(gap,nearest)
		if gap<=.025:
			edge[vertex]=true
	print(id," closest ",nearest," m, edge vertices within 25 mm ",edge.size())
	if nearest<-.0005 or nearest>.003 or edge.size()<5:
		return false
	var rays:=0
	for u in [-.49,-.25,0.,.25,.49]:
		for w in [.01,.5,.99]:
			var at=body.to_global(Vector3(u*size.x,w*size.y,.5*size.z))
			var hit=game.ray(at-Vector3.RIGHT*.04,at+Vector3.RIGHT*.04,[body.get_rid()])
			if hit.get("collider")!=wall or at.distance_to(hit.position)>.003:
				printerr("Detached ",id," at ",at)
				return false
			rays+=1
	# The vehicle aisle should reveal the panel long before the last pump bank.
	var visible=0
	for x in [45.5,87.5,122.]:
		var eye=point(x,(22. if id=="motor_ad_race" else -26.),1.62)
		var sight=game.ray(eye,body.global_position+Vector3.UP*size.y*.5,[player.get_rid()])
		if sight.get("collider")==body:visible+=1
		else:printerr("Obstructed at ",x," by ",sight.get("collider"))
	print(id," wall coverage rays ",rays," sightlines ",visible," headroom ",height," triangles ",vertices.size()/3)
	return visible==3

func run():
	if not await load_site():
		quit(1)
		return
	for key in FACES:
		if not inspect(key):
			printerr("Wall QA failed ",key)
			ok=false
	var path=[[34,14],[45.5,14],[45.5,22],[122.5,22],[124,4],[124,-22],
		[129,-22],[129,-30],[124,-31],[122.5,-26],[45.5,-26],
		[37,-26],[37,10],[30,14],[-5,14]]
	for pair in path:
		var goal=point(pair[0],pair[1])
		if not await walk(Vector2(goal.x,goal.z),null,true):
			printerr("Blocked ",pair)
			ok=false
			break
	print("Aisle and wall clearance ",ok," ticks ",steps)
	quit(0 if ok else 1)
