extends SceneTree
func _initialize():
 call_deferred("run")
func run() -> void:
 var packed:=load("res://assets/BigGuy.glb") as PackedScene
 if not packed:quit(2);return
 var studio:=Node3D.new();root.add_child(studio)
 var m:=packed.instantiate() as Node3D;studio.add_child(m)
 var meshes=m.find_children("*","MeshInstance3D",true,false)
 var skels=m.find_children("*","Skeleton3D",true,false)
 var players=m.find_children("*","AnimationPlayer",true,false)
 var tris:=0
 for mesh in meshes:
  for i in mesh.mesh.get_surface_count():
   var a=mesh.mesh.surface_get_arrays(i)
   tris+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null and not a[Mesh.ARRAY_INDEX].is_empty() else a[Mesh.ARRAY_VERTEX].size())/3
 if meshes.size()!=1 or skels.size()!=1 or players.size()!=1 or tris!=3130:
  push_error("Source mesh/rig changed");quit(3);return
 var sk:Skeleton3D=skels[0]
 var player:AnimationPlayer=players[0]
 if sk.get_bone_count()!=81 or player.get_animation_list().size()!=10:
  push_error("Source authored animation inventory changed");quit(4);return
 var world:=WorldEnvironment.new()
 world.environment=Environment.new()
 world.environment.background_mode=Environment.BG_COLOR
 world.environment.background_color=Color("#45494b")
 world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 world.environment.ambient_light_color=Color(.85,.85,.85)
 world.environment.ambient_light_energy=.45
 world.environment.tonemap_mode=Environment.TONE_MAPPER_AGX
 studio.add_child(world)
 var key:=DirectionalLight3D.new()
 key.rotation_degrees=Vector3(-27,24,0);key.light_energy=1.3;studio.add_child(key)
 var fill:=OmniLight3D.new();fill.position=Vector3(-3,3.2,4);fill.light_energy=.6;studio.add_child(fill)
 var camera:=Camera3D.new()
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=6.1;studio.add_child(camera)
 camera.position=Vector3(3.2,3,10);camera.look_at(Vector3(0,1.8,0));camera.current=true
 var out:=OS.get_environment("BIG_GUY_VIEW_OUT")
 var clips=["idle","walk","runnin","left arm hit","right arm hit","two arm hit","take hit front","die"]
 var rows:Array[Dictionary]=[]
 for name in clips:
  if not player.has_animation(name):
   push_error("missing source action "+name);quit(5);return
  var duration:=player.get_animation(name).length
  var samples:=maxi(4,roundi(duration*10.0))
  var folder:=out.path_join(name.replace(" ","_"))
  DirAccess.make_dir_recursive_absolute(folder)
  camera.size=8.5 if name=="die" else 6.1
  player.play(name);player.pause()
  for i in samples:
   player.seek(duration*float(i)/float(samples),true)
   player.advance(0)
   for _j in 2:
    await process_frame
    await RenderingServer.frame_post_draw
   var im:=root.get_texture().get_image()
   if im==null or im.is_empty() or im.save_png(folder.path_join("%04d.png"%i))!=OK:
    push_error("native frame missing "+name);quit(6);return
  rows.append({"name":name,"duration":duration,"frames":samples,"sample_fps":float(samples)/duration,"folder":name.replace(" ","_")})
 var receipt={"source":"Piacenti Big Guy CC BY 3.0 author source, no donor geometry or animation","gpu":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"triangles":tris,"bones":sk.get_bone_count(),"source_clips":Array(player.get_animation_list()),"captured_clips":rows,"status":"PASS","scope":"Actual isolated source animation display, not physical impacts or integrated gameplay."}
 var f:=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE);f.store_string(JSON.stringify(receipt,"  "));f.close();print(JSON.stringify(receipt));quit(0)
