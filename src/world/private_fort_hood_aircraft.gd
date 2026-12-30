extends RefCounted
# Optional private static art. Default off; no source archive IDs or binaries are tracked.
const PACK_DIR := "res://owner_preview/fort_hood_aircraft/"
const FEATURE := "application/config/owner_fort_hood_aircraft"

static func number(v:Variant)->bool:
 return (v is int or v is float) and is_finite(float(v))

static func vector_list(v:Variant,n:int)->bool:
 if not v is Array or v.size()!=n:return false
 for x:Variant in v:
  if not number(x):return false
 return true

static func digest(v:Variant)->bool:
 if not v is String or v.length()!=64:return false
 for character:String in v:
  if not "0123456789abcdef".contains(character):return false
 return true

static func validate_pack(raw:Variant)->Dictionary:
 if not raw is Dictionary or raw.get("schema")!=1:return {}
 var sources:Variant=raw.get("sources")
 var places:Variant=raw.get("placements")
 if not sources is Dictionary or sources.size()!=2 or not places is Array or places.size()!=5:return {}
 var roles:Dictionary={}
 for role:String in ["green","dark"]:
  var source:Variant=sources.get(role)
  if not source is Dictionary or not digest(source.get("sha256")):return {}
  var triangles:Variant=source.get("triangles")
  if not number(triangles) or triangles!=int(triangles) or triangles<1 or triangles>1000000:return {}
  if not vector_list(source.get("bounds_min"),3) or not vector_list(source.get("bounds_size"),3):return {}
  var p:Array=source.bounds_min
  var size:Array=source.bounds_size
  if minf(size[0],minf(size[1],size[2]))<=0.:return {}
  roles[role]={"file":PACK_DIR+role+".bin","sha":source.sha256,"tri":int(triangles),"p":Vector3(p[0],p[1],p[2]),"size":Vector3(size[0],size[1],size[2])}
 var entries:Array[Array]=[]
 var counts:Dictionary={"green":0,"dark":0}
 for row:Variant in places:
  if not row is Dictionary or not row.get("role") is String or not roles.has(row.role) or not vector_list(row.get("xz"),2):return {}
  var xz:=Vector2(row.xz[0],row.xz[1])
  if xz.length()>200.:return {}
  for entry:Array in entries:
   if xz.distance_to(entry[1])<14.:return {}
  counts[row.role]+=1
  entries.append([row.role,xz])
 if counts!={"green":3,"dark":2}:return {}
 return {"sources":roles,"places":entries}

static func pack()->Dictionary:
 var f:=FileAccess.open(PACK_DIR+"manifest.json",FileAccess.READ)
 if not f or f.get_length()>16384:return {}
 return validate_pack(JSON.parse_string(f.get_as_text()))

static func enabled()->bool:
 return bool(ProjectSettings.get_setting(FEATURE,false))

static func source(row:Dictionary)->Node3D:
 var path:String=row.file
 if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=row.sha:return null
 var doc:=GLTFDocument.new()
 var state:=GLTFState.new()
 if doc.append_from_file(path,state,64)!=OK:return null
 var n:=doc.generate_scene(state,120.,false,false)
 if n==null:return null
 var tri:int=0
 for m:MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
  for i in m.mesh.get_surface_count():
   var arr:Array=m.mesh.surface_get_arrays(i)
   tri+=int(arr[Mesh.ARRAY_INDEX].size()/3)
 if tri!=row.tri or not n.find_children("*","CollisionObject3D",true,false).is_empty():
  n.free();return null
 return n
static func ground(site:Node3D, offset:Vector2)->Dictionary:
 var center:Vector3=site.global_position+Vector3(offset.x,0,offset.y)
 var space:=site.get_world_3d().direct_space_state
 var ys:Array[float]=[]
 for dx:float in [-7.,-3.5,0.,3.5,7.]:
  for dz:float in [-5.,-2.5,0.,2.5,5.]:
   var q:Vector3=center+Vector3(dx,0,dz)
   var h:=space.intersect_ray(PhysicsRayQueryParameters3D.create(q+Vector3.UP*25.,q-Vector3.UP*25.))
   if h.is_empty() or not h.collider is Terrain3D:return {}
   ys.append(h.position.y)
 var sx:float=0.;var sz:float=0.
 for k in 5:
  sx+=(ys[20+k]-ys[k])/14./5.
  sz+=(ys[k*5+4]-ys[k*5])/10./5.
 var cy:float=ys[12]
 var residual:float=0.;var max_residual:float=-INF
 for i in 5:
  for j in 5:
   var e:float=ys[i*5+j]-cy-sx*(i*3.5-7.)-sz*(j*2.5-5.)
   residual=maxf(residual,absf(e));max_residual=maxf(max_residual,e)
 var up:=Vector3(-sx,1.,-sz).normalized()
 if residual>.20 or up.y<.97:return {}
 var right:=Vector3(1.,sx,0.).normalized()
 var back:=right.cross(up).normalized()
 return {"basis":Basis(right,up,back),"at":Vector3(center.x,cy+max_residual+.035,center.z),"residual":residual,"samples":25}
static func mount(site:Node3D)->bool:
 if not enabled() or not is_instance_valid(site) or not site.is_inside_tree():return false
 var hangar:=site.get_node_or_null("military_hangar_00")
 if hangar==null:return false
 if hangar.has_node("PrivateMixedAircraft"):return true
 var spec:Dictionary=pack()
 if spec.is_empty():return false
 var places:Array=spec.places
 var files:Dictionary=spec.sources
 var grounds:Array[Dictionary]=[]
 for entry:Array in places:
  var result:=ground(site,entry[1])
  if result.is_empty():
   print("FORT_HOOD_AIRCRAFT_HOLD pad ",entry);return false
  grounds.append(result)
 var sources:Dictionary={}
 for role:String in files:
  var node:=source(files[role])
  if node==null:
   for prev:Node3D in sources.values():prev.free()
   print("FORT_HOOD_AIRCRAFT_HOLD exact source ",role);return false
  sources[role]=node
 var group:=Node3D.new();group.name="PrivateMixedAircraft"
 hangar.add_child(group)
 var triangles:int=0
 for i in places.size():
  var role:String=places[i][0]
  var row:Dictionary=files[role]
  var pad:Dictionary=grounds[i]
  var holder:=Node3D.new()
  holder.name="ParkedAircraft_%d_%s"%[i+1,role]
  group.add_child(holder)
  holder.global_transform=Transform3D(pad.basis,pad.at)
  var model:Node3D=sources[role].duplicate()
  var scale:float=13./row.size.x
  holder.add_child(model)
  model.scale=Vector3.ONE*scale
  model.position=-Vector3(row.p.x+row.size.x*.5,row.p.y,row.p.z+row.size.z*.5)*scale
  holder.set_meta("source_sha256",row.sha)
  holder.set_meta("source_color",role)
  holder.set_meta("triangle_count",row.tri)
  holder.set_meta("terrain_samples",pad.samples)
  holder.set_meta("plane_residual",pad.residual)
  holder.set_meta("ground_normal",pad.basis.y)
  triangles+=row.tri
 for node:Node3D in sources.values():node.free()
 print("FORT_HOOD_AIRCRAFT_MOUNTED 3green 2dark triangles=",triangles," terrain_samples=",places.size()*25)
 return true
static func deferred_mount(site:Node3D)->void:
 if not enabled() or not is_instance_valid(site):return
 await site.get_tree().physics_frame
 if is_instance_valid(site) and site.is_inside_tree():mount(site)
