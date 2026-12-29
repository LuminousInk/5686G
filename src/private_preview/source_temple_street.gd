extends Node
# Owner-only source placement. Exact fixed sites; no world/route/terrain/save edits.
const TOWN_SHA="360a4afa3e87359f3e1d49460a2a41548dae7bbc955828a33ddf74be5bc177a3"
const MANIFEST="res://owner_preview/world/temple-street.json"
const BOOTH_SHA="fd3b9ea02b19efdc5c80e001541a548c9c7e42051bca1aed2e4a4cea887128e7"
const SIGNAL_SHA="9dc54e845c84897008d33e9d36d48d36a96853ab4f4e3337ddc0e02b1dbdc65c"
const BOOTH="res://owner_preview/world/street-booth.bin"
const SIGNAL="res://owner_preview/world/street-signal.bin"
var placed:Array[Node3D]=[]
static func enabled()->bool:
 return (OS.has_feature("owner_preview") or OS.get_environment("LONESTAR_PRIVATE_STREET")=="1") and FileAccess.file_exists(MANIFEST)
func _ready()->void:
 name="PrivateTempleStreet"
 mount.call_deferred()
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func snapshot(n:Node)->Array:
 var rows:Array=[]
 for c:CollisionShape3D in n.find_children("*","CollisionShape3D",true,false):
  rows.append([c.get_instance_id(),c.shape.get_instance_id(),c.global_transform,c.disabled])
 return rows
func geom(n:Node)->Dictionary:
 var lo:=Vector3(INF,INF,INF);var hi:=-lo;var tris:=0;var meshes:=0
 for m:MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
  meshes+=1
  for s in m.mesh.get_surface_count():
   var a:Array=m.mesh.surface_get_arrays(s);var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
   tris+=int(idx.size()/3)
   for v in vs:
    var p:Vector3=m.global_transform*v;lo=lo.min(p);hi=hi.max(p)
 return {"lo":lo,"hi":hi,"triangles":tris,"meshes":meshes}
func ray(game:Node,x:float,z:float,ex:Array[RID])->Dictionary:
 var h:float=game.town.streets.height(x,z)
 var r:Dictionary=game.ray(Vector3(x,h+3,z),Vector3(x,h-2,z),ex)
 if r.is_empty() or r.collider!=game.town.get_node("Streets") or r.normal.y<.8:return {}
 return r
func route(game:Node,x:float,z:float,ex:Array[RID],cap:CapsuleShape3D)->Array:
 var sp:PhysicsDirectSpaceState3D=game.player.get_world_3d().direct_space_state
 var pts:Array=[];var last:=Vector3.ZERO
 for i in 25:
  var zz:=z-3.+i*.25
  var r:=ray(game,x,zz,ex)
  if r.is_empty():return []
  var p:Vector3=r.position+Vector3.UP*(cap.height*.5+.04)
  var q:=PhysicsShapeQueryParameters3D.new();q.shape=cap;q.transform=Transform3D(Basis.IDENTITY,p);q.exclude=ex
  if not sp.intersect_shape(q,1).is_empty():return []
  if i:
   q.transform.origin=last;q.motion=p-last
   var cast:PackedFloat32Array=sp.cast_motion(q)
   if cast.size()!=2 or cast[0]<.9999:return []
  pts.append(p);last=p
 return pts
func mesh_faces(n:Node)->PackedVector3Array:
 var f:=PackedVector3Array()
 for m:MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
  for i in m.mesh.get_surface_count():
   var a:Array=m.mesh.surface_get_arrays(i);var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
   for k in idx:f.append(m.global_transform*v[k])
 return f

# Triangle-plane clipping: include intersections at road curb, not just vertices.
func minimum_road_y(f:PackedVector3Array,edge:float)->float:
 var lo:=INF
 for i in range(0,f.size(),3):
  for k in 3:
   var a:=f[i+k];var b:=f[i+(k+1)%3]
   if a.x>=edge:lo=minf(lo,a.y)
   if (a.x-edge)*(b.x-edge)<0.:
    var t:float=(edge-a.x)/(b.x-a.x)
    lo=minf(lo,lerpf(a.y,b.y,t))
 return lo
func source_data(path:String,sha:String,length:int)->PackedByteArray:
 var f:=FileAccess.open(path,FileAccess.READ)
 if not f or f.get_length()!=length or FileAccess.get_sha256(path)!=sha:return PackedByteArray()
 var b:=f.get_buffer(length)
 if b.size()<20 or b.decode_u32(0)!=0x46546c67 or b.decode_u32(4)!=2 or b.decode_u32(8)!=b.size():return PackedByteArray()
 var n:=b.decode_u32(12)
 if n<2 or n>b.size()-20 or b.decode_u32(16)!=0x4e4f534a:return PackedByteArray()
 var j=JSON.parse_string(b.slice(20,20+n).get_string_from_utf8())
 if not j is Dictionary:return PackedByteArray()
 for row in j.get("buffers",[])+j.get("images",[]):
  if not row is Dictionary or row.has("uri"):return PackedByteArray()
 return b

