extends Node
# Separate opt-in owner preview, fixed verified site, no quest or save edits.
const TOWN_SHA="360a4afa3e87359f3e1d49460a2a41548dae7bbc955828a33ddf74be5bc177a3"
const SOURCE="res://owner_preview/world/street-shelter.bin"
const MANIFEST="res://owner_preview/world/temple-shelter.json"
const SHA="1f5aa8eb9240d528a0d306f8fd61037a9df34e1e998c4246bc97ac0fa36d5c89"
static func enabled()->bool:
 return (OS.has_feature("owner_preview") or OS.get_environment("LONESTAR_PRIVATE_SHELTER")=="1") and FileAccess.file_exists(MANIFEST)
func _ready()->void:
 name="PrivateTempleShelter"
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
 if not cfg is Dictionary or cfg.get("schema")!="private_source_temple_shelter_v1" or cfg.get("town_sha256")!=TOWN_SHA or cfg.get("source_sha256")!=SHA:return
 var zone:=get_parent() as Node3D
 if not zone:return
 var game:=zone.get_node_or_null("Game")
 if not is_instance_valid(game) or (game.has_method("observer_only") and game.observer_only()):return
 # Mount after the two street fixtures complete their collision snapshots.
 for i in 180:
  await get_tree().physics_frame
  if not is_instance_valid(game):return
 if game.yard.defense.active or not is_instance_valid(game.town) or str(game.town.name)!="Temple":return
 var b:=source_data(SOURCE,SHA,774568)
 if b.is_empty():return
 var center:=Vector2(189.43,45.)
 var walk_center:=190.86
 var cap:=game.player.get_child(0).shape as CapsuleShape3D
 if not cap:return
 var ex:Array[RID]=[game.player.get_rid(),game.car.get_rid()]
 var baseline:=route(game,walk_center,center.y,ex,cap)
 if baseline.size()!=25:print("PRIVATE_TEMPLE_SHELTER_HOLD prior route");return
 var before:=snapshot(game.town)
 var d:=GLTFDocument.new();var st:=GLTFState.new()
 if d.append_from_buffer(b,"",st,64)!=OK:return
 var model:=d.generate_scene(st,60.,false,false) as Node3D
 if not model:return
 if st.get_images().size()!=3 or not model.find_children("*","CollisionObject3D",true,false).is_empty():model.free();return
 var temp:=Node3D.new();temp.visible=false;game.town.add_child(temp);temp.global_transform=Transform3D.IDENTITY;temp.add_child(model)
 var raw:=geom(temp)
 if raw.meshes!=4 or raw.triangles!=3006:temp.free();return
 var dim:Vector3=raw.hi-raw.lo;var scale:=2.45/dim.y;var half:=Vector2(dim.x,dim.z)*scale*.5
 var origin:Vector3=(raw.lo+raw.hi)*.5;origin.y=raw.lo.y
 if origin.distance_to(Vector3(902.889709,0.,45.401398))>.001 or absf(scale-.197370277241416)>.000001 or absf(walk_center-center.x)-half.x-cap.radius<.10:temp.free();return
 var low:=INF;var high:=-INF
 for i in 3:
  for j in 3:
   var hit:=ray(game,center.x+half.x*(i-1),center.y+half.y*(j-1),ex)
   if hit.is_empty():temp.free();print("PRIVATE_TEMPLE_SHELTER_HOLD source support");return
   low=minf(low,hit.position.y);high=maxf(high,hit.position.y)
 if high-low>.035 or absf(high-.87781023979187)>.001:temp.free();print("PRIVATE_TEMPLE_SHELTER_HOLD exact grade ",high);return
 var sp:=game.player.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
 var q:=PhysicsShapeQueryParameters3D.new();var bs:=BoxShape3D.new();bs.size=Vector3(half.x*2+.04,2.41,half.y*2+.04);q.shape=bs;q.transform=Transform3D(Basis.IDENTITY,Vector3(center.x,high+1.245,center.y));q.exclude=ex
 if not sp.intersect_shape(q,1).is_empty():temp.free();return
 var f3:=mesh_faces(temp);var off:=Vector3(center.x,high,center.y)-origin*scale
 temp.name="PrivatePulowskiShelter";temp.global_transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale),off)
 var fit:=geom(temp);var nf:=mesh_faces(temp)
 if fit.meshes!=4 or fit.triangles!=3006 or absf(fit.lo.y-high)>.001 or nf.size()!=9018 or f3.size()!=nf.size() or snapshot(game.town)!=before:temp.free();return
 for i in nf.size():
  if nf[i].distance_to(f3[i]*scale+off)>.0002:temp.free();return
 var body:=StaticBody3D.new();body.name="SourceOriginalTriangleCollider";temp.add_child(body);body.global_transform=Transform3D.IDENTITY
 var shape:=ConcavePolygonShape3D.new();shape.set_faces(nf);shape.backface_collision=true;var c:=CollisionShape3D.new();c.shape=shape;body.add_child(c)
 await get_tree().physics_frame
 await get_tree().physics_frame
 if not is_instance_valid(game) or not is_instance_valid(temp):return
 var after:=snapshot(game.town)
 if after.size()!=before.size()+1 or route(game,walk_center,center.y,ex,cap)!=baseline:temp.free();return
 for r in before:
  if not after.has(r):temp.free();return
 temp.visible=true;temp.set_meta("private_source_sha256",SHA);temp.set_meta("private_role","noninteractive closed original street shelter")
 print("PRIVATE_COMBINED_TEMPLE_SHELTER_NATIVE ",JSON.stringify({"source_sha256":SHA,"fixed_position":[center.x,high,center.y],"triangles":3006,"source_scale":scale,"prior_colliders":before.size(),"new_colliders":1,"actual_capsule_route_points":baseline.size(),"support_span_m":high-low}))
