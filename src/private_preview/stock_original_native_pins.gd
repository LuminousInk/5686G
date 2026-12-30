extends RefCounted
# Exact static source fingerprints, no private credentials and no geometry copying.
const ORIGINAL_NAMES=["DepotYard","TurntableOil","RoundhouseBays","Roof","Rails","Locomotive6","Shed9","BoilerValves","Sidings","RollingStock","Services","Rocks","Yucca"]
static func digest(v:Variant)->String:
 var ctx:=HashingContext.new()
 if ctx.start(HashingContext.HASH_SHA256)!=OK:return ""
 if ctx.update(var_to_bytes(v))!=OK:return ""
 return ctx.finish().hex_encode()
static func read(zone:Node3D)->Dictionary:
 var out:Dictionary={}
 for name:String in ORIGINAL_NAMES:
  var body:Node3D=zone.get_node_or_null(name)
  if body==null:return {}
  var m:MeshInstance3D=body.get_node_or_null("Mesh")
  if m==null or not m.mesh is ArrayMesh:return {}
  var a:ArrayMesh=m.mesh
  var surfaces:Array=[]
  for i:int in a.get_surface_count():
   var mat:Material=a.surface_get_material(i)
   surfaces.append([a.surface_get_primitive_type(i),a.surface_get_format(i),mat.resource_name if mat else "",digest(a.surface_get_arrays(i))])
  var c:CollisionShape3D=body.get_node_or_null("Collider")
  var collision:Variant=null
  if c:
   if not c.shape is ConcavePolygonShape3D:return {}
   collision=[digest(c.shape.get_faces()),digest(c.transform),c.disabled,c.shape.backface_collision]
  out[name]={"mesh":digest(surfaces),"surfaces":surfaces.size(),"transform":digest(body.transform),"mesh_transform":digest(m.transform),"collider":collision}
 return out
static func report(zone:Node3D)->bool:
 var pins:=read(zone)
 if pins.size()!=ORIGINAL_NAMES.size():return false
 print("PRIVATE_STOCK_ORIGINAL_NATIVE_PINS ",JSON.stringify(pins))
 return true