func mount()->void:
 if not enabled() or FileAccess.get_sha256(preload("res://content_path.gd").file("towns/temple.json"))!=TOWN_SHA:return
 var f:=FileAccess.open(MANIFEST,FileAccess.READ)
 if not f or f.get_length()>16384:return
 var cfg=JSON.parse_string(f.get_as_text())
 if not cfg is Dictionary or cfg.get("schema")!="private_source_temple_street_v1" or cfg.get("town_sha256")!=TOWN_SHA or cfg.get("booth_sha256")!=BOOTH_SHA or cfg.get("signal_sha256")!=SIGNAL_SHA:return
 var zone:=get_parent() as Node3D
 if not zone:return
 var game:=zone.get_node_or_null("Game")
 if not is_instance_valid(game) or (game.has_method("observer_only") and game.observer_only()):return
 for i in 60:
  await get_tree().physics_frame
  if not is_instance_valid(game):return
 if game.yard.defense.active or not is_instance_valid(game.town) or str(game.town.name)!="Temple":return
 # No forcing terrain, moving player, pausing streaming or touching saves.
 # Independent transactional objects: if actual current conditions differ, only
 # the affected exact object stays absent. No alternate/searching at runtime.
 for is_signal in [false,true]:
  if not is_instance_valid(game) or game.yard.defense.active:return
  await mount_one(game,is_signal)

