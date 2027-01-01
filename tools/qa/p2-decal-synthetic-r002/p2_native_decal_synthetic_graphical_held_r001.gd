extends SceneTree
# HELD public-safe synthetic graphics-only diagnostic. No game, private
# scenery, save, collision proof, actual world placement or device claim.
# Stage the existing authorized CC0 maps under these portable test paths.
const SIZE:=Vector2i(512,512)
const VOLUME:=Vector3(1.0,.04,1.0)
const FILES:={
 "albedo":["res://test_data/p2/BaseColor_RGBA.png","599cba0d4de573a0364ea6f5c61f49980d67e0994ef951c59a6d94f092a440ea","c0d0db5e6d255f6ec34bbfdf3e56a9975255af1b06f0803f0c86e5cbfbf880fb",Image.FORMAT_RGBA8],
 "normal":["res://test_data/p2/spalled-concrete-rusted-rebar-decal_NormalGL.png","32628c023e595b442296207a5cf06763d680c617523df612218df2331d54dee6","f4d65f07f0868413705faea04f7219294aa18cfde6234e0716b4152ba821255e",Image.FORMAT_RGB8],
 "orm":["res://test_data/p2/ORM_RGB.png","092c5cdeafeda1d9bcf363706223ca58d7a600f6688a99d0647254249091d7d4","6564f57fbbfff822ffd0ca73acb9eae5537f76c66e7d691895869732ea545722",Image.FORMAT_RGB8]}
var viewport:SubViewport
var camera:Camera3D
var decal:Decal
var albedo:ImageTexture
var normal:ImageTexture
var orm:ImageTexture
var receiver:MeshInstance3D
var excluded:MeshInstance3D
var shared:MeshInstance3D
var out:=""
var backend:=""
var frames:Dictionary={}

func _initialize()->void:
 run.call_deferred()

func hold(reason:String)->void:
 printerr("P2_SYNTHETIC_DECAL_HOLD ",reason)
 quit(2)

func pixel_sha(im:Image)->String:
 var h:=HashingContext.new()
 if h.start(HashingContext.HASH_SHA256)!=OK or h.update(im.get_data())!=OK:return ""
 return h.finish().hex_encode()

func texture(role:String)->ImageTexture:
 var spec:Array=FILES[role]
 if not FileAccess.file_exists(spec[0]) or FileAccess.get_sha256(spec[0])!=spec[1]:return null
 var im:=Image.load_from_file(spec[0])
 if im==null or im.is_empty() or im.get_size()!=Vector2i(1024,1024) or im.get_format()!=spec[3] or im.has_mipmaps() or pixel_sha(im)!=spec[2]:return null
 return ImageTexture.create_from_image(im)

func slab(parent:Node3D,label:String,extent:Vector2,position:Vector3,layers:int,color:Color)->MeshInstance3D:
 var node:=MeshInstance3D.new()
 node.name=label
 var mesh:=PlaneMesh.new()
 mesh.size=extent
 node.mesh=mesh
 var material:=StandardMaterial3D.new()
 material.albedo_color=color
 material.roughness=.42
 material.metallic=.15
 node.material_override=material
 node.layers=layers
 node.position=position
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
 parent.add_child(node)
 return node

func rect_for(center:Vector3,extent:Vector2)->Array:
 var lo:=Vector2(INF,INF)
 var hi:=Vector2(-INF,-INF)
 for x in [-1.0,1.0]:
  for z in [-1.0,1.0]:
   var q:=camera.unproject_position(center+Vector3(extent.x*.5*x,0.0,extent.y*.5*z))
   lo=lo.min(q)
   hi=hi.max(q)
 return [floori(lo.x),floori(lo.y),ceili(hi.x),ceili(hi.y)]

func capture(label:String)->Dictionary:
 for i in 3:
  await process_frame
  await RenderingServer.frame_post_draw
 var im:=viewport.get_texture().get_image()
 if im==null or im.is_empty() or im.get_size()!=SIZE:return {}
 im.convert(Image.FORMAT_RGBA8)
 var path:=out.path_join(label+".png")
 if FileAccess.file_exists(path) or im.save_png(path)!=OK:return {}
 return {"file":label+".png","png_sha256":FileAccess.get_sha256(path),"rgba_sha256":pixel_sha(im),"bytes":FileAccess.get_file_as_bytes(path).size()}

func unchanged(seal:Dictionary)->bool:
 return receiver.mesh==seal.receiver_mesh and receiver.material_override==seal.receiver_material and receiver.global_transform==seal.receiver_transform and receiver.layers==2 and excluded.mesh==seal.excluded_mesh and excluded.material_override==seal.excluded_material and excluded.global_transform==seal.excluded_transform and excluded.layers==1 and shared.mesh==seal.shared_mesh and shared.material_override==seal.shared_material and shared.global_transform==seal.shared_transform and shared.layers==2 and camera.global_transform==seal.camera and decal.transform==Transform3D.IDENTITY and decal.size==VOLUME and decal.cull_mask==2

func configure(role:String)->void:
 # Native normal/ORM-only Decal still needs actual alpha-bearing albedo;
 # native albedo_mix=0 suppresses only color, not its source alpha mask.
 decal.hide()
 decal.texture_albedo=albedo
 decal.texture_normal=normal if role in ["normal","full"] else null
 decal.texture_orm=orm if role in ["orm","full"] else null
 decal.albedo_mix=1.0 if role in ["albedo","full"] else 0.0
 decal.show()

