extends SceneTree
# Exact author Unvanquished Tyrant R004 source material-only Mobile preview. No game/physics/wave/sound.
# --path <isolated project> --rendering-method mobile --resolution 640x480 --script res://capture_tyrant.gd -- <actual native proof.json> <expected proof sha256> <new absolute out directory> <actual previous R003 graphical receipt.json> <actual variant tangent-role PASS JSON> <actual material proof SHA>
const W=640
const H=480
const FPS=12
const GLB_PATH="res://Tyrant-R004-Source-Material.glb"
const GLB_SHA="7189699b863e83599091ad7f69e0e8e9529aafc6586e3796742c01020141f55f"
const BASE_SHA="d45c4a43d6d9029f2bc622a58735483b204eb69b766f3d291c140d0ac7775831"
const BASE_POSE_SHA="4fe6e7cc03e5627e8fb423c2ddd031494bc04c62125269b576f21339d3a4ae3e"
const IQE_SHA="381ab456bdf931a40fed2cef33a4492c7006d45a2b4010d073cd92d4aa14855e"
const ALL={"stand":[241,60],"walk":[61,60],"run":[21,60],"attack":[31,60],"attack2":[33,60],"attack3":[36,60],"pain1":[41,60],"pain2":[41,60],"die":[155,60],"die2":[155,120],"die3":[155,120]}
const SHOW=["stand","walk","run","attack","die"]
func require(ok:bool,message:String)->bool:
 if not ok:push_error("HOLD "+message)
 return ok
func _initialize()->void:
 call_deferred("run")
func triangle_count(m:Mesh)->int:
 var n=0
 var arr=m as ArrayMesh
 if arr==null:return -1
 for i in arr.get_surface_count():
  if arr.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES:return -1
  var a=arr.surface_get_arrays(i)
  var ix=a[Mesh.ARRAY_INDEX]
  n+=int((ix.size() if not ix.is_empty() else a[Mesh.ARRAY_VERTEX].size())/3)
 return n
func actual_posed_vertices(m:MeshInstance3D)->PackedVector3Array:
 var baked=m.bake_mesh_from_current_skeleton_pose()
 if baked==null or triangle_count(baked)!=triangle_count(m.mesh):
  return PackedVector3Array()
 var out=PackedVector3Array()
 for i in baked.get_surface_count():
  var vs=baked.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
  for v in vs:out.append(m.global_transform*v)
 return out
func limits(points:PackedVector3Array,right:Vector3,up:Vector3,front:Vector3)->AABB:
 var lo=Vector3(INF,INF,INF)
 var hi=Vector3(-INF,-INF,-INF)
 for p in points:
  var q=Vector3(p.dot(right),p.dot(up),p.dot(front))
  lo=Vector3(minf(lo.x,q.x),minf(lo.y,q.y),minf(lo.z,q.z))
  hi=Vector3(maxf(hi.x,q.x),maxf(hi.y,q.y),maxf(hi.z,q.z))
 return AABB(lo,hi-lo)
func set_pose(ap:AnimationPlayer,sk:Skeleton3D,t:float)->void:
 ap.seek(t,true)
 sk.force_update_all_bone_transforms()
