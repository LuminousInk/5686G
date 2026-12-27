extends SceneTree
# Full 51 original authored key pose graphical film, no generated interpolation or animation export.
const W=640
const H=480
const TECH_SHA="ff35b2b7b8fa843113d0bc67d05be61659056cd320d7ac2173f7a11b080c7185"
const UPRIGHT_SHA="85f8114fe3e7355b27219a9e479ef224d880f933e99bd594a12cea66365a04e9"
const DIFFUSE_SHA="1f95f5f06ec5c2b7bf0c8225217c59b0b5900d690b6ed8144ef54a1cebab78ff"
const NATIVE_MESH_SHA="ac197b15da3457d285b370765f1de807acba9b14aacae875f8266fe38fb736fa"
var failed=false
func req(ok:bool,msg:String)->bool:
 if not ok:failed=true;push_error("HOLD "+msg)
 return ok
func _initialize():call_deferred("run")
func xyz(v:Vector3)->Array:return [v.x,v.y,v.z]
func tx(t:Transform3D)->Array:return [xyz(t.basis.x),xyz(t.basis.y),xyz(t.basis.z),xyz(t.origin)]
func tri_count(m:Mesh)->int:
 var count=0
 for k in m.get_surface_count():
  if m.surface_get_primitive_type(k)!=Mesh.PRIMITIVE_TRIANGLES:return -1
  var a=m.surface_get_arrays(k)
  count+=int(a[Mesh.ARRAY_INDEX].size()/3) if not a[Mesh.ARRAY_INDEX].is_empty() else int(a[Mesh.ARRAY_VERTEX].size()/3)
 return count
func globals(s:Skeleton3D)->Array:
 s.force_update_all_bone_transforms()
 var rows=[]
 for i in s.get_bone_count():
  rows.append(tx(s.global_transform*s.get_bone_global_pose(i)))
 return rows
func body_bounds(m:MeshInstance3D)->Dictionary:
 var sk=m.get_node_or_null(m.skeleton) as Skeleton3D
 if sk==null or m.skin==null:return {"status":"HOLD missing resolved skeleton"}
 sk.force_update_all_bone_transforms()
 var bind=[]
 for i in m.skin.get_bind_count():
  var name=String(m.skin.get_bind_name(i))
  var b=sk.find_bone(name) if name!="" else m.skin.get_bind_bone(i)
  if b<0 or b>=sk.get_bone_count():return {"status":"HOLD invalid named bind"}
  var tr=sk.global_transform*sk.get_bone_global_pose(b)*m.skin.get_bind_pose(i)
  if not tr.is_finite():return {"status":"HOLD invalid matrix"}
  bind.append(tr)
 var lo=Vector3(INF,INF,INF)
 var hi=Vector3(-INF,-INF,-INF)
 var points=0
 var max_error=0.0
 for j in m.mesh.get_surface_count():
  var a=m.mesh.surface_get_arrays(j)
  var verts=a[Mesh.ARRAY_VERTEX]
  var weights=a[Mesh.ARRAY_WEIGHTS]
  var bones=a[Mesh.ARRAY_BONES]
  if verts.size()==0 or weights.size()!=bones.size() or weights.size()%verts.size()!=0:return {"status":"HOLD invalid arrays"}
  var stride=int(weights.size()/float(verts.size()))
  if stride not in [4,8]:return {"status":"HOLD invalid stride"}
  for v in verts.size():
   var point=Vector3.ZERO
   var total=0.0
   for k in stride:
    var w=float(weights[v*stride+k])
    var index=int(bones[v*stride+k])
    if w<0 or w>1 or not is_finite(w):return {"status":"HOLD invalid skin weight"}
    if w==0:continue
    if index<0 or index>=bind.size():return {"status":"HOLD invalid bind index"}
    point+=(bind[index]*verts[v])*w
    total+=w
   max_error=maxf(max_error,absf(total-1))
   if absf(total-1)>.0001 or not point.is_finite():return {"status":"HOLD weight sum or point"}
   lo=lo.min(point);hi=hi.max(point);points+=1
 return {"status":"PASS" if points>0 else "HOLD no points","method":"actual native CPU skin binds and weighted global positions, no GPU bake","vertex_count":points,"triangles":tri_count(m.mesh),"min":xyz(lo),"max":xyz(hi),"size":xyz(hi-lo),"max_weight_error":max_error}
