extends SceneTree
# Actual source-only fixed-plane visual diagnostic.
# One exact original bare source model, two independent scene instances.
# Original source (left) + upward-only private visual root (right).
# No game, no physics/collider, no new original keys, no source saves.
const Adapt=preload("res://floor_adapt.gd")
const SOURCE="res://Ortnok-Bare-Source-CombatSamples.glb"
const PROOF="res://floor-offset-proof.json"
const NATIVE="res://floor-proof-native.log"
const SOURCE_SHA="91610fd37b0dbce7556759fe8039920e3643d2469029d85e7923ba32a22edddd"
const PROOF_SHA="69aaf4fa1269c6821f83132671524aa4913ab333e3758704e4a4e9c5da3c8dd5"
const NATIVE_SHA="3ed42a68739e74277326a41c9e89589a75b61bbe4d506010621339a8de462185"
const ADAPT_SHA="0b10546f27d2bbb101f45a0617a4b2083cc93319d6424548cd8a44604c0b1e02"
const W=1100
const H=720
const COUNTS={"body":[549,784],"head":[112,172]}
var out:=OS.get_environment("ORTNOK_BARE_AB_OUT")
func _initialize():
 call_deferred("run")
func fail(reason:String):
 push_error("BARE_ORIGINAL_VS_UPWARD_VISUAL_HOLD "+reason)
 quit(2)
func label(parent:CanvasLayer,text:String,at:Vector2,size:int)->Label:
 var l:=Label.new()
 l.text=text
 l.position=at
 l.add_theme_font_size_override("font_size",size)
 l.add_theme_color_override("font_outline_color",Color.BLACK)
 l.add_theme_constant_override("outline_size",5)
 parent.add_child(l)
 return l
func meshes(model:Node3D)->Dictionary:
 var out_mesh={}
 if not model.find_children("*","Skeleton3D",true,false).is_empty() or not model.find_children("*","CollisionObject3D",true,false).is_empty() or not model.find_children("*","CollisionShape3D",true,false).is_empty():
  return {}
 for n in model.find_children("*","MeshInstance3D",true,false):
  var m=n as MeshInstance3D
  var name=String(m.name)
  if not COUNTS.has(name) or out_mesh.has(name) or m.skin!=null or m.position!=Vector3.ZERO or m.rotation!=Vector3.ZERO or m.scale!=Vector3.ONE:
   return {}
  var a=m.mesh as ArrayMesh
  if a==null or a.get_surface_count()!=1 or a.get_blend_shape_count()!=53 or a.get_blend_shape_mode()!=Mesh.BLEND_SHAPE_MODE_NORMALIZED:
   return {}
  var ar=a.surface_get_arrays(0)
  if ar[Mesh.ARRAY_VERTEX].size()!=COUNTS[name][0] or ar[Mesh.ARRAY_INDEX].size()!=COUNTS[name][1]*3 or ar[Mesh.ARRAY_TEX_UV].size()!=COUNTS[name][0]:
   return {}
  var material=a.surface_get_material(0) as BaseMaterial3D
  if material==null or material.albedo_texture==null or material.albedo_texture.get_width()!=512 or material.albedo_texture.get_height()!=512:
   return {}
  out_mesh[name]={"node":m,"mesh":a,"points":ar[Mesh.ARRAY_VERTEX],"shapes":a.surface_get_blend_shape_arrays(0),"material":material,"texture":material.albedo_texture}
 return out_mesh
func row_projection(rows:Dictionary,cam:Camera3D)->Dictionary:
 var low=Vector2(INF,INF)
 var high=Vector2(-INF,-INF)
 var count=0
 for name in ["body","head"]:
  var rec=rows[name]
  var m=rec.node as MeshInstance3D
  m.force_update_transform()
  var active=[]
  for k in 53:
   var weight=m.get_blend_shape_value(k)
   if absf(weight)>0.0000001:
    active.append([k,weight])
  for i in rec.points.size():
   var p:Vector3=rec.points[i]
   for r in active:
    p+=(rec.shapes[int(r[0])][Mesh.ARRAY_VERTEX][i]-rec.points[i])*float(r[1])
   var gp=m.global_transform*p
   if cam.is_position_behind(gp):
    return {}
   var q=cam.unproject_position(gp)
   low=low.min(q);high=high.max(q)
   count+=1
 if count!=661:return {}
 return {"min":[low.x,low.y],"max":[high.x,high.y],"count":count}
