extends RefCounted
const Art=preload("res://private_preview/authentic_container_visual.gd")
const Pins=preload("res://private_preview/stock_original_native_pins.gd")
const PAINT=["Oxide","Turquoise","Canary","Ivory"]
const SOURCE_SHA="9191f5236dea2f174da2dfdc313c05d565803310fe2235ade8e6909d1c88fdfd"
const COLLIDER_SHA="3e12ff7e8e659f2ebb86613d2be42af1762653fc1a73a33c3b254b945e18a23d"
static func stack_index(p:Vector3,rows:Array)->int:
 var best:=INF;var id:=-1
 for i:int in rows.size():
  var row:Array=rows[i]
  var q:=p-Vector3(row[0],float(row[3])*1.29,row[1])
  var along:=q.z if row[2] else q.x
  var across:=q.x if row[2] else q.z
  var d:=maxf(maxf(absf(along)/3.15,absf(across)/1.35),absf(q.y)/(float(row[3])*1.29+.04))
  if d<best:best=d;id=i
 return id if best<=1.0 else -1
static func extract(mesh:MeshInstance3D,rows:Array)->Dictionary:
 if not mesh.mesh is ArrayMesh:return {}
 var source:ArrayMesh=mesh.mesh
 var out:=ArrayMesh.new()
 var raw_source:Array=source.get("_surfaces")
 if raw_source.size()!=source.get_surface_count():return {}
 var raw_kept:Array=[]
 var array_checks:Array=[]
 if source.has_meta("atlas"):out.set_meta("atlas",source.get_meta("atlas"))
 var counts:Array=[]
 for row:Array in rows:counts.append({})
 var remaining:Array=[]
 var removed:=0;var kept_total:=0
 for k:int in source.get_surface_count():
  var material:Material=source.surface_get_material(k)
  if material==null:return {}
  var key:String=material.resource_name
  var a:Array=source.surface_get_arrays(k)
  var ps:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
  var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
  if ix.is_empty() or ix.size()%3!=0:return {}
  var keep:=PackedInt32Array()
  for i:int in range(0,ix.size(),3):
   var id:=-1
   if key in PAINT or key in ["Steel","Truss"]:
    id=stack_index(mesh.global_transform*((ps[ix[i]]+ps[ix[i+1]]+ps[ix[i+2]])/3.),rows)
    if id<0 and (key in PAINT or key=="Steel"):
     print("PRIVATE_CONTAINER_BAKED_PARTITION_HOLD unmatched original paint/steel triangle ",key," ",i);return {}
   if id>=0:
    counts[id][key]=int(counts[id].get(key,0))+1;removed+=1
   else:keep.append_array(PackedInt32Array([ix[i],ix[i+1],ix[i+2]]))
  if keep.is_empty():continue
  # Clone the actual serialized original surface buffers and retain its
  # original unmodified vertex/normal/tangent/UV bytes. Filter ONLY index data.
  # Native round-tripping ArrayMesh.add_surface_from_arrays otherwise reencodes normals.
  var raw:Dictionary=raw_source[k].duplicate(true)
  if raw.has("lods") and not raw.lods.is_empty() and keep.size()!=ix.size():
   print("PRIVATE_CONTAINER_BAKED_HOLD source LOD requires matching index subset ",key);return {}
  var original_bytes:PackedByteArray=raw.index_data
  var width:=int(original_bytes.size()/ix.size())
  if width not in [2,4] or original_bytes.size()!=ix.size()*width:return {}
  if keep.size()!=ix.size():
   var retained_bytes:=PackedByteArray();retained_bytes.resize(keep.size()*width)
   for j:int in keep.size():
    if width==2:retained_bytes.encode_u16(j*width,keep[j])
    else:retained_bytes.encode_u32(j*width,keep[j])
   raw.index_data=retained_bytes;raw.index_count=keep.size()
  raw_kept.append(raw)
  var want:Array=a.duplicate()
  want[Mesh.ARRAY_INDEX]=keep
  array_checks.append(want)
  remaining.append(k);kept_total+=int(keep.size()/3)
 out.set("_surfaces",raw_kept)
 out.lightmap_size_hint=source.lightmap_size_hint
 if out.get_surface_count()!=remaining.size():return {}
 for k:int in remaining.size():
  var old_index:int=remaining[k]
  out.surface_set_material(k,source.surface_get_material(old_index));out.surface_set_name(k,source.surface_get_name(old_index))
  var actual:Array=out.surface_get_arrays(k)
  for j:int in Mesh.ARRAY_MAX:
   if actual[j]!=array_checks[k][j]:
    print("PRIVATE_CONTAINER_RAW_STREAM_HOLD ",old_index," role ",j);return {}
 for i:int in rows.size():
  var row:Array=rows[i];var expect:int=int(row[3])
  var expected:Dictionary={"Steel":48*expect,"Truss":48*expect};expected[row[4]]=552*expect
  if counts[i]!=expected:
   print("PRIVATE_CONTAINER_BAKED_PARTITION_HOLD row=",i," actual=",counts[i]);return {}
 var units:=0
 for row:Array in rows:units+=int(row[3])
 if units<=0 or removed!=648*units:return {}
 print("PRIVATE_CONTAINER_BAKED_PARTITION_PASS ",rows.size()," actual stacks, ",units," actual authored units, original container triangles=",removed," other retained=",kept_total)
 return {"mesh":out,"remaining":remaining,"removed":removed}
