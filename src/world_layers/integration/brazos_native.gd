extends "res://tests/brazos_cutout.gd"
# Separate integration witness; original owner world/route test remains unchanged.
# Run after static planner emits JSON. No private GLB loaded or owner scene edited.
const BASE:="b660afa6eec0349d1b17e271ec54cdc5dc0c4b61"
const ZONE_SHA:="b56d71e06ba0fdad0b38cdb8cdd39969b1c3f27daaab18594f16aff00801f0ec"
const CUTOUT_SHA:="61b1a9a1871020a5e8a9544490a2feaa831baa31500468f625d690d747f4330a"
const ORDER:=["roads","terrain_scatter","buildings","props"]
const ContentPath=preload("res://content_path.gd")
var tuft_count:int=0
var plan:Dictionary={}
var layer_roots:Array[Node3D]=[]
var placed_nodes:int=0
var anchor_count:int=0
func v(a:Array)->Vector3:return Vector3(a[0],a[1],a[2])
func hold(s:String)->bool:
 printerr("BRAZOS_LAYER_NATIVE_HOLD ",s)
 return false
func clean_layers()->void:
 for n in layer_roots:
  if is_instance_valid(n):n.free()
 layer_roots.clear()
func anchors(sector:Node3D)->Dictionary:
 var rows:Dictionary={}
 for child in sector.get_children():
  if not child is Node3D or not child.has_meta("instance_id"):continue
  var id:String=child.get_meta("instance_id")
  if rows.has(id):return {}
  var colliders:Array=[]
  for shape in child.find_children("*","CollisionShape3D",true,false):
   if not shape.shape is BoxShape3D:return {}
   colliders.append([shape,shape.shape,shape.global_transform,shape.shape.size,shape.disabled])
  rows[id]={"node":child,"transform":child.global_transform,"size":child.get_meta("fallback_greybox",{}).get("size",[]),"colliders":colliders}
 return rows
func access_support()->Array:
 # Existing simulation coordinate access lane endpoints and support points.
 # Same actual native terrain/road rays before and after staging, no invented road.
 var rows:Array=[]
 for x in [63.,80.,100.,125.,150.,180.,224.]:
  for z in [34.07,35.,35.93]:
   var a:=Vector3(x,10.,z);var b:=Vector3(x,-10.,z)
   var hit:Dictionary=game.ray(a,b,[game.car.get_rid(),game.player.get_rid()])
   if hit.is_empty() or not hit.has("collider") or not hit.position.is_finite():return []
   rows.append([hit.collider,hit.position,hit.normal])
 return rows
func same_support(a:Array,b:Array)->bool:
 if a.size()!=21 or b.size()!=21:return false
 for i in a.size():
  if a[i][0]!=b[i][0] or a[i][1].distance_to(b[i][1])>.000001 or a[i][2].distance_to(b[i][2])>.000001:return false
 return true
func actual_boxes(n:Node3D)->Array:
 var boxes:Array=[]
 for c in n.find_children("*","CollisionShape3D",true,false):
  if c.disabled or not c.shape is BoxShape3D:return []
  var t:Transform3D=n.global_transform.affine_inverse()*c.global_transform
  if not t.basis.is_equal_approx(Basis.IDENTITY):return []
  var half:Vector3=c.shape.size*.5
  boxes.append([t.origin-half,t.origin+half])
 return boxes
