extends RefCounted
# Optional local owner extension. Ordinary builds contain no provider or source art.
# This hook neither fetches an asset nor alters physics or the existing track layout.
const PROVIDER_PATH:="res://owner_preview/world/rail_visual_provider.gd"
const META:="optional_rail_visual_provider"
static func requested()->bool:
 return OS.has_feature("owner_authentic_rail_review") or (OS.has_feature("editor") and OS.get_environment("LONESTAR_OWNER_AUTHENTIC_RAIL_REVIEW")=="1")
static func valid(provider:Variant)->bool:
 return provider is RefCounted and provider.has_method("mount") and provider.has_method("route_allowed") and provider.has_method("build_siding")
static func mount(zone:Node3D)->bool:
 if not is_instance_valid(zone) or not requested() or zone.has_meta(META) or not ResourceLoader.exists(PROVIDER_PATH,"GDScript"):return false
 var script:=ResourceLoader.load(PROVIDER_PATH,"GDScript") as GDScript
 if not script or not script.can_instantiate():return false
 var provider:Variant=script.new()
 if not valid(provider):
  if provider is Object and not provider is RefCounted:provider.free()
  return false
 
 # The fixed local provider owns exact source admission and transactional rollback.
 var result:Variant=provider.mount(zone)
 if not result is bool or not result:return false
 zone.set_meta(META,provider)
 return true
static func from_zone(zone:Node)->RefCounted:
 if not is_instance_valid(zone) or not requested() or not zone.has_meta(META):return null
 var provider:Variant=zone.get_meta(META)
 return provider as RefCounted if valid(provider) else null
static func accepts(provider:RefCounted,index:int,points:Array)->bool:
 if not requested() or not valid(provider):return false
 var result:Variant=provider.route_allowed(index,points)
 return result is bool and result
static func siding(provider:RefCounted,index:int,chain:Array)->Dictionary:
 if not requested() or not valid(provider):return {}
 var result:Variant=provider.build_siding(index,chain)
 if not result is Dictionary:return {}
 var m:Variant=result.get("mesh")
 var name:Variant=result.get("name")
 if not m is ArrayMesh or m.get_surface_count()!=1 or not name is String or not name.is_valid_identifier():return {}
 if m.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES or not m.surface_get_material(0):return {}
 var a:Array=m.surface_get_arrays(0)
 if a[Mesh.ARRAY_VERTEX]==null or a[Mesh.ARRAY_VERTEX].size()<3:return {}
 var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
 var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
 if ix.is_empty():ix=PackedInt32Array(range(p.size()))
 if ix.size()<3 or ix.size()%3!=0:return {}
 for point in p:
  if not point.is_finite():return {}
 for i in range(0,ix.size(),3):
  var a0:int=ix[i]
  var b0:int=ix[i+1]
  var c0:int=ix[i+2]
  if a0<0 or b0<0 or c0<0 or a0>=p.size() or b0>=p.size() or c0>=p.size():return {}
  if (p[b0]-p[a0]).cross(p[c0]-p[a0]).length_squared()<=1.e-20:return {}
 return {"mesh":m,"name":name}
