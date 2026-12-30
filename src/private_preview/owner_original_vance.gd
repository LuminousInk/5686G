extends RefCounted
# Private one-role direct original source; default off. No source model serialization.
const FEATURE := "application/config/owner_private_original_legacy_vance"
const PATH := "res://archive/people/vance.glb"
const SHA := "80856f1236405d480813d854a289a3460f9ea9f1faab499a57cf08a9f696af9e"
const Idle = preload("res://private_preview/owner_original_pilar_civilian_idle.gd")
const PINS := {
 "res://archive/people/vance.glb":SHA,
 "res://archive/people/ROCKETBOX-LICENSE.md":"17474e386e0b9e1a700cc3d06b2b0882a2c376d9c6b49c7f8274409b8f8d2352",
 "res://owner_preview/named_civilian_idle/vance.res":"371e3ed742f24da51be414bb12d72a7dcbceb4fe37b98be73cc917f1f4f82f52",
 "res://owner_preview/named_civilian_idle/vance-talk.res":"09d921a66d017c94541b1cbd221ed739de3b11eaebf4b95398c00343ffb3ed92",
 "res://owner_preview/named_civilian_idle/vance-walk.res":"d8f1756e3e797e3fc69dcd7255cf63db16d8bc20740d71bddfc3cf1a671e6778"
}
static func requested(game,row:Dictionary)->bool:
 return ProjectSettings.get_setting(FEATURE,false)==true and game.watch!=null and game.convoy.day>=2 and row.get("id","")=="vance"
static func mount(game,row:Dictionary,look:Dictionary,figure:Node3D)->Node3D:
 if not requested(game,row) or row.get("look","")!="vance" or look.get("mesh_path","")!=PATH or float(look.get("scale",0.))!=1. or not figure.is_inside_tree() or figure.scale!=Vector3.ONE or figure.get_child_count()!=0:
  return null
 for path:String in PINS:
  if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=PINS[path]:return null
 var source:=FileAccess.get_file_as_bytes(PATH)
 if source.size()!=10479644:return null
 var doc:=GLTFDocument.new()
 var state:=GLTFState.new()
 if doc.append_from_buffer(source,"",state,64)!=OK:return null
 var model:=doc.generate_scene(state,120.,false,false) as Node3D
 if model==null:return null
 # Preserve exact original root transform and source-weighted fit; no unweighted AABB scaling.
 figure.add_child(model)
 var inspected:=Idle.inspect(model,Idle.SOURCE[PATH])
 if inspected.is_empty():
  model.free();return null
 Idle.mount(model,PATH)
 var ap:=inspected.ap as AnimationPlayer
 if ap==null or ap.get_meta("private_civilian_idle","")!=PATH or ap.get_meta("private_civilian_talk","")!=PATH or ap.get_meta("private_civilian_walk","")!=PATH or not ap.has_animation("idle") or not ap.has_animation("talk") or not ap.has_animation("walk"):
  model.free();return null
 for part:GeometryInstance3D in model.find_children("*","GeometryInstance3D",true,false):
  part.layers |= 2
 model.set_meta("owner_original_vance_raw_path",PATH)
 model.set_meta("owner_original_vance_raw_sha256",SHA)
 return model