func validate_new(n:Node3D,i:Dictionary)->bool:
 if not is_instance_valid(n) or n.get_meta("instance_id","")!=i.instance_id:return false
 var expected:=Transform3D(Basis(Vector3.UP,deg_to_rad(float(i.rotation_y_deg)))*Basis.from_scale(v(i.scale)),v(i.position_m))
 if not n.global_transform.is_equal_approx(expected):return false
 var visual_bounds:=AABB();var visual_count:=0
 for mi in n.find_children("*","MeshInstance3D",true,false):
  var local:Transform3D=n.global_transform.affine_inverse()*mi.global_transform
  var bb:AABB=local*mi.get_aabb()
  visual_bounds=bb if visual_count==0 else visual_bounds.merge(bb)
  visual_count+=1
 if visual_count==0 or visual_bounds.position.distance_to(v(i.bounds_local_min_m))>.000001 or visual_bounds.end.distance_to(v(i.bounds_local_max_m))>.000001:return false
 var actual:Array=actual_boxes(n)
 var shapes:=n.find_children("*","CollisionShape3D",true,false)
 var objects:=n.find_children("*","CollisionObject3D",true,false)
 if i.collision_role=="none":
  return shapes.is_empty() and objects.is_empty() and not n is CollisionObject3D
 if not n is StaticBody3D or n.collision_layer==0 or actual.is_empty() or shapes.size()!=actual.size():return false
 var expected_boxes:Array=[]
 if i.collision_role=="static_box":expected_boxes=[[v(i.bounds_local_min_m),v(i.bounds_local_max_m)]]
 elif i.collision_role=="segmented_static":
  for b in i.collision_boxes:expected_boxes.append([v(b.local_min_m),v(b.local_max_m)])
 else:return false
 if expected_boxes.size()!=actual.size():return false
 for want in expected_boxes:
  var found:=false
  for k in actual.size():
   if want[0].distance_to(actual[k][0])<=.000001 and want[1].distance_to(actual[k][1])<=.000001:
    actual.remove_at(k);found=true;break
  if not found:return false
 for o in objects:
  if not o is StaticBody3D:return false
 return actual.is_empty()
