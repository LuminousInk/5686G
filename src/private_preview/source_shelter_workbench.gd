extends Node
# Owner-only decorative source workbench outside actual open shelter. No crafting/action registration.
const MANIFEST="res://owner_preview/world/shelter-workbench.json"
const SOURCE="res://owner_preview/world/shelter-workbench.bin"
const SHA="abffc9f5f7c6aa079783ff01d7cfbeaea5a609378bfdfaebdccf685bf44af45a"
const CENTER=Vector3(7.3,0,38.8)
const SHELTER=Vector3(9.5,0,41.)
const SCALE=.29
const RAW_CENTER=Vector3(10.151021003723145,0,-16.639434814453125)
const SIZE=Vector3(1.48779794,1.36571278,.78696437)
const BASE_LO=Vector3(-.74389897,0,-.39348205)
const BASE_HI=Vector3(.74389897,.89847204,.33340921)
var placed:StaticBody3D
var result:Dictionary={}
static func enabled()->bool:
 return OS.has_feature("owner_preview") or OS.get_environment("LONESTAR_PRIVATE_WORLD")=="1"
func _ready()->void:
 name="PrivateShelterWorkbench"
 mount.call_deferred()
func fail(reason:String)->void:
 print("PRIVATE_SHELTER_WORKBENCH_HOLD ",reason)
 if is_instance_valid(placed):
  placed.queue_free();placed=null
func source_bytes()->PackedByteArray:
 var f:=FileAccess.open(SOURCE,FileAccess.READ)
 if not f or f.get_length()!=248836 or FileAccess.get_sha256(SOURCE)!=SHA:return PackedByteArray()
 var b:=f.get_buffer(f.get_length())
 if b.size()<20 or b.decode_u32(0)!=0x46546c67 or b.decode_u32(4)!=2 or b.decode_u32(8)!=b.size():return PackedByteArray()
 var n:=b.decode_u32(12)
 if n<2 or n>b.size()-20 or b.decode_u32(16)!=0x4e4f534a:return PackedByteArray()
 var j=JSON.parse_string(b.slice(20,20+n).get_string_from_utf8())
 if not j is Dictionary:return PackedByteArray()
 for row in j.get("buffers",[])+j.get("images",[]):
  if not row is Dictionary or row.has("uri"):return PackedByteArray()
 return b
func snapshot(zone:Node3D)->Dictionary:
 var out:Dictionary={}
 for c:CollisionShape3D in zone.find_children("*","CollisionShape3D",true,false):
  var parent:=c.get_parent()
  if not parent is StaticBody3D or not is_instance_valid(c.shape) or parent==placed:continue
  out[c.get_instance_id()]=[c.shape.get_instance_id(),c.global_transform,c.disabled,parent.collision_layer,parent.collision_mask]
 return out
func scan(model:Node3D,relative:Node3D)->Dictionary:
 var lo:=Vector3.INF;var hi:=-Vector3.INF;var base_lo:=Vector3.INF;var base_hi:=-Vector3.INF;var rows:=0;var tris:=0
 var meshes:=model.find_children("*","MeshInstance3D",true,false)
 if meshes.size()!=1:return {}
 for m:MeshInstance3D in meshes:
  if not m.mesh or m.mesh.get_surface_count()!=1:return {}
  var t:=relative.global_transform.affine_inverse()*m.global_transform
  if m.mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:return {}
  var a:Array=m.mesh.surface_get_arrays(0);var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
  if ix.is_empty():return {}
  rows=vs.size();tris=int(ix.size()/3)
  for v:Vector3 in vs:
   var p:=t*v;lo=lo.min(p);hi=hi.max(p)
   if p.y<.89871:base_lo=base_lo.min(p);base_hi=base_hi.max(p)
  var mat:=m.mesh.surface_get_material(0) as StandardMaterial3D
  if not mat or not mat.albedo_texture or not mat.normal_enabled or not mat.normal_texture:return {}
  var im:=mat.albedo_texture.get_image();var normal:=mat.normal_texture.get_image()
  if not im or im.is_empty() or im.get_width()!=512 or im.get_height()!=512 or not normal or normal.is_empty() or normal.get_width()!=256 or normal.get_height()!=256:return {}
 return {"lo":lo,"hi":hi,"base_lo":base_lo,"base_hi":base_hi,"rows":rows,"triangles":tris,"meshes":meshes.size()}
