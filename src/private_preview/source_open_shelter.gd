extends Node
# Owner-only actual open source shelter. Six measured slabs leave genuinely open front and walkable interior.
const MANIFEST="res://owner_preview/world/open-container.json"
const SOURCE="res://owner_preview/world/container-blue-open.bin"
const SHA="6d9c5ae38800f2297f2ef2859b360663065abf6f52e1afe908f228ed3dc96e93"
const CENTER=Vector3(9.5,0,41.)
const CRANE=Vector3(28.166561126709,0,-62.9499168395996)
const YAW=90.
const RAW=Vector3(8.838417053222656,8.454136848449707,21.519622802734375)
const SCALE=6.06/21.519622802734375
const SIZE=RAW*SCALE
const LIP=.1623214094
const DECK=.1893747891
const SPLIT=-2.81357
const INNER=1.02804
const ROOF=2.21839
const BACK=2.794973
var placed:StaticBody3D
var result:Dictionary={}
static func enabled()->bool:
 return OS.has_feature("owner_preview") or OS.get_environment("LONESTAR_PRIVATE_WORLD")=="1"
func _ready()->void:
 name="PrivateSourceOpenShelter"
 mount.call_deferred()
func source_bytes()->PackedByteArray:
 var f:=FileAccess.open(SOURCE,FileAccess.READ)
 if not f or f.get_length()!=1392208 or FileAccess.get_sha256(SOURCE)!=SHA:return PackedByteArray()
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
 var lo:=Vector3.INF;var hi:=-Vector3.INF;var rows:=0;var tris:=0;var mats:Dictionary={};var textures:Dictionary={}
 var meshes:=model.find_children("*","MeshInstance3D",true,false)
 for m:MeshInstance3D in meshes:
  if not m.mesh:return {}
  var t:=relative.global_transform.affine_inverse()*m.global_transform
  for k in m.mesh.get_surface_count():
   if m.mesh.surface_get_primitive_type(k)!=Mesh.PRIMITIVE_TRIANGLES:return {}
   var a:Array=m.mesh.surface_get_arrays(k);var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
   if ix.is_empty():return {}
   rows+=vs.size();tris+=int(ix.size()/3)
   for v:Vector3 in vs:
    var p:=t*v;lo=lo.min(p);hi=hi.max(p)
   var mat:=m.mesh.surface_get_material(k) as StandardMaterial3D
   if not mat or not mat.albedo_texture:return {}
   var tex:=mat.albedo_texture
   var im:=tex.get_image()
   if not im or im.is_empty() or im.get_width()!=512 or im.get_height()!=512:return {}
   mats[mat.get_instance_id()]=true;textures[tex.get_instance_id()]=true
 return {"lo":lo,"hi":hi,"meshes":meshes.size(),"rows":rows,"triangles":tris,"materials":mats.size(),"textures":textures.size()}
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
func fail(reason:String)->void:
 print("PRIVATE_OPEN_SHELTER_HOLD ",reason)
 if is_instance_valid(placed):
  placed.queue_free();placed=null