func run()->void:
 backend=OS.get_environment("P2_SYNTHETIC_RENDERER")
 out=OS.get_environment("P2_SYNTHETIC_OUT")
 if OS.get_environment("P2_SYNTHETIC_GRAPHICAL_REVIEW")!="1" or not OS.has_feature("editor") or DisplayServer.get_name().to_lower()=="headless" or backend not in ["forward_plus","mobile"] or RenderingServer.get_current_rendering_method()!=backend or not out.is_absolute_path() or not DirAccess.dir_exists_absolute(out) or not DirAccess.get_files_at(out).is_empty() or not DirAccess.get_directories_at(out).is_empty():
  hold("explicit actual graphical Forward+ or Mobile renderer and fresh output required");return
 albedo=texture("albedo")
 normal=texture("normal")
 orm=texture("orm")
 if albedo==null or normal==null or orm==null:
  hold("exact CC0 source byte+decoded pixel identity");return
 viewport=SubViewport.new()
 viewport.size=SIZE
 viewport.own_world_3d=true
 viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 viewport.msaa_3d=Viewport.MSAA_DISABLED
 viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
 viewport.use_taa=false
 viewport.transparent_bg=false
 root.add_child(viewport)
 var stage:=Node3D.new()
 viewport.add_child(stage)
 var env:=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 env.environment.background_color=Color(.075,.085,.10)
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=Color(.7,.75,.8)
 env.environment.ambient_light_energy=.55
 env.environment.tonemap_mode=Environment.TONE_MAPPER_LINEAR
 stage.add_child(env)
 var sun:=DirectionalLight3D.new()
 sun.rotation_degrees=Vector3(-55,-35,0)
 sun.light_energy=1.4
 sun.shadow_enabled=false
 stage.add_child(sun)
 receiver=slab(stage,"SyntheticReceiver",Vector2(2.8,2.8),Vector3.ZERO,2,Color(.62,.61,.59))
 # Two coplanar-ish elevated synthetic witnesses INSIDE the same volume:
 # layer1 must remain unchanged; mask-sharing layer2 demonstrates nonexclusive
 # projection. Colors distinguish these originally visible synthetic patches.
 excluded=slab(stage,"ExcludedMask1",Vector2(.14,.14),Vector3(-.18,.005,0),1,Color(.42,.60,.78))
 shared=slab(stage,"SharedMask2",Vector2(.14,.14),Vector3(.18,.005,0),2,Color(.70,.55,.42))
 camera=Camera3D.new()
 camera.position=Vector3(0,4,0)
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 camera.size=3.2
 camera.cull_mask=0xfffff
 stage.add_child(camera)
 camera.look_at(Vector3.ZERO,Vector3.FORWARD)
 camera.current=true
 decal=Decal.new()
 decal.name="SyntheticExactCC0NativeDecal"
 decal.hide()
 decal.size=VOLUME
 decal.cull_mask=2
 decal.upper_fade=0.0
 decal.lower_fade=0.0
 decal.normal_fade=.95
 decal.modulate=Color.WHITE
 stage.add_child(decal)
 await process_frame
 var seal:Dictionary={"receiver_mesh":receiver.mesh,"receiver_material":receiver.material_override,"receiver_transform":receiver.global_transform,"excluded_mesh":excluded.mesh,"excluded_material":excluded.material_override,"excluded_transform":excluded.global_transform,"shared_mesh":shared.mesh,"shared_material":shared.material_override,"shared_transform":shared.global_transform,"camera":camera.global_transform}
 var footprint:=rect_for(Vector3.ZERO,Vector2.ONE)
 var negative:=rect_for(excluded.global_position,Vector2(.14,.14))
 var same_layer:=rect_for(shared.global_position,Vector2(.14,.14))
 for label in ["baseline_a0","baseline_a1"]:
  var result:=await capture(label)
  if result.is_empty() or not unchanged(seal):
   hold("real baseline frame or source identity");return
  frames[label]=result
 for role in ["albedo","normal","orm","full"]:
  configure(role)
  if not decal.is_visible_in_tree() or decal.texture_albedo!=albedo or decal.texture_normal!=(normal if role in ["normal","full"] else null) or decal.texture_orm!=(orm if role in ["orm","full"] else null) or decal.albedo_mix!=(1.0 if role in ["albedo","full"] else 0.0) or not unchanged(seal):
   hold("actual native Decal channel binding "+role);return
  var result:=await capture(role+"_b")
  if result.is_empty() or not unchanged(seal):
   hold("actual channel draw/camera/source "+role);return
  frames[role+"_b"]=result
  decal.hide()
  var restore:=await capture(role+"_restore")
  if restore.is_empty() or not unchanged(seal):
   hold("actual hidden restore "+role);return
  frames[role+"_restore"]=restore
 var receipt:Dictionary={"scope":"SYNTHETIC NATIVE DECAL CHANNEL CONTROL ONLY; no current game, real placement, art quality or device claim","renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"adapter_api":RenderingServer.get_video_adapter_api_version(),"engine":Engine.get_version_info(),"size":[SIZE.x,SIZE.y],"projection_size":[1.0,.04,1.0],"footprint_rect_xyxy":footprint,"excluded_mask1_rect_xyxy":negative,"shared_mask2_rect_xyxy":same_layer,"receiver_layers":2,"decal_mask":2,"shared_layers_are_not_exclusive":true,"protected_synthetic_geometry_unchanged":unchanged(seal),"frames":frames}
 var f:=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE)
 if f==null:
  hold("receipt write");return
 f.store_string(JSON.stringify(receipt,"  "))
 f.close()
 print("P2_SYNTHETIC_NATIVE_DECAL_CAPTURE_READY ",backend," frames=",frames.size()," compare_required=true")
 quit(0)
