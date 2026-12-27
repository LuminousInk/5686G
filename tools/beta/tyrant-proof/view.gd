extends SceneTree
# Exact author Unvanquished Tyrant private Mobile preview. No game/physics/wave/sound.
# --path <isolated project> --rendering-method mobile --resolution 640x480 --script res://capture_tyrant.gd -- <actual native proof.json> <expected proof sha256> <new absolute out directory> <actual previous R002 graphical receipt.json>
const W=640
const H=480
const FPS=12
const GLB_PATH="res://Tyrant-Source-2k-Diagnostic.glb"
const GLB_SHA="d45c4a43d6d9029f2bc622a58735483b204eb69b766f3d291c140d0ac7775831"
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
 if not require(arg.size()==4,"prior native witness JSON + exact proof SHA + fresh output + exact R002 graphical receipt"):quit(8);return
 var proof_path=arg[0]
 var out=arg[2]
 const OLD_SHA="349419b8b33c10d9cf1bb4d8b82565f37d6fe8d38458e0b7765bd99585918935"
 if not require(FileAccess.get_sha256(arg[3])==OLD_SHA,"actual prior graphical receipt SHA"):quit(8);return
 var old=JSON.parse_string(FileAccess.get_file_as_string(arg[3]))
 if not require(old is Dictionary and old.get("status")=="ACTUAL_TYRANT_ORIGINAL_FIVE_CLIPS_MOBILE_CAPTURE_PASS_ART_REVIEW_PENDING" and old.get("exact_private_glb_sha256")==GLB_SHA and old.get("source_iqe_sha256")==IQE_SHA and old.get("prior_native_pose_witness_sha256")==arg[1] and old.get("native_import")=="GLTFDocument runtime generate_scene(state,120,false,false)" and old.get("renderer")=="mobile" and old.get("fps")==FPS and old.get("resolution") is Array and old["resolution"].size()==2 and old["resolution"][0]==W and old["resolution"][1]==H,"exact prior actual graphical scope"):quit(8);return
 var old_by_id:Dictionary={}
 for row in old["clips"]:old_by_id[row["source_role"]]=row
 if not require(old_by_id.size()==5,"exact prior five clips"):quit(8);return
 if not require(FileAccess.get_sha256(proof_path)==arg[1],"prior native proof SHA"):quit(8);return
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
  if not require(mat!=null and mat.albedo_texture!=null and mat.albedo_texture.get_width()==2048 and mat.albedo_texture.get_height()==2048 and not mat.normal_enabled,"source diffuse-only 2K exact derivative material"):quit(8);return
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
 var receipt={"status":"HOLD-until-complete","renderer":"mobile","godot":Engine.get_version_info(),"source_iqe_sha256":IQE_SHA,"exact_private_glb_sha256":GLB_SHA,"native_import":"GLTFDocument runtime generate_scene(state,120,false,false)","prior_R002_graphical_receipt_sha256":OLD_SHA,"all101_prior_native_pose_hashes_AABB_and_camera_match":true,"lighting_only":{"background":[.19,.19,.19],"ambient_rgb":[.9,.9,.9],"ambient_energy":1.4,"key_energy":2.8,"fill_energy":1.2,"source_material_unchanged":true},"prior_native_pose_witness_sha256":arg[1],"source_license":"CC BY-SA 4.0; official Unvanquished asset; private preview; distribution HOLD","display_height_m":2.8,"display_scale_not_canonical":true,"original_source_triangles":9738,"native_bone_count":63,"native_bind_aabb":str(bind_aabb),"native_deformed_union_projected":str(AABB(all_lo,all_hi-all_lo)),"camera_view_direction":str(front),"camera_ortho_size":camera_size,"fps":FPS,"resolution":[W,H],"visual_note":"2K resized source diffuse only, original UV/orientation visual review pending; no original shader parity, no physics/floor/world, no model/animation edits or game release","clips":[]}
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
 receipt.status="ACTUAL_TYRANT_LIGHTING_ONLY_R003_MOBILE_CAPTURE_PASS_ART_REVIEW_PENDING"
 var f=FileAccess.open(out.path_join("capture_receipt.json"),FileAccess.WRITE)
 if not require(f!=null,"capture receipt"):quit(8);return
 f.store_string(JSON.stringify(receipt,"  "))
 f.close()
 print("ACTUAL_TYRANT_MOBILE_CAPTURE_PASS ",out)
 quit(0)
