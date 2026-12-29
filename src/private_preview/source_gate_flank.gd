extends RefCounted
# Exact original composite source from independently verified private R002.
# 13 singles plus four exact paired spans; excludes Clutter and baked stock.
const SOURCE="res://owner_preview/world/gate-flank-source.bin"
const SHA="428f1fcae28faaa6a433d6ce5556782d8b5b1fcd8aeaf279b9ee53c990604486"
const BYTES=5562976
# Each row is [unit index, original world center, original yaw degrees].
const PLOTS={
 "South train, east":{"body":"Plot8","rows":[[4,Vector3(24,0,28),-180.0],[5,Vector3(16.76,0,28.22),-175.9],[6,Vector3(9.55,0,28.95),-172.8]]},
 "South train, west":{"body":"Plot9","rows":[[0,Vector3(-37.46,0,24.45),-171.8],[1,Vector3(-30.25,0,24.04),179.8],[2,Vector3(-23.45,0,25.53),149.1],[3,Vector3(-17.17,0,28.82),161.2],[4,Vector3(-10.09,0,29.97),178.1]]},
 "West train":{"body":"Plot11","rows":[[0,Vector3(-37.19,0,4.21),3.5],[1,Vector3(-43.91,0,6.3),33.4],[2,Vector3(-48.17,0,11.78),69.4],[3,Vector3(-49.58,0,18.82),86.1],[4,Vector3(-50.08,0,26.05),84.7]]}
}
const PAIRS={
 "South train, east":{"body":"Plot8","units":[[0,1],[2,3]],"centers":[Vector3(49.375,0,28),Vector3(34.875,0,28)]},
 "Siding cars, east":{"body":"Plot10","units":[[0,1],[2,3]],"centers":[Vector3(49.375,0,20),Vector3(34.875,0,20)]}
}
static var source_cache:Dictionary={}
static var attempted:=false
static func enabled()->bool:
 return OS.has_feature("owner_preview") or OS.get_environment("LONESTAR_PRIVATE_WORLD")=="1"
static func prefix_for(body_name:String,n:int)->String:
 return "PatchedAuthentic%sUnit%d_" % [body_name,n]
static func collider_rows(body:StaticBody3D)->Array:
 var rows:Array=[]
 for c in body.get_children():
  if c is CollisionShape3D:
   rows.append([c.get_instance_id(),c.shape,c.transform,c.disabled])
 return rows
static func source_parts()->bool:
 if attempted:return source_cache.size()==17
 attempted=true
 var f:=FileAccess.open(SOURCE,FileAccess.READ)
 if not f or f.get_length()!=BYTES or FileAccess.get_sha256(SOURCE)!=SHA:return false
 var bytes:=f.get_buffer(BYTES)
 if bytes.size()!=BYTES or bytes.decode_u32(0)!=0x46546c67:return false
 var doc:=GLTFDocument.new();var state:=GLTFState.new()
 if doc.append_from_buffer(bytes,"",state,64)!=OK:return false
 var loaded:=doc.generate_scene(state) as Node3D
 if not loaded:return false
 if not loaded.find_children("*","CollisionObject3D",true,false).is_empty() or not loaded.find_children("*","CollisionShape3D",true,false).is_empty():
  loaded.free();return false
 var stage:Dictionary={}
 for spec in PLOTS.values():
  for row in spec.rows:stage[prefix_for(spec.body,int(row[0]))]=[]
 for spec in PAIRS.values():
  for seq in spec.units:stage[prefix_for(spec.body,int(seq[0]))]=[]
 for part:MeshInstance3D in loaded.find_children("*","MeshInstance3D",true,false):
  var key:=""
  for p in stage:
   if str(part.name).begins_with(p):key=p;break
  if key.is_empty():continue
  if not part.mesh or part.mesh.get_surface_count()!=1 or not part.get_active_material(0):
   loaded.free();return false
  var a:Array=part.mesh.surface_get_arrays(0)
  var ps:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
  if ps.is_empty() or ix.size()%3!=0 or part.mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:
   loaded.free();return false
  # Exactly the original R001 world transform with generated scene root set to identity.
  # No tree node is retained after source load; only the selected native mesh/material resources.
  var xf:=Transform3D.IDENTITY
  var c:Node3D=part
  while c!=loaded:
   if not c:loaded.free();return false
   xf=c.transform*xf;c=c.get_parent() as Node3D
  stage[key].append({"name":part.name,"mesh":part.mesh,"override":part.material_override,"surface":part.get_surface_override_material(0),"xf":xf,"tris":int((ix.size() if not ix.is_empty() else ps.size())/3)})
 loaded.free()
 for p in stage:
  var tris:=0
  for part in stage[p]:tris+=int(part.tris)
  if stage[p].size()!=7 or tris!=16026:return false
 source_cache=stage
 print("PRIVATE_GATE_FLANK_CACHE_PASS prefixes=",source_cache.size()," source_meshes=119 source_decodes=1")
 return true
