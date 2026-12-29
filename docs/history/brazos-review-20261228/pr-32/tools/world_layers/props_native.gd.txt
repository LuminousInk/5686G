extends SceneTree
# Private source QC only. Existing source resolver and exact Boneyard data;
# no runtime world registration or new gameplay verb. Source bytes are never saved.
const Resolver=preload("res://world/asset_tag_resolver.gd")
var passed:=0
var failed:=0
var lane:Node3D
var bodies:Dictionary={}
var placed:Array=[]
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->bool:
 print(("PASS " if ok else "FAIL ")+label)
 if ok:passed+=1
 else:failed+=1
 return ok
func v(a:Array)->Vector3:return Vector3(float(a[0]),float(a[1]),float(a[2]))
func vec(a:Vector3)->Array:return [a.x,a.y,a.z]
func obj(path:String)->Dictionary:
 return JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary
func mesh_nodes(n:Node3D)->Array:
 var out:Array=n.find_children("*","MeshInstance3D",true,false)
 if n is MeshInstance3D:out.push_front(n)
 return out
func measure(n:Node3D,relative:Node3D)->Dictionary:
 var lo:=Vector3.INF
 var hi:=-Vector3.INF
 var tris:=0
 var rows:=0
 var meshes:=mesh_nodes(n)
 for mesh_node:MeshInstance3D in meshes:
  var tr:Transform3D=relative.global_transform.affine_inverse()*mesh_node.global_transform
  if not mesh_node.mesh:return {}
  for si in mesh_node.mesh.get_surface_count():
   if not mesh_node.mesh is ArrayMesh or mesh_node.mesh.surface_get_primitive_type(si)!=Mesh.PRIMITIVE_TRIANGLES:return {}
   var a:Array=mesh_node.mesh.surface_get_arrays(si)
   var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
   if verts.is_empty():return {}
   rows+=verts.size();tris+=int((idx.size() if not idx.is_empty() else verts.size())/3)
   for p in verts:
    var x:Vector3=tr*p
    lo=lo.min(x);hi=hi.max(x)
 return {"min":lo,"max":hi,"meshes":meshes.size(),"triangles":tris,"rows":rows}
func collision_signature(b:Node3D)->Array:
 var out:Array=[]
 for c:CollisionShape3D in b.find_children("*","CollisionShape3D",true,false):
  out.append([c.get_instance_id(),c.shape.get_instance_id(),c.transform,c.disabled])
 return out
func route()->Dictionary:
 var state:PhysicsDirectSpaceState3D=lane.get_world_3d().direct_space_state
 var cap:=CapsuleShape3D.new()
 cap.radius=.32;cap.height=1.7
 var query:=PhysicsShapeQueryParameters3D.new()
 query.shape=cap;query.collision_mask=1
 var clear:=true
 # Existing Boneyard west-side authored prop cluster; no change to terrain,
 # travel or quest. This path is a local clearance fixture, not whole game QA.
 for i in 17:
  query.transform=Transform3D(Basis.IDENTITY,Vector3(-12,.86,-25.+float(i)*.375))
  if not state.intersect_shape(query,4).is_empty():clear=false
 var ray:=PhysicsRayQueryParameters3D.create(Vector3(-12,.3,-23),Vector3(-15,.3,-23),1)
 var hit:Dictionary=state.intersect_ray(ray)
 var hit_id:String=""
 if hit.has("collider"):hit_id=String(hit.collider.get_meta("instance_id",""))
 return {"clear":clear,"crate_hit":hit_id}
