extends SceneTree

const Shelter=preload("res://world_layers/buildings/service_shelter.gd")
const BASE_SHA="b56d71e06ba0fdad0b38cdb8cdd39969b1c3f27daaab18594f16aff00801f0ec"
var game
var w
var shape: CapsuleShape3D
var excluded: Array[RID]=[]
var passed:=0
var failed:=0


func _initialize()->void:
	run.call_deferred()


func ck(ok:bool,label:String)->bool:
	print("PASS " if ok else "HOLD ",label)
	if ok:passed+=1
	else:failed+=1
	return ok


func point(x:float,z:float)->Dictionary:
	var p:=Vector3(x,0,z)
	var h:float=w.terrain.data.get_height(p)
	if not is_finite(h):return {}
	# Below roof, above the actual terrain; never ray from above the building.
	var hit:Dictionary=game.ray(Vector3(x,h+1.1,z),Vector3(x,h-1,z),excluded)
	if hit.is_empty() or not hit.collider is Terrain3D or hit.normal.y<.8 or absf(hit.position.y-h)>.08:
		return {}
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=shape
	q.transform=Transform3D(Basis.IDENTITY,Vector3(x,hit.position.y+shape.height*.5+.04,z))
	q.exclude=excluded
	q.collision_mask=game.player.collision_mask
	if not game.player.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():return {}
	return {"y":hit.position.y,"normal":hit.normal.y,"center":q.transform.origin}


func route()->Dictionary:
	var positions:Array=[]
	var max_step:=0.
	var previous:Dictionary={}
	for x:float in [107.5,108.,108.5]:
		previous={}
		for j in 39:
			var z:=42.+j*.5
			var hit:=point(x,z)
			if hit.is_empty():return {"blocked":[x,z]}
			if not previous.is_empty():
				var delta:float=absf(hit.y-previous.y)
				if delta>.12:return {"step":[x,z,delta]}
				max_step=maxf(max_step,delta)
			positions.append([x,hit.y,z])
			previous=hit
	return {"positions":positions,"max_step":max_step}


func original_route_snapshot()->Array:
	var out:Array=[]
	for x in range(51,128,4):
		var hit:Dictionary=game.ray(Vector3(x,3,35),Vector3(x,-4,35),excluded)
		if hit.is_empty():return []
		out.append([x,35,hit.position.y,String(hit.collider.name)])
	for z in range(18,36):
		var hit:Dictionary=game.ray(Vector3(119,3,z),Vector3(119,-4,z),excluded)
		if hit.is_empty():return []
		out.append([119,z,hit.position.y,String(hit.collider.name)])
	return out


