extends SceneTree
# Isolated parity: copy exact baseline plot_ground.gd to res://tests/plot_ground_baseline.gd,
# rename only its class_name PlotGround -> PlotGroundBaseline. Candidate at original path.
# The canonical fixture requires readable native MultiMesh transforms/AABB; never fake them.
const Base = preload("res://tests/plot_ground_baseline.gd")
const Candidate = preload("res://gameplay/plot_ground.gd")
var failures := 0
var checked := 0

func _initialize()->void: run.call_deferred()

func check(ok:bool,msg:String)->void:
	checked+=1
	if not ok:
		failures+=1;printerr("GROUND_BATCH_HOLD ",msg)

func key(a:Variant)->String: return var_to_bytes(a).hex_encode()

func attrs(node:GeometryInstance3D,mesh:Mesh,tr:Transform3D)->String:
	var arrays:Array=[]
	var materials:Array=[]
	for i in mesh.get_surface_count():
		arrays.append(mesh.surface_get_arrays(i))
		var mat:Material=node.material_override
		if mat==null:
			mat=mesh.surface_get_material(i)
		materials.append(mat.get_instance_id() if mat else 0)
	return key([tr,arrays,materials,node.layers,node.cast_shadow,node.gi_mode,node.visibility_range_begin,node.visibility_range_end,node.lod_bias,node.transparency,node.extra_cull_margin])

func visual_rows(body:Node3D)->Dictionary:
	var rows:Array[String]=[]
	var instances:=0
	var batches:=0
	for raw in body.find_children("*","MeshInstance3D",true,false):
		var node:=raw as MeshInstance3D
		var rel:=body.global_transform.affine_inverse()*node.global_transform
		if node.mesh:
			rows.append(attrs(node,node.mesh,rel));instances+=1
	for raw in body.find_children("*","MultiMeshInstance3D",true,false):
		var node:=raw as MultiMeshInstance3D
		var batch:=node.multimesh
		if not batch or not batch.mesh:
			return {"hold":"null batch mesh"}
		var rel:=body.global_transform.affine_inverse()*node.global_transform
		var merged:=AABB()
		var bounds:Array=[]
		for i in batch.instance_count:
			var tr:=batch.get_instance_transform(i)
			var b:=tr*batch.mesh.get_aabb()
			merged=b if i==0 else merged.merge(b)
			bounds.append(tr)
			rows.append(attrs(node,batch.mesh,rel*tr))
		if batch.instance_count>1 and bounds.all(func(tr):return tr==Transform3D.IDENTITY):
			return {"hold":"backend did not return actual instance transforms; rerun only on real renderer"}
		if merged.position.distance_to(batch.get_aabb().position)>.001 or merged.end.distance_to(batch.get_aabb().end)>.001:
			return {"hold":"native AABB mismatch"}
		batches+=1
	rows.sort()
	return {"rows":rows,"meshes":instances,"batches":batches}

func collisions(body:Node3D)->Array[String]:
	var rows:Array[String]=[]
	for raw in body.find_children("*","CollisionShape3D",true,false):
		var n:=raw as CollisionShape3D
		var tr:=body.global_transform.affine_inverse()*n.global_transform
		var shape:=n.shape
		if shape is BoxShape3D:
			rows.append(key([tr,shape.size,n.disabled]))
		else:
			rows.append(key([tr,shape.get_class(),n.disabled]))
	rows.sort()
	return rows

func labels(body:Node3D)->Array[String]:
	var rows:Array[String]=[]
	for raw in body.find_children("*","Label3D",true,false):
		var n:=raw as Label3D
		var tr:=body.global_transform.affine_inverse()*n.global_transform
		rows.append(key([tr,n.text,n.font.get_instance_id(),n.font_size,n.pixel_size,n.modulate,n.outline_size,n.shaded,n.double_sided]))
	rows.sort()
	return rows

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		printerr("GROUND_BATCH_HOLD exact plots.json path required");quit(2);return
	var plan:Variant=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not plan is Dictionary or plan.plots.size()!=14:
		printerr("GROUND_BATCH_HOLD exact fourteen plot plan required");quit(2);return
	var before:=0
	var after:=0
	for i in plan.plots.size():
		var plot:Dictionary=plan.plots[i]
		for mode in ["blank","cleared","built"]:
			if plot.size=="wall" and mode=="cleared":continue
			var site:Dictionary={"clear":mode!="blank" or plot.size=="wall","building":"verified_fixture" if mode=="built" else "","tier":1 if mode=="built" else 0,"auto":true}
			var a:=StaticBody3D.new();var b:=StaticBody3D.new()
			# Same identity parent avoids introducing a second inverse-transform
			# rounding path. Ground lay uses body.transform for wall hull frames.
			root.add_child(a);root.add_child(b)
			Base.lay(a,plot,site,i);Candidate.lay(b,plot,site,i)
			await process_frame
			var x:=visual_rows(a);var y:=visual_rows(b)
			if x.has("hold") or y.has("hold"):
				printerr("GROUND_BATCH_HOLD ",i," ",mode," ",x.get("hold","")," ",y.get("hold",""));a.free();b.free();quit(2);return
			check(x.rows==y.rows,"exact mesh/material/transform/render-state parity %s %s"%[i,mode])
			check(collisions(a)==collisions(b),"exact collision rows %s %s"%[i,mode])
			check(labels(a)==labels(b),"exact label rows %s %s"%[i,mode])
			check(x.meshes >= y.meshes+y.batches,"batch never introduces renderer objects %s %s"%[i,mode])
			if mode=="blank":
				before+=x.meshes+x.batches;after+=y.meshes+y.batches
			a.free();b.free()
			await process_frame
	print("GROUND_BATCH_RESULT ",JSON.stringify({"checked":checked,"failed":failures,"actual_blank_render_objects_before":before,"actual_blank_render_objects_after":after,"actual_native_instance_transforms_and_aabb":true}))
	quit(1 if failures else 0)