func exact_source_parity(a:AnimationPlayer,b:AnimationPlayer,ma:Dictionary,mb:Dictionary)->bool:
 if ma.size()!=2 or mb.size()!=2 or a.get_animation_list().size()!=5 or b.get_animation_list().size()!=5:
  return false
 for key in ["body","head"]:
  if not ma.has(key) or not mb.has(key) or ma[key].mesh!=mb[key].mesh or ma[key].material!=mb[key].material or ma[key].texture!=mb[key].texture:
   return false
 for clip in Adapt.CLIPS:
  var aa=a.get_animation(clip)
  var bb=b.get_animation(clip)
  if aa==null or bb==null or aa==bb or aa.get_track_count()!=106 or bb.get_track_count()!=107 or aa.length!=bb.length or aa.loop_mode!=bb.loop_mode:
   return false
  for t in 106:
   if aa.track_get_type(t)!=Animation.TYPE_BLEND_SHAPE or bb.track_get_type(t)!=aa.track_get_type(t) or aa.track_get_path(t)!=bb.track_get_path(t) or aa.track_get_interpolation_type(t)!=bb.track_get_interpolation_type(t) or aa.track_get_key_count(t)!=bb.track_get_key_count(t):
    return false
   for k in aa.track_get_key_count(t):
    if aa.track_get_key_time(t,k)!=bb.track_get_key_time(t,k) or aa.track_get_key_value(t,k)!=bb.track_get_key_value(t,k):
     return false
  if bb.track_get_type(106)!=Animation.TYPE_POSITION_3D or bb.track_get_path(106)!=NodePath(".") or bb.track_get_interpolation_type(106)!=Animation.INTERPOLATION_LINEAR:
   return false
 return true
