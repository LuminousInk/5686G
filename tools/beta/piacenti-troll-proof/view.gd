extends SceneTree
func _initialize():
 call_deferred("run")
func run() -> void:
 var packed := load("res://assets/Troll.glb") as PackedScene
 if not packed:
  push_error("Missing source model")
  quit(2); return
 var studio:=Node3D.new()
 root.add_child(studio)
 var m:=packed.instantiate() as Node3D
 studio.add_child(m)
 var meshes=m.find_children("*","MeshInstance3D",true,false)
 var skels=m.find_children("*","Skeleton3D",true,false)
 var anims=m.find_children("*","AnimationPlayer",true,false)
 var tris:=0
 for mesh in meshes:
  for i in mesh.mesh.get_surface_count():
   var a=mesh.mesh.surface_get_arrays(i)
   tris+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null and not a[Mesh.ARRAY_INDEX].is_empty() else a[Mesh.ARRAY_VERTEX].size())/3
 if meshes.size()!=3 or skels.size()!=1 or anims.size()!=1 or tris!=6370:
  push_error("source rig or mesh changed")
  quit(3);return
 var player:AnimationPlayer=anims[0]
 var sk:Skeleton3D=skels[0]
 var clip=player.get_animation_list()[0]
 var duration=player.get_animation(clip).length
 if sk.get_bone_count()!=33 or duration<1.8 or duration>2.3:
  push_error("original source animation timing changed")
  quit(4);return
 var world:=WorldEnvironment.new()
 world.environment=Environment.new()
 world.environment.background_mode=Environment.BG_COLOR
 world.environment.background_color=Color("#45494b")
 world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 world.environment.ambient_light_color=Color(.85,.85,.85)
 world.environment.ambient_light_energy=.35
 world.environment.tonemap_mode=Environment.TONE_MAPPER_AGX
 studio.add_child(world)
 var key:=DirectionalLight3D.new()
 key.rotation_degrees=Vector3(-26,22,0)
 key.light_energy=1.0
 studio.add_child(key)
 var fill:=OmniLight3D.new()
 fill.position=Vector3(-2.2,3.0,3.5)
 fill.light_energy=.4
 studio.add_child(fill)
 var camera:=Camera3D.new()
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 camera.size=3.5
 studio.add_child(camera)
 camera.position=Vector3(.72,1.6,6.0)
 camera.look_at(Vector3(0,1.55,0))
 camera.current=true
 player.play(clip)
 player.pause()
 var out:=OS.get_environment("TROLL_VIEW_OUT")
 var samples:=16
 for i in samples:
  player.seek(duration*float(i)/float(samples),true)
  player.advance(0.0)
  for _j in 3:
   await process_frame
   await RenderingServer.frame_post_draw
  var im:=root.get_texture().get_image()
  if im==null or im.is_empty() or im.save_png(out.path_join("%04d.png"%i))!=OK:
   push_error("Actual native frame missing")
   quit(5);return
 var receipt={"source":"Piacenti Troll Mauler CC BY 3.0; original visible source rig, maps and authored NLA motion","renderer":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),"triangles":tris,"meshes":meshes.size(),"bones":sk.get_bone_count(),"source_action":str(clip),"duration_s":duration,"frames":samples,"sample_fps":float(samples)/duration,"status":"PASS","scope":"Isolated actual original stationary authored motion; not combat, game-world footage or device measurement."}
 var f:=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE)
 f.store_string(JSON.stringify(receipt,"  "));f.close()
 print(JSON.stringify(receipt));quit(0)
