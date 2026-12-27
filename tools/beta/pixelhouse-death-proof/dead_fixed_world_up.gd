extends SceneTree
# Fixed native world-up side/three-quarter source DEAD take diagnostic only.
# No pose correction, no root offset, no new motion, no rig or source writes.
const ZIP="062733d16d1ac3146fd82de55ffadb71ab09fcad119c2f8002edae50b9d2a880"
const FBX="bdd27d11c1c0e9b5fe799c4f13e86efc216f29c5ed6dde38b838814865888d9a"
const CACHE="e6d65a3506fcd19d9800e99213e8f9d9f8ca11c9c67037b47aabcbf4c28b9994"
const DIFF="1f95f5f06ec5c2b7bf0c8225217c59b0b5900d690b6ed8144ef54a1cebab78ff"
const PRIOR="85f8114fe3e7355b27219a9e479ef224d880f933e99bd594a12cea66365a04e9"
const TRAJ="a5cbdd432e4b84b140d03f7879b3dd13244a83207afb3ca6b37b6cde4f8f4b28"
const W=640
const H=480
func _initialize():call_deferred("run")
func fail(s:String):
 push_error("PIXELHOUSE_WORLD_UP_DEAD_HOLD "+s)
 quit(8)
func xyz(v:Vector3)->Array:return [v.x,v.y,v.z]
func points_at(m:MeshInstance3D)->Array[Vector3]:
 var pts:Array[Vector3]=[]
 var baked=m.bake_mesh_from_current_skeleton_pose()
 if baked==null or baked.get_surface_count()!=m.mesh.get_surface_count():return pts
 var tri=0
 for i in baked.get_surface_count():
  var a=baked.surface_get_arrays(i);var ix=a[Mesh.ARRAY_INDEX];var vs=a[Mesh.ARRAY_VERTEX]
  tri+=int(ix.size()/3) if not ix.is_empty() else int(vs.size()/3)
  for v in vs:pts.append(m.global_transform*v)
 if tri!=3574:return []
 return pts
func pose_at(p:AnimationPlayer,s:Skeleton3D,t:float):
 p.seek(t,true)
 s.force_update_all_bone_transforms()