const SOURCE="b5a2f11c36432ec88a8aebf5e33cd79fe470d42e5f7ca98d6801bdec3a2c4bd9"
const DONOR="866a178edf09d7b0e3eb36ee8401f999839e241449184db7842ad2ec0e514739"
const JSON_PIN="ddf60abfda3053055555838adbf80537f94c34c63a4dcb04c8918560c1f1ebec"
const DIRECT_REF_PIN="9f113853b97aebd4b28029e869a359bb12937fc0973a6328ddcab1b7addb63f0"
const DIRECT_NATIVE_PIN="d3001ad952405726b9f8bd1e122ca8a2b3c93a0239e30ce5873dc33ffc528363"
const TARGET_LOG_PIN="59e9a89c9d00ad1410e2336d749a44e4025a37bd26950080ab03f2fb590856d2"
const MAPPED=["Bip01 Spine3","Bip01 Neck","Bip01 Head","Bip01 L Clavicle","Bip01 L UpperArm","Bip01 L Forearm","Bip01 R Clavicle","Bip01 R UpperArm","Bip01 R Forearm"]
const REFLECTED=["Bip01 R Finger0Nub","Bip01 R Finger1Nub","Bip01 R Finger2Nub","Bip01 R Finger3Nub","Bip01 R Finger4Nub","Bip01 L Toe0Nub"]
const LOWER=["Bip01","Bip01 Pelvis","Bip01 Spine","Bip01 Spine1","Bip01 Spine2","Bip01 L Thigh","Bip01 L Calf","Bip01 L Foot","Bip01 L Toe0","Bip01 L Toe0Nub","Bip01 R Thigh","Bip01 R Calf","Bip01 R Foot","Bip01 R Toe0","Bip01 R Toe0Nub"]
func vec(a:Array)->Vector3:return Vector3(float(a[0]),float(a[1]),float(a[2]))
func bas(a:Array)->Basis:return Basis(vec(a[0]),vec(a[1]),vec(a[2]))
func unpack_tx(a:Array)->Transform3D:return Transform3D(bas(a),vec(a[3]))
func matrix_error(a:Basis,b:Basis)->float:
 return maxf((a.x-b.x).length(),maxf((a.y-b.y).length(),(a.z-b.z).length()))
func mesh_sha(m:Mesh)->String:
 var ctx=HashingContext.new()
 ctx.start(HashingContext.HASH_SHA256)
 for i in m.get_surface_count():
  ctx.update(var_to_bytes(m.surface_get_arrays(i)))
 return ctx.finish().hex_encode()
func same_tx(a:Transform3D,b:Transform3D,pos_tol:float,mat_tol:float)->bool:
 return a.is_finite() and b.is_finite() and (a.origin-b.origin).length()<=pos_tol and matrix_error(a.basis,b.basis)<=mat_tol
func original_pose(p:AnimationPlayer,s:Skeleton3D):
 p.stop()
 s.reset_bone_poses()
 p.play("Take 001")
 p.advance(0.0)
 p.pause()
 p.seek(0.0,true)
 s.force_update_all_bone_transforms()
func lower_points(m:MeshInstance3D,s:Skeleton3D)->Dictionary:
 # Only vertices whose nonzero influences are EXCLUSIVELY exact original L/R lower-limb roles.
 # No guessed spatial region; mixed torso/leg vertices excluded from this contact mask.
 var allowed=[]
 for side in ["L","R"]:
  for role in ["Thigh","Calf","Foot","Toe0","Toe0Nub"]:allowed.append("Bip01 "+side+" "+role)
 var names=[]
 var transforms=[]
 for k in m.skin.get_bind_count():
  var label=String(m.skin.get_bind_name(k))
  var index=s.find_bone(label) if label!="" else m.skin.get_bind_bone(k)
  if index<0 or index>=s.get_bone_count():return {"status":"HOLD invalid bind"}
  names.append(String(s.get_bone_name(index)))
  transforms.append(s.global_transform*s.get_bone_global_pose(index)*m.skin.get_bind_pose(k))
 var arr=[]
 var ids=[]
 var lo=Vector3(INF,INF,INF)
 var hi=Vector3(-INF,-INF,-INF)
 for k in m.mesh.get_surface_count():
  var a=m.mesh.surface_get_arrays(k)
  var vs=a[Mesh.ARRAY_VERTEX]
  var ws=a[Mesh.ARRAY_WEIGHTS]
  var bs=a[Mesh.ARRAY_BONES]
  if vs.is_empty() or ws.size()!=bs.size() or ws.size()%vs.size()!=0:return {"status":"HOLD arrays"}
  var stride=int(ws.size()/float(vs.size()))
  if stride not in [4,8]:return {"status":"HOLD stride"}
  for i in vs.size():
   var point=Vector3.ZERO
   var total=0.0
   var lower=true
   for q in stride:
    var w=float(ws[i*stride+q])
    if not is_finite(w) or w<0 or w>1:return {"status":"HOLD weight"}
    if w==0:continue
    var ix=int(bs[i*stride+q])
    if ix<0 or ix>=transforms.size():return {"status":"HOLD index"}
    if names[ix] not in allowed:lower=false
    point+=(transforms[ix]*vs[i])*w
    total+=w
   if absf(total-1)>.0001 or not point.is_finite():return {"status":"HOLD skin point"}
   if lower:
    ids.append([k,i])
    arr.append(point)
    lo=lo.min(point);hi=hi.max(point)
 if arr.is_empty():return {"status":"HOLD no lower-only weighted points"}
 return {"status":"PASS","ids":ids,"points":arr,"count":arr.size(),"min":xyz(lo),"max":xyz(hi)}
