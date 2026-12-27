extends Node3D
# Existing licensed Rocketbox source skeleton. Runtime bind pose only; no mesh creation.
# Character axes remain +X rightward, +Y up, +Z front. Existing VisualRoot owns yaw.
func keyname(value: String) -> String:
 return value.to_lower().replace(" ","").replace("_","").replace(":","").replace(".","")

func joint(s: Skeleton3D, label: String) -> int:
 var wanted:=keyname("Bip01 "+label)
 var found:=-1
 for k in s.get_bone_count():
  if keyname(s.get_bone_name(k))==wanted:
   if found!=-1: return -1
   found=k
 return found

func swing(s: Skeleton3D,a: int,b: int,target_local: Vector3) -> bool:
 if a<0 or b<0: return false
 var old:=s.get_bone_global_pose(a)
 var child:=s.get_bone_global_pose(b)
 var d0: Vector3=(child.origin-old.origin).normalized()
 # Correct for existing rotated VisualRoot; use wrapper basis, not global world axes.
 var target_world: Vector3=global_transform.basis*target_local
 var d1: Vector3=(s.global_transform.basis.inverse()*target_world).normalized()
 if not d0.is_finite() or not d1.is_finite() or d0.length()<.99 or d1.length()<.99: return false
 s.set_bone_global_pose(a,Transform3D(Basis(Quaternion(d0,d1))*old.basis,old.origin))
 s.force_update_all_bone_transforms()
 return true

func _ready() -> void:
 set_meta("rocketbox_relaxed_pass",false)
 var ss:=find_children("*","Skeleton3D",true,false)
 if ss.size()!=1: 
  push_error("Rocketbox skeleton missing")
  return
 var s:=ss[0] as Skeleton3D
 if s.get_bone_count() not in [80,81]:
  push_error("Rocketbox incorrect bone count")
  return
 s.force_update_all_bone_transforms()
 for side in ["L","R"]:
  var sign_x: float=1.0 if side=="L" else -1.0
  var upper:=joint(s,side+" UpperArm")
  var elbow:=joint(s,side+" Forearm")
  var hand:=joint(s,side+" Hand")
  if not swing(s,upper,elbow,Vector3(sign_x*.19,-.98,.015)) or not swing(s,elbow,hand,Vector3(sign_x*.05,-.98,.16)):
   push_error("Rocketbox relaxed pose failed")
   return
  var local_hand: Vector3=global_transform.affine_inverse()*(s.global_transform*s.get_bone_global_pose(hand).origin)
  if absf(local_hand.x)<.15 or absf(local_hand.x)>.32 or local_hand.y<.70 or local_hand.y>1.13:
   push_error("Rocketbox restored joint position out of range")
   return
 set_meta("rocketbox_relaxed_pass",true)
 print("ROCKETBOX_ACTUAL_MOUNT_IDLE_PASS ",name," bones=",s.get_bone_count())
