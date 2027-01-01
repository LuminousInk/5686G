extends SceneTree
# HELD public-safe synthetic graphics-only diagnostic. No game, private
# scenery, save, collision proof, actual world placement or device claim.
# Stage the existing authorized CC0 maps under these portable test paths.
const SIZE:=Vector2i(512,512)
const VOLUME:=Vector3(1.0,.04,1.0)
const FILES:={
 "albedo":["res://test_data/p2/BaseColor_RGBA.png","599cba0d4de573a0364ea6f5c61f49980d67e0994ef951c59a6d94f092a440ea","c0d0db5e6d255f6ec34bbfdf3e56a9975255af1b06f0803f0c86e5cbfbf880fb",Image.FORMAT_RGBA8],
 "normal":["res://test_data/p2/NormalGL_transport.png","2b3e3138fd879411ce86e6368417f68fc541971b194e9cfd594c701ba69f18c4","f4d65f07f0868413705faea04f7219294aa18cfde6234e0716b4152ba821255e",Image.FORMAT_RGB8],
 "orm":["res://test_data/p2/ORM_RGB.png","092c5cdeafeda1d9bcf363706223ca58d7a600f6688a99d0647254249091d7d4","6564f57fbbfff822ffd0ca73acb9eae5537f76c66e7d691895869732ea545722",Image.FORMAT_RGB8]}
const SOURCE_MEMBER_SHA:={
 "LICENSE-CC0.txt":"72ebe5704b5c0a9b41b62277a28abad6b27b98b1bda1d586b704d9a606ee4fb6",
 "spalled-concrete-rusted-rebar-decal_AO.png":"0f1385b2008d28380e492fb44c99b4e7b38680435b86a45c2d73d9bd8cb04987",
 "spalled-concrete-rusted-rebar-decal_BaseColor.png":"cd5ceeacb1b22b9ec5ce02c273594e28a06e44ddfc045f9ad49c14810a6b19db",
 "spalled-concrete-rusted-rebar-decal_Height.png":"c68d5b120e444020970918b0a427ccbae28545ce29e8e5c8a29665e6493a2455",
 "spalled-concrete-rusted-rebar-decal_Metallic.png":"180c42a4b9eac6f611b548174982d810edebd66fecf37667b59a7202691ee451",
 "spalled-concrete-rusted-rebar-decal_NormalGL.png":"32628c023e595b442296207a5cf06763d680c617523df612218df2331d54dee6",
 "spalled-concrete-rusted-rebar-decal_Opacity.png":"ebf7c6cb75d54d41a8d09a1dfb1a44d50811e99b5ee6a9ba4609d5efa2d110a4",
 "spalled-concrete-rusted-rebar-decal_Roughness.png":"eca1274d3bcdb3c95d5a84f0fc291460cd79777703954e7b00ab3c5eb0449d75",
}
const PNG_CONTRACT:="8-bit RGB/RGBA; IHDR+IDAT+IEND only; CRC exact; no ancillary metadata; no color conversion/premultiply"
var pack_receipt_sha:=""
var pack_maps:Dictionary={}
var map_inputs:Dictionary={}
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

