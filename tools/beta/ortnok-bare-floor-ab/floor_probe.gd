extends SceneTree
# Bare-only exact native fixed-plane technical diagnostic. Original source is unchanged.
# No gameplay, scene save, graphical render, collider, actual terrain, or phone-performance claim.
const Adapt=preload("res://floor_adapt.gd")
const SOURCE="res://Ortnok-Bare-Source-CombatSamples.glb"
const PROOF="res://floor-offset-proof.json"
const EXPECT_SOURCE_SHA="91610fd37b0dbce7556759fe8039920e3643d2469029d85e7923ba32a22edddd"
const EXPECT_PROOF_SHA="69aaf4fa1269c6821f83132671524aa4913ab333e3758704e4a4e9c5da3c8dd5"
const COUNTS={"body":[549,784],"head":[112,172]}
const CLIP_COUNTS={"stand0":3,"walk0":17,"shoot_melee":5,"death1":31,"dead1":2}
const CLIP_NAMES=["stand0","walk0","shoot_melee","death1","dead1"]
var original:Node3D
var adapted:Node3D
var ap0:AnimationPlayer
var ap1:AnimationPlayer
var source_meshes={}
var adapted_meshes={}
var proof={}
var minimum0:=INF
var minimum1:=INF
var peak_offset_error:=0.0
var peak_weight_error:=0.0
var peak_local_error:=0.0
var peak_world_delta_error:=0.0
var peak_original_min_error:=0.0
var peak_adapted_min_error:=0.0
var sample_count:=0
var vertex_pose_count:=0
var source_key_count:=0
var midpoint_count:=0
var clip_receipts=[]
func _initialize():
 call_deferred("run")
func fail(message:String):
 push_error("ORTNOK_BARE_ALL_CLIPS_FLOOR_HOLD "+message)
 quit(2)
func mesh_sig(mesh:ArrayMesh)->String:
 var ctx=HashingContext.new()
 ctx.start(HashingContext.HASH_SHA256)
 ctx.update(var_to_bytes(mesh.surface_get_arrays(0)))
 ctx.update(var_to_bytes(mesh.surface_get_blend_shape_arrays(0)))
 return ctx.finish().hex_encode()
func mesh_records(root_node:Node3D)->Dictionary:
 var out={}
 if not root_node.find_children("*","Skeleton3D",true,false).is_empty() or not root_node.find_children("*","CollisionObject3D",true,false).is_empty() or not root_node.find_children("*","CollisionShape3D",true,false).is_empty():
  return {}
 for item in root_node.find_children("*","MeshInstance3D",true,false):
  var mi=item as MeshInstance3D
  var name=String(mi.name)
  if not COUNTS.has(name) or out.has(name) or mi.skin!=null:
   return {}
  if mi.position!=Vector3.ZERO or mi.rotation!=Vector3.ZERO or mi.scale!=Vector3.ONE:
   return {}
  var mesh=mi.mesh as ArrayMesh
  if mesh==null or mesh.get_surface_count()!=1 or mesh.get_blend_shape_count()!=53 or mesh.get_blend_shape_mode()!=Mesh.BLEND_SHAPE_MODE_NORMALIZED:
   return {}
  if mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:
   return {}
  var ar=mesh.surface_get_arrays(0)
  var shapes=mesh.surface_get_blend_shape_arrays(0)
  if ar[Mesh.ARRAY_VERTEX].size()!=int(COUNTS[name][0]) or ar[Mesh.ARRAY_INDEX].size()!=int(COUNTS[name][1])*3 or ar[Mesh.ARRAY_TEX_UV].size()!=int(COUNTS[name][0]) or shapes.size()!=53:
   return {}
  for shape in shapes:
   if shape[Mesh.ARRAY_VERTEX].size()!=int(COUNTS[name][0]):
    return {}
  var material=mesh.surface_get_material(0) as BaseMaterial3D
  if material==null or material.albedo_texture==null or material.albedo_texture.get_width()!=512 or material.albedo_texture.get_height()!=512:
   return {}
  if mi.material_override!=null or mi.get_surface_override_material(0)!=null:
   return {}
  out[name]={"node":mi,"mesh":mesh,"points":ar[Mesh.ARRAY_VERTEX],"shapes":shapes,"material":material,"texture":material.albedo_texture,"signature":mesh_sig(mesh),"triangle_count":int(COUNTS[name][1]),"vertex_count":int(COUNTS[name][0]),"texture_dimensions":[512,512]}
 return out