func run()->void:
 var arg=OS.get_cmdline_user_args()
 if not require(arg.size()==6,"variant native pose witness + exact proof SHA + fresh output + exact R003 graphical receipt + native material PASS JSON + exact SHA"):quit(8);return
 var proof_path=arg[0]
 var out=arg[2]
 const OLD_SHA="3fb495ce045c4f1421783c50bfaae76b1d15962dc41cbadcf300e3dca9ff3422"
 if not require(FileAccess.get_sha256(arg[3])==OLD_SHA,"actual prior graphical receipt SHA"):quit(8);return
 var old=JSON.parse_string(FileAccess.get_file_as_string(arg[3]))
 if not require(old is Dictionary and old.get("status")=="ACTUAL_TYRANT_LIGHTING_ONLY_R003_MOBILE_CAPTURE_PASS_ART_REVIEW_PENDING" and old.get("exact_private_glb_sha256")==BASE_SHA and old.get("source_iqe_sha256")==IQE_SHA and old.get("prior_native_pose_witness_sha256")==BASE_POSE_SHA and old.get("all101_prior_native_pose_hashes_AABB_and_camera_match")==true and old.get("native_import")=="GLTFDocument runtime generate_scene(state,120,false,false)" and old.get("renderer")=="mobile" and old.get("fps")==FPS and old.get("resolution") is Array and old["resolution"].size()==2 and old["resolution"][0]==W and old["resolution"][1]==H,"exact prior actual graphical scope"):quit(8);return
 var light=old.get("lighting_only")
 if not require(light is Dictionary and light.get("source_material_unchanged")==true and light.get("ambient_energy")==1.4 and light.get("key_energy")==2.8 and light.get("fill_energy")==1.2 and light.get("background") is Array and light["background"].size()==3 and light["background"][0]==.19 and light["background"][1]==.19 and light["background"][2]==.19 and light.get("ambient_rgb") is Array and light["ambient_rgb"].size()==3 and light["ambient_rgb"][0]==.9 and light["ambient_rgb"][1]==.9 and light["ambient_rgb"][2]==.9,"exact prior R003 diagnostic lighting"):quit(8);return
 if not require(arg[5]=="c491a2e27076b79c01f017e456f6c9b77fe3f2cf5a58eab95e81071a4cf3a393" and FileAccess.get_sha256(arg[4])==arg[5],"actual native variant tangent-role proof SHA"):quit(8);return
 var mp=JSON.parse_string(FileAccess.get_file_as_string(arg[4]))
 # Material witness output JSON payload from exact TYRANT_R004_TANGENT_ROLE_PASS sentinel only.
 # Root must materialize actual successful log payload; no synthetic receipt.
 if not require(mp is Dictionary and mp.get("variant_sha256")==GLB_SHA and mp.get("native_import")=="GLTFDocument.generate_scene(state,120,false,false)" and mp.get("vertices")==6103 and mp.get("unmatched")==0 and mp.get("sign_mismatch")==0 and mp.get("residual_fail")==0 and mp.get("octahedral_native_quantization_only")==true and mp.get("original_shader_parity")==false and absf(float(mp.get("head_alpha_cutoff",0.0))-128.0/255.0)<.0000001,"exact native material tangent/role PASS evidence"):quit(8);return
 for k in ["max_position_error_m","max_uv_error","max_raw_normal_delta","max_raw_tangent_delta","max_raw_bitangent_delta","max_predicted_normal_delta","max_predicted_tangent_delta","max_predicted_bitangent_delta"]:
  if not require(mp.has(k) and is_finite(float(mp[k])) and float(mp[k])>=0.0,"actual native material numeric proof "+k):quit(8);return
 for k in ["max_position_error_m","max_uv_error","max_predicted_normal_delta","max_predicted_tangent_delta","max_predicted_bitangent_delta"]:
  if not require(mp[k]==0.0,"actual native material zero predicted residual "+k):quit(8);return
 var old_by_id:Dictionary={}
 for row in old["clips"]:old_by_id[row["source_role"]]=row
 if not require(old_by_id.size()==5,"exact prior five clips"):quit(8);return
 if not require(arg[1]=="b0b45cbc6a5e9f198377e0a0db26a88227d7b437cf948906aefbd5c4eef8a143" and FileAccess.get_sha256(proof_path)==arg[1],"actual variant native weighted proof SHA"):quit(8);return
 var prior=JSON.parse_string(FileAccess.get_file_as_string(proof_path))
 # Exact actual runtime pose witness, not failed editor import.
 if not require(prior is Dictionary and prior.get("status")=="PASS_TYRANT_NATIVE_SOURCE_WEIGHTED_POSES" and prior.get("glb_sha256")==GLB_SHA and prior.get("source_sha256")==IQE_SHA and prior.get("native_import")=="GLTFDocument runtime generate_scene(state,120,false,false)","actual pinned runtime pose proof PASS"):quit(8);return
 if not require(prior.get("bones")==63 and prior.get("frames")==970 and prior.get("samples")==37830 and prior.get("weighted_bones")==37 and prior.get("max_rest_position_error_m")==0.0 and prior.get("max_uv_sample_error")==0.0 and prior.get("max_pose_position_error_m")<.0000011 and prior.get("rms_pose_position_error_m")<.0000003,"actual prior independent weighted and UV proof"):quit(8);return
 if not require(prior.get("roles").size()==2 and prior.get("clips").size()==11,"actual prior source roles/takes"):quit(8);return
 var old_roles:Dictionary={}
 for row in prior["roles"]:old_roles[int(row["triangles"])]=row
 if not require(old_roles.has(4940) and old_roles.has(4798) and old_roles[4940]["mesh"]=="tyrant body" and old_roles[4798]["mesh"]=="tyrant head" and old_roles[4940]["binds"]==63 and old_roles[4798]["binds"]==63 and old_roles[4940]["native_vertices"]==3154 and old_roles[4798]["native_vertices"]==2949,"actual prior exact body/head topology"):quit(8);return
 for id in ALL:
  if not require(prior["clips"].has(id),"actual prior source take "+id):quit(8);return
  var prev=prior["clips"][id]
  if not require(prev["frames"]==ALL[id][0] and prev["fps"]==ALL[id][1] and prev["native_tracks"]==126 and prev["samples"]==ALL[id][0]*39 and absf(prev["native_duration"]-float(ALL[id][0]-1)/ALL[id][1])<.000001,"actual prior native take witness "+id):quit(8);return
 if not require(FileAccess.get_sha256(GLB_PATH)==GLB_SHA,"exact derivative GLB"):quit(8);return
 if not require(not DirAccess.dir_exists_absolute(out) and not FileAccess.file_exists(out),"new output directory only"):quit(8);return
 if not require(RenderingServer.get_current_rendering_method()=="mobile" and DisplayServer.get_name()!="headless","actual visible Godot Mobile renderer"):quit(8);return
 root.size=Vector2i(W,H)
 var world=Node3D.new()
 root.add_child(world)
 var env=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 env.environment.background_color=Color(.19,.19,.19)
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=Color(.9,.9,.9)
 env.environment.ambient_light_energy=1.4
 world.add_child(env)
 # Same tested exact runtime route. Never use the editor-optimized PackedScene.
 var document=GLTFDocument.new()
 var state=GLTFState.new()
 var ierr=document.append_from_file(ProjectSettings.globalize_path(GLB_PATH),state)
 if not require(ierr==OK,"exact native GLTFDocument append"):quit(8);return
 var inst=document.generate_scene(state,120.0,false,false)
 if not require(inst!=null,"exact native GLTFDocument runtime scene"):quit(8);return
 world.add_child(inst)
 await process_frame
 var meshes=inst.find_children("*","MeshInstance3D",true,false)
 var skeletons=inst.find_children("*","Skeleton3D",true,false)
 var players=inst.find_children("*","AnimationPlayer",true,false)
 if not require(meshes.size()==2 and skeletons.size()==1 and players.size()==1,"exact two native source meshes one skeleton one player"):quit(8);return
 var roles:Dictionary={}
 for node in meshes:
  var m=node as MeshInstance3D
  var n=triangle_count(m.mesh)
  if not require(n in [4940,4798] and not roles.has(n),"exact body/head source tris"):quit(8);return
  if not require(m.skin!=null and m.skin.get_bind_count()==63 and m.mesh.get_surface_count()==1 and m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()==int(old_roles[n]["native_vertices"]),"63 source skin binds and exact native vertices/surface each"):quit(8);return
  var mat=m.get_active_material(0) as BaseMaterial3D
  if not require(mat!=null and mat.albedo_texture!=null and mat.albedo_texture.get_width()==2048 and mat.albedo_texture.get_height()==2048 and mat.normal_enabled and mat.normal_texture!=null and mat.normal_texture.get_width()==2048 and mat.normal_texture.get_height()==2048,"source 2K diffuse+normal exact variant material"):quit(8);return
  if n==4940:
   if not require(mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.emission_enabled,"source body opaque no glow"):quit(8);return
  else:
   if not require(mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and absf(mat.alpha_scissor_threshold-128.0/255.0)<.0001 and mat.emission_enabled and mat.emission_texture!=null and mat.emission_texture.get_width()==1024 and mat.emission_texture.get_height()==1024,"source head alpha scissor + source 1K glow"):quit(8);return
  roles[n]=m
 var sk=skeletons[0] as Skeleton3D
 var ap=players[0] as AnimationPlayer
 if not require(sk.get_bone_count()==63,"63 native joint poses"):quit(8);return
 var names=ap.get_animation_list()
 if not require(names.size()==11,"exact 11 source takes only"):quit(8);return
 for id in ALL:
  if not require(ap.has_animation(id),"exact source animation "+id):quit(8);return
  var a=ap.get_animation(id)
  var expected=float(ALL[id][0]-1)/float(ALL[id][1])
  if not require(absf(a.length-expected)<.0001 and a.get_track_count()==126,"exact first-to-last key duration and 126 native tracks "+id):quit(8);return
 for id in names:
  if not require(ALL.has(str(id)),"unexpected animation "+str(id)):quit(8);return
 # Asset coordinates stay unchanged. Exporter defined display +Y up and +Z forward.
 var cam=Camera3D.new()
 cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 world.add_child(cam)
 cam.current=true
 var front=Vector3(.68,.19,1.0).normalized()
 var right=Vector3.UP.cross(front).normalized()
 var up=front.cross(right).normalized()
 var key=DirectionalLight3D.new()
 key.light_energy=2.8
 key.shadow_enabled=false
 world.add_child(key)
 var fill=DirectionalLight3D.new()
 fill.light_energy=1.2
 world.add_child(fill)
 # Exact native undeformed imported bind AABB, not inferred physical stature.
 var bind_points=PackedVector3Array()
 for n in [4940,4798]:
  var m=roles[n] as MeshInstance3D
  var b=m.get_aabb()
  for k in 8:bind_points.append(m.global_transform*b.get_endpoint(k))
 var bind_aabb=limits(bind_points,Vector3.RIGHT,Vector3.UP,Vector3.BACK)
 if not require(absf(bind_aabb.size.y-2.8)<.005 and absf(bind_aabb.position.y)<.005,"2.8m display bind extent; no body modification"):quit(8);return
 var all_lo=Vector3(INF,INF,INF)
 var all_hi=Vector3(-INF,-INF,-INF)
 var clips:Array[Dictionary]=[]
 for id in SHOW:
  var a=ap.get_animation(id)
  ap.play(id)
  ap.advance(0)
  ap.pause()
  var times:Array[float]=[]
  var hashes:Array[String]=[]
  var aabbs:Array[String]=[]
  var nframes=int(ceil(float(ALL[id][0]-1)*FPS/float(ALL[id][1])))
  var clip_lo=Vector3(INF,INF,INF)
  var clip_hi=Vector3(-INF,-INF,-INF)
  for i in range(nframes):
   # The preview samples source time; never modify author animation keys or duration.
   var t=minf(float(i)/FPS,a.length)
   times.append(t)
   set_pose(ap,sk,t)
   await process_frame
   await RenderingServer.frame_post_draw
   var pp=PackedVector3Array()
   for tris in [4940,4798]:
    var pts=actual_posed_vertices(roles[tris])
    if not require(pts.size()>0,id+" real deformed mesh vertices "+str(tris)):quit(8);return
    pp.append_array(pts)
   var bb=limits(pp,right,up,front)
   clip_lo=Vector3(minf(clip_lo.x,bb.position.x),minf(clip_lo.y,bb.position.y),minf(clip_lo.z,bb.position.z))
   clip_hi=Vector3(maxf(clip_hi.x,bb.end.x),maxf(clip_hi.y,bb.end.y),maxf(clip_hi.z,bb.end.z))
   hashes.append(pp.to_byte_array().hex_encode().sha256_text())
   aabbs.append(str(bb))
  if not require(hashes.size()>1 and hashes[0]!=hashes[int(hashes.size()/2)],id+" original source deformed geometry changes"):quit(8);return
  var priorclip=old_by_id[id]
  if not require(priorclip["frames"].size()==times.size() and priorclip["frame_count"]==nframes and absf(priorclip["duration_s"]-a.length)<.000001 and priorclip["original_pose_union"]==str(AABB(clip_lo,clip_hi-clip_lo)),id+" exact prior clip count/duration/deformed union"):quit(8);return
  for i in range(times.size()):
   var pf=priorclip["frames"][i]
   if not require(absf(float(pf["source_time"])-times[i])<.000001 and pf["native_preflight_pose_sha256"]==hashes[i] and pf["native_deformed_projected_aabb"]==aabbs[i],id+" exact prior actual pose hash and AABB "+str(i)):quit(8);return
  all_lo=Vector3(minf(all_lo.x,clip_lo.x),minf(all_lo.y,clip_lo.y),minf(all_lo.z,clip_lo.z))
  all_hi=Vector3(maxf(all_hi.x,clip_hi.x),maxf(all_hi.y,clip_hi.y),maxf(all_hi.z,clip_hi.z))
  clips.append({"id":id,"duration_s":a.length,"frame_count":nframes,"times":times,"pose_hashes":hashes,"native_deformed_projected_aabbs":aabbs,"union_projected":str(AABB(clip_lo,clip_hi-clip_lo))})
 var c=(all_lo+all_hi)*.5
 var target=right*c.x+up*c.y+front*c.z
 var camera_size=maxf(all_hi.y-all_lo.y,(all_hi.x-all_lo.x)*float(H)/W)*1.28
 if not require(is_finite(camera_size) and camera_size>.1,"finite native deformed full preview bounds"):quit(8);return
 if not require(old["native_bind_aabb"]==str(bind_aabb) and old["native_deformed_union_projected"]==str(AABB(all_lo,all_hi-all_lo)) and old["camera_view_direction"]==str(front) and absf(old["camera_ortho_size"]-camera_size)<.0000001,"actual prior exact framing and source bind/deformed bounds"):quit(8);return
 cam.size=camera_size
 cam.near=.01
 cam.far=maxf(camera_size*40,100.0)
 cam.position=target+front*camera_size*3
 cam.look_at(target,up)
 key.position=target+(front+up*.65-right*.3)*camera_size
 key.look_at(target,up)
 fill.position=target+(front+right*.9+up*.2)*camera_size
 fill.look_at(target,up)
 if not require(DirAccess.make_dir_absolute(out)==OK,"fresh output dir"):quit(8);return
 var receipt={"status":"HOLD-until-complete","renderer":"mobile","godot":Engine.get_version_info(),"source_iqe_sha256":IQE_SHA,"exact_private_glb_sha256":GLB_SHA,"native_import":"GLTFDocument runtime generate_scene(state,120,false,false)","prior_R003_graphical_receipt_sha256":OLD_SHA,"native_variant_material_tangent_role_proof_sha256":arg[5],"matched_base_glb_sha256":BASE_SHA,"all101_prior_native_pose_hashes_AABB_and_camera_match":true,"lighting_unchanged":{"background":[.19,.19,.19],"ambient_rgb":[.9,.9,.9],"ambient_energy":1.4,"key_energy":2.8,"fill_energy":1.2},"source_material_variant_only":true,"prior_native_pose_witness_sha256":arg[1],"source_license":"CC BY-SA 4.0; official Unvanquished asset; private preview; distribution HOLD","display_height_m":2.8,"display_scale_not_canonical":true,"original_source_triangles":9738,"native_bone_count":63,"native_bind_aabb":str(bind_aabb),"native_deformed_union_projected":str(AABB(all_lo,all_hi-all_lo)),"camera_view_direction":str(front),"camera_ortho_size":camera_size,"fps":FPS,"resolution":[W,H],"visual_note":"2K source diffuse+normal, source head alpha scissor and 1K glow; append-only source material variant, source position/skin/takes unchanged; no original shader parity, no physics/floor/world, no game release","clips":[]}
 for row in clips:
  var id: String=row["id"]
  var clipdir=out.path_join(id)
  if not require(DirAccess.make_dir_absolute(clipdir)==OK,id+" output directory"):quit(8);return
  ap.play(id)
  ap.advance(0)
  ap.pause()
  var frames:Array[Dictionary]=[]
  for i in range(row["times"].size()):
   var t:float=row["times"][i]
   set_pose(ap,sk,t)
   await process_frame
   await RenderingServer.frame_post_draw
   var img=root.get_texture().get_image()
   if not require(img!=null and img.get_width()==W and img.get_height()==H,id+" actual framebuffer"):quit(8);return
   var file="f%03d.png"%i
   var p=clipdir.path_join(file)
   if not require(img.save_png(p)==OK and FileAccess.file_exists(p),id+" actual frame "+file):quit(8);return
   frames.append({"file":id+"/"+file,"source_time":t,"native_preflight_pose_sha256":row["pose_hashes"][i],"native_deformed_projected_aabb":row["native_deformed_projected_aabbs"][i],"sha256":FileAccess.get_sha256(p)})
  receipt.clips.append({"source_role":id,"duration_s":row["duration_s"],"frame_count":frames.size(),"source_rate":ALL[id][1],"source_samples":ALL[id][0],"original_pose_union":row["union_projected"],"frames":frames})
 receipt.status="ACTUAL_TYRANT_SOURCE_MATERIAL_ONLY_R004_MOBILE_CAPTURE_PASS_ART_REVIEW_PENDING"
 var f=FileAccess.open(out.path_join("capture_receipt.json"),FileAccess.WRITE)
 if not require(f!=null,"capture receipt"):quit(8);return
 f.store_string(JSON.stringify(receipt,"  "))
 f.close()
 print("ACTUAL_TYRANT_MOBILE_CAPTURE_PASS ",out)
 quit(0)
