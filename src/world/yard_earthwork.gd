extends RefCounted
# Private Temple grade proposal: original baked bluff top, lowered and softened.
# A single sampled surface is also its exact collision, never an invisible old cliff.
const STEP := 2.0
const RADIUS := 124.0
const SIDE := 125
const MAX_RISE := 2.60

static func raster(source: Mesh) -> PackedFloat32Array:
 var field := PackedFloat32Array()
 field.resize(SIDE*SIDE)
 var faces := source.get_faces()
 for k in range(0,faces.size(),3):
  var a:Vector3=faces[k];var b:Vector3=faces[k+1];var c:Vector3=faces[k+2]
  var p:=Vector2(a.x,a.z);var u:=Vector2(b.x,b.z)-p;var v:=Vector2(c.x,c.z)-p
  var det:=u.cross(v)
  if absf(det)<.00001:continue
  var lx:=clampi(ceili((minf(a.x,minf(b.x,c.x))+RADIUS)/STEP),0,SIDE-1)
  var hx:=clampi(floori((maxf(a.x,maxf(b.x,c.x))+RADIUS)/STEP),0,SIDE-1)
  var lz:=clampi(ceili((minf(a.z,minf(b.z,c.z))+RADIUS)/STEP),0,SIDE-1)
  var hz:=clampi(floori((maxf(a.z,maxf(b.z,c.z))+RADIUS)/STEP),0,SIDE-1)
  for z in range(lz,hz+1):
   for x in range(lx,hx+1):
    var d:=Vector2(x*STEP-RADIUS,z*STEP-RADIUS)-p
    var m:=d.cross(v)/det;var n:=u.cross(d)/det
    if m<-.000001 or n<-.000001 or m+n>1.000001:continue
    var hit:=a.y+(b.y-a.y)*m+(c.y-a.y)*n
    var i:=z*SIDE+x
    field[i]=maxf(field[i],hit)
 return field

static func soften(raw: PackedFloat32Array) -> PackedFloat32Array:
 var previous:=raw.duplicate()
 for _pass in 2:
  var next:=previous.duplicate()
  for z in range(1,SIDE-1):
   for x in range(1,SIDE-1):
    var i:=z*SIDE+x
    if raw[i]<=0.:continue
    var value:=0.
    for dz in range(-1,2):
     for dx in range(-1,2):
      var weight:float=(2. if dx==0 else 1.)*(2. if dz==0 else 1.)
      value+=previous[i+dz*SIDE+dx]*weight
    next[i]=minf(raw[i],value/16.)
  previous=next
 return previous

static func segments(game) -> Array:
 var rows:Array=[]
 var cfg:Dictionary=game.data("zones/roundhouse_greybox")
 for route:Array in cfg.yard.routes.values():rows.append(route)
 for route:Array in game.plots.plan.yard.tracks:rows.append(route)
 var profile=game.corridor.relief
 for id in ["rail_south","rail_north","access"]:
  var route:Array=[]
  for world:Array in game.corridor.plan[id]:
   route.append([world[0]-profile.depot.x,world[1]-profile.depot.z])
  rows.append(route)
 var result:Array=[]
 for route:Array in rows:
  for i in range(route.size()-1):
   var a:=Vector2(route[i][0],route[i][1]);var b:=Vector2(route[i+1][0],route[i+1][1])
   # Exact current authored rail/access line; distant segments cannot affect this pad.
   if Rect2(a.min(b),Vector2(absf(b.x-a.x),absf(b.y-a.y))).grow(12.).intersects(Rect2(-RADIUS,-RADIUS,RADIUS*2,RADIUS*2)):
    result.append([a,b])
 return result

static func rect_distance(p:Vector2,lo:Vector2,hi:Vector2)->float:
 return Vector2(maxf(0.,maxf(lo.x-p.x,p.x-hi.x)),maxf(0.,maxf(lo.y-p.y,p.y-hi.y))).length()

