extends SceneTree
# Synthetic, source-independent test. No imported meshes, data, roles or artwork.
const Repeat=preload("res://story/authored_repeat.gd")
var good:=0
var bad:=0
func _initialize()->void:
 call_deferred("run")
func check(ok:bool,label:String)->void:
 if ok:good+=1
 else:bad+=1
 print("PASS " if ok else "HOLD ",label)
func build(length:float)->AnimationPlayer:
 var host:=Node3D.new();root.add_child(host)
 var sample:=Node3D.new();sample.name="Sample";host.add_child(sample)
 var ap:=AnimationPlayer.new();host.add_child(ap)
 ap.root_node=NodePath("..")
 ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 var library:=AnimationLibrary.new()
 for name_of in ["Repeat","Finite"]:
  var a:=Animation.new();a.length=length;a.loop_mode=Animation.LOOP_NONE
  var track:=a.add_track(Animation.TYPE_VALUE)
  a.track_set_path(track,NodePath("Sample:position"))
  a.track_insert_key(track,0.,Vector3.ZERO)
  a.track_insert_key(track,a.length,Vector3(0,1,0))
  library.add_animation(name_of,a)
 ap.add_animation_library(&"",library)
 return ap
func stock_pose(ap:AnimationPlayer,clip:String,t:float)->void:
 if ap.current_animation!=clip:ap.play(clip)
 ap.seek(t,true);ap.advance(0.)
func run()->void:
 for seconds in [4.,2.91666674613953]:
  var ap:=build(seconds);var legacy:=build(seconds)
  var a:=ap.get_animation("Repeat");var length:=a.length
  var elapsed:=0.;var before:=0.;var wraps:=0;var old_playing:=0;var new_playing:=0
  var max_error:=0.;var half_open:=true
  var count:=int(ceil(length*60.))*3+2
  for i in count:
   var previous:=elapsed
   elapsed=Repeat.clock(elapsed+1./60.,length)
   before=fmod(before+1./60.,length)
   if elapsed<previous:wraps+=1
   Repeat.pose(ap,"Repeat",elapsed)
   stock_pose(legacy,"Repeat",before)
   if ap.is_playing():new_playing+=1
   if legacy.is_playing():old_playing+=1
   half_open=half_open and elapsed>=0. and elapsed<length
   var sample:=ap.get_parent().get_node("Sample") as Node3D
   max_error=maxf(max_error,absf(sample.position.y-elapsed/length))
  print(JSON.stringify({"length":length,"ticks":count,"old_playing":old_playing,"new_playing":new_playing,"wraps":wraps,"max_value_error":max_error}))
  check(new_playing==count and wraps>=2 and half_open and max_error<.000002,"periodic nonloop continuous sampling")
  check(a.loop_mode==Animation.LOOP_NONE and a.length==length and a.track_get_key_count(0)==2 and a.track_get_key_time(0,0)==0. and a.track_get_key_time(0,1)==length and a.track_get_key_value(0,0)==Vector3.ZERO and a.track_get_key_value(0,1)==Vector3(0,1,0),"original synthetic resource unchanged")
  # Force finite endpoint on both players, then verify new repeat helper re-enters
  # exactly the original clip; finite utility is unchanged.
  stock_pose(legacy,"Repeat",length)
  Repeat.pose(ap,"Repeat",length)
  Repeat.pose(ap,"Repeat",0.)
  check(ap.is_playing() and ap.current_animation=="Repeat" and ap.current_animation_position==0.,"stopped/repeat re-entry")
  var finite_equal:=true
  for i in 9:
   var t:=minf(length*float(i)/5.,length)
   stock_pose(ap,"Finite",t)
   stock_pose(legacy,"Finite",t)
   var x:=ap.get_parent().get_node("Sample") as Node3D
   var y:=legacy.get_parent().get_node("Sample") as Node3D
   finite_equal=finite_equal and x.position==y.position and ap.is_playing()==legacy.is_playing() and ap.current_animation_position==legacy.current_animation_position
  check(finite_equal and ap.get_animation("Finite").loop_mode==Animation.LOOP_NONE,"original finite utility remains equivalent after repeat entry")
  ap.get_parent().free();legacy.get_parent().free()
 print("PUBLIC_REPEAT_SYNTHETIC ",good," passed ",bad," held")
 quit(1 if bad else 0)

