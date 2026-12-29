extends Node
# Explicit private visual-only replacement of the existing streamed Randy.
# Quartermaster (legacy internal Ticket node/person) is deliberately untouched.
const SOURCE="res://owner_preview/world/randy-mister-handy.bin"
const SHA="5abb7bb97e621c363ba416b3642d236c8a036d92126015202a60a7ab84128b21"
const BYTES=8865224
const ZONE_SHA="b56d71e06ba0fdad0b38cdb8cdd39969b1c3f27daaab18594f16aff00801f0ec"
const RAW_LO=Vector3(-7.355327,1.675308,-1.850764)
const RAW_HI=Vector3(-2.976624,4.391192,1.120188)
const TARGET_HEIGHT=1.5
const HOVER=.12
# Largest exact welded source component, 12578tri, spherical torso.
const CORE=Vector3(-4.98641102,3.74820548,-1.11151250)
const CORE_DIAMETER_RAW=1.28597256
var game:Node
var mounted_id:=0
var busy:=false
var latest:Dictionary={}

static func source_path()->String:
 if OS.has_feature("owner_preview") and FileAccess.file_exists(SOURCE):return SOURCE
 if DisplayServer.get_name()=="headless" and OS.get_environment("LONESTAR_PRIVATE_RANDY")=="1":
  return OS.get_environment("LONESTAR_PRIVATE_RANDY_SOURCE")
 return ""
static func enabled()->bool:
 return not source_path().is_empty()

func _ready()->void:
 name="PrivateStreamedRandySource"
 start.call_deferred()

func start()->void:
 if not enabled():return
 game=get_parent().get_node_or_null("Game")
 if not game or FileAccess.get_sha256(game.content("zones/boneyard.json"))!=ZONE_SHA:
  print("PRIVATE_RANDY_HOLD exact authored sector source");return
 game.corridor.sectors.instantiated.connect(on_part)
 if game.corridor.sectors.loaded.has("boneyard"):
  var body=game.corridor.sectors.loaded["boneyard"].get_node_or_null("mr_handy_randy_00")
  if body:on_part("boneyard",body)

func on_part(id:String,part:Node3D)->void:
 if id!="boneyard" or part.get_meta("instance_id","")!="boneyard_mr_handy_randy_00":return
 mount.call_deferred(part)

func done(result:Dictionary)->void:
 latest=result
 busy=false
 print("PRIVATE_RANDY_SOURCE_",("PASS " if result.ok else "HOLD "),JSON.stringify(result))