static func reserve(p:Vector2,lines:Array,objects:Array)->float:
 # Engineered active yard, settlement plots, roads and railway alignment remain level.
 var factor:=smoothstep(0.,8.,rect_distance(p,Vector2(-56,-44),Vector2(56,56)))
 factor=minf(factor,smoothstep(0.,6.,rect_distance(p,Vector2(54,27),Vector2(124,43))))
 factor=minf(factor,smoothstep(0.,6.,rect_distance(p,Vector2(54,19),Vector2(62,29))))
 if factor==0.:return 0.
 for seg:Array in lines:
  var d:=p.distance_to(Geometry2D.get_closest_point_to_segment(p,seg[0],seg[1]))
  factor=minf(factor,smoothstep(5.,11.,d))
  if factor==0.:return 0.
 for ob:Dictionary in objects:
  var a:Array=ob.transform.pos
  var sz:Array=ob.get("fallback_greybox",{}).get("size",[1.,1.,1.])
  var half:=Vector2(maxf(sz[0],sz[2]),maxf(sz[0],sz[2]))*.5+Vector2.ONE*2.
  var at:=Vector2(a[0],a[2])
  factor=minf(factor,smoothstep(0.,6.,rect_distance(p,at-half,at+half)))
  if factor==0.:return 0.
 return factor

# Exact current candidate Caliche lattice formula, 8m sample and native triangle interpolation.
# This is used only to tuck berm edges under underlying terrain outside the baked apron.
static func ground_node(profile,x:float,z:float)->float:
 var r:=maxf(absf(x),absf(z))
 if r<116.:
  return lerpf(-.27,-.035,smoothstep(72.,88.,r))*(1.-smoothstep(88.,116.,r))
 return profile.ground(x+profile.depot.x,z+profile.depot.z)

static func floor_height(profile,p:Vector2)->float:
 if maxf(absf(p.x),absf(p.y))<=90.:return 0.
 var x:=floorf(p.x/8.)*8.;var z:=floorf(p.y/8.)*8.
 var u:=(p.x-x)/8.;var v:=(p.y-z)/8.
 var east:=ground_node(profile,x+8.,z);var south:=ground_node(profile,x,z+8.)
 if u+v<=1.:return ground_node(profile,x,z)*(1.-u-v)+east*u+south*v
 return ground_node(profile,x+8.,z+8.)*(u+v-1.)+east*(1.-v)+south*(1.-u)

# Downward-only min-plus distance sweep. Zero reservations and original-source
# support stay zero; adjacent rise difference ≤.40m on the 2m lattice.
static func limit_slopes(source:PackedFloat32Array)->PackedFloat32Array:
 var field:=source.duplicate()
 for _pass in 2:
  for reverse in [false,true]:
   var offsets:Array[Vector2i]=[Vector2i(-1,0),Vector2i(0,-1),Vector2i(-1,-1),Vector2i(1,-1)]
   if reverse:offsets=[Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(-1,1)]
   for rz in SIDE:
    var z:=SIDE-1-rz if reverse else rz
    for rx in SIDE:
     var x:=SIDE-1-rx if reverse else rx
     var i:=z*SIDE+x
     for o:Vector2i in offsets:
      var xx:=x+o.x;var zz:=z+o.y
      if xx<0 or xx>=SIDE or zz<0 or zz>=SIDE:continue
      var step:=.40 if o.x==0 or o.y==0 else .40*sqrt(2.)
      field[i]=minf(field[i],field[zz*SIDE+xx]+step)
 return field

static func normal_at(height:PackedFloat32Array,x:int,z:int)->Vector3:
 var a:=height[z*SIDE+maxi(0,x-1)];var b:=height[z*SIDE+mini(SIDE-1,x+1)]
 var c:=height[maxi(0,z-1)*SIDE+x];var d:=height[mini(SIDE-1,z+1)*SIDE+x]
 return Vector3(a-b,STEP*2.,c-d).normalized()

