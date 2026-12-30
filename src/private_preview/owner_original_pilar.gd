extends RefCounted
# Private one-role direct original source; default off. No source model serialization.
const FEATURE := "application/config/owner_private_original_legacy_civilians"
const PATH := "res://archive/people/reyes.glb"
const SHA := "f2a127fa0588f672f2143fac4c482445afdd92dcfad80d2b82544f3277cc25c3"
const Idle = preload("res://private_preview/owner_original_pilar_civilian_idle.gd")
const PINS := {
 "res://archive/people/reyes.glb":SHA,
 "res://archive/people/ROCKETBOX-LICENSE.md":"17474e386e0b9e1a700cc3d06b2b0882a2c376d9c6b49c7f8274409b8f8d2352",
 "res://owner_preview/named_civilian_idle/reyes.res":"a8fbe47546aea0c248b7b8a66ca1ed4a3e54382fa639713936b51809bb2d6680",
 "res://owner_preview/named_civilian_idle/reyes-talk.res":"a43ad2604fb4c8ad73c12abe2a60ddf99ebe835eea296be6f7ccc597be0bf6bb",
 "res://owner_preview/named_civilian_idle/reyes-walk.res":"82c05fe4ee53e260beaf71fff9576ef1a2bb111f516ea319d19569ff41e9afeb"
}
static func requested(game,row:Dictionary)->bool:
 return ProjectSettings.get_setting(FEATURE,false)==true and game.watch!=null and game.convoy.day>=2 and row.get("id","")=="pilar"
static func mount(game,row:Dictionary,look:Dictionary,figure:Node3D)->Node3D:
 if not requested(game,row) or row.get("look","")!="reyes" or look.get("mesh_path","")!=PATH or float(look.get("scale",0.))!=1. or not figure.is_inside_tree() or figure.scale!=Vector3.ONE or figure.get_child_count()!=0:
  return null
 for path:String in PINS:
  if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=PINS[path]:return null
 var source:=FileAccess.get_file_as_bytes(PATH)
 if source.size()!=7671164:return null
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
 model.set_meta("owner_original_pilar_raw_path",PATH)
 model.set_meta("owner_original_pilar_raw_sha256",SHA)
 return model
