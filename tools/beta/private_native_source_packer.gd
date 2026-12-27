extends SceneTree
const ASSETS=[
 {"glb":"res://demo/creatures/giant-cockroach-512.glb","out":"res://demo/creatures/RoachSourcePacked.res","sha":"b36decdfd285d848703d8d0de9a074b93fdb7686b5dd0a55dcc6407c59264cc6"},
 {"glb":"res://demo/creatures/QuadShell-source-embedded.glb","out":"res://demo/creatures/QuadShellSourcePacked.res","sha":"4c05d8e3ac96bd42510dc592b1661211127564cf0fd5b36ba486c407ef652e20"}
]
func _initialize()->void:run.call_deferred()
func own(n:Node,o:Node)->void:
 for child in n.get_children():
  child.owner=o
  own(child,o)
func run()->void:
 for spec in ASSETS:
  if FileAccess.get_sha256(spec.glb)!=spec.sha:push_error("SOURCE HASH HOLD");quit(2);return
  var gd:=GLTFDocument.new();var st:=GLTFState.new()
  if gd.append_from_file(ProjectSettings.globalize_path(spec.glb),st)!=OK:push_error("GLTF HOLD");quit(2);return
  var scene:=gd.generate_scene(st,120,false,false)
  own(scene,scene)
  var packed:=PackedScene.new()
  if packed.pack(scene)!=OK:push_error("PACK HOLD");quit(2);return
  if ResourceSaver.save(packed,spec.out,ResourceSaver.FLAG_BUNDLE_RESOURCES)!=OK:push_error("SAVE HOLD");quit(2);return
  scene.free()
  var reload:=ResourceLoader.load(spec.out,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE)
  if not reload is PackedScene:push_error("RELOAD HOLD");quit(2);return
  var reopened:Node=reload.instantiate()
  root.add_child(reopened); await process_frame
  print("DIRECT_SOURCE_PACK ",spec.out," rig=",reopened.find_children("*","Skeleton3D",true,false).size()," player=",reopened.find_children("*","AnimationPlayer",true,false).size())
  reopened.queue_free();await process_frame
 print("DIRECT_PACK_PERSISTED assets=2 no_source_edits=true")
 quit(0)