static func build(game,body:StaticBody3D)->bool:
 var original:MeshInstance3D=body.get_node("Mesh")
 var collider:CollisionShape3D=body.get_node("Collider")
 if original.mesh==null or not collider.shape is ConcavePolygonShape3D:return false
 var raw:=raster(original.mesh);var softened:=soften(raw)
 var lines:=segments(game)
 var objects:Array=game.data("zones/boneyard").objects
 var profile=game.corridor.relief
 var rise:=PackedFloat32Array();rise.resize(SIDE*SIDE)
 var heights:=PackedFloat32Array();heights.resize(SIDE*SIDE)
 var peak:=0.;var positive:=0
 for z in SIDE:
  for x in SIDE:
   var i:=z*SIDE+x;var p:=Vector2(x*STEP-RADIUS,z*STEP-RADIUS)
   var h:=0.
   if raw[i]>.02:
    h=minf(MAX_RISE,softened[i]*.13)*smoothstep(.02,2.5,raw[i])*reserve(p,lines,objects)
   rise[i]=h
 rise=limit_slopes(rise)
 var max_axis_rise_step:=0.
 for z in SIDE:
  for x in SIDE:
   var i:=z*SIDE+x;var p:=Vector2(x*STEP-RADIUS,z*STEP-RADIUS);var h:float=rise[i]
   peak=maxf(peak,h)
   if h>.06:positive+=1
   if x>0:max_axis_rise_step=maxf(max_axis_rise_step,absf(h-rise[i-1]))
   if z>0:max_axis_rise_step=maxf(max_axis_rise_step,absf(h-rise[i-SIDE]))
   heights[i]=floor_height(profile,p)+h-.015
 if max_axis_rise_step>.400001:return false
 var tool:=SurfaceTool.new();tool.begin(Mesh.PRIMITIVE_TRIANGLES)
 var count:=0
 for z in SIDE-1:
  for x in SIDE-1:
   var i:=z*SIDE+x
   # The two source mesh triangles share exact vertex positions and native collision.
   for ids:Array in [[i,i+1,i+SIDE],[i+1,i+SIDE+1,i+SIDE]]:
    if maxf(rise[ids[0]],maxf(rise[ids[1]],rise[ids[2]]))<=.06:continue
    for id:int in ids:
     var xx:=id%SIDE;var zz:=int(id/SIDE)
     var p:=Vector3(xx*STEP-RADIUS,heights[id],zz*STEP-RADIUS)
     tool.set_normal(normal_at(heights,xx,zz))
     tool.set_uv(Vector2(p.x,p.z)*.16)
     # Continuous single planar lightmap chart; every 2m cell maps uniquely.
     # One full lattice cell margin on each side, no stale baked atlas reuse.
     tool.set_uv2((Vector2(p.x,p.z)+Vector2.ONE*(RADIUS+STEP))/(2.*RADIUS+2.*STEP))
     tool.add_vertex(p)
    count+=1
 if count==0 or peak>MAX_RISE+.00001:return false
 tool.index()
 var mesh:=tool.commit()
 if mesh==null or mesh.get_faces().size()!=count*3:return false
 # Opt-in UV-derived tangent basis. Existing geometry and collider faces
 # are preserved; retain original mesh if correction cannot be verified.
 if OS.has_feature("yard_uv_tangents") or (DisplayServer.get_name()=="headless" and OS.get_environment("LONESTAR_YARD_UV_TANGENTS")=="1"):
  var alternate:=preload("res://world/yard_uv_tangents.gd").correct(tool,mesh)
  if alternate:mesh=alternate
 mesh.lightmap_size_hint=Vector2i(256,256)
 var uv2:PackedVector2Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
 if uv2.size()==0:return false
 var shape:=ConcavePolygonShape3D.new();shape.backface_collision=true;shape.set_faces(mesh.get_faces())
 if shape.get_faces()!=mesh.get_faces():return false
 var soil:=StandardMaterial3D.new()
 soil.albedo_texture=preload("res://rendering/materials/soil_color.png")
 soil.normal_texture=preload("res://rendering/materials/soil_normal.png")
 soil.normal_enabled=true;soil.albedo_color=Color("e2bd8a");soil.roughness=.95
 soil.cull_mode=BaseMaterial3D.CULL_DISABLED
 # The lighting inspector cached the old hidden two-surface baked Bluffs before
 # Session setup. The previous visible MesaWalls was standalone and unregistered.
 # Keep the replacement standalone too, never sample an unrelated old irradiance atlas.
 var rig=game.get_parent().lighting
 var old_slot:int=rig.surfaces.find(original)
 if old_slot<0 or rig.surfaces.count(original)!=1 or rig.originals.size()!=rig.surfaces.size() or rig.originals[old_slot].size()!=original.mesh.get_surface_count():return false
 # Clear original overrides while their indices are still valid; then install
 # matching new visual/collider and remove exactly the obsolete cache pair.
 for i in original.mesh.get_surface_count():original.set_surface_override_material(i,null)
 var skin:Material=rig.hybrid.soil() if rig.hybrid.scanned else soil
 mesh.surface_set_material(0,skin)
 original.mesh=mesh;original.material_override=skin;original.layers|=Visuals.BOUNCED
 original.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 original.show();collider.shape=shape
 rig.surfaces.remove_at(old_slot);rig.originals.remove_at(old_slot)
 print("TEMPLE_EARTHWORK_MATCHED_NATIVE triangles=",count," peak_rise=",peak," active_lattice=",positive," max_axis_rise_step=",max_axis_rise_step," exact_visual_collision=",shape.get_faces()==mesh.get_faces()," uv2_rows=",uv2.size()," removed_stale_inspector_row=",old_slot)
 return true
