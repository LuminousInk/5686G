extends SceneTree
const Rail=preload("res://private_preview/optional_rail_visuals.gd")
class Refusal extends RefCounted:
 var observed:=0
 func mount(_zone:Node3D)->bool:return false
 func route_allowed(_index:int,_points:Array)->bool:return true
 func build_siding(_index:int,chain:Array)->Dictionary:
  observed+=chain.size()
  return {}
class InvalidMesh extends RefCounted:
 func mount(_zone:Node3D)->bool:return false
 func route_allowed(_index:int,_points:Array)->bool:return true
 func build_siding(_index:int,_chain:Array)->Dictionary:
  return {"mesh":ArrayMesh.new(),"name":"InvalidEmptyMesh"}
var failures:=0
func check(ok:bool,label:String)->void:
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1
func _initialize()->void:
 call_deferred("run")
func stock_paint()->ArrayMesh:
 var result:=ArrayMesh.new()
 for name in ["Rail","Timber"]:
  var tool:=SurfaceTool.new()
  tool.begin(Mesh.PRIMITIVE_TRIANGLES)
  for p in [Vector3.ZERO,Vector3.RIGHT,Vector3.FORWARD]:tool.add_vertex(p)
  tool.generate_normals()
  var paint:=StandardMaterial3D.new()
  paint.resource_name=name
  tool.set_material(paint)
  tool.commit(result)
 return result
func snapshot(zone:Node3D)->Array:
 var rows:Array=[]
 for child in zone.get_children():
  if child is MeshInstance3D:
   rows.append([child.mesh.surface_get_arrays(0),child.layers,child.transform])
 return rows
func run()->void:
 var zone:=Node3D.new()
 root.add_child(zone)
 var prior:=OS.get_environment("LONESTAR_OWNER_AUTHENTIC_RAIL_REVIEW")
 OS.set_environment("LONESTAR_OWNER_AUTHENTIC_RAIL_REVIEW","0")
 check(not Rail.requested() and not Rail.mount(zone) and Rail.from_zone(zone)==null and not zone.has_meta(Rail.META),"default stock: no provider lookup or metadata")
 check(not ResourceLoader.exists(Rail.PROVIDER_PATH,"GDScript"),"public fixture has no private provider")
 OS.set_environment("LONESTAR_OWNER_AUTHENTIC_RAIL_REVIEW","1")
 check(Rail.requested(),"explicit local editor opt-in recognized")
 check(not Rail.mount(zone) and Rail.from_zone(zone)==null and not zone.has_meta(Rail.META),"explicit opt-in with missing provider safely retains stock")
 zone.set_meta(Rail.META,RefCounted.new())
 check(Rail.from_zone(zone)==null,"malformed optional provider metadata refused")
 zone.remove_meta(Rail.META)
 OS.set_environment("LONESTAR_OWNER_AUTHENTIC_RAIL_REVIEW","0")
 var tracks:=[[[0.,0.],[0.,8.]],[[5.,0.],[5.,7.]],[[0.,0.],[0.,8.]]]
 var worn:=stock_paint()
 var ordinary:=Node3D.new()
 var refused:=Node3D.new()
 root.add_child(ordinary)
 root.add_child(refused)
 YardTrack.lay(ordinary,tracks,worn)
 var optional:=Refusal.new()
 check(not Rail.accepts(optional,0,tracks[0]),"disabled flag rejects explicit provider")
 OS.set_environment("LONESTAR_OWNER_AUTHENTIC_RAIL_REVIEW","1")
 YardTrack.lay(refused,tracks,worn,null,optional)
 var a:=snapshot(ordinary)
 var b:=snapshot(refused)
 check(optional.observed>0 and a.size()==3 and b.size()==3 and a==b,"all ordinary track arrays/poses/layers identical when conversion refuses after frame probe")
 check(Rail.siding(optional,0,[])=={},"refused conversion cannot suppress original strip")
 check(Rail.siding(InvalidMesh.new(),0,[])=={},"malformed empty mesh refused before strip suppression")
 OS.set_environment("LONESTAR_OWNER_AUTHENTIC_RAIL_REVIEW",prior)
 zone.free()
 ordinary.free()
 refused.free()
 print("FINAL failures ",failures)
 quit(0 if failures==0 else 1)