func route_clear(game,extra:Array,center:Vector2)->Dictionary:
 var paths:Array=game.plots.plan.yard.tracks.duplicate(true)
 for lane in game.yard.defense.lanes:
  var p:Array=[]
  for point in game.yard.defense.way(lane):p.append([point.x,point.z])
  paths.append(p)
 paths+=extra
 var radius:=Vector2(SIZE.x,SIZE.z).length()*.5
 var count:=0;var gap:=INF
 for points in paths:
  for i in range(1,points.size()):
   var a:=Vector2(points[i-1][0],points[i-1][1]);var b:=Vector2(points[i][0],points[i][1])
   var q:=Geometry2D.get_closest_point_to_segment(center,a,b)
   gap=minf(gap,center.distance_to(q)-radius);count+=1
 return {"segments":count,"gap":gap,"clear":count>0 and gap>=2.}
func shelter_clear(space:PhysicsDirectSpaceState3D,shelter:StaticBody3D,ground:RID)->int:
 var cap:=CapsuleShape3D.new();cap.radius=.32;cap.height=1.8
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=cap;q.collision_mask=1;q.exclude=[ground]
 var count:=0
 for z in [-4.1,-3.3,-3.,-2.7,-2.,-1.,0.,1.,2.]:
  q.transform=Transform3D(Basis.IDENTITY,shelter.global_transform*Vector3(0,.1893747891+.92,z))
  if not space.intersect_shape(q,32).is_empty():return -1
  count+=1
 return count