func mount()->void:
 if not enabled() or not FileAccess.file_exists(MANIFEST):return
 var f:=FileAccess.open(MANIFEST,FileAccess.READ)
 if not f or f.get_length()>65536:return
 var manifest=JSON.parse_string(f.get_as_text())
 if not manifest is Dictionary or manifest.get("schema")!="private_source_open_shelter_v1" or manifest.get("source_sha256")!=SHA or manifest.get("source_group")!=6. or not manifest.get("protected_routes") is Array:return
 var zone:=get_parent() as Node3D
 if not zone:return
 var game=zone.get_node_or_null("Game")
 if not is_instance_valid(game) or (game.has_method("observer_only") and game.observer_only()):return
 var ticks:=0
 while ticks<120:
  await get_tree().physics_frame
  if not get_tree().paused:ticks+=1
 if game.yard.defense.active:return
 var basis:=Basis(Vector3.UP,deg_to_rad(YAW))
 var base:Dictionary=game.ray(CENTER+Vector3.UP*4.,CENTER-Vector3.UP*4.,[])
 if base.is_empty() or str(base.collider.name)!="DepotYard" or base.normal.y<.94 or absf(base.position.y-CENTER.y)>.008:fail("exact original apron center support");return
 var center:=Vector3(CENTER.x,base.position.y,CENTER.z)
 var route:=route_clear(game,manifest.protected_routes,Vector2(center.x,center.z))
 if not route.clear:fail("protected authored route clearance");return
 # Genuine prior crane location stays outside source container plus .5m clearance.
 if center.distance_to(CRANE)<Vector2(SIZE.x,SIZE.z).length()*.5+Vector2(2.139343,5.193118).length()*.5+.5:fail("crane clearance");return
 var grounds:=0
 for ix in 7:
  for iz in 7:
   var x:=lerpf(-SIZE.x*.5,SIZE.x*.5,ix/6.);var z:=lerpf(-SIZE.z*.5,SIZE.z*.5,iz/6.)
   var p:=center+basis*Vector3(x,0,z)
   var h:Dictionary=game.ray(p+Vector3.UP*4.,p-Vector3.UP*4.,[])
   if h.is_empty() or h.rid!=base.rid or h.normal.y<.94 or absf(h.position.y-center.y)>.008:fail("exact 49-source footprint supports");return
   grounds+=1
 var space:=zone.get_world_3d().direct_space_state
 var q:=PhysicsShapeQueryParameters3D.new();var clear_box:=BoxShape3D.new()
 clear_box.size=Vector3(SIZE.x+.5,SIZE.y-.03,SIZE.z+1.8)
 q.shape=clear_box;q.transform=Transform3D(basis,center+basis*Vector3(0,(SIZE.y+.03)*.5,-.65));q.collision_mask=4294967295;q.exclude=[base.rid]
 if not space.intersect_shape(q,32).is_empty():fail("source volume or exterior occupied");return
 var bytes:=source_bytes()
 if bytes.is_empty():fail("exact authorized source bytes");return
 var doc:=GLTFDocument.new();var state:=GLTFState.new()
 if doc.append_from_buffer(bytes,"",state,64)!=OK:fail("native direct source import");return
 var model:=doc.generate_scene(state,60.,false,false) as Node3D
 if not model:return
 if not model.find_children("*","CollisionObject3D",true,false).is_empty():model.free();fail("unexpected source collisions");return
 var body:=StaticBody3D.new();body.name="PrivateOriginalOpenShelter";body.collision_layer=0;body.collision_mask=0
 zone.add_child(body);body.global_transform=Transform3D(basis,center);placed=body
 var holder:=Node3D.new();holder.name="VisualRoot";body.add_child(holder);holder.scale=Vector3.ONE*SCALE;holder.add_child(model)
 var g:=scan(model,body)
 if g.is_empty() or g.meshes!=2 or g.rows!=1074 or g.triangles!=694 or g.materials!=2 or g.textures!=2:fail("native exact source topology/maps");return
 var low:=Vector3(-SIZE.x*.5,0,-SIZE.z*.5);var high:=Vector3(SIZE.x*.5,SIZE.y,SIZE.z*.5)
 if g.lo.distance_to(low)>.0002 or g.hi.distance_to(high)>.0002:fail("actual uniform source envelope");return
 var baseline:=snapshot(zone)
 # Exact source-derived floor deck, lip, side inner walls, rear and roof.
 # No front wall. All six shapes lie inside actual original external envelope.
 slab(body,"OpenThreshold",Vector3(-SIZE.x*.5,0,-SIZE.z*.5),Vector3(SIZE.x*.5,LIP,SPLIT))
 slab(body,"InteriorDeck",Vector3(-SIZE.x*.5,0,SPLIT),Vector3(SIZE.x*.5,DECK,SIZE.z*.5))
 slab(body,"LeftWall",Vector3(-SIZE.x*.5,LIP,-SIZE.z*.5),Vector3(-INNER,SIZE.y,SIZE.z*.5))
 slab(body,"RightWall",Vector3(INNER,LIP,-SIZE.z*.5),Vector3(SIZE.x*.5,SIZE.y,SIZE.z*.5))
 slab(body,"ClosedBack",Vector3(-INNER,LIP,BACK),Vector3(INNER,SIZE.y,SIZE.z*.5))
 slab(body,"Roof",Vector3(-INNER,ROOF,-SIZE.z*.5),Vector3(INNER,SIZE.y,SIZE.z*.5))
 body.collision_layer=1
 body.set_meta("private_world_role","owner preview open shelter; source-measured six slabs, no front wall")
 body.set_meta("private_visual_source_sha256",SHA)
 for i in 3:await get_tree().physics_frame
 if snapshot(zone)!=baseline:fail("existing static collider identity/transform changed");return
 var cap:=CapsuleShape3D.new();cap.radius=.32;cap.height=1.8
 q.shape=cap;q.collision_mask=1;q.exclude=[base.rid]
 # Real collision-free raised capsule samples at opening, threshold and interior route.
 var accessible:=0
 for z in [-4.1,-3.3,-3.,-2.7,-2.,-1.,0.,1.,2.]:
  var y:=DECK+.92
  q.transform=Transform3D(Basis.IDENTITY,body.global_transform*Vector3(0,y,z))
  if not space.intersect_shape(q,32).is_empty():fail("actual open capsule route");return
  accessible+=1
 # Actual source deck supports at exact main height and lip supports measured height.
 for z in [-2.95,-2.,0.,2.]:
  var from:=body.global_transform*Vector3(0,1.5,z)
  var to:=body.global_transform*Vector3(0,-.1,z)
  var h:Dictionary=game.ray(from,to,[])
  var expected:=LIP if z<SPLIT else DECK
  if h.is_empty() or h.collider!=body or absf((body.global_transform.affine_inverse()*h.position).y-expected)>.001:fail("actual source interior floor");return
 # Existing true physical side/back walls but open front center.
 for p in [Vector3(-INNER,.92,0),Vector3(INNER,.92,0),Vector3(0,.92,BACK)]:
  q.transform=Transform3D(Basis.IDENTITY,body.global_transform*p)
  if not space.intersect_shape(q,32).any(func(hit):return hit.collider==body):fail("actual source wall/back contact");return
 result={"source_sha":SHA,"source_group":6,"position":str(center),"uniform_scale":SCALE,"native_triangles":694,"native_meshes":2,"native_original_texture_count":2,"source_interior_width":INNER*2.,"source_deck":DECK,"source_min_headroom":ROOF-DECK,"ground_samples":grounds,"protected_segments":route.segments,"minimum_gap":route.gap,"actual_open_capsule_samples":accessible,"six_source_slabs":true}
 print("PRIVATE_COMBINED_OPEN_SHELTER_NATIVE ",JSON.stringify(result))
func slab(body:StaticBody3D,id:String,lo:Vector3,hi:Vector3)->void:
 var col:=CollisionShape3D.new();col.name=id
 var box:=BoxShape3D.new();box.size=hi-lo;col.shape=box;col.position=(lo+hi)*.5;body.add_child(col)