func track_parity()->bool:
 if ap0.get_animation_list().size()!=5 or ap1.get_animation_list().size()!=5:
  return false
 for name in CLIP_NAMES:
  var a=ap0.get_animation(name)
  var b=ap1.get_animation(name)
  if a==null or b==null or a==b or a.get_track_count()!=106 or b.get_track_count()!=107 or a.length!=b.length or a.loop_mode!=b.loop_mode:
   return false
  var group=proof["clips"][name]
  var rows=group["keys"]
  if rows.size()!=CLIP_COUNTS[name] or absf(a.length-float(group["source_duration_s"]))>.000001:
   return false
  for i in 106:
   if a.track_get_type(i)!=Animation.TYPE_BLEND_SHAPE or b.track_get_type(i)!=a.track_get_type(i) or a.track_get_path(i)!=b.track_get_path(i) or a.track_get_interpolation_type(i)!=b.track_get_interpolation_type(i) or a.track_get_key_count(i)!=b.track_get_key_count(i):
    return false
   for k in a.track_get_key_count(i):
    if a.track_get_key_time(i,k)!=b.track_get_key_time(i,k) or a.track_get_key_value(i,k)!=b.track_get_key_value(i,k):
     return false
  if b.track_get_type(106)!=Animation.TYPE_POSITION_3D or b.track_get_path(106)!=NodePath(".") or b.track_get_interpolation_type(106)!=Animation.INTERPOLATION_LINEAR or b.track_get_key_count(106)!=rows.size():
   return false
  for i in rows.size():
   var row=rows[i]
   var y=float(row["offset_y_m"])
   if int(row["relative_key"])!=i or y<0.0 or y>.35 or absf(b.track_get_key_time(106,i)-float(row["time_s"]))>.000001:
    return false
   if b.track_get_key_value(106,i).distance_to(Vector3(0,y,0))>.000002:
    return false
 return true
func mesh_parity()->bool:
 if source_meshes.size()!=2 or adapted_meshes.size()!=2 or not source_meshes.has("body") or not source_meshes.has("head") or not adapted_meshes.has("body") or not adapted_meshes.has("head"):
  return false
 for key in ["body","head"]:
  var a=source_meshes[key]
  var b=adapted_meshes[key]
  if a.mesh!=b.mesh or a.material!=b.material or a.texture!=b.texture or a.signature!=b.signature or mesh_sig(a.mesh)!=a.signature or mesh_sig(b.mesh)!=b.signature:
   return false
  if a.points.size()!=b.points.size() or a.shapes.size()!=53 or b.shapes.size()!=53:
   return false
  if a.texture.get_width()!=512 or a.texture.get_height()!=512 or b.texture.get_width()!=512 or b.texture.get_height()!=512:
   return false
 return true
