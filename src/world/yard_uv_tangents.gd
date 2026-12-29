extends RefCounted
# Actual existing earthwork SurfaceTool before original mesh/collider assignment.
# Keep every native attribute except tangent bit-exact; fail closed otherwise.
static func digest(v:Variant)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(var_to_bytes(v));return h.finish().hex_encode()
static func fingerprint(mesh:Mesh)->Array:
 if not mesh or mesh.get_surface_count()!=1:return []
 var a:=mesh.surface_get_arrays(0)
 var pins:Array=[]
 for i in Mesh.ARRAY_MAX:
  if i!=Mesh.ARRAY_TANGENT:pins.append([i,digest(a[i])])
 pins.append(["faces",digest(mesh.get_faces())])
 return pins
static func basis(mesh:Mesh)->Dictionary:
 if not mesh or mesh.get_surface_count()!=1:return {}
 var a:=mesh.surface_get_arrays(0)
 var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
 var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
 var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
 var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
 var raw=a[Mesh.ARRAY_TANGENT]
 if not raw is PackedFloat32Array or raw.size()!=p.size()*4 or uv.size()!=p.size() or n.size()!=p.size() or ix.size()%3!=0:return {}
 var lo_u:=1.;var lo_v:=1.;var max_orth:=0.;var max_len:=0.;var rows:=0
 for k in range(0,ix.size(),3):
  var i:=ix[k];var j:=ix[k+1];var l:=ix[k+2]
  var du:=uv[j]-uv[i];var dv:=uv[l]-uv[i];var det:=du.cross(dv)
  if absf(det)<.000001:return {}
  var e1:=p[j]-p[i];var e2:=p[l]-p[i]
  var u:=((e1*dv.y-e2*du.y)/det).normalized()
  var v:=((e2*du.x-e1*dv.x)/det).normalized()
  if not u.is_finite() or not v.is_finite():return {}
  for index:int in [i,j,l]:
   var t:=Vector3(raw[index*4],raw[index*4+1],raw[index*4+2])
   var sign:float=raw[index*4+3]
   if not t.is_finite() or not is_finite(sign) or absf(absf(sign)-1.)>.000001:return {}
   max_len=maxf(max_len,absf(t.length()-1.))
   max_orth=maxf(max_orth,absf(t.dot(n[index])))
   lo_u=minf(lo_u,t.dot(u))
   # Godot 4.6.3 SurfaceTool negates Mikk bitangent; evaluate native sign convention.
   lo_v=minf(lo_v,(n[index].cross(t)*sign).normalized().dot(-v))
   rows+=1
 return {"min_u":lo_u,"min_v":lo_v,"max_orth":max_orth,"max_len":max_len,"corners":rows,"vertices":p.size()}
static func correct(tool:SurfaceTool,base:ArrayMesh)->ArrayMesh:
 if not tool or not base or base.get_surface_count()!=1:return null
 var original:=fingerprint(base)
 var baseline:=basis(base)
 # Existing source may acquire proper tangents in a later engine; never
 # alter already-correct native data.
 if not baseline.is_empty() and baseline.min_u>.9 and baseline.min_v>.9:
  print("YARD_UV_TANGENT_ALREADY_ALIGNED ",baseline);return null
 tool.generate_tangents()
 var candidate:=tool.commit()
 if not candidate or candidate.get_surface_count()!=1:
  print("YARD_UV_TANGENT_HOLD actual candidate mesh");return null
 var a:=base.surface_get_arrays(0);var b:=candidate.surface_get_arrays(0)
 for i in Mesh.ARRAY_MAX:
  if i!=Mesh.ARRAY_TANGENT and a[i]!=b[i]:
   print("YARD_UV_TANGENT_HOLD actual non-tangent attribute index=",i);return null
 if candidate.get_faces()!=base.get_faces() or fingerprint(candidate)!=original:
  print("YARD_UV_TANGENT_HOLD exact source geometry/faces fingerprint");return null
 var result:=basis(candidate)
 if result.is_empty() or result.corners!=base.get_faces().size() or result.min_u<=.9 or result.min_v<=.9 or result.max_orth>.001 or result.max_len>.001:
  print("YARD_UV_TANGENT_HOLD actual UV-derived basis ",result);return null
 candidate.set_meta("yard_uv_tangent_evidence",{"baseline":baseline,"corrected":result,"unchanged_attributes":original,"old_tangent_sha":digest(a[Mesh.ARRAY_TANGENT]),"new_tangent_sha":digest(b[Mesh.ARRAY_TANGENT])})
 print("YARD_UV_TANGENT_CORRECTED_NATIVE corners=",result.corners," vertices=",result.vertices," original=",baseline," corrected=",result," exact_non_tangent_arrays=true exact_faces=true")
 return candidate
