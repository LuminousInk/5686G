extends RefCounted
# Owner-private versioned NPC overlay. No default load, no generic stand-in,
# no original cast/faction, world, or persistent state mutations.
const FEATURE := "application/config/owner_private_comanche_v1"
const PACK_ENV := "LONESTAR_COMANCHE_V1_PACK"
const PACK_SHA := "ea57b2fe367e0f91478654efd2d097b77e7b947e188be6066a01658c3b07ca6b"
const SCENE := "res://comanche_review/dust_runner.tscn"
const ROOT := "res://comanche_review/"
const ID := "comanche_dust_runner"
# Two source-map clear offsets close to Cutter's genuine authored station.
# Actual terrain/capsule sweep is mandatory before any mount.
const HOME := Vector2(37.,-26.)
const TURN := Vector2(37.,-23.)
static var mounted := false

static func enabled()->bool:
 return bool(ProjectSettings.get_setting(FEATURE,false))

static func register_imports()->bool:
 for file:String in DirAccess.get_files_at(ROOT):
  if not file.ends_with(".import"):continue
  var cfg:=ConfigFile.new()
  if cfg.load(ROOT+file)!=OK:return false
  var uid:=ResourceUID.text_to_id(cfg.get_value("remap","uid",""))
  var path:=ROOT+file.trim_suffix(".import")
  if uid==ResourceUID.INVALID_ID or not ResourceLoader.exists(path):return false
  if ResourceUID.has_id(uid):
   if ResourceUID.get_id_path(uid)!=path:return false
  else:ResourceUID.add_id(uid,path)
 return true

static func ready()->bool:
 if not enabled():return false
 if mounted:return ResourceLoader.exists(SCENE,"PackedScene")
 var file:=OS.get_environment(PACK_ENV)
 if file.is_empty() or not FileAccess.file_exists(file) or FileAccess.get_sha256(file)!=PACK_SHA:return false
 # No silent substitution of any already registered resource.
 if ResourceLoader.exists(SCENE,"PackedScene"):return false
 if not ProjectSettings.load_resource_pack(file,false) or not register_imports():return false
 mounted=ResourceLoader.exists(SCENE,"PackedScene")
 return mounted

static func route(site:Node3D)->Array[Vector3]:
 var result:Array[Vector3]=[]
 if not is_instance_valid(site) or not site.is_inside_tree():return result
 var direct:=site.get_world_3d().direct_space_state
 var shape:=CapsuleShape3D.new()
 shape.radius=.30
 shape.height=1.75
 var prev:=Vector3.INF
 for i:int in 7:
  var offset:=HOME.lerp(TURN,float(i)/6.)
  var center:=site.global_position+Vector3(offset.x,0,offset.y)
  var hit:=direct.intersect_ray(PhysicsRayQueryParameters3D.create(center+Vector3.UP*12.,center-Vector3.UP*12.))
  if hit.is_empty() or hit.normal.y<.90:return []
  var at:Vector3=hit.position
  if prev.is_finite() and absf(at.y-prev.y)>.20:return []
  var q:=PhysicsShapeQueryParameters3D.new()
  q.shape=shape
  q.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*.93)
  q.collide_with_areas=false
  q.collide_with_bodies=true
  if not direct.intersect_shape(q,1).is_empty():return []
  result.append(at)
  prev=at
 return result

static func is_scout(body:Node)->bool:
 return body!=null and body.has_meta("private_comanche_v1") and body.get_meta("person","")==ID and body.get_meta("faction","")=="chrome"

static func patrol(npc:Node3D,site:Node3D,marks:Array[Vector3])->void:
 if not is_instance_valid(npc) or not is_instance_valid(site) or not npc.is_inside_tree():return
 if npc.busy or npc.walking or not npc.is_on_floor():return
 var goal:=marks[-1] if npc.global_position.distance_to(marks[0])<npc.global_position.distance_to(marks[-1]) else marks[0]
 npc.go(goal)

static func deferred_mount(site:Node3D)->void:
 if not enabled() or not is_instance_valid(site) or not site.is_inside_tree():return
 await site.get_tree().physics_frame
 if not is_instance_valid(site) or not site.is_inside_tree() or site.name!=&"nukees":return
 if site.has_node("ComancheDustRunner") or not site.has_node("cutter_rawls_130"):return
 var marks:=route(site)
 if marks.size()!=7 or not ready():return
 var packed:=ResourceLoader.load(SCENE,"PackedScene") as PackedScene
 if not packed:return
 var npc:=packed.instantiate() as CharacterBody3D
 if not npc:return
 npc.name="ComancheDustRunner"
 npc.position=site.to_local(marks[0])+Vector3.UP*.01
 site.add_child(npc)
 if not npc.ready_source or npc.get_meta("person","")!=ID or npc.get_meta("faction","")!="chrome":
  npc.queue_free();return
 npc.set_meta("private_comanche_v1",true)
 # Return to the original verified Watch state if no clearance or conversation.
 var timer:=Timer.new()
 timer.wait_time=1.5
 timer.autostart=true
 npc.add_child(timer)
 timer.timeout.connect(patrol.bind(npc,site,marks))
