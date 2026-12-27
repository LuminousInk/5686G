extends SceneTree
const A=preload("res://actors/humanoid_original.gd")
const B=preload("res://actors/humanoid_cache.gd")
const BASE="res://actors/humanoid_original.gd"
const CAND="res://actors/humanoid_cache.gd"
const VALID="res://assets/characters/quaternius/Zombie_Basic.glb"
const EMPTY="res://assets/empty_optional.tscn"
const MISSING="res://assets/absent.glb"
var bad=0
func _initialize():
	call_deferred("run")
func need(ok:bool,label:String):
	if not ok:
		bad+=1
		push_error("HOLD "+label)
func hash_arrays(mesh:Mesh)->String:
	var surfaces=[]
	for i in mesh.get_surface_count():
		surfaces.append(mesh.surface_get_arrays(i))
	return var_to_bytes(surfaces).hex_encode().sha256_text()
func material_state(mat:StandardMaterial3D)->Dictionary:
	# All actual serializable properties, not resource-local path/identity.
	# Textureless fallback expected; unexpected object-valued material state is HOLD.
	var data={}
	for prop in mat.get_property_list():
		var name=String(prop.name)
		if (int(prop.usage)&PROPERTY_USAGE_STORAGE)==0 or name in ["resource_scene_unique_id","resource_path"]:
			continue
		var value=mat.get(name)
		if typeof(value)==TYPE_OBJECT and value!=null:
			need(false,"unexpected object-valued fallback material property "+name)
			continue
		data[name]=value
	return data
func actor(rig,path:String,archetype:String,index:int)->CharacterBody3D:
	var a=CharacterBody3D.new()
	var hit=CollisionShape3D.new()
	hit.shape=CapsuleShape3D.new()
	hit.position.y=1
	a.add_child(hit)
	a.position=Vector3(index*5,0,0)
	root.add_child(a)
	rig.setup(a,{"archetype":archetype,"mesh_path":""},path)
	return a
func snapshot(a:CharacterBody3D)->Dictionary:
	var visual=a.get_node_or_null("VisualRoot")
	if visual==null:
		need(false,"missing VisualRoot")
		return {}
	var skels=visual.find_children("*","Skeleton3D",true,false)
	var meshes=visual.find_children("*","MeshInstance3D",true,false)
	if skels.size()!=1 or meshes.size()!=15 or not a.has_meta("rag"):
		need(false,"fallback native role counts")
		return {}
	var sk=skels[0] as Skeleton3D
	var hit=a.get_child(0) as CollisionShape3D
	var cap=hit.shape as CapsuleShape3D
	var rag=a.get_meta("rag")
	if cap==null or rag==null or rag.skeleton!=sk or rag.simulator==null or rag.bones.size()!=15:
		need(false,"ordinary collider/rag independent roles")
		return {}
	var semantic_parts={}
	var mesh_ids={}
	var mat_ids={}
	var node_ids=[]
	var rag_node_ids=[]
	var rag_shape_ids=[]
	for n in meshes:
		var m=n as MeshInstance3D
		var attachment=m.get_parent() as BoneAttachment3D
		var geom=m.mesh as CapsuleMesh
		if attachment==null or geom==null or m.get_active_material(0)==null or geom.get_surface_count()!=1:
			need(false,"native fallback mesh type")
			return {}
		var material=m.get_active_material(0) as StandardMaterial3D
		if material==null or material!=geom.material:
			need(false,"native fallback material role")
			return {}
		var key=String(attachment.bone_name)
		if semantic_parts.has(key):
			need(false,"duplicate fallback bone role")
			return {}
		var ar=geom.surface_get_arrays(0)
		if ar[Mesh.ARRAY_VERTEX].size()==0 or ar[Mesh.ARRAY_INDEX].size()==0:
			need(false,"empty mesh data")
			return {}
		semantic_parts[key]={"attachment_transform":attachment.transform,"attachment_bone_index":attachment.bone_idx,"mesh_transform":m.transform,"visible":m.visible,"visible_in_tree":m.is_visible_in_tree(),"radius":geom.radius,"height":geom.height,"radial_segments":geom.radial_segments,"rings":geom.rings,"vertex_count":ar[Mesh.ARRAY_VERTEX].size(),"index_count":ar[Mesh.ARRAY_INDEX].size(),"all_surface_arrays_sha256":hash_arrays(geom),"material_properties_sha256":var_to_bytes(material_state(material)).hex_encode().sha256_text(),"color":material.albedo_color}
		mesh_ids[key]=geom.get_instance_id()
		mat_ids[key]=material.get_instance_id()
		node_ids.append(m.get_instance_id())
		node_ids.append(attachment.get_instance_id())
	var bone_state=[]
	for i in sk.get_bone_count():
		bone_state.append([String(sk.get_bone_name(i)),sk.get_bone_parent(i),sk.get_bone_rest(i),sk.get_bone_pose(i)])
	var physics_parts={}
	for key in rag.bones:
		var pb=rag.bones[key] as PhysicalBone3D
		if pb==null or pb.get_parent()!=rag.simulator or pb.get_child_count()!=1:
			need(false,"actual rag bone ownership")
			return {}
		var shape_node=pb.get_child(0) as CollisionShape3D
		var shape=shape_node.shape as CapsuleShape3D if shape_node!=null else null
		if shape==null:
			need(false,"actual rag capsule")
			return {}
		var joints={}
		for prop in pb.get_property_list():
			var name=String(prop.name)
			if name.begins_with("joint_constraints/"):
				joints[name]=pb.get(name)
		physics_parts[String(key)]={"local_transform":pb.transform,"mass":pb.mass,"friction":pb.friction,"linear_damp":pb.linear_damp,"angular_damp":pb.angular_damp,"collision_layer":pb.collision_layer,"collision_mask":pb.collision_mask,"body_offset":pb.body_offset,"joint_offset":pb.joint_offset,"joint_rotation":pb.joint_rotation,"joint_type":pb.joint_type,"joint_constraints":joints,"shape_transform":shape_node.transform,"shape_radius":shape.radius,"shape_height":shape.height,"shape_disabled":shape_node.disabled}
		rag_node_ids.append(pb.get_instance_id())
		rag_node_ids.append(shape_node.get_instance_id())
		rag_shape_ids.append(shape.get_instance_id())
	var semantics={"actor_transform":a.transform,"visual_transform":visual.transform,"skeleton_transform":sk.transform,"bones":bone_state,"parts":semantic_parts,"collider_transform":hit.transform,"collider_radius":cap.radius,"collider_height":cap.height,"collider_disabled":hit.disabled,"actor_layer":a.collision_layer,"actor_mask":a.collision_mask,"rag_layer":rag.collision_layer,"rag_mask":rag.collision_mask,"rag_sim_active":rag.simulator.active,"physics_parts":physics_parts}
	return {"semantics":semantics,"mesh_ids":mesh_ids,"material_ids":mat_ids,"visual_node_ids":node_ids,"bone_node_ids":rag_node_ids,"bone_shape_ids":rag_shape_ids,"body_id":a.get_instance_id(),"visual_id":visual.get_instance_id(),"skeleton_id":sk.get_instance_id(),"collider_id":cap.get_instance_id(),"collider_node_id":hit.get_instance_id(),"rag_id":rag.get_instance_id(),"sim_id":rag.simulator.get_instance_id()}