func run():
 if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="mobile" or out.is_empty() or DirAccess.dir_exists_absolute(out) or FileAccess.file_exists(out):
  fail("fresh private output and actual Mobile graphics required");return
 if FileAccess.get_sha256(SOURCE)!=SOURCE_SHA or FileAccess.get_sha256(PROOF)!=PROOF_SHA or FileAccess.get_sha256(NATIVE)!=NATIVE_SHA or FileAccess.get_sha256("res://floor_adapt.gd")!=ADAPT_SHA:
  fail("exact native acceptance and source/proof/adapter pins");return
 var technical={}
 for line in FileAccess.get_file_as_string(NATIVE).split("\n"):
  if line.begins_with("BARE_ALL_CLIPS_FIXED_PLANE_NATIVE_PASS "):
   technical=JSON.parse_string(line.substr("BARE_ALL_CLIPS_FIXED_PLANE_NATIVE_PASS ".length()))
 if technical.get("status")!="ACTUAL_BARE_SOURCE_ONLY_FIXED_PLANE_TECHNICAL_PASS_ART_HOLD" or technical.get("samples")!=111 or technical.get("actual_vertex_pose_samples")!=73371 or technical.get("source_glb_sha256")!=SOURCE_SHA or technical.get("source_proof_sha256")!=PROOF_SHA or not technical.get("all106_source_tracks_exact") or not technical.get("source_material_geometry_unchanged") or technical.get("ground_collision_verified"):
  fail("actual previously passed private native source-only proof");return
 if DirAccess.make_dir_recursive_absolute(out)!=OK:
  fail("fresh output directory");return
 var proof=JSON.parse_string(FileAccess.get_file_as_string(PROOF))
 var studio:=Node3D.new()
 root.add_child(studio)
 var env:=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 env.environment.background_color=Color("#34383b")
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=Color(.9,.9,.9)
 env.environment.ambient_light_energy=.7
 env.environment.tonemap_mode=Environment.TONE_MAPPER_AGX
 studio.add_child(env)
 var key:=DirectionalLight3D.new()
 key.rotation_degrees=Vector3(-36,-16,0)
 key.light_energy=1.3
 studio.add_child(key)
 # Purely visible diagnostic plane: no collision, no actual terrain.
 var floor:=MeshInstance3D.new()
 var pm:=PlaneMesh.new()
 pm.size=Vector2(10,10)
 floor.mesh=pm
 var mat:=StandardMaterial3D.new()
 mat.albedo_color=Color("#858585")
 mat.roughness=1.0
 floor.material_override=mat
 studio.add_child(floor)
 var cam:=Camera3D.new()
 cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 cam.size=4.0
 studio.add_child(cam)
 cam.position=Vector3(3.3,2.7,8.2)
 cam.look_at(Vector3(0,.72,0))
 cam.current=true
 var holders:Array[Node3D]=[]
 var models:Array[Node3D]=[]
 var aps:Array[AnimationPlayer]=[]
 var records=[]
 var pack=load(SOURCE) as PackedScene
 if pack==null:
  fail("exact source scene import");return
 for i in 2:
  var holder:=Node3D.new()
  # Lateral displacement along the orthographic camera's horizontal right direction;
  # same camera projection/scale and view direction for both copies.
  holder.position=cam.basis.x*(-1.55 if i==0 else 1.55)
  studio.add_child(holder)
  holders.append(holder)
  var model=pack.instantiate() as Node3D
  if model==null:
   fail("exact source model instance");return
  holder.add_child(model)
  models.append(model)
  var players=model.find_children("*","AnimationPlayer",true,false)
  if players.size()!=1:
   fail("one source animator");return
  aps.append(players[0])
  records.append(meshes(model))
 await process_frame
 var source_library=aps[0].get_animation_library("")
 if source_library==null or not Adapt.install(models[1],aps[1],PROOF) or aps[1].get_animation_library("")==source_library or aps[0].get_animation_library("")!=source_library or not exact_source_parity(aps[0],aps[1],records[0],records[1]):
  fail("exact source morph/material/clip parity, private root-only adaptation");return
 var overlay:=CanvasLayer.new()
 root.add_child(overlay)
 label(overlay,"ORIGINAL BARE SOURCE",Vector2(70,17),24)
 label(overlay,"UPWARD-ONLY ROOT",Vector2(620,17),24)
 label(overlay,"UFO:AI source | same orthographic camera, scale, pose and timing | fixed plane only",Vector2(12,690),17)
 var live_label=label(overlay,"",Vector2(12,52),19)
 var captures=[]
 var ranges={"walk0":17,"death1":31}
 for clip in ["walk0","death1"]:
  var rows=proof["clips"][clip]["keys"]
  if rows.size()!=ranges[clip]:
   fail("exact source authored key count");return
  for ap in aps:
   ap.play(clip)
   ap.pause()
  for i in rows.size():
   var row=rows[i]
   var t=float(row["time_s"])
   var offset=float(row["offset_y_m"])
   for ap in aps:
    ap.seek(t,true)
    ap.advance(0.0)
   if models[0].position!=Vector3.ZERO or absf(models[1].position.y-offset)>.000002 or absf(models[1].position.x)>.000001 or absf(models[1].position.z)>.000001 or models[0].rotation!=Vector3.ZERO or models[1].rotation!=Vector3.ZERO or models[0].scale!=Vector3.ONE or models[1].scale!=Vector3.ONE:
    fail("actual source vs root-Y transform parity "+clip+" "+str(i));return
   for name in ["body","head"]:
    var left=records[0][name].node as MeshInstance3D
    var right=records[1][name].node as MeshInstance3D
    for k in 53:
     if absf(left.get_blend_shape_value(k)-right.get_blend_shape_value(k))>.000001:
      fail("exact per-frame source shape weights");return
   var p0=row_projection(records[0],cam)
   var p1=row_projection(records[1],cam)
   if p0.is_empty() or p1.is_empty():
    fail("actual camera source projection");return
   # Guard both full silhouettes, including below-plane source vertices, within their separate halves.
   if float(p0.min[0])<10 or float(p0.max[0])>W/2.0-5 or float(p1.min[0])<W/2.0+5 or float(p1.max[0])>W-10 or float(p0.min[1])<75 or float(p1.min[1])<75 or float(p0.max[1])>H-28 or float(p1.max[1])>H-28:
    fail("fixed source comparison camera crop "+clip+" "+str(i));return
   live_label.text="%s | source key %d | %.3f s | root + %.3f m"%(clip,int(row["frame"]),t,offset)
   await process_frame
   await RenderingServer.frame_post_draw
   var im=root.get_texture().get_image()
   var filename="%s-%03d.png"%[clip,i]
   if im==null or im.is_empty() or im.get_size()!=Vector2i(W,H) or im.save_png(out.path_join(filename))!=OK:
    fail("actual native frame readback/save");return
   captures.append({"clip":clip,"source_key_index":i,"source_frame":int(row["frame"]),"source_time_s":t,"source_fps":proof["clips"][clip]["fps"],"file":filename,"sha256":FileAccess.get_sha256(out.path_join(filename)),"original_y":models[0].position.y,"adapted_y":models[1].position.y,"source_min_y_m":row["source_min_y_m"],"adapted_min_y_m":row["adapted_min_y_m"],"original_projected_bounds":p0,"adapted_projected_bounds":p1})
 if captures.size()!=48 or FileAccess.get_sha256(SOURCE)!=SOURCE_SHA or FileAccess.get_sha256(PROOF)!=PROOF_SHA or FileAccess.get_sha256(NATIVE)!=NATIVE_SHA or FileAccess.get_sha256("res://floor_adapt.gd")!=ADAPT_SHA or aps[0].get_animation_library("")!=source_library or not exact_source_parity(aps[0],aps[1],records[0],records[1]):
  fail("exact full capture/source parity at end");return
 var receipt={"status":"ACTUAL_BARE_ORIGINAL_VS_UPWARD_ONLY_GRAPHICAL_CAPTURE_ART_HOLD","source_glb_sha256":SOURCE_SHA,"source_floor_proof_sha256":PROOF_SHA,"prior_actual_native_proof_sha256":NATIVE_SHA,"adapter_sha256":ADAPT_SHA,"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"resolution":[W,H],"actual_frames":captures.size(),"walk0_source_key_count":17,"death1_source_key_count":31,"walk0_source_fps":22,"death1_source_fps":18,"exact_original_source_timing":true,"same_orthographic_camera_light_scale":true,"source_geometry_morph_uv_texture_unchanged":true,"terminal_hold_frames_added":0,"fixed_plane_no_physics":true,"no_actual_world_contact":true,"no_game_or_source_save":true,"no_art_approval":true,"attribution":"UFO: Alien Invasion Team source, Lukas Rastaman Beyeler / MCR textures, GPL2 source obligations; private diagnostic only, no raw source distribution","captures":captures}
 var f=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE)
 if f==null:
  fail("capture receipt");return
 f.store_string(JSON.stringify(receipt,"  "))
 f.close()
 print("BARE_SOURCE_AB_CAPTURE_JSON "+JSON.stringify(receipt))
 quit(0)
