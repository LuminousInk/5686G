extends SceneTree
const Layer=preload("res://world_layers/terrain/scatter.gd")
var game
var w
var overlay:Node3D
func _initialize()->void:run.call_deferred()
func finish(ok:bool,msg:String)->void:
 print(("BRAZOS_TERRAIN_PASS " if ok else "BRAZOS_TERRAIN_HOLD ")+msg)
 quit(0 if ok else 2)
func ticks(n:int)->void:
 for i in n:await physics_frame
 await process_frame
func trace(d:Dictionary)->Array:
 var rows:Array=[]
 for route in d.protected_routes:
  for i in range(route.size()-1):
   var a:=Vector2(route[i][0],route[i][1]);var b:=Vector2(route[i+1][0],route[i+1][1])
   for j in range(ceili(a.distance_to(b)/3.)+1):
    var q:=a.lerp(b,float(j)/maxf(1.,ceilf(a.distance_to(b)/3.)))
    var h:float=w.terrain.data.get_height(Vector3(q.x,0,q.y))
    if not is_finite(h):rows.append({"xz":q,"terrain_missing":true});continue
    var hit:Dictionary=game.ray(Vector3(q.x,h+2.,q.y),Vector3(q.x,h-2.,q.y),[game.player.get_rid(),game.car.get_rid()])
    rows.append({"xz":q,"terrain_h":h,"hit":not hit.is_empty(),"position":hit.get("position",Vector3.ZERO),"normal":hit.get("normal",Vector3.ZERO),"rid":hit.get("rid",RID())})
 return rows
func body_signature(zone:Node)->Dictionary:
 var out:Dictionary={}
 for b in zone.find_children("*","CollisionObject3D",true,false):
  var shapes:Array=[]
  for s in b.find_children("*","CollisionShape3D",false,false):
   shapes.append([s.get_instance_id(),s.global_transform,s.disabled,s.shape.get_instance_id() if s.shape else 0])
  out[b.get_instance_id()]=[b.global_transform,b.collision_layer,b.collision_mask,shapes]
 return out
func run()->void:
 var version:Dictionary=Engine.get_version_info()
 if version.major!=4 or version.minor!=6:finish(false,"requires native Godot4.6");return
 var zone:Node=(load("res://main.tscn") as PackedScene).instantiate()
 root.add_child(zone);current_scene=zone
 await ticks(15)
 game=zone.get_node("Game");w=game.corridor
 w.set_physics_process(false)
 w.refresh(Vector3(106,0,-48))
 for i in 420:
  await physics_frame
  if w.active and w.sectors.loaded.has("boneyard") and not w.sectors.building.has("boneyard"):break
 await ticks(10)
 if not w.active or not w.sectors.loaded.has("boneyard") or w.sectors.building.has("boneyard"):finish(false,"actual sector not ready");return
 var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(preload("res://content_path.gd").file(Layer.DATA)))
 var original:Variant=JSON.parse_string(FileAccess.get_file_as_string(preload("res://content_path.gd").file(Layer.ZonePath)))
 if typeof(data)!=TYPE_DICTIONARY or typeof(original)!=TYPE_DICTIONARY:finish(false,"data");return
 var before:=trace(data)
 var existing:Dictionary=body_signature(w.sectors.loaded["boneyard"])
 var terrain_id:int=w.terrain.get_instance_id()
 var route_hits:=0
 for r in before:
  if bool(r.get("hit",false)):route_hits+=1
 if route_hits<before.size()*.8 or existing.is_empty():finish(false,"original support absent "+str(route_hits)+"/"+str(before.size()));return
 overlay=Node3D.new();overlay.name="PrivateBrazosTerrainSample";zone.add_child(overlay)
 var result:Dictionary=Layer.new().generate(w,game,overlay,data,original)
 if result.is_empty() or result.get("instances",[]).size()<12:finish(false,JSON.stringify(result));return
 # Query immediately while original actor transforms and streaming are unchanged.
 var after:=trace(data)
 if before!=after or existing!=body_signature(w.sectors.loaded["boneyard"]) or terrain_id!=w.terrain.get_instance_id():finish(false,"original terrain/route/collider changed");return
 if result.triangles>int(data.budget.max_triangles) or result.multimesh_nodes!=1 or not overlay.find_children("*","CollisionObject3D",true,false).is_empty():finish(false,"budget/collision");return
 var native_id:=overlay.get_instance_id()
 overlay.free()
 if is_instance_id_valid(native_id) or before!=trace(data) or existing!=body_signature(w.sectors.loaded["boneyard"]):finish(false,"cleanup or original parity");return
 result["baseline_route_samples"]=before.size();result["baseline_route_hits"]=route_hits
 result["original_sector_collision_nodes"]=existing.size();result["original_terrain_same"]=true;result["route_exact_before_after_cleanup"]=true;result["native_overlay_freed"]=true
 finish(true,JSON.stringify(result))