func compare_sample(clip:String,t:float,offset:float,expected_source_min:float,expected_adapted_min:float)->bool:
 ap0.seek(t,true)
 ap1.seek(t,true)
 ap0.advance(0)
 ap1.advance(0)
 original.force_update_transform()
 adapted.force_update_transform()
 if original.position!=Vector3.ZERO or original.rotation!=Vector3.ZERO or original.scale!=Vector3.ONE or absf(adapted.position.x)>.000001 or absf(adapted.position.z)>.000001 or adapted.rotation!=Vector3.ZERO or adapted.scale!=Vector3.ONE:
  return false
 peak_offset_error=maxf(peak_offset_error,absf(adapted.position.y-offset))
 if absf(adapted.position.y-offset)>.000002:
  return false
 var min0=INF
 var min1=INF
 var compared=0
 for key in ["body","head"]:
  var a=source_meshes[key]
  var b=adapted_meshes[key]
  var mi0:MeshInstance3D=a.node
  var mi1:MeshInstance3D=b.node
  mi0.force_update_transform()
  mi1.force_update_transform()
  if mi0.mesh!=mi1.mesh or a.points.size()!=b.points.size() or mi0.position!=Vector3.ZERO or mi1.position!=Vector3.ZERO or mi0.rotation!=Vector3.ZERO or mi1.rotation!=Vector3.ZERO or mi0.scale!=Vector3.ONE or mi1.scale!=Vector3.ONE:
   return false
  var active=[]
  for k in 53:
   var w0=mi0.get_blend_shape_value(k)
   var w1=mi1.get_blend_shape_value(k)
   peak_weight_error=maxf(peak_weight_error,absf(w0-w1))
   if absf(w0-w1)>.000001:
    return false
   if absf(w0)>0.0000001 or absf(w1)>0.0000001:
    active.append([k,w0,w1])
  for i in a.points.size():
   var p0:Vector3=a.points[i]
   var p1:Vector3=b.points[i]
   for row in active:
    var k:int=row[0]
    # Actual prior native source ArrayMesh arrays are absolute, normalized morph mode.
    p0+=(a.shapes[k][Mesh.ARRAY_VERTEX][i]-a.points[i])*float(row[1])
    p1+=(b.shapes[k][Mesh.ARRAY_VERTEX][i]-b.points[i])*float(row[2])
   peak_local_error=maxf(peak_local_error,p0.distance_to(p1))
   if p0.distance_to(p1)>.000002:
    return false
   var g0=mi0.global_transform*p0
   var g1=mi1.global_transform*p1
   var err=(g1-g0-Vector3(0,offset,0)).length()
   peak_world_delta_error=maxf(peak_world_delta_error,err)
   if err>.000003:
    return false
   min0=minf(min0,g0.y)
   min1=minf(min1,g1.y)
   compared+=1
 if compared!=661 or not is_finite(min0) or not is_finite(min1):
  return false
 peak_original_min_error=maxf(peak_original_min_error,absf(min0-expected_source_min))
 peak_adapted_min_error=maxf(peak_adapted_min_error,absf(min1-expected_adapted_min))
 if absf(min0-expected_source_min)>.000003 or absf(min1-expected_adapted_min)>.000003 or min1<-.000003:
  return false
 minimum0=minf(minimum0,min0)
 minimum1=minf(minimum1,min1)
 sample_count+=1
 vertex_pose_count+=compared
 print("BARE_ALL_CLIPS_FLOOR_SAMPLE "+JSON.stringify({"clip":clip,"time":t,"source_min_y":min0,"adapted_min_y":min1,"expected_source_min_y":expected_source_min,"expected_adapted_min_y":expected_adapted_min,"offset_y":adapted.position.y,"compared_vertices":compared}))
 return true
func begin_clip(name:String):
 ap0.play(name)
 ap1.play(name)
 ap0.pause()
 ap1.pause()