static func mount(body:StaticBody3D,root:Node3D,old:Node3D,plot:Dictionary,n:int,k:int)->bool:
 if not enabled() or k!=0 or not PLOTS.has(plot.get("name","")):return false
 var spec:Dictionary=PLOTS[plot.name]
 if str(body.name)!=str(spec.body):return false
 var picked:Array=[]
 for row in spec.rows:
  if int(row[0])==n:picked=row;break
 if picked.is_empty():return false
 if not old is MeshInstance3D or not old.mesh is BoxMesh or old.get_parent()!=root or not old.visible:return false
 if old.scale.distance_to(Vector3(6.8,3.64,2.4))>.0001 or old.position.distance_to(Vector3(0,1.82,0))>.0001:return false
 if root.global_position.distance_to(picked[1])>.001 or root.global_basis.get_rotation_quaternion().angle_to(Basis(Vector3.UP,deg_to_rad(float(picked[2]))).get_rotation_quaternion())>.001:return false
 var prior:=collider_rows(body)
 var hit:=body.get_child(body.get_child_count()-1) as CollisionShape3D
 if not hit or not hit.shape is BoxShape3D or hit.disabled:return false
 if hit.shape.size.distance_to(Vector3(7.2,3.64,2.4))>.0001 or not hit.transform.is_equal_approx(root.transform*Transform3D(Basis.IDENTITY,Vector3(0,1.85,0))):return false
 if not source_parts():return false
 var pre:=prefix_for(str(body.name),n)
 if not source_cache.has(pre):return false
 var wrap:=Node3D.new();wrap.name="PrivateActualFlankSource"
 root.add_child(wrap);wrap.hide()
 var count:=0;var tris:=0
 var lo:=Vector3.INF;var hi:=-Vector3.INF
 for part in source_cache[pre]:
  var rel:Transform3D=root.global_transform.affine_inverse()*part.xf
  var mesh:Mesh=part.mesh
  var a:Array=mesh.surface_get_arrays(0)
  var ps:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
  for pos in ps:
   var q:=rel*pos;lo=lo.min(q);hi=hi.max(q)
  var m:=MeshInstance3D.new();m.name=part.name;m.mesh=mesh;m.material_override=part.override
  if part.surface:m.set_surface_override_material(0,part.surface)
  wrap.add_child(m);m.transform=rel;m.layers|=Visuals.BOUNCED
  count+=1;tris+=int(part.tris)
 if count!=7 or tris!=16026 or lo.distance_to(Vector3(-3.40214,.12902057,-1.192002))>.002 or hi.distance_to(Vector3(3.40214,3.6390004,1.192002))>.002 or collider_rows(body)!=prior:
  print("PRIVATE_GATE_FLANK_HOLD ",body.name," unit=",n," ",count," ",tris," ",lo," ",hi)
  wrap.free();return false
 old.hide();wrap.show()
 print("PRIVATE_GATE_FLANK_SOURCE_PASS ",body.name," unit=",n," count=",count," tris=",tris," local=",lo," ",hi," colliders_exact=true")
 return true

# Caller supplies each actual single fallback root/model only after the entire original
# PlotWall.found has created all its colliders. This never hides one half alone.
static func exact_pair_collider(body:StaticBody3D,root:Node3D)->CollisionShape3D:
 var found:CollisionShape3D
 for c in body.get_children():
  if not c is CollisionShape3D or not c.shape is BoxShape3D or c.disabled:continue
  if c.shape.size.distance_to(Vector3(7.2,3.64,2.4))>.0001:continue
  if not c.transform.is_equal_approx(root.transform*Transform3D(Basis.IDENTITY,Vector3(0,1.85,0))):continue
  if found:return null
  found=c
 return found
static func actual_gap_clear_of_authored_routes(body:StaticBody3D,mid:Vector3)->bool:
 # Only game walking/raid lane and entry paths, not the rail tracks under the stock.
 # Collision itself is preserved; a 50 mm gap cannot admit the actual player capsule.
 var plots=body.get_parent()
 if not plots or not is_instance_valid(plots.game):return false
 var game=plots.game
 var player:Node3D=game.player
 if not is_instance_valid(player):return false
 var capsule_radius:=0.0
 for node in player.find_children("*","CollisionShape3D",true,false):
  if node.shape is CapsuleShape3D and not node.disabled:
   capsule_radius=maxf(capsule_radius,node.shape.radius)
 if capsule_radius<.31:return false
 var gap:=.05
 if gap>=capsule_radius*2.:return false
 var at:=Vector2(mid.x,mid.z)
 var nearest:=INF
 var authored:Dictionary=game.data("zones/roundhouse_greybox").yard
 for lane in authored.lanes:
  var a:=Vector2(lane.entry[0],lane.entry[1]);var b:=Vector2(lane.end[0],lane.end[1])
  nearest=minf(nearest,Geometry2D.get_closest_point_to_segment(at,a,b).distance_to(at))
 for row in plots.plan.yard.entries:
  var prev:=Vector2.ZERO
  var have:=false
  for p in row.path:
   var q:=Vector2(p[0],p[1])
   nearest=minf(nearest,q.distance_to(at))
   if have:nearest=minf(nearest,Geometry2D.get_closest_point_to_segment(at,prev,q).distance_to(at))
   prev=q;have=true
 # Existing through gate is separate; don't interpret its yaw as height.
 var through:Array=plots.plan.yard.through
 nearest=minf(nearest,Vector2(through[0],through[1]).distance_to(at))
 return nearest>2.4+capsule_radius