func unique_count(snaps:Array,field:String)->int:
	var ids={}
	for row in snaps:
		var values=row[field]
		if values is Dictionary:
			for id in values.values():ids[id]=true
		elif values is Array:
			for id in values:ids[id]=true
		else:ids[values]=true
	return ids.size()
func inventory(snaps:Array)->Dictionary:
	var r={}
	for field in ["mesh_ids","material_ids","visual_node_ids","bone_node_ids","bone_shape_ids","body_id","visual_id","skeleton_id","collider_id","collider_node_id","rag_id","sim_id"]:
		r[field]=unique_count(snaps,field)
	return r
func check_identity(r:Dictionary,meshes:int,mats:int,label:String):
	need(r.mesh_ids==meshes and r.material_ids==mats,label+" distinct mesh/material IDs")
	need(r.visual_node_ids==240 and r.bone_node_ids==240 and r.bone_shape_ids==120,label+" distinct visible/physics nodes and bone collider resources")
	for k in ["body_id","visual_id","skeleton_id","collider_id","collider_node_id","rag_id","sim_id"]:
		need(r[k]==8,label+" distinct "+k)
func valid_state(a:CharacterBody3D)->Dictionary:
	var visual=a.get_node("VisualRoot")
	var meshes=visual.find_children("*","MeshInstance3D",true,false)
	var rows={}
	for m in meshes:
		if m.mesh==null or m.mesh.get_surface_count()==0:
			continue
		var key=String(visual.get_path_to(m))
		var mats=[]
		for i in m.mesh.get_surface_count():
			var mat=m.get_active_material(i)
			mats.append([mat.get_class(),mat.resource_name] if mat!=null else [])
		rows[key]={"geometry":hash_arrays(m.mesh),"mesh_transform":m.transform,"material_roles":mats}
	var players=visual.find_children("*","AnimationPlayer",true,false)
	var clips=[]
	if players.size()==1:
		clips=Array(players[0].get_animation_list())
	return {"rows":rows,"player_count":players.size(),"clips":clips,"rag":a.has_meta("rag")}