func admit_packing_receipt()->bool:
 var path:=OS.get_environment("P2_SYNTHETIC_PACK_RECEIPT")
 pack_receipt_sha=OS.get_environment("P2_SYNTHETIC_PACK_RECEIPT_SHA")
 if not path.is_absolute_path() or pack_receipt_sha.length()!=64 or not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=pack_receipt_sha:return false
 var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
 if not parsed is Dictionary:return false
 var receipt:Dictionary=parsed
 if receipt.get("scope")!="P2_CC0_LOSSLESS_PACKED_INPUTS_ONLY" or receipt.get("archive_sha256")!="c625d264628124d84e650995a4e6565a354507d1f30b8b49088eb4eeca7b18c1" or receipt.get("archive_bytes")!=2847635 or receipt.get("archive_crc_pass")!=true or receipt.get("source_member_sha256")!=SOURCE_MEMBER_SHA or receipt.get("source_channel_samples")!=7340032 or receipt.get("source_channel_mismatches")!=0 or receipt.get("derived_png_contract")!=PNG_CONTRACT:return false
 if not receipt.get("normal_transport") is Dictionary:return false
 var transport:Dictionary=receipt.normal_transport
 if transport.get("original_file")!="spalled-concrete-rusted-rebar-decal_NormalGL.png" or transport.get("original_bytes")!=704998 or transport.get("original_encoded_sha256")!="32628c023e595b442296207a5cf06763d680c617523df612218df2331d54dee6":return false
 if transport.get("derivative_file")!="NormalGL_transport.png" or transport.get("derivative_bytes")!=704982 or transport.get("derivative_encoded_sha256")!="2b3e3138fd879411ce86e6368417f68fc541971b194e9cfd594c701ba69f18c4":return false
 if transport.get("removed_chunk")!="gAMA" or transport.get("removed_bytes")!=16 or transport.get("gamma_integer")!=100000 or transport.get("source_bytes_preserved")!=true:return false
 if transport.get("original_idat_sha256")!="83e924d84c79b7f2af1cb94f7527e34ae2c4f6e93a04b39a3fff0539c4505254" or transport.get("derivative_idat_sha256")!=transport.original_idat_sha256 or transport.get("authored_rgb_sha256")!="f4d65f07f0868413705faea04f7219294aa18cfde6234e0716b4152ba821255e" or transport.get("equal_samples")!=3145728:return false
 if not receipt.get("maps") is Dictionary:return false
 pack_maps=receipt.maps
 if pack_maps.size()!=3:return false
 for role in FILES:
  if not pack_maps.get(role) is Dictionary:return false
  var row:Dictionary=pack_maps[role]
  var spec:Array=FILES[role]
  if row.get("file")!=String(spec[0]).get_file() or row.get("decoded_sha256")!=spec[2] or row.get("mode")!=("RGBA" if role=="albedo" else "RGB"):return false
  var dimensions:Variant=row.get("dimensions")
  if not dimensions is Array or dimensions.size()!=2:return false
  for dimension in dimensions:
   if not (dimension is int or dimension is float) or not is_finite(float(dimension)) or float(dimension)!=1024.0:return false
  var encoded:Variant=row.get("encoded_sha256")
  var count:Variant=row.get("bytes")
  if not encoded is String or encoded.length()!=64 or not encoded.is_valid_hex_number(false) or encoded!=encoded.to_lower() or not (count is float or count is int) or count<=0 or count!=int(count):return false
  if not row.get("png_chunks") is Array:return false
  var chunks:Array=row.png_chunks
  if role=="normal":
   if encoded!=spec[1] or count!=704982 or chunks.size()<4 or chunks.front()!="IHDR" or chunks[1]!="pHYs" or chunks.back()!="IEND":return false
   for n in range(2,chunks.size()-1):
    if chunks[n]!="IDAT":return false
  else:
   if chunks.size()<3 or chunks.front()!="IHDR" or chunks.back()!="IEND":return false
   for n in range(1,chunks.size()-1):
    if chunks[n]!="IDAT":return false
 return true

func texture(role:String)->ImageTexture:
 var spec:Array=FILES[role]
 var row:Dictionary=pack_maps[role]
 if not FileAccess.file_exists(spec[0]) or FileAccess.get_sha256(spec[0])!=row.encoded_sha256 or FileAccess.get_file_as_bytes(spec[0]).size()!=int(row.bytes):return null
 var im:=Image.load_from_file(spec[0])
 if im==null or im.is_empty() or im.get_size()!=Vector2i(1024,1024) or im.get_format()!=spec[3] or im.has_mipmaps() or pixel_sha(im)!=spec[2]:return null
 map_inputs[role]=row.duplicate(true)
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
 if not admit_packing_receipt():
  hold("exact validated CC0 packing provenance receipt required");return
 albedo=texture("albedo")
 normal=texture("normal")
 orm=texture("orm")
 if albedo==null or normal==null or orm==null:
  hold("exact CC0 validated input byte+decoded pixel identity");return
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
 var receipt:Dictionary={"scope":"SYNTHETIC NATIVE DECAL CHANNEL CONTROL ONLY; no current game, real placement, art quality or device claim","renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"adapter_api":RenderingServer.get_video_adapter_api_version(),"engine":Engine.get_version_info(),"size":[SIZE.x,SIZE.y],"projection_size":[1.0,.04,1.0],"footprint_rect_xyxy":footprint,"excluded_mask1_rect_xyxy":negative,"shared_mask2_rect_xyxy":same_layer,"receiver_layers":2,"decal_mask":2,"shared_layers_are_not_exclusive":true,"protected_synthetic_geometry_unchanged":unchanged(seal),"pack_receipt_sha256":pack_receipt_sha,"map_inputs":map_inputs,"frames":frames}
 var f:=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE)
 if f==null:
  hold("receipt write");return
 f.store_string(JSON.stringify(receipt,"  "))
 f.close()
 print("P2_SYNTHETIC_NATIVE_DECAL_CAPTURE_READY ",backend," frames=",frames.size()," compare_required=true")
 quit(0)
