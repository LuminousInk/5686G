extends SceneTree
# Private isolated import only, exact source material representation gate.
func _initialize():
	call_deferred("run")
func die(s):
	print("TYRANT_R004_HOLD ",s)
	quit(2)
func vec3j(v):
	return Vector3(float(v[0]),float(v[1]),float(v[2]))
func vec2j(v):
	return Vector2(float(v[0]),float(v[1]))
# Godot4.6 core/math/vector3.cpp:84-121 and servers/rendering/rendering_server.cpp
# uncompressed normal/tangent storage still truncates octahedral axes to uint16.
func f32(x:float)->float:
	return PackedFloat32Array([x])[0]
func q_normal(v:Vector3)->Vector3:
	var e=v.octahedron_encode()
	var qx=int(clampf(f32(e.x*65535.0),0.0,65535.0))
	var qy=int(clampf(f32(e.y*65535.0),0.0,65535.0))
	return Vector3.octahedron_decode(Vector2(float(qx)/65535.0,float(qy)/65535.0))
func q_tangent(v:Vector3,w:float)->Vector4:
	var e=v.octahedron_encode()
	e.y=maxf(e.y,f32(1.0/32767.0))
	e.y=f32(f32(e.y*0.5)+0.5)
	if w<0.0: e.y=f32(1.0-e.y)
	var qx=int(clampf(f32(e.x*65535.0),0.0,65535.0))
	var qy=int(clampf(f32(e.y*65535.0),0.0,65535.0))
	if qx==0 and qy==65535: qx=65535
	var d=Vector2(float(qx)/65535.0,float(qy)/65535.0)
	d.y=f32(f32(d.y*2.0)-1.0)
	var signw=1.0 if d.y>=0.0 else -1.0
	d.y=absf(d.y)
	var p=Vector3.octahedron_decode(d)
	return Vector4(p.x,p.y,p.z,signw)