static func mount(zone:Node3D,game)->bool:
 if not Art.enabled() or zone.name!="Roundhouse" or not zone.get_meta("campaign_opening",false):return false
 if zone.has_node("PrivateAuthenticBakedContainers") or YardMoves.ready() or not Art.prepare():return false
 var old:MeshInstance3D=zone.get_node_or_null("Services/Mesh")
 var hit:CollisionShape3D=zone.get_node_or_null("Services/Collider")
 if old==null or hit==null or not old.mesh is ArrayMesh or not hit.shape is ConcavePolygonShape3D:
  print("PRIVATE_CONTAINER_BAKED_HOLD exact Services original mesh/collider roles");return false
 var original:ArrayMesh=old.mesh
 var signatures:Array=[]
 for k:int in original.get_surface_count():
  var material:Material=original.surface_get_material(k)
  signatures.append([original.surface_get_primitive_type(k),original.surface_get_format(k),material.resource_name if material else "",Pins.digest(original.surface_get_arrays(k))])
 var mesh_sha:=Pins.digest(signatures)
 var collision_sha:=Pins.digest(hit.shape.get_faces())
 var identity_sha:="be9f301699d258d220426ad8735455710ff34570d90324037dfb901c8dc72950"
 print("PRIVATE_CONTAINER_SERVICES_NATIVE_PINS actual_mesh=",mesh_sha," expected=",SOURCE_SHA," actual_collision=",collision_sha," expected=",COLLIDER_SHA," surfaces=",original.get_surface_count()," body=",Pins.digest(old.get_parent().transform)," mesh_xf=",Pins.digest(old.transform)," collider_xf=",Pins.digest(hit.transform)," visible=",old.visible," disabled=",hit.disabled)
 if mesh_sha!=SOURCE_SHA or collision_sha!=COLLIDER_SHA or original.get_surface_count()!=10 or Pins.digest(old.get_parent().transform)!=identity_sha or Pins.digest(old.transform)!=identity_sha or Pins.digest(hit.transform)!=identity_sha or hit.shape.backface_collision or not old.visible or hit.disabled:return false
 var rows:Array=game.data("zones/roundhouse_greybox").yard.stacks
 var expected_units:=0
 for row:Array in rows:
  if row.size()!=5 or not row[4] in PAINT or float(row[3])!=float(int(row[3])) or int(row[3])<=0:return false
  expected_units+=int(row[3])
 var plan:=extract(old,rows)
 if plan.is_empty():
  print("PRIVATE_CONTAINER_BAKED_HOLD native retained source extraction");return false
 var holder:=Node3D.new();holder.name="PrivateAuthenticBakedContainers"
 var made:=0
 for i:int in rows.size():
  var row:Array=rows[i]
  var frame:=Transform3D(Basis(Vector3.UP,-PI/2. if row[2] else 0.),Vector3(row[0],0.,row[1]))
  for level:int in int(row[3]):
   var n:=Art.make(row[4],Vector3(6.03,2.597,2.455),.015)
   if n==null:holder.free();return false
   n.name="AuthenticStack_%02d_%d"%[i,level]
   n.set_meta("stack_index",i);n.set_meta("stack_level",level)
   holder.add_child(n)
   n.transform=frame*Transform3D(Basis.IDENTITY,Vector3(0.,level*2.58,0.))
   made+=1
 if made!=expected_units:holder.free();return false
 var retained:=MeshInstance3D.new()
 retained.name="ServicesOriginalNonContainerTriangles"
 retained.mesh=plan.mesh;retained.gi_mode=old.gi_mode;retained.layers=old.layers
 retained.cast_shadow=old.cast_shadow
 var original_materials:Array=[]
 for i:int in plan.remaining.size():
  var old_index:int=plan.remaining[i]
  retained.set_surface_override_material(i,old.get_surface_override_material(old_index))
  original_materials.append(old.mesh.surface_get_material(old_index))
 old.get_parent().add_child(retained);retained.transform=old.transform
 zone.add_child(holder)
 old.hide()
 var lighting=zone.get("lighting")
 if lighting!=null:
  lighting.surfaces.append(retained);lighting.originals.append(original_materials)
 print("PRIVATE_AUTHENTIC_BAKED_CONTAINERS_PASS ",made," actual genuine source closed containers from accepted yard rows; original physical Services collider unchanged sha=",COLLIDER_SHA)
 return true

