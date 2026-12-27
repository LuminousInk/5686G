extends SceneTree
func _initialize(): run.call_deferred()
func run():
 var zone=(load("res://main.tscn") as PackedScene).instantiate()
 root.add_child(zone)
 current_scene=zone
 for i in 8: await process_frame
 var game=zone.get_node("Game")
 var base=game.armory.view.get_node_or_null("VisualRoot")
 if not is_instance_valid(base): quit(2); return
 paused=true
 var id=game.weapon.id
 var hp=game.hp
 var rounds=game.rounds
 var payload=SaveManager.rows(game.bag)
 var holder=Node3D.new()
 holder.name="SourceArtPreview"
 base.add_child(holder)
 var source=OS.get_environment("SOURCE_ART_DIR")
 var rows=[["fallout4-shotgun-1k.glb","059a45508d719980a9dcfe126337100485e2c9945ecf63b48881752d79e08c9d",1274],["fallout-10mm-foxx-1k.glb","52a6180fd2c3d06e9b44a0e47a2b9a3055b271182eb20f5c4c5f4e0e7536a929",8588]]
 for row in rows:
  var path=source.path_join(row[0])
  if FileAccess.get_sha256(path)!=row[1]: quit(3); return
  var doc=GLTFDocument.new()
  var st=GLTFState.new()
  if doc.append_from_file(path,st)!=OK: quit(4); return
  var model=doc.generate_scene(st,30,false,false)
  if not model is Node3D: quit(5); return
  holder.add_child(model)
  var instances=model.find_children("*","MeshInstance3D",true,false)
  var triangles=0
  var textures=0
  for node in instances:
   if node.mesh==null: quit(6); return
   for s in node.mesh.get_surface_count():
    if node.mesh.surface_get_primitive_type(s)!=Mesh.PRIMITIVE_TRIANGLES: quit(7); return
    var n=node.mesh.surface_get_array_index_len(s)
    if n==0: n=node.mesh.surface_get_array_len(s)
    triangles+=n/3
    var mat=node.get_active_material(s) as BaseMaterial3D
    if mat and mat.get_texture(BaseMaterial3D.TEXTURE_ALBEDO):textures+=1
  if triangles!=row[2] or textures==0 or game.weapon.id!=id or game.hp!=hp or game.rounds!=rounds or SaveManager.rows(game.bag)!=payload: quit(8); return
  print("SOURCE_ART_MOUNT_PASS ",row[0]," triangles=",triangles," native_material_refs=",textures," existing_slot_unchanged=",id)
  model.free()
 holder.free()
 print("COSMETIC_SOURCE_MOUNT_RESULT pass=2 fail=0 existing gameplay unchanged")
 quit(0)