func run():
	var glb_path="res://Tyrant-R004-Source-Material.glb"
	var reference=JSON.parse_string(FileAccess.get_file_as_string("res://R004-source-witness.json"))
	if not reference is Dictionary: die("missing reference"); return
	if reference.get("base_sha256","")!="d45c4a43d6d9029f2bc622a58735483b204eb69b766f3d291c140d0ac7775831": die("wrong original source receipt"); return
	var actual_sha=FileAccess.get_sha256(glb_path)
	if actual_sha.length()!=64 or actual_sha!=reference.get("variant_sha256",""): die("actual R004 GLB hash mismatch"); return
	if not is_equal_approx(float(reference.get("head_alpha_cutoff",-1)),128.0/255.0): die("source alpha receipt mismatch"); return
	var document:=GLTFDocument.new()
	var state:=GLTFState.new()
	var err:=document.append_from_file(ProjectSettings.globalize_path(glb_path),state)
	if err!=OK: die("direct source GLTFDocument append failed"); return
	var instance:=document.generate_scene(state,120.0,false,false)
	if not is_instance_valid(instance): die("direct source GLTFDocument generation failed"); return
	root.add_child(instance)
	await process_frame
	var meshes=instance.find_children("*","MeshInstance3D",true,false)
	var skins=instance.find_children("*","Skeleton3D",true,false)
	var players=instance.find_children("*","AnimationPlayer",true,false)
	if meshes.size()!=2 or skins.size()!=1 or skins[0].get_bone_count()!=63 or players.size()!=1 or players[0].get_animation_list().size()!=11:
		die("source inventory changed"); return
	var count=0
	var max_pos=0.0
	var max_uv=0.0
	var max_nraw=0.0
	var max_traw=0.0
	var max_npred=0.0
	var max_tpred=0.0
	var max_braw=0.0
	var max_bpred=0.0
	var sign_mismatch=0
	var unmatched=0
	var residual_fail=0
	for m in meshes:
		var name=String(m.name)
		if not reference.source_roles.has(name) or m.mesh.get_surface_count()!=1:
			die("source mesh identity "+name); return
		var r=reference.source_roles[name]
		var srcpos:Array=r.position
		var srcuv:Array=r.uv
		var srcnormal:Array=r.normal
		var srctan:Array=r.tangent
		var ar=m.mesh.surface_get_arrays(0)
		var pos:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV]
		var normal:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
		var tan:PackedFloat32Array=ar[Mesh.ARRAY_TANGENT]
		if pos.size()!=srcpos.size() or uv.size()!=pos.size() or tan.size()!=pos.size()*4 or normal.size()!=pos.size():
			die("native arrays differ "+name);return
		if ar[Mesh.ARRAY_INDEX].size()/3 != (4940 if name=="tyrant body" else 4798) or not m.skin or m.skin.get_bind_count()!=63:
			die("source topology/skin changed");return
		# Position buckets avoid O(n²) scan; check adjacent buckets for importer float rounding.
		var bins={}
		var step=0.00005
		for k in srcpos.size():
			var v=vec3j(srcpos[k])
			var cell=Vector3i(floori(v.x/step),floori(v.y/step),floori(v.z/step))
			if not bins.has(cell): bins[cell]=[]
			bins[cell].append(k)
		var matched={}
		for k in pos.size():
			var v=pos[k]
			var cell=Vector3i(floori(v.x/step),floori(v.y/step),floori(v.z/step))
			var hit=-1
			var best_score=INF
			var actual_t=Vector3(tan[k*4],tan[k*4+1],tan[k*4+2])
			var actual_w=tan[k*4+3]
			for dx in range(-1,2):
				for dy in range(-1,2):
					for dz in range(-1,2):
						for i in bins.get(cell+Vector3i(dx,dy,dz),[]):
							if matched.has(i): continue
							if v.distance_to(vec3j(srcpos[i]))>0.00005 or uv[k].distance_to(vec2j(srcuv[i]))>0.00005:
								continue
							var en=q_normal(vec3j(srcnormal[i]))
							var et=q_tangent(vec3j(srctan[i]),float(srctan[i][3]))
							var errn=normal[k].distance_to(en)
							var errt=actual_t.distance_to(Vector3(et.x,et.y,et.z))
							var score=errn+errt+(1.0 if actual_w!=et.w else 0.0)
							if score<best_score:
								best_score=score
								hit=i
			if hit<0:
				unmatched+=1
				continue
			matched[hit]=true
			count+=1
			var raw_n=vec3j(srcnormal[hit])
			var raw_t=vec3j(srctan[hit])
			var raw_w=float(srctan[hit][3])
			var pred_n=q_normal(raw_n)
			var pred_t4=q_tangent(raw_t,raw_w)
			var pred_t=Vector3(pred_t4.x,pred_t4.y,pred_t4.z)
			var actual_b=normal[k].cross(actual_t)*actual_w
			var raw_b=raw_n.cross(raw_t)*raw_w
			var pred_b=pred_n.cross(pred_t)*pred_t4.w
			var nn=normal[k].distance_to(pred_n)
			var tt=actual_t.distance_to(pred_t)
			var bb=actual_b.distance_to(pred_b)
			max_pos=maxf(max_pos,v.distance_to(vec3j(srcpos[hit])))
			max_uv=maxf(max_uv,uv[k].distance_to(vec2j(srcuv[hit])))
			max_nraw=maxf(max_nraw,normal[k].distance_to(raw_n))
			max_traw=maxf(max_traw,actual_t.distance_to(raw_t))
			max_braw=maxf(max_braw,actual_b.distance_to(raw_b))
			max_npred=maxf(max_npred,nn)
			max_tpred=maxf(max_tpred,tt)
			max_bpred=maxf(max_bpred,bb)
			if actual_w!=raw_w or pred_t4.w!=raw_w:sign_mismatch+=1
			if nn>0.000001 or tt>0.000001 or bb>0.000003:
				residual_fail+=1
				if residual_fail<=5: print("TYRANT_OCT_RESIDUAL ",name," ",k," source ",hit," n ",nn," t ",tt," b ",bb)

		var mat:StandardMaterial3D=m.mesh.surface_get_material(0)
		if not mat or not mat.albedo_texture or mat.albedo_texture.get_size()!=Vector2(2048,2048) or not mat.normal_enabled or not mat.normal_texture or mat.normal_texture.get_size()!=Vector2(2048,2048):
			die("source diffuse/normal role missing "+name);return
		if name=="tyrant head":
			if mat.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or absf(mat.alpha_scissor_threshold-128.0/255.0)>0.0001 or not mat.emission_enabled or not mat.emission_texture or mat.emission_texture.get_size()!=Vector2(1024,1024):
				die("head source cutout/glow missing");return
		elif mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.emission_enabled:
			die("body opaque/no-glow role mismatch");return
		print("TYRANT_R004_MATERIAL ",name," normal ",mat.normal_texture.get_size()," opacity ",mat.transparency," threshold ",mat.alpha_scissor_threshold," emission ",mat.emission_enabled)
	var pass_gate=count==6103 and unmatched==0 and sign_mismatch==0 and residual_fail==0 and max_pos<=0.000002 and max_uv<=0.000001
	var receipt={"variant_sha256":actual_sha,"native_import":"GLTFDocument.generate_scene(state,120,false,false)","vertices":count,"unmatched":unmatched,"sign_mismatch":sign_mismatch,"residual_fail":residual_fail,"max_position_error_m":max_pos,"max_uv_error":max_uv,"max_raw_normal_delta":max_nraw,"max_raw_tangent_delta":max_traw,"max_raw_bitangent_delta":max_braw,"max_predicted_normal_delta":max_npred,"max_predicted_tangent_delta":max_tpred,"max_predicted_bitangent_delta":max_bpred,"original_shader_parity":false,"head_alpha_cutoff":128.0/255.0,"octahedral_native_quantization_only":pass_gate}
	print(("TYRANT_R004_TANGENT_ROLE_PASS " if pass_gate else "TYRANT_R004_OCTAHEDRON_HOLD ")+JSON.stringify(receipt))
	quit(0 if pass_gate else 2)