func mount()->void:
 if not enabled() or not FileAccess.file_exists(MANIFEST):return
 var f:=FileAccess.open(MANIFEST,FileAccess.READ)
 if not f or f.get_length()>65536:return
 var manifest=JSON.parse_string(f.get_as_text())
 if not manifest is Dictionary or manifest.get("schema")!="private_source_shelter_workbench_v1" or manifest.get("source_sha256")!=SHA or not manifest.get("protected_routes") is Array:return
 var zone:=get_parent() as Node3D
 if not zone:return
 var game=zone.get_node_or_null("Game")
 if not is_instance_valid(game) or (game.has_method("observer_only") and game.observer_only()):return
 var ticks:=0
 while ticks<150:
  await get_tree().physics_frame
  if not get_tree().paused:ticks+=1
 if game.yard.defense.active:return
 var shelter:=zone.get_node_or_null("PrivateOriginalOpenShelter") as StaticBody3D
 var shelter_role:=zone.get_node_or_null("PrivateSourceOpenShelter")
 if not is_instance_valid(shelter) or not is_instance_valid(shelter_role) or shelter_role.placed!=shelter or shelter_role.result.get("actual_open_capsule_samples",0)!=9 or shelter.global_position.distance_to(SHELTER)>.001:fail("actual proven open shelter required");return
 var base:Dictionary=game.ray(CENTER+Vector3.UP*4.,CENTER-Vector3.UP*4.,[])
 if base.is_empty() or str(base.collider.name)!="DepotYard" or base.normal.y<.94 or absf(base.position.y-CENTER.y)>.008:fail("original apron center support");return
 var center:=Vector3(CENTER.x,base.position.y,CENTER.z)
 var route:=route_clear(game,manifest.protected_routes,Vector2(center.x,center.z))
 if not route.clear:fail("protected authored route clearance");return
 var grounds:=0
 for ix in 7:
  for iz in 7:
   var p:=center+Vector3(lerpf(-SIZE.x*.5,SIZE.x*.5,ix/6.),0,lerpf(-SIZE.z*.5,SIZE.z*.5,iz/6.))
   var h:Dictionary=game.ray(p+Vector3.UP*4.,p-Vector3.UP*4.,[])
   if h.is_empty() or h.rid!=base.rid or h.normal.y<.94 or absf(h.position.y-center.y)>.008:fail("exact 49 source footprint supports");return
   grounds+=1
 var space:=zone.get_world_3d().direct_space_state
 if shelter_clear(space,shelter,base.rid)!=9:fail("actual shelter entry/interior before");return
 var q:=PhysicsShapeQueryParameters3D.new();var clear_box:=BoxShape3D.new()
 clear_box.size=Vector3(SIZE.x+.35,SIZE.y-.03,SIZE.z+.35)
 q.shape=clear_box;q.transform=Transform3D(Basis.IDENTITY,center+Vector3.UP*(SIZE.y+.03)*.5);q.collision_mask=4294967295;q.exclude=[base.rid]
 if not space.intersect_shape(q,32).is_empty():fail("source visual volume or exterior occupied");return
 var bytes:=source_bytes()
 if bytes.is_empty():fail("exact original source bytes");return
 var doc:=GLTFDocument.new();var state:=GLTFState.new()
 if doc.append_from_buffer(bytes,"",state,64)!=OK:fail("native direct source import");return
 var model:=doc.generate_scene(state,60.,false,false) as Node3D
 if not model:return
 if not model.find_children("*","CollisionObject3D",true,false).is_empty():model.free();fail("unexpected source collisions");return
 var body:=StaticBody3D.new();body.name="PrivateOriginalShelterWorkbench";body.collision_layer=0;body.collision_mask=0
 zone.add_child(body);body.position=center;placed=body
 var holder:=Node3D.new();holder.name="VisualRoot";body.add_child(holder);holder.scale=Vector3.ONE*SCALE;holder.add_child(model);model.position=-RAW_CENTER
 var g:=scan(model,body)
 if g.is_empty() or g.meshes!=1 or g.triangles!=3655:fail("native exact source geometry and original two maps");return
 if (g.hi-g.lo).distance_to(SIZE)>.0002 or g.base_lo.distance_to(BASE_LO)>.0003 or g.base_hi.distance_to(BASE_HI)>.0003 or absf(g.lo.y)>.0001:fail("exact native source lower tabletop bounds");return
 var baseline:=snapshot(zone)
 var shape:=CollisionShape3D.new();shape.name="SourceLowerWorkbenchEnvelope";var box:=BoxShape3D.new();box.size=g.base_hi-g.base_lo;shape.shape=box;shape.position=(g.base_lo+g.base_hi)*.5;body.add_child(shape)
 body.collision_layer=1
 body.set_meta("private_world_role","owner-private original source decorative workbench; no craft or action hook")
 body.set_meta("private_visual_source_sha256",SHA)
 for i in 3:await get_tree().physics_frame
 if snapshot(zone)!=baseline or shelter_clear(space,shelter,base.rid)!=9:fail("original collisions and actual shelter route after");return
 var cap:=CapsuleShape3D.new();cap.radius=.32;cap.height=1.8
 q.shape=cap;q.transform=Transform3D(Basis.IDENTITY,body.global_transform*Vector3(0,.92,0));q.collision_mask=1;q.exclude=[]
 if not space.intersect_shape(q,32).any(func(hit):return hit.collider==body):fail("actual source lower bench solid body");return
 q.transform=Transform3D(Basis.IDENTITY,body.global_transform*Vector3(0,.92,-SIZE.z*.5-.8));q.exclude=[base.rid]
 if not space.intersect_shape(q,32).is_empty():fail("actual clear north-side approach");return
 result={"source_sha":SHA,"position":str(center),"uniform_scale":SCALE,"native_triangles":3655,"native_rows":g.rows,"native_meshes":1,"original_albedo":[512,512],"original_normal":[256,256],"tabletop_height":g.base_hi.y,"ground_samples":grounds,"protected_segments":route.segments,"minimum_gap":route.gap,"actual_shelter_capsule_samples":9,"source_lower_bench_contact":true,"no_craft_registration":true}
 print("PRIVATE_COMBINED_SHELTER_WORKBENCH_NATIVE ",JSON.stringify(result))

