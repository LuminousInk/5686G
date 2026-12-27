extends SceneTree
func _initialize():
 call_deferred("run")
func check(ok:bool,label:String)->void:
 if not ok:
  push_error("FAIL "+label)
  quit(2)
  return
 print("PASS "+label)
func run()->void:
 var gd:=GLTFDocument.new()
 var state:=GLTFState.new()
 if gd.append_from_file("res://assets/Mutant.glb",state)!=OK:
  push_error("source import fail")
  quit(2)
  return
 var m:=gd.generate_scene(state)
 root.add_child(m)
 var skels=m.find_children("*","Skeleton3D",true,false)
 var players=m.find_children("*","AnimationPlayer",true,false)
 check(skels.size()==1 and players.size()==1,"one native deformation rig and authored animation player")
 if skels.size()!=1 or players.size()!=1:return
 var s:Skeleton3D=skels[0]
 var a:AnimationPlayer=players[0]
 check(s.get_bone_count()==55,"original 55 bone rig retained")
 var clip=&"KayKit_Idle_A_UpperBody"
 check(a.has_animation(clip),"actual authored idle loaded")
 if not a.has_animation(clip):return
 var dur:=a.get_animation(clip).length
 check(absf(dur-1.966667)<.001,"source clip duration retained")
 var feet:Array[int]=[]
 for n in ["tarsal.cr.L","toe.cr.L","tarsal.cr.R","toe.cr.R"]:
  feet.append(s.find_bone(n))
 var upper=s.find_bone("upper_arm.cr.L")
 if feet.has(-1) or upper==-1:
  push_error("missing native bone names")
  quit(3)
  return
 a.play(clip)
 a.seek(0,true)
 a.advance(0)
 var baseline:Array[Transform3D]=[]
 for i in feet:baseline.append(s.get_bone_global_pose(i))
 var upper0:=s.get_bone_global_pose(upper).basis.get_rotation_quaternion()
 var maxfoot:=0.0
 var maxmotion:=0.0
 for f in [0.0,.25,.5,.75,.9999]:
  a.seek(dur*f,true);a.advance(0)
  for j in feet.size():
   maxfoot=maxf(maxfoot,s.get_bone_global_pose(feet[j]).origin.distance_to(baseline[j].origin))
  maxmotion=maxf(maxmotion,rad_to_deg(upper0.angle_to(s.get_bone_global_pose(upper).basis.get_rotation_quaternion())))
 print("IDLE_POSE_METRICS feet_delta_m=",maxfoot," arm_angle_deg=",maxmotion)
 check(maxfoot<.00005,"feet remain stationary in actual native samples")
 check(maxmotion>.25,"authored upper body motion is not static")
 print("AUTHORED_IDLE_NATIVE_PASS")
 quit(0 if maxfoot<.00005 and maxmotion>.25 else 5)