func run():
 var args=OS.get_cmdline_user_args()
 if args.size()!=6:fail("ZIP, new output, prior R003 receipt, trajectory log, verified semantic receipt and SHA required");return
 if FileAccess.get_sha256(args[0])!=ZIP or FileAccess.get_sha256(args[2])!=PRIOR or FileAccess.get_sha256(args[3])!=TRAJ:
  fail("exact source/prior/trajectory pins");return
 var output=args[1]
 if DirAccess.dir_exists_absolute(output) or FileAccess.file_exists(output):
  fail("new output only");return
 if RenderingServer.get_current_rendering_method()!="mobile" or DisplayServer.get_name()=="headless":
  fail("actual graphical Mobile required");return
 var raw_fbx_sha=FileAccess.get_sha256("res://assets/dead.fbx")
 var diffuse_sha=FileAccess.get_sha256("res://assets/difusse.jpg")
 if raw_fbx_sha!=FBX or diffuse_sha!=DIFF:
  fail("exact raw FBX/diffuse");return
 if FileAccess.get_sha256(args[4])!=args[5]:
  fail("exact actual native semantic receipt SHA");return
 var sem=JSON.parse_string(FileAccess.get_file_as_string(args[4]))
 if not sem is Dictionary or sem.get("status")!="HOSTED_DECODED_SEMANTIC_EXACT" or sem.get("raw_source_sha256")!=FBX or sem.get("raw_diffuse_sha256")!=DIFF or sem.get("local_reference_sha256","").length()!=64 or not sem.get("differences",[]).is_empty():
  fail("verified local-reference semantic equivalence required");return
 var imp=ConfigFile.new()
 if imp.load("res://assets/dead.fbx.import")!=OK or imp.get_value("deps","source_file","")!="res://assets/dead.fbx":
  fail("current native source remap");return
 var imported_path=String(imp.get_value("remap","path",""))
 var actual_cache_sha=FileAccess.get_sha256(imported_path)
 print("PIXELHOUSE_DEAD_CURRENT_CACHE "+JSON.stringify({"raw_fbx_sha256":raw_fbx_sha,"raw_diffuse_sha256":diffuse_sha,"current_cache_path":imported_path,"current_cache_sha256":actual_cache_sha,"local_cache_sha256":CACHE,"verified_semantic_receipt_sha256":args[5]}))
 if imported_path!=sem.get("actual_cache_path","") or actual_cache_sha!=sem.get("actual_cache_sha256",""):
  fail("current actual native cache differs from semantically proven cache");return
 var prior=JSON.parse_string(FileAccess.get_file_as_string(args[2]))
 var prior_dead={}
 for c in prior.clips:
  if c.source_role=="dead":prior_dead=c
 if prior_dead.get("source_fbx_sha256")!=FBX or prior_dead.get("frames",[]).size()!=51:
  fail("exact prior dead native geometry samples");return
 var traj={}
 for line in FileAccess.get_file_as_string(args[3]).split("\n"):
  if line.begins_with("PIXELHOUSE_SOURCE_MOTION_EVIDENCE "):
   var row=JSON.parse_string(line.substr("PIXELHOUSE_SOURCE_MOTION_EVIDENCE ".length()))
   for c in row.clips:
    if c.file_role=="dead":traj=c
 if traj.get("source_fbx_sha256")!=FBX or traj.get("rows",[]).size()!=127 or float(traj.first.height_y)<.54 or float(traj.last.height_y)>.18 or float(traj.last.head_feet_up_dot)>.04:
  fail("actual original terminal collapse trajectory receipt");return
 root.size=Vector2i(W,H)
 var world=Node3D.new()
 root.add_child(world)
 var env=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 env.environment.background_color=Color(.065,.073,.08)
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=Color(.7,.76,.82)
 env.environment.ambient_light_energy=.62
 world.add_child(env)
 var cam=Camera3D.new()
 cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 cam.current=true
 world.add_child(cam)
 var light=DirectionalLight3D.new();light.light_energy=1.25;light.shadow_enabled=false;world.add_child(light)
 var fill=DirectionalLight3D.new();fill.light_energy=.5;world.add_child(fill)
 var inst=(load("res://assets/dead.fbx") as PackedScene).instantiate()
 world.add_child(inst)
 await process_frame
 var bodies=[]
 for m in inst.find_children("*","MeshInstance3D",true,false):
  if m.name=="default" and m.skin and m.skin.get_bind_count()==44:bodies.append(m)
  elif m.name=="Plane01":m.visible=false
  else:fail("original source mesh roles");return
 var ss=inst.find_children("*","Skeleton3D",true,false)
 var pp=inst.find_children("*","AnimationPlayer",true,false)
 if bodies.size()!=1 or ss.size()!=1 or pp.size()!=1:
  fail("original source hierarchy");return
 var body:MeshInstance3D=bodies[0]
 var sk:Skeleton3D=ss[0]
 var p:AnimationPlayer=pp[0]
 if sk.get_bone_count()!=57 or not p.has_animation("Take 001"):
  fail("original source rig/take");return
 var a=p.get_animation("Take 001")
 if absf(a.length-4.19999980926514)>0.000001 or a.get_track_count()!=53:
  fail("exact original take duration/tracks");return
 var tex=load("res://assets/difusse.jpg") as Texture2D
 if not tex or tex.get_size()!=Vector2(2048,2048):fail("exact diffuse texture decode");return
 var mat=StandardMaterial3D.new()
 mat.albedo_texture=tex;mat.roughness=.78;mat.normal_enabled=false;mat.metallic=0.0
 body.material_override=mat
 p.play("Take 001");p.advance(0.0);p.pause()
 # Fixed world horizontal viewing vector; +Y is original native up. Side component
 # reveals source +X collapse trajectory, instead of nearly frontal old camera.
 var front=Vector3(-.32,0,.9474175).normalized()
 var up=Vector3.UP
 var right=up.cross(front).normalized()
 if absf(front.dot(up))>0.000001 or absf(right.x)<.9:
  fail("world-up side view not valid");return
 # Reproduce actual R003 diagnostic light positions exactly from same baked sample bounds.
 var basis=body.global_transform.basis.orthonormalized()
 var old_front=(-basis.x-basis.y*.14+basis.z*.08).normalized()
 var pre_up=basis.z.normalized()
 var pre_right=pre_up.cross(old_front).normalized()
 var old_up=-pre_right
 var old_right=old_up.cross(old_front).normalized()
 old_up=old_front.cross(old_right).normalized()
 var lo=Vector3(INF,INF,INF);var hi=Vector3(-INF,-INF,-INF)
 var old_lo=Vector3(INF,INF,INF);var old_hi=Vector3(-INF,-INF,-INF)
 var prior_hashes=[]
 for f in range(52):
  var t=a.length if f==51 else float(f)/12.0
  pose_at(p,sk,t)
  await process_frame
  await RenderingServer.frame_post_draw
  var pts=points_at(body)
  if pts.size()!=2169:fail("native baked source mesh count");return
  var hash=PackedVector3Array(pts).to_byte_array().hex_encode().sha256_text()
  if f<51 and (hash!=prior_dead.frames[f].preflight_native_deformed_geometry_hash or absf(t-float(prior_dead.frames[f].source_time))>0.000001):
   fail("prior actual deformed geometry hash "+str(f));return
  prior_hashes.append(hash)
  for q in pts:
   var v=Vector3(q.dot(right),q.dot(up),q.dot(front))
   lo=lo.min(v);hi=hi.max(v)
   if f<51:
    var ov=Vector3(q.dot(old_right),q.dot(old_up),q.dot(old_front))
    old_lo=old_lo.min(ov);old_hi=old_hi.max(ov)
 var old_c=(old_lo+old_hi)*.5
 var old_target=old_right*old_c.x+old_up*old_c.y+old_front*old_c.z
 var old_size=float(prior_dead.camera_ortho_size)
 light.position=old_target+(old_front+old_up*.65)*old_size*2
 light.look_at(old_target,old_up)
 fill.position=old_target+(old_front-old_up*.2+old_up.cross(old_front)*.8)*old_size*2
 fill.look_at(old_target,old_up)
 var center=(lo+hi)*.5
 var target=right*center.x+up*center.y+front*center.z
 var size=maxf(hi.y-lo.y,(hi.x-lo.x)*float(H)/W)*1.42
 cam.size=size;cam.near=.001;cam.far=maxf(100.0,size*50)
 cam.position=target+front*size*3
 cam.look_at(target,up)
 if cam.global_transform.basis.y.dot(Vector3.UP)<.999999:
  fail("fixed graphic world up");return
 if DirAccess.make_dir_absolute(output)!=OK:fail("new output");return
 var frames=[]
 for f in range(52):
  var t=a.length if f==51 else float(f)/12.0
  pose_at(p,sk,t)
  await process_frame
  await RenderingServer.frame_post_draw
  var pts=points_at(body)
  if PackedVector3Array(pts).to_byte_array().hex_encode().sha256_text()!=prior_hashes[f]:
   fail("capture pose differs "+str(f));return
  var im=root.get_texture().get_image()
  if not im or im.get_width()!=W or im.get_height()!=H:
   fail("actual framebuffer");return
  var filename="terminal_exact.png" if f==51 else "f%03d.png"%f
  var path=output.path_join(filename)
  if im.save_png(path)!=OK:fail("actual frame save");return
  frames.append({"file":filename,"source_time":t,"pose_geometry_hash":prior_hashes[f],"sha256":FileAccess.get_sha256(path),"terminal_still_not_video_frame":f==51})
 var receipt={"status":"ACTUAL_NATIVE_ORIGINAL_DEAD_FIXED_WORLD_UP_CAPTURE_ART_REVIEW_PENDING","verified_semantic_receipt_sha256":args[5],"actual_imported_cache_sha256":actual_cache_sha,"known_local_imported_cache_sha256":CACHE,"imported_cache_content_semantic_equivalence":true,"source_fbx_sha256":FBX,"prior_R003_receipt_sha256":PRIOR,"source_trajectory_sha256":TRAJ,"source_take":"Take 001","source_duration_s":a.length,"video_frame_count":51,"video_fps":12,"terminal_exact_still":frames[-1],"all_51_prior_native_geometry_hashes_exact":true,"source_head_feet_up_dot_start":traj.first.head_feet_up_dot,"source_head_feet_up_dot_end":traj.last.head_feet_up_dot,"source_height_start":traj.first.height_y,"source_height_end":traj.last.height_y,"camera_direction":xyz(front),"camera_world_up":xyz(up),"camera_target":xyz(target),"camera_ortho_size":size,"prior_R003_diagnostic_light_transforms_preserved":true,"no_material_normal_override":true,"no_model_pose_rotation_or_root_offset":true,"frames":frames,"license":"CC BY 3.0 Pixelhouse team https://opengameart.org/content/zombie"}
 var f=FileAccess.open(output.path_join("capture_receipt.json"),FileAccess.WRITE)
 if not f:fail("receipt output");return
 f.store_string(JSON.stringify(receipt,"  "));f.close()
 print("PIXELHOUSE_WORLD_UP_DEAD_CAPTURE_PASS ",output)
 quit(0)