func run()->void:
	var file:=preload("res://content_path.gd").file("zones/boneyard.json")
	if not ck(FileAccess.get_sha256(file)==BASE_SHA,"exact original authored boneyard source bytes"):quit(2);return
	var layer_path:=preload("res://content_path.gd").file("world_layers/brazos/buildings.json")
	var layer:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(layer_path))
	if not ck(layer.base_commit=="b660afa6eec0349d1b17e271ec54cdc5dc0c4b61" and layer.instances.size()==1 and FileAccess.get_sha256("res://world_layers/buildings/service_shelter.gd")==layer.instances[0].source_sha256,"exact one project-native layer + builder source identity"):quit(2);return
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene);current_scene=scene
	for i in 15:await physics_frame
	game=scene.get_node("Game")
	w=game.corridor;w.set_physics_process(false);w.refresh(Vector3(108,0,55))
	for i in 550:
		await physics_frame
		if w.active and w.sectors.loaded.has("boneyard") and not w.sectors.building.has("boneyard") and i>15:break
	if not ck(w.active and w.sectors.loaded.has("boneyard") and not w.sectors.building.has("boneyard"),"actual b660 sector and streamed terrain resident"):quit(2);return
	var anchor:Node=w.sectors.loaded.boneyard.get_node_or_null("vehicle_bay_02")
	if not ck(anchor!=null and anchor.get_meta("placeholder_pending",false) and anchor.get_meta("fallback_greybox").size==layer.existing_anchors[0].fallback_size_m,"original solid vehicle annex placeholder remains, no replacement/enterable claim"):quit(2);return
	excluded=[game.player.get_rid(),game.car.get_rid()]
	shape=game.player.get_child(0).shape
	if not ck(shape.radius==float(.32) or absf(shape.radius-.32)<.000001,"actual source player capsule radius"):quit(2);return
	var low:=INF;var high:=-INF;var n:=0
	for x in range(103,114):
		for z in range(51,60):
			var hit:=point(x,z)
			if not ck(not hit.is_empty(),"actual level pad footprint support "+str(Vector2(x,z))):quit(2);return
			low=minf(low,hit.y);high=maxf(high,hit.y);n+=1
			var atlas:Vector3=Vector3(x,0,z)-w.position
			for lane in w.roads:
				if lane.nearby(atlas,2.):printerr("HOLD road margin");quit(2);return
	if not ck(n==99 and high-low<=.10 and absf(low+.27)<.00001,"99 actual base support samples, floor range ≤.10 and road/rail exclusion"):quit(2);return
	var baseline:=route()
	if not ck(baseline.has("positions") and baseline.positions.size()==117,"actual pre-layer pedestrian path from existing access shoulder through both exits"):print(baseline);quit(2);return
	var original:=original_route_snapshot()
	if not ck(original.size()==38,"actual existing east access route support baseline"):quit(2);return
	var parent:=Node3D.new();scene.add_child(parent)
	var built:=Shelter.stage_for_integration(parent,layer)
	if not ck(built.size()==1 and built[0] is StaticBody3D and built[0].get_meta("instance_id")==layer.instances[0].instance_id,"actual project-native building staged only in test"):quit(2);return
	var body:=built[0]
	for i in 3:await physics_frame
	var specs:Array=layer.instances[0].collision_boxes
	var col:=body.find_children("*","CollisionShape3D",true,false)
	var meshes:=body.find_children("*","MeshInstance3D",true,false)
	if not ck(col.size()==5 and meshes.size()==5,"actual five visual/collision segments"):quit(2);return
	for i in 5:
		var lo:=Shelter.vec(specs[i].local_min_m);var hi:=Shelter.vec(specs[i].local_max_m)
		if not ck((col[i] as CollisionShape3D).shape.size.is_equal_approx(hi-lo) and (col[i] as CollisionShape3D).position.is_equal_approx((lo+hi)*.5) and (meshes[i] as MeshInstance3D).mesh.size.is_equal_approx(hi-lo),"actual segment geometry + collider bounds"):quit(2);return
	var after:=route()
	if not ck(after==baseline,"117 actual capsule/ground samples and support step unchanged through both open exits"):print(after);quit(2);return
	if not ck(original_route_snapshot()==original,"38 original access lane ray supports exactly unchanged"):quit(2);return
	# Real continuous collision sweeps along all three half-metre sample paths.
	var sweeps:=0
	for lane in 3:
		for j in 38:
			var aa:Array=after.positions[lane*39+j];var bb:Array=after.positions[lane*39+j+1]
			var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape
			var from:=Vector3(aa[0],aa[1]+shape.height*.5+.04,aa[2])
			var to:=Vector3(bb[0],bb[1]+shape.height*.5+.04,bb[2])
			q.transform=Transform3D(Basis.IDENTITY,from);q.motion=to-from;q.exclude=excluded;q.collision_mask=game.player.collision_mask
			var result:PackedFloat32Array=game.player.get_world_3d().direct_space_state.cast_motion(q)
			if result.size()!=2 or result[0]<.9999:printerr("HOLD swept capsule ",aa," -> ",bb," ",result);quit(2);return
			sweeps+=1
	ck(sweeps==114,"114 actual native swept capsule intervals")
	parent.free();await physics_frame
	ck(route()==baseline and FileAccess.get_sha256(file)==BASE_SHA,"clean layer removal and original authored source unchanged")
	print("BRAZOS_BUILDINGS_PRIVATE_NATIVE_RESULT ",JSON.stringify({"pass":passed,"fail":failed,"source_fixture":"b660afa6eec0349d1b17e271ec54cdc5dc0c4b61","ground_min":low,"ground_max":high,"ground_samples":99,"route_capsule_samples":117,"route_max_step":after.max_step,"continuous_sweeps":sweeps,"original_access_ray_samples":original.size(),"visual_triangles":60,"segmented_boxes":5,"game_integration":false}))
	quit(0 if failed==0 else 2)