func run():
	var args=OS.get_cmdline_user_args()
	var expected={"res://actors/humanoid_original.gd":"b4e7d1d8333e5109aac758ec705791d05c742a458c184bc51bffb5f52c099015","res://gameplay/visuals.gd":"3ac563b02df0a2ad433fba9b2e807a3de1e425b4272f28219cc6f471fa7912fd",VALID:"866a178edf09d7b0e3eb36ee8401f999839e241449184db7842ad2ec0e514739",EMPTY:"c24c8f97712b9b5874a6d83c54bbeca7a2001c06f51681334d4b4ff323e5e5fd"}
	if args.size()!=1 or args[0].length()!=64 or FileAccess.get_sha256(CAND)!=args[0] or DisplayServer.get_name()!="headless":
		push_error("HOLD candidate SHA/headless")
		quit(2)
		return
	for f in expected:
		need(FileAccess.get_sha256(f)==expected[f],"source pin "+f)
	need(not FileAccess.get_file_as_string(BASE).contains("has_actor_mesh") and not FileAccess.get_file_as_string(CAND).contains("has_actor_mesh"),"same ORIGINAL guard state")
	if bad:quit(2);return
	var baseline=[]
	var baseline_bodies=[]
	var candidates=[]
	# Single cold A; no physics/process frame during construction/snapshots.
	for i in 8:
		var a=actor(A,MISSING,"ghoul",i)
		var row=snapshot(a)
		if row.is_empty():quit(2);return
		baseline.append(row)
		baseline_bodies.append(a)
	# All eight baseline actors remain alive for actual simultaneous resource ID cardinality.
	var a_inventory=inventory(baseline)
	check_identity(a_inventory,120,120,"A original")
	for a in baseline_bodies:a.free()
	# Single cold B.
	var actual_bodies=[]
	for i in 8:
		var a=actor(B,MISSING,"ghoul",i)
		actual_bodies.append(a)
		var row=snapshot(a)
		if row.is_empty():quit(2);return
		candidates.append(row)
		need(row.semantics==baseline[i].semantics,"A/B all arrays/material/transforms/physics exact actor "+str(i))
	var b_inventory=inventory(candidates)
	check_identity(b_inventory,15,2,"B cached")
	for i in range(1,8):
		need(candidates[i].mesh_ids==candidates[0].mesh_ids and candidates[i].material_ids==candidates[0].material_ids,"shared exact geometry/material per bone "+str(i))
	# Lifecycle free seven; original survivor unchanged, replacement shares only visual resources.
	for i in range(1,8):
		actual_bodies[i].free()
		need(not is_instance_valid(actual_bodies[i]),"freed old actor "+str(i))
	var survivor=actual_bodies[0]
	var after=snapshot(survivor)
	need(after==candidates[0],"survivor exact after seven frees")
	var replacement=actor(B,MISSING,"ghoul",1)
	var repl=snapshot(replacement)
	need(repl.semantics==baseline[1].semantics and repl.mesh_ids==after.mesh_ids and repl.material_ids==after.material_ids,"replacement exact shared visuals")
	for k in ["body_id","visual_id","skeleton_id","collider_id","collider_node_id","rag_id","sim_id"]:
		need(repl[k]!=after[k],"replacement independent "+k)
	# Other fixed tint: compare independent A/B raider, preserve ghoul.
	var ra=actor(A,MISSING,"raider",10)
	var rb=actor(B,MISSING,"raider",10)
	var rsa=snapshot(ra)
	var rsb=snapshot(rb)
	need(not rsa.is_empty() and not rsb.is_empty() and rsa.semantics==rsb.semantics,"second tint source parity")
	need(rsb.semantics.parts["Hips"].color!=after.semantics.parts["Hips"].color,"different source tint not leaked")
	need(snapshot(survivor)==after,"survivor exact after other tint")
	# Existing actual source scene, not a fallback.
	var va=actor(A,VALID,"ghoul",12)
	var vb=actor(B,VALID,"ghoul",12)
	var vsa=valid_state(va)
	var vsb=valid_state(vb)
	need(vsa==vsb and vsa.rows.size()==2 and vsa.player_count==1,"existing authored CC0 source role unchanged")
	# Both ORIGINAL guard state deliberately reproduces known empty visual HOLD,
	# not a correction; this task isolates cache only.
	var ea=actor(A,EMPTY,"ghoul",13)
	var eb=actor(B,EMPTY,"ghoul",13)
	need(valid_state(ea)==valid_state(eb) and valid_state(ea).rows.is_empty() and not ea.has_meta("rag") and not eb.has_meta("rag"),"same original empty-model behavior (known HOLD)")
	need(snapshot(survivor)==after,"survivor after valid/empty source")
	for n in [survivor,replacement,ra,rb,va,vb,ea,eb]:n.free()
	need(FileAccess.get_sha256(CAND)==args[0],"candidate unchanged during test")
	print("OWNER_FALLBACK_CACHE_AB ",JSON.stringify({"status":"PASS_OWNER_FALLBACK_CACHE_AB" if bad==0 else "HOLD_OWNER_FALLBACK_CACHE_AB","baseline_sha256":expected[BASE],"candidate_sha256":args[0],"baseline":a_inventory,"candidate":b_inventory,"exact_actor_semantics_comparisons":8,"exact_per_actor_mesh_comparisons":120,"lifecycle_reuse_test":bad==0,"second_tint_test":bad==0,"valid_source_unchanged":bad==0,"empty_source_original_known_hold_preserved":bad==0,"physics_simulation_tested":false,"timings_or_device_fps_claim":false,"failures":bad}))
	quit(0 if bad==0 else 2)