func run():
 if Adapt.SOURCE_SHA!=EXPECT_SOURCE_SHA or Adapt.PROOF_SHA!=EXPECT_PROOF_SHA or FileAccess.get_sha256(SOURCE)!=EXPECT_SOURCE_SHA or FileAccess.get_sha256(PROOF)!=EXPECT_PROOF_SHA:
  fail("exact source/proof pin");return
 proof=JSON.parse_string(FileAccess.get_file_as_string(PROOF))
 if not proof is Dictionary or proof.get("status")!="BARE_ORIGINAL_ALL_CLIPS_FIXED_PLANE_SOURCE_FEASIBILITY_NATIVE_PENDING_ART_HOLD" or proof.get("source_glb_sha256")!=EXPECT_SOURCE_SHA or proof.get("source_vertices")!=661 or proof.get("source_triangles")!=956 or proof.get("source_morph_targets_each")!=53 or proof.get("clips",{}).size()!=5:
  fail("source proof declaration");return
 var packed=load(SOURCE) as PackedScene
 if packed==null:
  fail("native source import");return
 original=packed.instantiate() as Node3D
 adapted=packed.instantiate() as Node3D
 if original==null or adapted==null:
  fail("source instances");return
 root.add_child(original)
 root.add_child(adapted)
 await process_frame
 var p0=original.find_children("*","AnimationPlayer",true,false)
 var p1=adapted.find_children("*","AnimationPlayer",true,false)
 if p0.size()!=1 or p1.size()!=1:
  fail("exact single source animation player each");return
 ap0=p0[0]
 ap1=p1[0]
 var original_library=ap0.get_animation_library("")
 if original_library==null or not Adapt.install(adapted,ap1,PROOF):
  fail("private root-only track install");return
 if ap0.get_animation_library("")!=original_library or ap1.get_animation_library("")==original_library or not track_parity():
  fail("original source tracks or private library isolation");return
 source_meshes=mesh_records(original)
 adapted_meshes=mesh_records(adapted)
 if not mesh_parity():
  fail("actual unchanged native body/head mesh, shape arrays, UV, triangles, material/512px diffuse");return
 for name in CLIP_NAMES:
  if not proof["clips"].has(name):
   fail("source clip missing");return
  var group=proof["clips"][name]
  var key_rows=group["keys"]
  var midpoint_rows=group["midpoints"]
  if key_rows.size()!=CLIP_COUNTS[name] or midpoint_rows.size()!=key_rows.size()-1:
   fail("exact source key/midpoint count "+name);return
  var start_count=sample_count
  begin_clip(name)
  for row in key_rows:
   if not compare_sample(name,float(row["time_s"]),float(row["offset_y_m"]),float(row["source_min_y_m"]),float(row["adapted_min_y_m"])):
    fail(name+" exact source key "+str(row["relative_key"]));return
   source_key_count+=1
  for row in midpoint_rows:
   if not compare_sample(name,float(row["time_s"]),float(row["interpolated_offset_y_m"]),float(row["source_min_y_m"]),float(row["adapted_min_y_m"])):
    fail(name+" actual native midpoint "+str(row["relative_interval"]));return
   midpoint_count+=1
  clip_receipts.append({"clip":name,"actual_samples":sample_count-start_count,"source_keys":key_rows.size(),"midpoints":midpoint_rows.size(),"source_duration_s":ap0.get_animation(name).length,"native_original_loop_mode":ap0.get_animation(name).loop_mode,"native_adapted_loop_mode":ap1.get_animation(name).loop_mode})
 if sample_count!=111 or source_key_count!=58 or midpoint_count!=53 or vertex_pose_count!=73371 or minimum0>-.21 or minimum1<-.000003:
  fail("unexpected source crossing or exact coverage");return
 if FileAccess.get_sha256(SOURCE)!=EXPECT_SOURCE_SHA or FileAccess.get_sha256(PROOF)!=EXPECT_PROOF_SHA or ap0.get_animation_library("")!=original_library or not track_parity() or not mesh_parity():
  fail("source file/mesh/material/track parity after all samples");return
 var mesh_summary=[]
 for key in ["body","head"]:
  var r=source_meshes[key]
  mesh_summary.append({"name":key,"vertices":r.vertex_count,"triangles":r.triangle_count,"morph_targets":53,"diffuse_dimensions":r.texture_dimensions,"source_mesh_arrays_and_morph_sha256":r.signature})
 print("BARE_ALL_CLIPS_FIXED_PLANE_NATIVE_PASS "+JSON.stringify({"status":"ACTUAL_BARE_SOURCE_ONLY_FIXED_PLANE_TECHNICAL_PASS_ART_HOLD","source_glb_sha256":EXPECT_SOURCE_SHA,"source_proof_sha256":EXPECT_PROOF_SHA,"samples":sample_count,"actual_vertex_pose_samples":vertex_pose_count,"source_keys":source_key_count,"source_midpoints":midpoint_count,"native_meshes":mesh_summary,"all106_source_tracks_exact":true,"exact_extra_visual_y_track_only":true,"private_library_isolated":true,"source_original_min_y":minimum0,"adapted_native_min_y":minimum1,"max_offset_difference_m":peak_offset_error,"max_morph_weight_difference":peak_weight_error,"max_source_local_vertex_difference_m":peak_local_error,"max_world_translation_difference_m":peak_world_delta_error,"max_original_min_error_m":peak_original_min_error,"max_adapted_min_error_m":peak_adapted_min_error,"source_animation_duration_unchanged":true,"source_material_geometry_unchanged":true,"clip_receipts":clip_receipts,"whole_art_verified":false,"ground_collision_verified":false,"no_game_or_source_save":true,"art_status":"HOLD: authored death1 upward crossing adjacent correction .175449m exceeds prior accepted medium death2 .098159m; no terrain/phone/game claim"}))
 quit(0)

