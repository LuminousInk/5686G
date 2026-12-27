extends SceneTree

func _initialize():
 call_deferred("run")

func run() -> void:
 var packed := load("res://assets/Mutant.glb") as PackedScene
 if not packed:
  push_error("Missing actual source model")
  quit(2)
  return
 var studio := Node3D.new()
 root.add_child(studio)
 var m := packed.instantiate() as Node3D
 studio.add_child(m)
 var meshes := m.find_children("*","MeshInstance3D",true,false)
 var skels := m.find_children("*","Skeleton3D",true,false)
 var tris := 0
 for mesh in meshes:
  for i in mesh.mesh.get_surface_count():
   var a = mesh.mesh.surface_get_arrays(i)
   tris += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null and not a[Mesh.ARRAY_INDEX].is_empty() else a[Mesh.ARRAY_VERTEX].size())/3
 if meshes.size()!=2 or skels.size()!=1 or tris!=3930:
  push_error("Source model changed")
  quit(3)
  return
 var world := WorldEnvironment.new()
 world.environment=Environment.new()
 world.environment.background_mode=Environment.BG_COLOR
 world.environment.background_color=Color("#45494b")
 world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 world.environment.ambient_light_color=Color(0.85,0.85,0.85)
 world.environment.ambient_light_energy=0.55
 world.environment.tonemap_mode=Environment.TONE_MAPPER_AGX
 studio.add_child(world)
 var light:=DirectionalLight3D.new()
 light.rotation_degrees=Vector3(-32,28,0)
 light.light_energy=1.8
 studio.add_child(light)
 var fill:=OmniLight3D.new()
 fill.position=Vector3(-2,2,2)
 fill.light_energy=0.8
 studio.add_child(fill)
 var camera:=Camera3D.new()
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 camera.size=2.2
 studio.add_child(camera)
 camera.position=Vector3(.18,.95,3)
 camera.look_at(Vector3(0,.9,.16))
 camera.current=true
 for _i in 8:
  await process_frame
  await RenderingServer.frame_post_draw
 var out:=OS.get_environment("MUTANT_VIEW_OUT")
 var image:=root.get_texture().get_image()
 if image==null or image.is_empty() or image.save_png(out.path_join("front.png"))!=OK:
  push_error("Missing actual native screenshot")
  quit(4)
  return
 camera.position=Vector3(2.5,1.0,2.5)
 camera.look_at(Vector3(0,.9,.16))
 for _i in 8:
  await process_frame
  await RenderingServer.frame_post_draw
 image=root.get_texture().get_image()
 if image==null or image.is_empty() or image.save_png(out.path_join("three-quarter.png"))!=OK:
  push_error("Missing actual second screenshot")
  quit(5)
  return
 var receipt={"source":"thecubber mutant original source converted from 2011 blend; attribution CC BY-SA 3.0","renderer":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),"triangles":tris,"mesh_count":meshes.size(),"bones":skels[0].get_bone_count(),"images":["front.png","three-quarter.png"],"animation":"not exported; source-only visual inspection","status":"PASS"}
 var f=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE)
 f.store_string(JSON.stringify(receipt,"  "))
 f.close()
 print(JSON.stringify(receipt))
 quit(0)