func stage(sector:Node3D,w)->bool:
 var a:=OS.get_cmdline_user_args()
 if a.size()!=1 or FileAccess.get_sha256(ContentPath.file("zones/boneyard.json"))!=ZONE_SHA or FileAccess.get_sha256("res://tests/brazos_cutout.gd")!=CUTOUT_SHA:return hold("exact input plan/source pins")
 var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(a[0]))
 if not raw is Dictionary or raw.get("schema","")!="brazos-integration-plan-v1" or raw.get("base_commit","")!=BASE:return hold("static integration plan absent")
 plan=raw
 var names:Array=[];var owned:Dictionary={}
 var baseline:=anchors(sector)
 if baseline.size()!=14:return hold("actual entire original Boneyard authored nodes not ready")
 for layer in plan.ordered_layers:
  var name:String=layer.layer_id
  if name in names or name not in ORDER:return hold("duplicate/unknown separate layer")
  names.append(name)
  var new_rows:Dictionary={}
  for i in layer.instances:
   if i.placement_mode=="existing_placeholder":
    var id:String=i.authored_instance_id
    if not baseline.has(id) or owned.has(id):return hold("authored source missing or cross-layer ownership")
    var actual:Dictionary=baseline[id];owned[id]=name
    var size:Vector3=v(i.bounds_local_max_m)-v(i.bounds_local_min_m)
    if not v(actual.size).is_equal_approx(size):return hold("actual fallback bounds mismatch "+id)
    # Source offset y is authored terrain-relative; actual node transform must
    # remain unchanged rather than guessing world height from JSON.
    if actual.transform.origin.x!=float(i.position_m[0]) or actual.transform.origin.z!=float(i.position_m[2]):return hold("actual authored horizontal anchor mismatch "+id)
    if not actual.transform.basis.get_scale().is_equal_approx(v(i.scale)):return hold("actual authored scale mismatch "+id)
    anchor_count+=1
   elif i.placement_mode=="new_project_native":
    if new_rows.has(i.instance_id) or i.rights_status not in ["PROJECT_NATIVE","project_native_original_geometry"]:return hold("new source role")
    new_rows[i.instance_id]=i
   elif i.placement_mode!="reference_only":return hold("unknown placement mode")
  if new_rows.is_empty():continue
  if name=="terrain_scatter":
   var space:=Node3D.new();space.name="BrazosLayer_terrain_scatter";root.add_child(space);layer_roots.append(space)
   var terrain_script=load("res://world_layers/terrain/scatter.gd").new()
   var zone:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(ContentPath.file("zones/boneyard.json")))
   var generated:Dictionary=terrain_script.generate(w,game,space,layer,zone)
   if generated.get("instances",[]).size()!=27 or generated.get("triangles",0)!=81 or generated.get("multimesh_nodes",0)!=1 or not space.find_children("*","CollisionObject3D",true,false).is_empty():return hold("actual terrain MultiMesh cardinality")
   var accepted:Array=layer.accepted_instances
   if accepted.size()!=27:return hold("prior native terrain receipt missing")
   for j in 27:
    var actual:Dictionary=generated.instances[j];var prior:Dictionary=accepted[j]
    if actual.instance_id!=prior.instance_id or actual.source_id!=prior.source_id or actual.source_sha256!=prior.source_sha256 or not v(actual.position_m).is_equal_approx(v(prior.position_m)) or absf(float(actual.rotation_y_deg)-float(prior.rotation_y_deg))>.000001 or not v(actual.bounds_local_min_m).is_equal_approx(v(prior.bounds_local_min_m)) or not v(actual.bounds_local_max_m).is_equal_approx(v(prior.bounds_local_max_m)):return hold("actual terrain accepted source row mismatch "+str(j))
   tuft_count=27
   print("BRAZOS_LAYER_NATIVE_TERRAIN 27 accepted tufts, 81 triangles, one MultiMesh, no colliders")
   continue
  var entry:String=layer.integration_entrypoint
  if not entry.begins_with("res://world_layers/"+name+"/") or not ResourceLoader.exists(entry):return hold("exact layer source unavailable "+name)
  var helper=load(entry)
  if name!="buildings":return hold("nonterrain new layer entrypoint not approved "+name)
  for i in new_rows.values():
   if FileAccess.get_sha256(entry)!=i.source_sha256:return hold("actual project-native source pin "+name)
  var space:=Node3D.new();space.name="BrazosLayer_"+name;root.add_child(space);layer_roots.append(space)
  var nodes:Variant=helper.stage_for_integration(space,layer)
  if not nodes is Array or nodes.size()!=new_rows.size():return hold("actual staged node count mismatch "+name)
  for n in nodes:
   if not n is Node3D or not space.is_ancestor_of(n):return hold("cross-layer node escape "+name)
   var id:String=n.get_meta("instance_id","")
   if not new_rows.has(id) or not validate_new(n,new_rows[id]):return hold("actual geometry/collision envelope mismatch "+id)
   new_rows.erase(id);placed_nodes+=1
  if not new_rows.is_empty():return hold("missing actual staged placement")
 var ordered:Array=[]
 for name in ORDER:
  if name in names:ordered.append(name)
 if names!=ordered:return hold("layer staging order")
 if anchors(sector)!=baseline:return hold("existing authored nodes/colliders changed by layer stage")
 print("BRAZOS_LAYER_NATIVE_STAGED ",JSON.stringify({"layers":names,"existing_anchors":anchor_count,"new_actual_nodes":placed_nodes,"actual_terrain_tufts":tuft_count,"existing_original_nodes":baseline.size()}))
 return true
func check_loop(w) -> bool:
 # Original integrated test has already exercised real stock drive-in.
 # Composed stage occurs after dismount, so road proof is actual support ray
 # parity and collision reservation, not a new composed vehicle-drive claim.
 var sector=w.sectors.loaded.get("boneyard")
 if not is_instance_valid(sector):return hold("original Boneyard sector unavailable")
 var before:=access_support()
 if before.size()!=21:return hold("actual baseline access support rays incomplete")
 if not stage(sector,w):
  clean_layers();return false
 for i in 3:await physics_frame
 if not same_support(before,access_support()):
  clean_layers();return hold("actual original access support changed")
 print("BRAZOS_LAYER_NATIVE_ACCESS_PARITY 21/21 exact source support rays")
 var ok:bool=await super.check_loop(w)
 clean_layers();await physics_frame
 print("BRAZOS_LAYER_NATIVE_RESULT ",JSON.stringify({"pass":ok,"layers":plan.get("ordered_layers",[]).size(),"existing_anchors":anchor_count,"new_actual_nodes":placed_nodes,"actual_terrain_tufts":tuft_count,"scope":"stock drive baseline then actual composed Cutout walk/loot/save and 21 exact access support rays; no composed drive, art, rights, device performance or owner adoption claim"}))
 return ok

