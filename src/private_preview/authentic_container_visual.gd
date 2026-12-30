extends RefCounted
# Four exact already acquired closed source variants, no new art or materials.
const COLORS={
 "Oxide":["res://owner_preview/world/container-red-closed.bin","da36bdce22141481ceea26478102e8ffc5f48943493601c22ce09525ab7fe60a"],
 "Turquoise":["res://owner_preview/world/container-turquoise-closed.bin","9f7b3b179a754389382d98136415a2f41152de61703e1dc78246b8261ccf8a82"],
 "Canary":["res://owner_preview/world/container-orange-closed.bin","87ab7d6cd33e32e1a1cd976f855ef1d8325db9f3b4a19f41cb738a8da3979631"],
 "Ivory":["res://owner_preview/world/container-tan-closed.bin","8075cbef1f4373507e5320de64f50cc9a80c175b6310a66dffb23dfe2dc7803c"]
}
const WALL_COLORS={"oxide":"Oxide","teal":"Turquoise","ochre":"Canary","bone":"Ivory"}
const SOURCE_SIZE=Vector3(8.838417,8.454137,21.675735)
static var cached:Dictionary={}
static var attempted:=false
static func enabled()->bool:
 return OS.has_feature("owner_private_authentic_containers") or (DisplayServer.get_name()=="headless" and OS.get_environment("LONESTAR_PRIVATE_AUTHENTIC_CONTAINERS")=="1")
static func relative(root:Node3D,n:Node3D)->Transform3D:
 var t:=Transform3D.IDENTITY
 while n!=root:
  t=n.transform*t;n=n.get_parent() as Node3D
 return t
static func load_color(color:String)->Dictionary:
 var row:Array=COLORS[color]
 var path:String=row[0]
 if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=row[1]:return {}
 var raw:=FileAccess.get_file_as_bytes(path)
 var doc:=GLTFDocument.new();var state:=GLTFState.new()
 if doc.append_from_buffer(raw,"",state,64)!=OK:return {}
 var src:=doc.generate_scene(state) as Node3D
 if not src:return {}
 var parts:Array=[]
 var lo:=Vector3.INF;var hi:=-Vector3.INF
 var tris:=0
 for n:MeshInstance3D in src.find_children("*","MeshInstance3D",true,false):
  var xf:=relative(src,n)
  var mesh:Mesh=n.mesh
  if mesh==null:src.free();return {}
  var overrides:Array=[]
  for k:int in mesh.get_surface_count():
   var mat:Material=n.get_active_material(k)
   if not mat is BaseMaterial3D or mat.albedo_texture==null:src.free();return {}
   overrides.append(n.get_surface_override_material(k))
   var a:Array=mesh.surface_get_arrays(k)
   var ps:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
   var ix:Variant=a[Mesh.ARRAY_INDEX]
   tris+=int((ps.size() if ix==null or ix.is_empty() else ix.size())/3)
   for p:Vector3 in ps:
    var v:=xf*p;lo=lo.min(v);hi=hi.max(v)
  parts.append({"name":n.name,"mesh":mesh,"transform":xf,"override":n.material_override,"surfaces":overrides})
 src.free()
 if parts.size()!=2 or tris!=1028 or (hi-lo).distance_to(SOURCE_SIZE)>.012:return {}
 return {"parts":parts,"lo":lo,"hi":hi,"sha":row[1]}
static func prepare()->bool:
 if attempted:return cached.size()==4
 attempted=true
 var stage:Dictionary={}
 for color:String in COLORS:
  var d:=load_color(color)
  if d.is_empty():return false
  stage[color]=d
 cached=stage
 print("PRIVATE_AUTHENTIC_CONTAINER_SOURCE_PASS 4 exact closed GLBs, 1028 triangles per source, actual original textures")
 return true
static func make(color:String,size:Vector3,shift_x:=0.0)->Node3D:
 if not enabled() or not prepare() or not cached.has(color):return null
 var d:Dictionary=cached[color]
 var lo:Vector3=d.lo;var hi:Vector3=d.hi
 var ext:Vector3=hi-lo
 # Source long axis Z; exact old visual envelope uses local X. This is
 # display-only proportional fitting per axis, no mesh/texture/collider change.
 var scale:=Vector3(size.z/ext.x,size.y/ext.y,size.x/ext.z)
 var basis:=Basis(Vector3.UP,PI/2.)*Basis.from_scale(scale)
 var mid:=Vector3((lo.x+hi.x)*.5,lo.y,(lo.z+hi.z)*.5)
 var xf:=Transform3D(basis,Vector3(shift_x,0,0)-basis*mid)
 var wrap:=Node3D.new()
 wrap.name="PrivateAuthenticClosedContainer"
 wrap.set_meta("authentic_container",true);wrap.set_meta("source_color",color)
 wrap.set_meta("source_sha",d.sha)
 wrap.set_meta("fit_size",size);wrap.set_meta("fit_shift_x",shift_x)
 var lower:=Vector3.INF;var upper:=-Vector3.INF
 for p:Dictionary in d.parts:
  var m:=MeshInstance3D.new()
  m.name=p.name;m.mesh=p.mesh;m.material_override=p.override
  for k:int in p.surfaces.size():
   if p.surfaces[k]:m.set_surface_override_material(k,p.surfaces[k])
  wrap.add_child(m);m.transform=xf*p.transform;m.layers|=Visuals.BOUNCED
  for k:int in m.mesh.get_surface_count():
   for v:Vector3 in m.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
    var q:Vector3=m.transform*v;lower=lower.min(q);upper=upper.max(q)
 if lower.distance_to(Vector3(shift_x-size.x*.5,0.,-size.z*.5))>.002 or upper.distance_to(Vector3(shift_x+size.x*.5,size.y,size.z*.5))>.002:
  wrap.free();return null
 return wrap
static func mount_plot(root:Node3D,color:String,size:Vector3,high:float,flip:float)->Node3D:
 if not WALL_COLORS.has(color):return null
 var n:=make(WALL_COLORS[color],size)
 if n==null:return null
 root.add_child(n);n.position.y=high;n.rotation_degrees.y=flip
 n.set_meta("authentic_plot_container",true)
 return n