func gpu_points(m:MeshInstance3D)->PackedVector3Array:
 var baked=m.bake_mesh_from_current_skeleton_pose()
 var pts=PackedVector3Array()
 if baked==null or baked.get_surface_count()!=m.mesh.get_surface_count() or tri_count(baked)!=3574:return pts
 for k in baked.get_surface_count():
  var verts=baked.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]
  for v in verts:pts.append(m.global_transform*v)
 return pts
func projected_bounds(pts:PackedVector3Array,right:Vector3,up:Vector3,front:Vector3)->AABB:
 var lo=Vector3(INF,INF,INF)
 var hi=Vector3(-INF,-INF,-INF)
 for v in pts:
  if not v.is_finite():return AABB()
  var p=Vector3(v.dot(right),v.dot(up),v.dot(front))
  lo=lo.min(p);hi=hi.max(p)
 return AABB(lo,hi-lo)
func gpu_hash(pts:PackedVector3Array)->String:
 return pts.to_byte_array().hex_encode().sha256_text()
func run():
 var args=OS.get_cmdline_user_args()
 if not req(args.size()==7,"full51 candidate, actual target log, actual full51 technical receipt, upright graphical receipt, fresh output directory, direct donor key reference, actual direct donor key witness log"):quit(8);return
 if not req(FileAccess.get_sha256(args[2])==TECH_SHA and FileAccess.get_sha256(args[3])==UPRIGHT_SHA,"exact prior Idle_Attack technical and upright graphic receipts"):quit(8);return
 var tech=JSON.parse_string(FileAccess.get_file_as_string(args[2]))
 var upright=JSON.parse_string(FileAccess.get_file_as_string(args[3]))
 var output=args[4]
 if not req(tech is Dictionary and tech.get("status")=="ACTUAL_51_ORIGINAL_SOURCE_KEY_UPPER_BODY_NATIVE_SKIN_TECHNICAL_PASS_VISUAL_HOLD" and tech.get("source")==SOURCE and tech.get("donor")==DONOR and tech.get("candidate_sha256")==JSON_PIN and tech.get("exact_source_clip")=="Idle_Attack" and tech.get("source_target_original_clip")=="Take 001" and tech.get("bones")==57 and tech.get("binds")==44 and tech.get("triangles")==3574 and tech.get("vertices")==2169 and tech.get("source_geometry_arrays_sha256")==NATIVE_MESH_SHA and tech.get("original_actual_lower_only_vertex_count")==468 and tech.get("rows").size()==51 and tech.get("actual_target_bone_key_comparisons")==2907 and tech.get("actual_target_weighted_vertex_key_samples")==110619 and tech.get("actual_exact_lower_vertex_key_samples")==23868 and tech.get("direct_source_reference_sha256")==DIRECT_REF_PIN and tech.get("direct_native_key_witness_sha256")==DIRECT_NATIVE_PIN and tech.get("no_animation_export")==true,"actual exact native Idle_Attack 51 source-key scope"):quit(8);return
 for row in tech.rows:
  if not req(row.actual_lower_joint_anchor_error_max==0.0 and row.actual_lower_only_weighted_vertex_count==468 and row.actual_lower_only_native_vertex_error_max==0.0 and row.actual_full_body_floor_delta==0.0,"exact prior lower anchor zero drift"):quit(8);return
 if not req(upright is Dictionary and upright.get("status")=="ACTUAL_NATIVE_ORIGINAL_THREE_CLIPS_UPRIGHT_FRAME_CAPTURE_PASS_ART_REVIEW_PENDING" and upright.get("all_pose_hashes_exact_prior_R002_required")==true and upright.get("source_zip_sha256")=="062733d16d1ac3146fd82de55ffadb71ab09fcad119c2f8002edae50b9d2a880" and upright.get("renderer")=="mobile" and upright["resolution"].size()==2 and upright["resolution"][0]==W and upright["resolution"][1]==H,"actual prior upright scope"):quit(8);return
 if not req(RenderingServer.get_current_rendering_method()=="mobile" and DisplayServer.get_name()!="headless" and not DirAccess.dir_exists_absolute(output) and not FileAccess.file_exists(output),"actual visible Mobile renderer and fresh output"):quit(8);return
 root.size=Vector2i(W,H)
 var previous_walk={}
 for row in upright.clips:
  if row.source_role=="walk":previous_walk=row
 if not req(previous_walk.get("source_fbx_sha256")==SOURCE and previous_walk.get("native_name")=="Take 001" and previous_walk.get("triangles")==3574 and previous_walk.get("bones")==57 and previous_walk.get("skin_binds")==44,"actual upright source walk role"):quit(8);return
 if not req(FileAccess.get_sha256(args[0])==JSON_PIN and FileAccess.get_sha256(args[1])==TARGET_LOG_PIN,"exact actual candidate and source snapshot bytes"):quit(8);return
 if not req(FileAccess.get_sha256(args[5])==DIRECT_REF_PIN and FileAccess.get_sha256(args[6])==DIRECT_NATIVE_PIN,"exact direct donor raw source keys/native witness hashes"):quit(8);return
 var can=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
 var direct=JSON.parse_string(FileAccess.get_file_as_string(args[5]))
 var original={}
 for line in FileAccess.get_file_as_string(args[1]).split("\n"):
  if line.begins_with("RIG_SNAPSHOT_JSON "):original=JSON.parse_string(line.substr(18))
 if not req(can is Dictionary and original is Dictionary and can.get("status")=="SOURCE_DRIVEN_IDLE_ATTACK_51_ORIGINAL_KEYS_R002_EXACT_LOWER_WALK0_ANCHOR_NOT_NATIVE_PASS" and can.get("target_source")==SOURCE and can.get("donor_source")==DONOR and can.get("source_clip")=="Idle_Attack" and can.get("frames",[]).size()==51 and int(can.get("source_key_count",0))==51 and can.get("source_exact_times_s",[]).size()==51 and absf(float(can.get("duration_s",0))-1.66666662693024)<1e-7,"exact private 51 original source-key scope"):quit(8);return
 if not req(direct is Dictionary and direct.get("source_sha256")==DONOR and direct.get("clip")=="Idle_Attack" and int(direct.get("source_keys",0))==51 and direct.get("frames",[]).size()==51 and can.get("direct_source_reference_sha256")==DIRECT_REF_PIN and can.get("direct_native_key_witness_sha256")==DIRECT_NATIVE_PIN,"exact direct donor source key provenance"):quit(8);return
 if not req(can.get("exact_lower_walk0_anchor_names",[])==LOWER and can.get("exact_lower_walk0_local_translation",{}).size()==15,"exact full authored lower anchor declaration"):quit(8);return
 if not req(original.get("sha256")==SOURCE and original.get("bones",[]).size()==57 and original.get("skin_binds",[]).size()==44 and original.get("clips",[]).size()==1,"exact prior native target source"):quit(8);return
 var path="res://assets/walk.fbx"
 if not req(FileAccess.get_sha256(path)==SOURCE,"exact source FBX"):quit(8);return
 var pack=load(path) as PackedScene
 if not req(pack!=null,"native source scene"):quit(8);return
 var node=pack.instantiate()
 root.add_child(node)
 await process_frame
 var sk=node.find_children("*","Skeleton3D",true,false)
 var ap=node.find_children("*","AnimationPlayer",true,false)
 var meshes=node.find_children("*","MeshInstance3D",true,false)
 if not req(sk.size()==1 and ap.size()==1 and meshes.size()==1,"exact original source scene roles"):quit(8);return
 var s=sk[0] as Skeleton3D
 var p=ap[0] as AnimationPlayer
 var b=meshes[0] as MeshInstance3D
 if not req(s.get_bone_count()==57 and b.skin!=null and b.skin.get_bind_count()==44 and tri_count(b.mesh)==3574 and p.get_animation_list().size()==1 and p.has_animation("Take 001"),"native source structure"):quit(8);return
 var a=p.get_animation("Take 001")
 if not req(absf(a.length-1.43333327770233)<1e-7 and a.get_track_count()==56,"original authored walk0"):quit(8);return
 var geometry_pin=mesh_sha(b.mesh)
 if not req(geometry_pin==NATIVE_MESH_SHA,"actual prior source native mesh array hash"):quit(8);return
 var bones0=[]
 var binds0=[]
 for i in s.get_bone_count():
  var v=original.bones[i]
  if not req(String(s.get_bone_name(i))==v.name and s.get_bone_parent(i)==int(v.parent) and same_tx(s.get_bone_rest(i),unpack_tx(v.local_rest),1e-7,1e-6),"exact actual original native rest "+String(s.get_bone_name(i))):quit(8);return
  bones0.append(s.get_bone_rest(i))
 for i in b.skin.get_bind_count():
  var v=original.skin_binds[i]
  if not req(b.skin.get_bind_bone(i)==int(v.bone) and String(b.skin.get_bind_name(i))==v.name and same_tx(b.skin.get_bind_pose(i),unpack_tx(v.transform),1e-7,1e-6),"exact original bind "+str(i)):quit(8);return
  binds0.append(b.skin.get_bind_pose(i))
 if not req(same_tx(s.global_transform,unpack_tx(original.skeleton_global),1e-7,1e-6) and same_tx(b.global_transform,unpack_tx(original.body_global),1e-7,1e-6),"native source scene transforms"):quit(8);return
 original_pose(p,s)
 var anchor=[]
 var native_reflections=[]
 for i in s.get_bone_count():
  var name=String(s.get_bone_name(i))
  var expected=unpack_tx(original.clips[0].frames[0].world_bone_poses[i])
  if not req(same_tx(s.global_transform*s.get_bone_global_pose(i),expected,1e-6,2e-6),"actual walk0 anchor pose "+name):quit(8);return
  anchor.append(s.get_bone_pose(i))
  if s.get_bone_pose(i).basis.determinant()<0:native_reflections.append(name)
 if not req(native_reflections.size()==6 and can.source_parent_relative_terminal_reflections_preserve.size()==6,"six original reflected terminal Nubs"):quit(8);return
 for name in REFLECTED:
  if not req(name in native_reflections and name in can.source_parent_relative_terminal_reflections_preserve and name not in MAPPED,"exact reflected terminal role "+name):quit(8);return
 var original_bounds=body_bounds(b)
 var original_lower=lower_points(b,s)
 if not req(original_bounds.get("status")=="PASS" and original_bounds.get("vertex_count")==2169 and original_bounds.get("triangles")==3574 and original_lower.get("status")=="PASS" and original_lower.get("count")==468,"actual source CPU weighted geometry and exact468 lower-only vertices"):quit(8);return
 if not req((vec(original_bounds.min)-vec(original.clips[0].frames[0].body_bounds.min)).length()<1e-6 and (vec(original_bounds.max)-vec(original.clips[0].frames[0].body_bounds.max)).length()<1e-6,"exact source native weighted anchor bounds"):quit(8);return
 # Original native source material not modified; this is the exact previous diagnostic
 # diffuse alias only, used as per-instance override, not a source material rewrite.
 if not req(FileAccess.get_sha256("res://assets/difusse.jpg")==DIFFUSE_SHA,"exact original diffuse texture"):quit(8);return
 var texture=load("res://assets/difusse.jpg") as Texture2D
 if not req(texture!=null and texture.get_width()==2048 and texture.get_height()==2048,"exact diagnostic diffuse texture decode"):quit(8);return
 var material=StandardMaterial3D.new()
 material.albedo_texture=texture
 material.roughness=.78
 material.normal_enabled=false
 material.metallic=0.0
 b.material_override=material
 var env=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 env.environment.background_color=Color(.065,.073,.08)
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=Color(.7,.76,.82)
 env.environment.ambient_light_energy=.62
 root.add_child(env)
 var cam=Camera3D.new()
 cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 root.add_child(cam)
 cam.current=true
 var key=DirectionalLight3D.new()
 key.light_energy=1.25
 key.shadow_enabled=false
 root.add_child(key)
 var fill=DirectionalLight3D.new()
 fill.light_energy=.5
 root.add_child(fill)
 var basis=b.global_transform.basis.orthonormalized()
 var front=(-basis.x-basis.y*.14+basis.z*.08).normalized()
 var old_up=basis.z.normalized()
 var old_right=old_up.cross(front).normalized()
 var up=-old_right
 var right=up.cross(front).normalized()
 up=front.cross(right).normalized()
 if not req(str(front)==previous_walk.native_hierarchy.source_front_diagnostic and str(up)==previous_walk.native_hierarchy.source_up_diagnostic,"exact actual upright view directions; no asset turn"):quit(8);return
 original_pose(p,s)
 await process_frame
 await RenderingServer.frame_post_draw
 var anchor_gpu=gpu_points(b)
 if not req(anchor_gpu.size()==2169,"actual original walk0 native skinned vertices"):quit(8);return
 var original_bb=projected_bounds(anchor_gpu,right,up,front)
 if not req(original_bb.size.x>0 and original_bb.size.y>0,"finite original posed mesh bounds"):quit(8);return
 var all_bb=original_bb
 var preflight:Array[Dictionary]=[{"kind":"original_walk0","source_time":0.0,"gpu_pose_hash":gpu_hash(anchor_gpu),"projected_bounds":str(original_bb)}]
 var rows=[]
 for sample_index in range(51):
  var row=can.frames[sample_index]
  if not req(float(row.t_s)==float(direct.frames[sample_index].time) and float(row.t_s)==float(can.source_exact_times_s[sample_index]) and row.expected_world_bone_transforms.size()==57 and row.mapped_local_rotation_columns.size()==9,"exact 51 original authored key timestamps/mapped roles"):quit(8);return
  original_pose(p,s)
  # No copied donor translations; exact native original local rest offsets only.
  for i in s.get_bone_count():
   var name=String(s.get_bone_name(i))
   if name in LOWER:
    if not req(can.exact_lower_walk0_local_translation.has(name) and (s.get_bone_pose(i).origin-vec(can.exact_lower_walk0_local_translation[name])).length()<1e-7 and same_tx(s.get_bone_pose(i),anchor[i],1e-7,1e-6),"exact original lower authored position and pose "+name):quit(8);return
   elif s.get_bone_parent(i)>=0:
    if not req(can.exact_target_local_rest_translation.has(name) and (vec(can.exact_target_local_rest_translation[name])-bones0[i].origin).length()<1e-7,"source upper rest offset pin "+name):quit(8);return
    s.set_bone_pose_position(i,bones0[i].origin)
   if name in MAPPED:
    if not req(row.mapped_local_rotation_columns.has(name),"exact mapped bone "+name):quit(8);return
    var q=bas(row.mapped_local_rotation_columns[name])
    if not req(q.is_finite() and absf(q.determinant()-1)<2e-5 and matrix_error(q,q.orthonormalized())<2e-5,"proper mapped native rotation "+name):quit(8);return
    s.set_bone_pose_rotation(i,q.get_rotation_quaternion())
  s.force_update_all_bone_transforms()
  var max_pos_error=0.0
  var max_rot_error=0.0
  var max_lower_joint=0.0
  var max_length_error=0.0
  for i in s.get_bone_count():
   var name=String(s.get_bone_name(i))
   var actual=s.global_transform*s.get_bone_global_pose(i)
   var expected=unpack_tx(row.expected_world_bone_transforms[i])
   max_pos_error=maxf(max_pos_error,(actual.origin-expected.origin).length())
   max_rot_error=maxf(max_rot_error,matrix_error(actual.basis,expected.basis))
   if s.get_bone_parent(i)>=0:
    var length_ref=anchor[i].origin.length() if name in LOWER else bones0[i].origin.length()
    max_length_error=maxf(max_length_error,absf(s.get_bone_pose(i).origin.length()-length_ref))
   if name in REFLECTED:
    if not req(s.get_bone_pose(i).basis.determinant()<0 and matrix_error(s.get_bone_pose(i).basis,anchor[i].basis)<2e-6,"preserve actual signed terminal Nub "+name):quit(8);return
   if name in LOWER:
    var original_global=unpack_tx(original.clips[0].frames[0].world_bone_poses[i])
    max_lower_joint=maxf(max_lower_joint,(actual.origin-original_global.origin).length())
    if not req(same_tx(s.get_bone_pose(i),anchor[i],1e-7,1e-6) and same_tx(actual,original_global,1e-6,2e-6),"exact complete lower source walk0 local/world pose "+name):quit(8);return
   if not req(s.get_bone_rest(i)==bones0[i],"source bone rest unchanged "+name):quit(8);return
  if not req(max_pos_error<1e-5 and max_rot_error<2e-5 and max_lower_joint<4e-5 and max_length_error<1e-7 and same_tx(s.get_bone_pose(0),anchor[0],1e-7,1e-6),"all 57 actual native transforms and fixed lower body source root/lengths sample "+str(sample_index)):quit(8);return
  for i in b.skin.get_bind_count():
   if not req(b.skin.get_bind_pose(i)==binds0[i] and b.skin.get_bind_count()==44,"source skin bind unchanged"):quit(8);return
  if not req(mesh_sha(b.mesh)==geometry_pin and tri_count(b.mesh)==3574,"source vertex UV/weights/indices arrays unchanged"):quit(8);return
  var bounds=body_bounds(b)
  var low=lower_points(b,s)
  if not req(bounds.get("status")=="PASS" and bounds.get("vertex_count")==2169 and bounds.get("triangles")==3574 and low.get("status")=="PASS" and low.ids==original_lower.ids,"actual weighted source body and same exact lower-only vertex mask"):quit(8);return
  var footprint_error=0.0
  for i in low.points.size():footprint_error=maxf(footprint_error,(low.points[i]-original_lower.points[i]).length())
  var floor_error=absf(float(bounds.min[1])-float(original_bounds.min[1]))
  if not req(footprint_error==0.0 and floor_error==0.0,"actual source lower-only weighted vertex and full-body floor footprint tolerance sample "+str(sample_index)):quit(8);return
  await process_frame
  await RenderingServer.frame_post_draw
  var pts=gpu_points(b)
  if not req(pts.size()==2169,"actual deformed native candidate vertex count "+str(sample_index)):quit(8);return
  var bb=projected_bounds(pts,right,up,front)
  if not req(bb.size.x>0 and bb.size.y>0,"finite candidate projected geometry "+str(sample_index)):quit(8);return
  all_bb=all_bb.merge(bb)
  preflight.append({"kind":"retarget_idle_attack_pose","source_sample":sample_index,"source_time":row.t_s,"gpu_pose_hash":gpu_hash(pts),"projected_bounds":str(bb)})
  if not req(tech.rows[sample_index].source_sample==sample_index and absf(tech.rows[sample_index].source_time_s-row.t_s)<1e-7 and (vec(tech.rows[sample_index].actual_cpu_weighted_body_bounds.min)-vec(bounds.min)).length()<1e-6 and (vec(tech.rows[sample_index].actual_cpu_weighted_body_bounds.max)-vec(bounds.max)).length()<1e-6 and footprint_error==0.0 and floor_error==0.0,"actual candidate CPU bounds and exact lower contact match prior native Idle_Attack "+str(sample_index)):quit(8);return
  rows.append({"source_sample":sample_index,"source_time_s":row.t_s,"actual_all57_world_position_error_max":max_pos_error,"actual_all57_matrix_column_error_max":max_rot_error,"actual_lower_joint_anchor_error_max":max_lower_joint,"actual_mixed_lower_source_pose_upper_rest_length_error_max":max_length_error,"actual_lower_only_weighted_vertex_count":low.count,"actual_lower_only_native_vertex_error_max":footprint_error,"actual_full_body_floor_delta":floor_error,"actual_cpu_weighted_body_bounds":bounds,"actual_lower_min":low.min,"actual_lower_max":low.max,"actual_left_wrist":xyz((s.global_transform*s.get_bone_global_pose(s.find_bone("Bip01 L Hand"))).origin),"actual_right_wrist":xyz((s.global_transform*s.get_bone_global_pose(s.find_bone("Bip01 R Hand"))).origin)})
 if not req(FileAccess.get_sha256(path)==SOURCE and FileAccess.get_sha256(args[0])==JSON_PIN and FileAccess.get_sha256(args[1])==TARGET_LOG_PIN and FileAccess.get_sha256(args[5])==DIRECT_REF_PIN and FileAccess.get_sha256(args[6])==DIRECT_NATIVE_PIN and mesh_sha(b.mesh)==geometry_pin and rows.size()==51,"all exact pins and original geometry untouched after 51 source-key pose tests"):quit(8);return
 # Actual common framing across original control and every 51 exact source key; no interpolation or new clip generated.
 var center=all_bb.position+all_bb.size*.5
 var target=right*center.x+up*center.y+front*center.z
 var size=maxf(float(previous_walk.camera_ortho_size),maxf(all_bb.size.y,all_bb.size.x*float(H)/W)*1.42)
 if not req(is_finite(size) and size>.01,"finite common camera framing"):quit(8);return
 cam.size=size
 cam.near=.001
 cam.far=maxf(100.0,size*50)
 cam.position=target+front*size*3
 cam.look_at(target,up)
 key.position=target+(front+up*.65)*size*2
 key.look_at(target,up)
 fill.position=target+(front-up*.2+up.cross(front)*.8)*size*2
 fill.look_at(target,up)
 if not req(DirAccess.make_dir_absolute(output)==OK,"fresh actual capture directory"):quit(8);return
 var files:Array[Dictionary]=[]
 var film_frames:Array[Dictionary]=[]
 var film_dir=output.path_join("frames")
 if not req(DirAccess.make_dir_absolute(film_dir)==OK,"fresh exact-source film frame directory"):quit(8);return
 for i in range(52):
  original_pose(p,s)
  if i>0:
   var row=can.frames[i-1]
   # Same exact native R002 pose application; no source clip or interpolation generated.
   for j in s.get_bone_count():
    var name=String(s.get_bone_name(j))
    if name in LOWER:
     if not req(same_tx(s.get_bone_pose(j),anchor[j],1e-7,1e-6),"preserve lower original on graphic replay"):quit(8);return
    elif s.get_bone_parent(j)>=0:
     s.set_bone_pose_position(j,bones0[j].origin)
    if name in MAPPED:
     s.set_bone_pose_rotation(j,bas(row.mapped_local_rotation_columns[name]).get_rotation_quaternion())
   s.force_update_all_bone_transforms()
   for j in s.get_bone_count():
    if not req(same_tx(s.global_transform*s.get_bone_global_pose(j),unpack_tx(row.expected_world_bone_transforms[j]),1e-5,2e-5),"exact prior 57 world poses on graphic replay"):quit(8);return
  await process_frame
  await RenderingServer.frame_post_draw
  var pts=gpu_points(b)
  if not req(pts.size()==2169 and gpu_hash(pts)==preflight[i].gpu_pose_hash,"exact native deformed geometry graphic replay "+str(i)):quit(8);return
  var img=root.get_texture().get_image()
  if not req(img!=null and img.get_width()==W and img.get_height()==H,"actual Mobile framebuffer"):quit(8);return
  var filename="original-walk0.png" if i==0 else "frames/f%03d.png"%(i-1)
  var fp=output.path_join(filename)
  if not req(img.save_png(fp)==OK and FileAccess.file_exists(fp),"native still "+filename):quit(8);return
  var rec=preflight[i].duplicate()
  rec["file"]=filename
  rec["sha256"]=FileAccess.get_sha256(fp)
  files.append(rec)
  if i>0:film_frames.append(rec)
 if not req(mesh_sha(b.mesh)==NATIVE_MESH_SHA and FileAccess.get_sha256(path)==SOURCE and FileAccess.get_sha256(args[0])==JSON_PIN and FileAccess.get_sha256(args[5])==DIRECT_REF_PIN and FileAccess.get_sha256(args[6])==DIRECT_NATIVE_PIN and film_frames.size()==51,"original source mesh/model and candidate unchanged after 51 exact source-key replays"):quit(8);return
 var result={"status":"ACTUAL_NATIVE_51_ORIGINAL_SOURCE_KEY_RETARGET_VISUAL_FILM_WITNESS_ART_REVIEW_PENDING","candidate_sha256":JSON_PIN,"actual_prior_idle_attack_native_technical_receipt_sha256":TECH_SHA,"prior_exact_upright_graphical_receipt_sha256":UPRIGHT_SHA,"source_fbx_sha256":SOURCE,"donor_source_sha256":DONOR,"source_geometry_arrays_sha256":NATIVE_MESH_SHA,"diffuse_sha256":DIFFUSE_SHA,"original_target_clip":"Take 001 walk0 only","donor_authored_clip":"Idle_Attack","exact_51_original_authored_source_key_samples":true,"source_time_span_s":can.duration_s,"film_fps":30,"film_frame_count":51,"container_duration_s_at_30fps":51.0/30.0,"terminal_sample_once":true,"direct_source_reference_sha256":DIRECT_REF_PIN,"direct_native_key_witness_sha256":DIRECT_NATIVE_PIN,"no_interpolation_no_animation_export":true,"renderer":"mobile","resolution":[W,H],"source_display_scale_not_physical":true,"camera_front":str(front),"camera_up":str(up),"camera_ortho_size":size,"common_native_gpu_projected_bounds":str(all_bb),"same_comparison_camera_for_original_control_and_all_51":true,"source_triangles":3574,"source_vertices":2169,"source_bones":57,"source_skin_binds":44,"lower_only_source_vertices":468,"technical_rows":rows,"actual_frames":files,"film_frames":film_frames,"art_status":"HOLD pending direct actual pose quality review"}
 var f=FileAccess.open(output.path_join("capture_receipt.json"),FileAccess.WRITE)
 if not req(f!=null,"receipt output"):quit(8);return
 f.store_string(JSON.stringify(result,"  "))
 f.close()
 print("PRIVATE_IDLE_ATTACK_51_SOURCE_KEY_VISUAL_FILM_PASS ",output)
 quit(0)