func mount_one(game:Node,is_signal:bool)->void:
 var source_path:=SIGNAL if is_signal else BOOTH
 var source_sha:=SIGNAL_SHA if is_signal else BOOTH_SHA
 var length:=250236 if is_signal else 910984
 var b:=source_data(source_path,source_sha,length)
 if b.is_empty():print("PRIVATE_TEMPLE_STREET_HOLD source closure",source_path);return
 var center:=Vector2(144.64,72.) if is_signal else Vector2(155.36,44.)
 var expected_ground:=.469648361206055 if is_signal else .803575992584229
 var walk_center:=143.14 if is_signal else 156.86
 var expected_meshes:=2 if is_signal else 3
 var expected_tris:=3650 if is_signal else 3030
 var expected_images:=1 if is_signal else 2
 var cap:=game.player.get_child(0).shape as CapsuleShape3D
 if not cap:return
 var ex:Array[RID]=[game.player.get_rid(),game.car.get_rid()]
 var baseline:=route(game,walk_center,center.y,ex,cap)
 if baseline.size()!=25:print("PRIVATE_TEMPLE_STREET_HOLD prior route",source_path);return
 var before:=snapshot(game.town)
 var d:=GLTFDocument.new();var state:=GLTFState.new()
 if d.append_from_buffer(b,"",state,64)!=OK:return
 var model:=d.generate_scene(state,60.,false,false) as Node3D
 if not model:return
 if state.get_images().size()!=expected_images or not model.find_children("*","CollisionObject3D",true,false).is_empty():model.free();return
 var temp:=Node3D.new();temp.visible=false;game.town.add_child(temp);temp.global_transform=Transform3D.IDENTITY;temp.add_child(model)
 var raw:=geom(temp)
 if raw.meshes!=expected_meshes or raw.triangles!=expected_tris:temp.free();return
 var dim:Vector3=raw.hi-raw.lo
 var scale:=.35 if is_signal else 2.1/dim.y
 var origin:Vector3=(raw.lo+raw.hi)*.5;origin.y=raw.lo.y
 var half:=Vector2(dim.x,dim.z)*scale*.5
 var f3:=mesh_faces(temp)
 if is_signal:
  var lo:=Vector3(INF,INF,INF);var hi:=-lo
  for v in f3:
   if v.y<=raw.lo.y+.15:lo=lo.min(v);hi=hi.max(v)
  origin=(lo+hi)*.5;origin.y=raw.lo.y
  if origin.distance_to(Vector3(910.610799,0,14.2598978))>.001:temp.free();return
  half=Vector2(hi.x-lo.x,hi.z-lo.z)*scale*.5
 if absf(walk_center-center.x)-half.x-cap.radius<.10:temp.free();return
 var low:=INF;var high:=-INF
 for i in 3:
  for j in 3:
   var hit:=ray(game,center.x+half.x*(i-1),center.y+half.y*(j-1),ex)
   if hit.is_empty():temp.free();print("PRIVATE_TEMPLE_STREET_HOLD support",source_path);return
   low=minf(low,hit.position.y);high=maxf(high,hit.position.y)
 if high-low>.035 or absf(high-expected_ground)>.001:temp.free();print("PRIVATE_TEMPLE_STREET_HOLD exact ground",source_path,high);return
 var sp:=game.player.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
 var q:=PhysicsShapeQueryParameters3D.new();var bs:=BoxShape3D.new()
 var clearance_height:=4.85 if is_signal else 2.06
 bs.size=Vector3(half.x*2+.04,clearance_height,half.y*2+.04);q.shape=bs;q.transform=Transform3D(Basis.IDENTITY,Vector3(center.x,high+clearance_height*.5+.04,center.y));q.exclude=ex
 if not sp.intersect_shape(q,1).is_empty():temp.free();print("PRIVATE_TEMPLE_STREET_HOLD source volume",source_path);return
 var off:=Vector3(center.x,high,center.y)-origin*scale
 var tf:=PackedVector3Array()
 for v in f3:tf.append(v*scale+off)
 var clearance:=0.
 if is_signal:
  var min_y:=minimum_road_y(tf,145.3);var road_h:=-INF
  for i in 8:
   for j in 3:
    var rh:=ray(game,145.35+i*.85,center.y-.4+j*.4,ex)
    if rh.is_empty():temp.free();return
    road_h=maxf(road_h,rh.position.y)
  clearance=min_y-road_h
  if not is_finite(clearance) or clearance<4.5:temp.free();return
  var al:=Vector3(INF,INF,INF);var ah:=-al
  for v in tf:
   if v.y>=high+4.89:al=al.min(v);ah=ah.max(v)
  var aq:=PhysicsShapeQueryParameters3D.new();var upper:=BoxShape3D.new();upper.size=ah-al;aq.shape=upper;aq.transform=Transform3D(Basis.IDENTITY,(al+ah)*.5);aq.exclude=ex
  if not sp.intersect_shape(aq,1).is_empty():temp.free();return
 # Stage source art and exact source collision unseen; publish only after physics parity.
 temp.name="PrivateSourceSignal" if is_signal else "PrivateSourcePhoneBooth"
 temp.global_transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale),off)
 var fit:=geom(temp)
 if fit.meshes!=expected_meshes or fit.triangles!=expected_tris or absf(fit.lo.y-high)>.001 or snapshot(game.town)!=before:temp.free();return
 var body:=StaticBody3D.new();body.name="SourceMeasuredCollision"
 temp.add_child(body);body.global_transform=Transform3D.IDENTITY
 var hitshape:=CollisionShape3D.new();var shape:Shape3D
 if is_signal:
  var nf:=mesh_faces(temp)
  if nf.size()!=tf.size():temp.free();return
  for i in nf.size():
   if nf[i].distance_to(tf[i])>.0002:temp.free();return
  var cs:=ConcavePolygonShape3D.new();cs.set_faces(nf);cs.backface_collision=true;shape=cs
  hitshape.shape=shape;body.add_child(hitshape)
 else:
  var basepart:MeshInstance3D
  for m:MeshInstance3D in temp.find_children("*","MeshInstance3D",true,false):
   if str(m.name)=="MeshPart_415":basepart=m
  if basepart==null:temp.free();return
  var bb:=basepart.global_transform*basepart.mesh.get_aabb()
  if bb.size.distance_to(Vector3(.613678,1.044035,.450790))>.002:temp.free();return
  var bx:=BoxShape3D.new();bx.size=bb.size;shape=bx;hitshape.shape=shape;body.add_child(hitshape);hitshape.global_position=bb.get_center()
 await get_tree().physics_frame
 await get_tree().physics_frame
 if not is_instance_valid(game) or not is_instance_valid(temp):return
 var after:=snapshot(game.town)
 if after.size()!=before.size()+1 or route(game,walk_center,center.y,ex,cap)!=baseline:temp.free();return
 for r in before:
  if not after.has(r):temp.free();return
 temp.visible=true;temp.set_meta("private_source_sha256",source_sha);placed.append(temp)
 print("PRIVATE_COMBINED_TEMPLE_STREET_NATIVE ",JSON.stringify({"source_sha256":source_sha,"fixed_position":[center.x,high,center.y],"triangles":expected_tris,"source_scale":scale,"prior_colliders":before.size(),"new_colliders":1,"actual_capsule_route_points":baseline.size(),"overhead_clearance_m":clearance,"support_span_m":high-low}))