func mount(body:Node3D)->void:
 if busy or not is_instance_valid(body) or body.get_instance_id()==mounted_id:return
 busy=true
 # Wait for actual world publication before physical clearance queries.
 for i in 240:
  if not is_instance_valid(body):busy=false;return
  if not game.corridor.sectors.building.has("boneyard"):break
  await get_tree().physics_frame
 for i in 3:await get_tree().physics_frame
 if not is_instance_valid(body):busy=false;return
 if game.corridor.sectors.building.has("boneyard") or not body is StaticBody3D or body.get_meta("asset_tag","")!="npc.mr_handy_randy" or body.get_meta("label","")!="Randy" or body.get_meta("archive_key","")!="npc/mr_handy_randy":
  done({"ok":false,"reason":"exact streamed identity/publication"});return
 if absf(body.position.x+6.)>.0002 or absf(body.position.z+11.)>.0002 or body.scale!=Vector3.ONE:
  done({"ok":false,"reason":"exact authored separate Randy anchor","actual":str(body.position)});return
 var quartermaster:Node3D=game.get_parent().get_node_or_null("Ticket")
 if not quartermaster or quartermaster==body:
  done({"ok":false,"reason":"original separate Quartermaster missing"});return
 var figure:Node3D=body.get_node_or_null("VisualRoot")
 var old:CollisionShape3D=null
 var label:Label3D=null
 for child in body.get_children():
  if child is CollisionShape3D:old=child
  if child is Label3D and child.text=="Randy":label=child
 if not figure or not old or not old.shape is BoxShape3D or old.shape.size.distance_to(Vector3(.7,1.8,.65))>.0002 or not label or not body.get_meta("placeholder_pending",false):
  done({"ok":false,"reason":"exact original placeholder, collision and label"});return
 var path:=source_path()
 var file:=FileAccess.open(path,FileAccess.READ)
 if not file or file.get_length()!=BYTES or FileAccess.get_sha256(path)!=SHA:
  done({"ok":false,"reason":"exact owner-private original source bytes"});return
 file.close()
 var doc:=GLTFDocument.new()
 var state:=GLTFState.new()
 if doc.append_from_buffer(FileAccess.get_file_as_bytes(path),"",state,64)!=OK:
  done({"ok":false,"reason":"native original import"});return
 var source:=doc.generate_scene(state,120.,false,false)
 if not source:
  done({"ok":false,"reason":"native original scene"});return
 var holder:=Node3D.new();holder.name="PrivateOriginalMisterHandy";holder.visible=false
 body.add_child(holder);holder.add_child(source)
 var meshes:Array=source.find_children("*","MeshInstance3D",true,false)
 var lo:=Vector3(INF,INF,INF);var hi:=-lo;var tris:=0;var rows:=0
 if meshes.size()!=4 or not source.find_children("*","Skeleton3D",true,false).is_empty() or not source.find_children("*","AnimationPlayer",true,false).is_empty():
  holder.free();done({"ok":false,"reason":"exact original native source inventory"});return
 for part:MeshInstance3D in meshes:
  if part.mesh.get_surface_count()!=1:
   holder.free();done({"ok":false,"reason":"exact original surfaces"});return
  var arr:Array=part.mesh.surface_get_arrays(0)
  var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
  var ix:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
  var tr:=holder.global_transform.affine_inverse()*part.global_transform
  for p in v:
   var point:Vector3=tr*p
   lo=lo.min(point);hi=hi.max(point)
  var mat:Material=part.mesh.surface_get_material(0)
  if not mat is BaseMaterial3D or not mat.albedo_texture or mat.albedo_texture.get_width()!=1024 or mat.albedo_texture.get_height()!=1024:
   holder.free();done({"ok":false,"reason":"original visible texture proof"});return
  rows+=v.size();tris+=int(ix.size()/3)
 if rows!=95205 or tris!=120366 or lo.distance_to(RAW_LO)>.0002 or hi.distance_to(RAW_HI)>.0002:
  holder.free();done({"ok":false,"reason":"exact original native geometry and bounds","rows":rows,"tris":tris,"lo":str(lo),"hi":str(hi)});return
 var scale:=TARGET_HEIGHT/(hi.y-lo.y)
 var ext:Vector3=(hi-lo)*scale
 var center:=Vector3(CORE.x,lo.y,CORE.z)
 var visual_lo:Vector3=(lo-center)*scale
 var visual_hi:Vector3=(hi-center)*scale
 var yaw_basis:=Basis(Vector3.UP,figure.rotation.y)
 var visual_mid:Vector3=yaw_basis*Vector3((visual_lo.x+visual_hi.x)*.5,0,(visual_lo.z+visual_hi.z)*.5)
 var skip:Array[RID]=[body.get_rid(),game.player.get_rid()]
 var space:PhysicsDirectSpaceState3D=body.get_world_3d().direct_space_state
 var min_floor:=INF;var max_floor:=-INF
 for i in 7:
  for j in 7:
   var offset:=Vector3(lerpf(visual_lo.x,visual_hi.x,float(i)/6.),0,lerpf(visual_lo.z,visual_hi.z,float(j)/6.))
   var p:=body.global_position+body.global_basis*yaw_basis*offset
   var hit:Dictionary=game.ray(p+Vector3.UP*1.,p-Vector3.UP*1.,skip)
   if hit.is_empty() or hit.normal.y<.98:
    holder.free();done({"ok":false,"reason":"actual source footprint support","point":str(p),"collider":str(hit.get("collider",""))});return
   min_floor=minf(min_floor,hit.position.y);max_floor=maxf(max_floor,hit.position.y)
 if max_floor-min_floor>.05:
  holder.free();done({"ok":false,"reason":"actual source hover support slope","range":[min_floor,max_floor]});return
 var ground_offset:float=max_floor-body.global_position.y
 var shape:=BoxShape3D.new();shape.size=ext
 var local_xform:=Transform3D(yaw_basis,visual_mid+Vector3.UP*(ground_offset+HOVER+ext.y*.5))
 var query:=PhysicsShapeQueryParameters3D.new()
 query.shape=shape;query.transform=body.global_transform*local_xform;query.exclude=skip;query.collision_mask=1
 var hits:=space.intersect_shape(query,32)
 if not hits.is_empty():
  var paths:Array=hits.map(func(h):return str(h.collider.get_path()))
  holder.free();done({"ok":false,"reason":"actual source envelope obstructed","source_extent":str(ext),"colliders":paths,"anchor":str(body.global_position)});return
 # Outer box above was a visual clearance query only. Keep the original
 # collider resource and transform exactly. Largest source torso diameter
 # .710251m matches the original .7 x .65 body footprint closely; outer arms
 # intentionally nonblocking. Center source torso on authored original body.
 holder.position.y=ground_offset+HOVER;holder.scale=Vector3.ONE*scale
 holder.rotation.y=figure.rotation.y
 source.position-=center
 var old_shape:Shape3D=old.shape;var old_transform:Transform3D=old.transform
 var old_shape_id:=old_shape.get_instance_id()
 figure.hide();holder.show()
 await get_tree().physics_frame
 if not is_instance_valid(body):busy=false;return
 var approach_count:=0
 var cap:=CapsuleShape3D.new();cap.radius=.32;cap.height=1.8
 for direction in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
  var old_size:Vector3=old.shape.size
  var reach:float=(old_size.x*.5 if absf(direction.x)>0 else old_size.z*.5)+.75
  var p:Vector3=body.global_position+body.global_basis*direction*reach
  var ground:Dictionary=game.ray(p+Vector3.UP*1.,p-Vector3.UP*1.,skip)
  if ground.is_empty() or ground.normal.y<.98:continue
  var probe:=PhysicsShapeQueryParameters3D.new();probe.shape=cap;probe.exclude=[game.player.get_rid()]
  probe.transform=Transform3D(Basis.IDENTITY,ground.position+Vector3.UP*.94)
  if not space.intersect_shape(probe,1).is_empty():continue
  var eye:Vector3=ground.position+Vector3.UP*1.65
  var aim:Vector3=body.global_position+Vector3.UP*(ground_offset+HOVER+(CORE.y-lo.y)*scale)
  var hit:Dictionary=game.ray(eye,aim,[game.player.get_rid()])
  if not hit.is_empty() and hit.collider==body and eye.distance_to(hit.position)<3.5:approach_count+=1
 if approach_count<1 or old.shape.get_instance_id()!=old_shape_id or old.transform!=old_transform:
  figure.show();holder.free()
  done({"ok":false,"reason":"no actual clear original Check Randy approach"});return
 body.set_meta("placeholder_pending",false)
 body.set_meta("resolved_path",SOURCE)
 body.set_meta("private_source_sha",SHA)
 mounted_id=body.get_instance_id()
 done({"ok":true,"source_sha":SHA,"triangles":tris,"rows":rows,"mesh_count":4,"original_authored_clips":0,"source_uniform_scale":scale,"source_extent":str(ext),"hover_m":HOVER,"native_ground_samples":49,"native_ground_range":[min_floor,max_floor],"actual_safe_interaction_approaches":approach_count,"body_id":mounted_id,"quartermaster_unchanged":quartermaster==game.get_parent().get_node("Ticket"),"name":label.text,"core_diameter_m":CORE_DIAMETER_RAW*scale,"source_core_center":str(CORE),"original_collider_shape_unchanged":old.shape.get_instance_id()==old_shape_id,"original_collider_transform_unchanged":old.transform==old_transform,"scope":"private static source visual, exact original centered core collider, peripheral arms nonblocking; mobile 120K HOLD"})
