extends Node
# Explicit isolated owner-private source salvage prop; no ordinary vehicle behavior.
const MANIFEST="res://owner_preview/world/pickr.json"
const SOURCE="res://owner_preview/world/pickr-destroyed-2.bin"
const SHA="429f25cf8fa9b14887ddfbda9454e2f11b353bee9c72b6bb57971325c5216562"
const AT=Vector3(78.5630569458008,0.0000019073486328125,42.5126304626465)
const YAW=-4.99999857388599
const SCALE=.222772432873144
const EXTENT=Vector3(2.07388854026794,1.57018792629242,4.60401916503906)
const RAW_CENTER=Vector3(641.034484863281,0.000000715255737304688,264.422882080078)
var placed:StaticBody3D

static func enabled()->bool:
 return OS.has_feature("owner_preview") or OS.get_environment("LONESTAR_PRIVATE_WORLD")=="1"

func _ready()->void:
 name="PrivateSourcePickR"
 mount.call_deferred()

func inventory(model:Node3D,relative:Node3D)->Dictionary:
 var lo:=Vector3.INF;var hi:=-Vector3.INF;var counts:=0;var tris:=0;var textures:=0
 for m:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  counts+=1
  var tf:=relative.global_transform.affine_inverse()*m.global_transform
  for i in m.mesh.get_surface_count():
   if m.mesh.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES:return {}
   var data:Array=m.mesh.surface_get_arrays(i);var rows:PackedVector3Array=data[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=data[Mesh.ARRAY_INDEX]
   tris+=int((ix.size() if not ix.is_empty() else rows.size())/3)
   var mat:=m.mesh.surface_get_material(i) as BaseMaterial3D
   if mat and mat.albedo_texture:textures+=1
   for row in rows:
    var p:=tf*row;lo=lo.min(p);hi=hi.max(p)
 return {"bounds":AABB(lo,hi-lo),"meshes":counts,"triangles":tris,"albedo_textures":textures}
func routes(center:Vector2,radius:float,paths:Array)->Dictionary:
 var gap:=INF;var n:=0
 for path in paths:
  for i in range(1,path.size()):
   var a:=Vector2(path[i-1][0],path[i-1][1]);var b:=Vector2(path[i][0],path[i][1])
   gap=minf(gap,Geometry2D.get_closest_point_to_segment(center,a,b).distance_to(center)-radius);n+=1
 return {"n":n,"gap":gap,"clear":n>0 and gap>=2.}
func source_bytes()->PackedByteArray:
 var f:=FileAccess.open(SOURCE,FileAccess.READ)
 if not f or f.get_length()!=799236:return PackedByteArray()
 var b:=f.get_buffer(f.get_length())
 if FileAccess.get_sha256(SOURCE)!=SHA or b.size()<20 or b.decode_u32(0)!=0x46546c67 or b.decode_u32(4)!=2 or b.decode_u32(8)!=b.size():return PackedByteArray()
 var n:=b.decode_u32(12)
 if n<2 or n>b.size()-20 or b.decode_u32(16)!=0x4e4f534a:return PackedByteArray()
 var j=JSON.parse_string(b.slice(20,20+n).get_string_from_utf8())
 if not j is Dictionary:return PackedByteArray()
 for row in j.get("buffers",[])+j.get("images",[]):
  if not row is Dictionary or row.has("uri"):return PackedByteArray()
 return b

func mount()->void:
 if not enabled() or not FileAccess.file_exists(MANIFEST):return
 var f:=FileAccess.open(MANIFEST,FileAccess.READ)
 if not f or f.get_length()>65536:return
 var manifest=JSON.parse_string(f.get_as_text())
 if not manifest is Dictionary or manifest.get("schema")!="private_source_pickr_v1" or manifest.get("source_sha256")!=SHA or not manifest.get("protected_routes") is Array:return
 var zone:=get_parent() as Node3D
 if not zone:return
 var game=zone.get_node_or_null("Game")
 if not is_instance_valid(game) or (game.has_method("observer_only") and game.observer_only()):return
 var tick:=0
 while tick<60:
  await get_tree().physics_frame
  if not get_tree().paused:tick+=1
 if game.yard.defense.active:return
 var locomotive:Node3D=zone.get_node_or_null("Locomotive6")
 if not is_instance_valid(locomotive) or locomotive.global_position.distance_to(Vector3(1.416281,0,-16.188164))>.001 or absf(locomotive.rotation_degrees.y+95.)>.001:return
 var old:CollisionShape3D=locomotive.get_node("Collider");var old_shape:=old.shape
 var basis:=Basis(Vector3.UP,deg_to_rad(YAW));var center:=AT
 var ground:Dictionary=game.ray(center+Vector3.UP*30.,center-Vector3.UP*12.,[game.player.get_rid()])
 if ground.is_empty() or ground.normal.y<.94 or absf(float(ground.position.y)-AT.y)>.045:return
 center.y=ground.position.y
 var paths:Array=game.plots.plan.yard.tracks.duplicate(true)
 for lane in game.yard.defense.lanes:
  var path:Array=[]
  for p in game.yard.defense.way(lane):path.append([p.x,p.z])
  paths.append(path)
 paths+=manifest.protected_routes
 var route:=routes(Vector2(center.x,center.z),Vector2(EXTENT.x,EXTENT.z).length()*.5,paths)
 if not route.clear:return
 for x in [-EXTENT.x*.5,0.,EXTENT.x*.5]:
  for z in [-EXTENT.z*.5,0.,EXTENT.z*.5]:
   var p:=center+basis*Vector3(x,0,z)
   var h:Dictionary=game.ray(p+Vector3.UP*30.,p-Vector3.UP*12.,[game.player.get_rid()])
   if h.is_empty() or h.normal.y<.9 or absf(float(h.position.y)-center.y)>.045:return
 var bytes:=source_bytes()
 if bytes.is_empty():return
 var doc:=GLTFDocument.new();var state:=GLTFState.new()
 if doc.append_from_buffer(bytes,"",state)!=OK:return
 var model:=doc.generate_scene(state,60.,false,false) as Node3D
 if not model:return
 if not model.find_children("*","CollisionObject3D",true,false).is_empty():model.free();return
 var body:=StaticBody3D.new();body.name="PrivateOriginalPickRStaticWreck";body.collision_layer=0;body.collision_mask=0;zone.add_child(body)
 body.global_transform=Transform3D(basis,center)
 var holder:=Node3D.new();holder.name="VisualRoot";body.add_child(holder);holder.add_child(model)
 var original:=inventory(model,holder)
 if original.is_empty() or original.meshes!=4 or original.triangles!=9968 or original.albedo_textures!=4:body.queue_free();return
 var raw:AABB=original.bounds
 var anchor:=Vector3(raw.get_center().x,raw.position.y,raw.get_center().z)
 if anchor.distance_to(RAW_CENTER)>.003 or (raw.size*SCALE).distance_to(EXTENT)>.003:body.queue_free();return
 holder.scale=Vector3.ONE*SCALE;holder.position=-anchor*SCALE
 var fitted:=inventory(model,zone);var bounds:AABB=fitted.bounds
 if bounds.position.distance_to(Vector3(77.5425186157227,0,40.1663398742676))>.05 or bounds.end.distance_to(Vector3(79.7596664428711,1.57018971443176,44.8596801757812))>.05:body.queue_free();return
 var shape:=BoxShape3D.new();shape.size=Vector3(bounds.size.x,bounds.size.y-.02,bounds.size.z)
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,bounds.get_center()+Vector3.UP*.01);q.collision_mask=1;q.exclude=[ground.rid,game.player.get_rid()]
 var space:=zone.get_world_3d().direct_space_state
 if not space.intersect_shape(q,16).is_empty():body.queue_free();return
 var hit:=CollisionShape3D.new();hit.name="SourceMeasuredStaticHull";var proxy:=BoxShape3D.new();proxy.size=EXTENT;hit.shape=proxy;hit.position=Vector3.UP*EXTENT.y*.5;body.add_child(hit);body.collision_layer=1
 if old.shape!=old_shape:body.queue_free();return
 body.set_meta("private_visual_source_sha256",SHA);body.set_meta("private_collision_scope","measured static wreck hull; not drivable")
 for i in 3:await get_tree().physics_frame
 var cap:=CapsuleShape3D.new();cap.radius=.32;cap.height=1.8
 var inside:=PhysicsShapeQueryParameters3D.new();inside.shape=cap;inside.collision_mask=1;inside.transform=Transform3D(Basis.IDENTITY,center+Vector3.UP*.92)
 if not space.intersect_shape(inside,16).any(func(h):return h.collider==body):body.queue_free();return
 for side in [-1.,1.]:
  var p:=PhysicsShapeQueryParameters3D.new();p.shape=cap;p.collision_mask=1;p.transform=Transform3D(Basis.IDENTITY,center+basis*Vector3(side*(EXTENT.x*.5+.75),.92,0))
  if not space.intersect_shape(p,16).is_empty():body.queue_free();return
 placed=body
 print("PRIVATE_COMBINED_PICKR_NATIVE ",JSON.stringify({"source_sha":SHA,"position":str(center),"scale":SCALE,"yaw":YAW,"triangles":9968,"meshes":4,"textured_materials":4,"collision_hull":str(EXTENT),"protected_segments":route.n,"minimum_gap":route.gap,"actual_capsule_proof":true,"drivable":false}))