func mount(row:Dictionary,source_dir:String)->bool:
 var group:Dictionary=row.source_group
 var p:String=source_dir.path_join(String(row.source_id)+".glb")
 if not ck(FileAccess.get_sha256(p)==String(row.source_sha256),"exact source bytes "+row.instance_id):return false
 var st:=GLTFState.new()
 var doc:=GLTFDocument.new()
 # Exact explicitly uncompressed native import. No source rewriting/export.
 if not ck(doc.append_from_file(p,st,64)==OK,"original source native import "+row.instance_id):return false
 var imported:=doc.generate_scene(st) as Node3D
 if not ck(is_instance_valid(imported),"generated original scene "+row.instance_id):return false
 lane.add_child(imported)
 var node:Node=st.get_scene_node(int(group.gltf_node_index))
 if not ck(is_instance_valid(node) and node is Node3D and (node==imported or imported.is_ancestor_of(node)),"exact native source node index "+row.instance_id):
  imported.free();return false
 var part:=node as Node3D
 var measured:=measure(part,lane)
 if not ck(not measured.is_empty(),"actual native selected source geometry "+row.instance_id):
  imported.free();return false
 print("BRAZOS_PROP_GROUP ",JSON.stringify({"id":row.instance_id,"node_name":String(part.name),"index":group.gltf_node_index,"min":vec(measured.min),"max":vec(measured.max),"triangles":measured.triangles,"meshes":measured.meshes,"rows":measured.rows}))
 if not ck(measured.triangles==int(group.source_triangle_count) and measured.meshes==int(group.source_mesh_count) and measured.rows==int(group.source_vertex_rows) and measured.min.distance_to(v(group.source_bounds_min))<.003 and measured.max.distance_to(v(group.source_bounds_max))<.003,"exact source member rows/triangles/bounds "+row.instance_id):
  imported.free();return false
 var b:Node3D=bodies[row.instance_id]
 var vr:Node3D=b.get_node("VisualRoot")
 var before:=collision_signature(b)
 var lo:Vector3=measured.min
 var hi:Vector3=measured.max
 var intended_min:Vector3=v(row.bounds_local_min_m)
 var intended_max:Vector3=v(row.bounds_local_max_m)
 var size:Vector3=hi-lo
 var intended:Vector3=intended_max-intended_min
 var s:float=minf(intended.x/size.x,minf(intended.y/size.y,intended.z/size.z))*.995
 if not ck(is_finite(s) and s>0. and s<1.,"uniform fitted scale "+row.instance_id):
  imported.free();return false
 var transform_from_source:Transform3D=lane.global_transform.affine_inverse()*part.global_transform
 var holder:=Node3D.new()
 holder.name="PrivateDiagnosticSource"
 for n:Node in vr.get_children():
  if n is Node3D:n.hide()
 vr.add_child(holder)
 holder.scale=Vector3.ONE*s
 holder.position=Vector3(-(lo.x+hi.x)*.5,-lo.y,-(lo.z+hi.z)*.5)*s
 part.reparent(holder,false)
 part.transform=transform_from_source
 imported.free()
 var fitted:=measure(holder,b)
 var fits:bool=not fitted.is_empty() and absf(fitted.min.y)<.0003 and fitted.min.x>=intended_min.x-.0003 and fitted.min.z>=intended_min.z-.0003 and fitted.max.x<=intended_max.x+.0003 and fitted.max.y<=intended_max.y+.0003 and fitted.max.z<=intended_max.z+.0003
 ck(fits and fitted.triangles==measured.triangles and fitted.rows==measured.rows,"actual subgroup model fits unchanged authored footprint "+row.instance_id)
 ck(collision_signature(b)==before and b.get_meta("label")==row.label and b.get_meta("instance_id")==row.authored_instance_id and b.get_meta("resolved_path")=="" and FileAccess.get_sha256(p)==String(row.source_sha256),"original collision metadata/source unchanged "+row.instance_id)
 print("BRAZOS_PROP_FIT ",JSON.stringify({"id":row.instance_id,"scale":s,"offset":vec(holder.position),"min":vec(fitted.min),"max":vec(fitted.max),"rows":fitted.rows,"triangles":fitted.triangles,"source_sha256":row.source_sha256,"private_diagnostic_only":true}))
 placed.append(row.instance_id)
 return fits
func run()->void:
 var args:=OS.get_cmdline_user_args()
 if args.size()!=3:
  print("HOLD expected layer.json exact-base/content folder native-source dir");quit(2);return
 var layer_data:=obj(args[0])
 var zone_path:String=args[1].path_join("zones/boneyard.json")
 if not ck(FileAccess.get_sha256(zone_path)==String(layer_data.authored_zone_sha256),"exact authored Boneyard data"):quit(2);return
 var zone:=obj(zone_path)
 var manifest:=obj(args[1].path_join("assets/archive_manifest.json"))
 var resolver:=Resolver.new(manifest)
 lane=Node3D.new();root.add_child(lane)
 # Base scene geometry follows the actual resolver, not a duplicate proxy method.
 for item:Dictionary in zone.objects:
  var own_item:=item.duplicate(true)
  own_item["resolved"]=""
  var b:Node3D=resolver.create(own_item)
  lane.add_child(b)
  b.position=v(item.transform.pos)
  bodies[item.instance_id]=b
 ck(bodies.size()==zone.objects.size(),"actual authored resolver created every Boneyard instance")
 await physics_frame;await physics_frame
 var before:=route()
 ck(before.clear and before.crate_hit=="boneyard_freight_crate_07","baseline native local route clear; actual crate collider hit")
 for row:Dictionary in layer_data.instances:
  if row.source_group is Dictionary:mount(row,args[2])
  else:
   var b:Node3D=bodies[row.instance_id]
   ck(b.get_meta("label")==row.label and b.get_meta("resolved_path")=="" and b.get_meta("instance_id")==row.authored_instance_id,"retain existing authored fallback/label "+row.instance_id)
 await physics_frame;await physics_frame
 var after:=route()
 ck(after==before and after.clear,"same native prop route and physical crate interaction collider after visual-only diagnostic")
 ck(placed.size()==4,"four isolated source subgroups, no global pack mount")
 print("BRAZOS_PROP_NATIVE_TOTAL ",JSON.stringify({"pass":passed,"fail":failed,"private_fits":placed,"scope":"isolated existing resolver and authored collision/clearance, private source subgroup visual fit; no live gameplay or placement adoption"}))
 lane.free()
 await process_frame
 quit(0 if failed==0 else 2)
