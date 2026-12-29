extends SceneTree
const Hook=preload("res://world/private_fort_hood_aircraft.gd")
func _initialize()->void:run.call_deferred()
func require(ok:bool,label:String)->bool:
 print("PASS " if ok else "FAIL ",label);return ok
func run()->void:
 var okay:bool=true
 okay=require(not Hook.enabled(),"feature defaults off") and okay
 okay=require(Hook.validate_pack({}).is_empty() and Hook.validate_pack({"schema":1,"sources":{},"placements":[]}).is_empty(),"malformed pack rejected") and okay
 okay=require(Hook.pack().is_empty(),"source-only checkout has no private manifest") and okay
 var zone:Node3D=(load("res://main.tscn") as PackedScene).instantiate()
 root.add_child(zone)
 for i in 15:await physics_frame
 var game=zone.get_node("Game")
 var w=game.corridor
 w.set_physics_process(false)
 game.player.set_physics_process(false)
 game.car.set_physics_process(false)
 var stream=w.sectors
 var at:Vector3=stream.location("fort_hood",[0,0,0])
 game.player.position=at+Vector3(0,1,20)
 w.refresh(at+Vector3(0,0,20))
 for i in 600:
  await process_frame
  if stream.loaded.has("fort_hood") and not stream.building.has("fort_hood") and not stream.busy():break
 for i in 8:await physics_frame
 var site:Node3D=stream.loaded.get("fort_hood")
 if site==null or stream.building.has("fort_hood"):print("FAIL sector mount");quit(2);return
 var original_children:int=site.get_child_count()
 var original_colliders:int=site.find_children("*","CollisionObject3D",true,false).size()
 okay=require(original_children==41 and site.get_node_or_null("military_hangar_00/PrivateMixedAircraft")==null,"original sector and default absent visuals") and okay
 ProjectSettings.set_setting(Hook.FEATURE,true)
 okay=require(Hook.enabled() and not Hook.mount(site),"enabled with missing pack fails closed") and okay
 okay=require(site.get_child_count()==original_children and site.find_children("*","CollisionObject3D",true,false).size()==original_colliders and site.get_node_or_null("military_hangar_00/PrivateMixedAircraft")==null,"missing pack preserves exact root and collider counts") and okay
 ProjectSettings.set_setting(Hook.FEATURE,false)
 print("FORT_HOOD_AIRCRAFT_SOURCE_ONLY_PASS" if okay else "FORT_HOOD_AIRCRAFT_SOURCE_ONLY_HOLD")
 zone.queue_free();await process_frame
 quit(0 if okay else 2)
