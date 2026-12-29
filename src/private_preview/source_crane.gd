extends Node
# Explicit isolated owner-only world placement; no ordinary source/quest replacement.
const MANIFEST="res://owner_preview/world/crane.json"
const SOURCE="res://owner_preview/world/crane-a.bin"
const SHA="4e71a9077a6ecba0f24adacd9f733181561eef708ebd482e05eb507895c97c60"
const AT=Vector3(65,0,40)
const YAW=-4.99999857388599
const SCALE=.222772432873144
const EXTENT=Vector3(2.13934326171875,10.686692237854,5.19311761856079)
var placed:StaticBody3D

static func enabled()->bool:
 return OS.has_feature("owner_preview") or OS.get_environment("LONESTAR_PRIVATE_WORLD")=="1"

func _ready()->void:
 name="PrivateSourceCrane"
 mount.call_deferred()

func actual_routes(center:Vector2,radius:float,paths:Array)->Dictionary:
 var min_gap:=INF;var count:=0
 for points in paths:
  for i in range(1,points.size()):
   var a:=Vector2(points[i-1][0],points[i-1][1]);var b:=Vector2(points[i][0],points[i][1])
   var q:=Geometry2D.get_closest_point_to_segment(center,a,b)
   min_gap=minf(min_gap,q.distance_to(center)-radius);count+=1
 return {"segments":count,"min_gap":min_gap,"clear":count>0 and min_gap>=2.}

func scan(model:Node3D)->Dictionary:
 var merged:=AABB();var have:=false;var count:=0;var tris:=0
 for part:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  if not part.mesh:return {}
  var b:=part.global_transform*part.mesh.get_aabb()
  merged=merged.merge(b) if have else b;have=true;count+=1
  for i in part.mesh.get_surface_count():
   if part.mesh.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES:return {}
   var a:Array=part.mesh.surface_get_arrays(i);var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX];var rows:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   tris+=int((ix.size() if not ix.is_empty() else rows.size())/3)
 return {"aabb":merged,"meshes":count,"triangles":tris} if have else {}

func source_bytes()->PackedByteArray:
 var f:=FileAccess.open(SOURCE,FileAccess.READ)
 if not f or f.get_length()!=1360144:return PackedByteArray()
 var b:=f.get_buffer(f.get_length())
 if FileAccess.get_sha256(SOURCE)!=SHA or b.size()<20 or b.size()>16777216 or b.decode_u32(0)!=0x46546c67 or b.decode_u32(4)!=2 or b.decode_u32(8)!=b.size():return PackedByteArray()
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
 if not manifest is Dictionary or manifest.get("schema")!="private_source_crane_v1" or manifest.get("source_sha256")!=SHA or not manifest.get("protected_routes") is Array:return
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
 var basis:=Basis(Vector3.UP,deg_to_rad(YAW))
 var center:=AT
 var base:Dictionary=game.ray(center+Vector3.UP*30.,center-Vector3.UP*12.,[game.player.get_rid()])
 if base.is_empty() or base.normal.y<.94 or absf(float(base.position.y)-AT.y)>.045:return
 center.y=base.position.y
 var paths:Array=game.plots.plan.yard.tracks.duplicate(true)
 for lane in game.yard.defense.lanes:
  var p:Array=[]
  for point in game.yard.defense.way(lane):p.append([point.x,point.z])
  paths.append(p)
 paths+=manifest.protected_routes
 var route:=actual_routes(Vector2(center.x,center.z),Vector2(EXTENT.x,EXTENT.z).length()*.5,paths)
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
 var body:=StaticBody3D.new();body.name="PrivateOriginalCrane";body.collision_layer=0;body.collision_mask=0
 zone.add_child(body);body.global_transform=Transform3D(basis,center)
 var holder:=Node3D.new();holder.name="VisualRoot";body.add_child(holder);holder.scale=Vector3.ONE*SCALE;holder.add_child(model)
 var result:=scan(model)
 if result.is_empty() or result.meshes!=6 or result.triangles!=10255:body.queue_free();return
 var box:AABB=result.aabb
 if box.position.distance_to(Vector3(63.708093643291,0,37.32010268959961))>.05 or box.end.distance_to(Vector3(66.291906353291,10.68669128,42.67990493959961))>.05:body.queue_free();return
 var shape:=BoxShape3D.new();shape.size=Vector3(box.size.x,box.size.y-.02,box.size.z)
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,box.get_center()+Vector3.UP*.01);q.collision_mask=1;q.exclude=[base.rid,game.player.get_rid()]
 var space:=zone.get_world_3d().direct_space_state
 if not space.intersect_shape(q,16).is_empty():body.queue_free();return
 var candidates:Array[AABB]=[]
 for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  var a:=body.global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_aabb()
  if absf(a.position.y)<=.001 and a.size.y>.8 and a.size.y<.9 and a.size.x>1.9 and a.size.x<2.1 and a.size.z>2.65 and a.size.z<2.9:candidates.append(a)
 if candidates.size()!=1:body.queue_free();return
 var measured:=candidates[0]
 if measured.position.distance_to(Vector3(-.995089,0,-2.333716))>.005 or measured.size.distance_to(Vector3(2.000592,.860928,2.766477))>.005:body.queue_free();return
 var hit:=CollisionShape3D.new();hit.name="SourceMeasuredBaseProxy";var proxy:=BoxShape3D.new();proxy.size=measured.size;hit.shape=proxy;hit.position=measured.get_center();body.add_child(hit);body.collision_layer=1
 if old.shape!=old_shape:body.queue_free();return
 body.set_meta("private_visual_source_sha256",SHA);body.set_meta("private_collision_scope","source measured low base only")
 body.set_meta("private_world_role","owner preview only; tall boom visual")
 for i in 3:await get_tree().physics_frame
 var cap:=CapsuleShape3D.new();cap.radius=.32;cap.height=1.8
 var inside:=PhysicsShapeQueryParameters3D.new();inside.shape=cap;inside.collision_mask=1
 inside.transform=Transform3D(Basis.IDENTITY,body.global_transform*Vector3(measured.get_center().x,.92,measured.get_center().z))
 if not space.intersect_shape(inside,16).any(func(h):return h.collider==body):body.queue_free();return
 for side in [-1.,1.]:
  var p:=PhysicsShapeQueryParameters3D.new();p.shape=cap;p.collision_mask=1;p.transform=Transform3D(Basis.IDENTITY,body.global_transform*Vector3(measured.get_center().x+side*(measured.size.x*.5+.75),.92,measured.get_center().z))
  if not space.intersect_shape(p,16).is_empty():body.queue_free();return
 placed=body
 print("PRIVATE_COMBINED_CRANE_NATIVE ",JSON.stringify({"source_sha":SHA,"position":str(center),"scale":SCALE,"yaw":YAW,"triangles":10255,"meshes":6,"collision_base":str(measured),"protected_segments":route.segments,"minimum_gap":route.min_gap,"actual_capsule_proof":true}))