static func pair_unit_valid(row:Array,body:StaticBody3D,expected:Vector3)->bool:
 if row.size()!=2 or not row[0] is Node3D or not row[1] is MeshInstance3D:return false
 var root:Node3D=row[0];var old:MeshInstance3D=row[1]
 return root.get_parent()==body and old.get_parent()==root and old.visible and old.mesh is BoxMesh and old.scale.distance_to(Vector3(6.8,3.64,2.4))<.0001 and old.position.distance_to(Vector3(0,1.82,0))<.0001 and root.global_position.distance_to(expected)<.001 and root.global_basis.get_rotation_quaternion().angle_to(Basis(Vector3.UP,PI).get_rotation_quaternion())<.001 and exact_pair_collider(body,root)!=null
static func mount_pairs(body:StaticBody3D,plot:Dictionary,old_rows:Array)->int:
 if not enabled() or not PAIRS.has(plot.get("name","")):return 0
 var spec:Dictionary=PAIRS[plot.name]
 if str(body.name)!=spec.body or old_rows.size()!=plot.units.size() or not source_parts():return 0
 var done:=0
 for si in spec.units.size():
  var seq:Array=spec.units[si];var a:int=seq[0];var b:int=seq[1]
  var r0:Array=old_rows[a];var r1:Array=old_rows[b]
  var p0:Array=plot.units[a];var p1:Array=plot.units[b]
  var at0:=Vector3(p0[0],0,p0[1]);var at1:=Vector3(p1[0],0,p1[1])
  if not pair_unit_valid(r0,body,at0) or not pair_unit_valid(r1,body,at1):continue
  var mid:Vector3=(at0+at1)*.5
  if mid.distance_to(spec.centers[si])>.001 or absf(at0.distance_to(at1)-7.25)>.0001:continue
  var frame:=Transform3D(Basis(Vector3.UP,PI),mid)
  var f0:Vector3=frame.affine_inverse()*at0;var f1:Vector3=frame.affine_inverse()*at1
  if absf(absf(f0.x)-3.625)>.0001 or absf(absf(f1.x)-3.625)>.0001 or absf(f0.z)>.0001 or absf(f1.z)>.0001:continue
  var c0:=exact_pair_collider(body,r0[0]);var c1:=exact_pair_collider(body,r1[0])
  if c0==c1 or absf(at0.distance_to(at1)-(c0.shape.size.x+c1.shape.size.x)*.5-.05)>.0001:continue
  if not actual_gap_clear_of_authored_routes(body,mid):continue
  var prior:=collider_rows(body)
  var pre:=prefix_for(str(body.name),a)
  if not source_cache.has(pre):continue
  var wrap:=Node3D.new();wrap.name="PrivateActualPairedWallSource_"+str(a)
  body.add_child(wrap);wrap.global_transform=frame;wrap.hide()
  var count:=0;var tris:=0
  var lo:=Vector3.INF;var hi:=-Vector3.INF
  for part in source_cache[pre]:
   var rel:Transform3D=frame.affine_inverse()*part.xf
   var mesh:Mesh=part.mesh;var arrays:Array=mesh.surface_get_arrays(0)
   var ps:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
   for pos in ps:
    var q:=rel*pos;lo=lo.min(q);hi=hi.max(q)
   var m:=MeshInstance3D.new();m.name=part.name;m.mesh=mesh;m.material_override=part.override
   if part.surface:m.set_surface_override_material(0,part.surface)
   wrap.add_child(m);m.transform=rel;m.layers|=Visuals.BOUNCED
   count+=1;tris+=int(part.tris)
  # Strict independent prior source bounds plus exact old two-collider outer envelope.
  # Source joins the original 50mm non-traversable physical gap only; no collider edits.
  if count!=7 or tris!=16026 or lo.distance_to(Vector3(-7.02714,.12902057,-1.192002))>.002 or hi.distance_to(Vector3(7.02714,3.6390004,1.192002))>.002 or lo.x < -7.225 or hi.x > 7.225 or lo.z < -1.2 or hi.z > 1.2 or lo.y<.03 or hi.y>3.67 or collider_rows(body)!=prior:
   print("PRIVATE_PAIRED_WALL_HOLD ",body.name," units=",seq," ",count," ",tris," ",lo," ",hi)
   wrap.free();continue
  var old0:MeshInstance3D=r0[1];var old1:MeshInstance3D=r1[1]
  old0.hide();old1.hide();wrap.show()
  done+=1
  print("PRIVATE_PAIRED_WALL_SOURCE_PASS ",body.name," units=",seq," count=",count," tris=",tris," local=",lo," ",hi," physical_gap=.05 colliders_exact=true")
 return done
