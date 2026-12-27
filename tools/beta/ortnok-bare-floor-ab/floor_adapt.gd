extends RefCounted
const SOURCE_SHA="91610fd37b0dbce7556759fe8039920e3643d2469029d85e7923ba32a22edddd"
const PROOF_SHA="69aaf4fa1269c6821f83132671524aa4913ab333e3758704e4a4e9c5da3c8dd5"
const CLIPS=["stand0","walk0","shoot_melee","death1","dead1"]
const KEY_COUNTS={"stand0":3,"walk0":17,"shoot_melee":5,"death1":31,"dead1":2}
const FPS={"stand0":1,"walk0":22,"shoot_melee":10,"death1":18,"dead1":18}
static func install(source_model:Node3D,animator:AnimationPlayer,proof_path:String)->bool:
 if source_model==null or animator==null or animator.get_node_or_null(animator.root_node)!=source_model:return false
 if source_model.position!=Vector3.ZERO or source_model.rotation!=Vector3.ZERO or source_model.scale!=Vector3.ONE:return false
 if FileAccess.get_sha256(proof_path)!=PROOF_SHA:return false
 var proof=JSON.parse_string(FileAccess.get_file_as_string(proof_path))
 if not proof is Dictionary or proof.get("source_glb_sha256")!=SOURCE_SHA or proof.get("status")!="BARE_ORIGINAL_ALL_CLIPS_FIXED_PLANE_SOURCE_FEASIBILITY_NATIVE_PENDING_ART_HOLD" or proof.clips.size()!=5:return false
 var libs=animator.get_animation_library_list()
 if libs.size()!=1 or String(libs[0])!="":return false
 var original=animator.get_animation_library("")
 if original==null or original.get_animation_list().size()!=5:return false
 var private_lib=AnimationLibrary.new()
 for name in CLIPS:
  if not original.has_animation(name):return false
  var a=original.get_animation(name)
  var rows=proof["clips"][name]["keys"]
  if a.get_track_count()!=106 or rows.size()!=KEY_COUNTS[name] or absf(float(proof.clips[name].source_duration_s)-a.length)>.000001:return false
  for i in a.get_track_count():
   if a.track_get_type(i)!=Animation.TYPE_BLEND_SHAPE:return false
  var copy=a.duplicate(true) as Animation
  if copy==null or copy.get_track_count()!=106 or copy.length!=a.length or copy.loop_mode!=a.loop_mode:return false
  var track=copy.add_track(Animation.TYPE_POSITION_3D)
  if track!=106:return false
  copy.track_set_path(track,NodePath("."))
  copy.track_set_interpolation_type(track,Animation.INTERPOLATION_LINEAR)
  for i in rows.size():
   var row=rows[i]
   var t=float(row.time_s)
   var y=float(row.offset_y_m)
   if int(row.relative_key)!=i or absf(t-float(i)/float(FPS[name]))>.000001 or y<0 or y>.35 or t>copy.length+.000001:return false
   copy.position_track_insert_key(track,t,Vector3(0,y,0))
  if copy.track_get_key_count(track)!=rows.size():return false
  if private_lib.add_animation(name,copy)!=OK:return false
 animator.stop(true)
 animator.remove_animation_library("")
 if animator.add_animation_library("",private_lib)!=OK:
  animator.add_animation_library("",original);return false
 return true
