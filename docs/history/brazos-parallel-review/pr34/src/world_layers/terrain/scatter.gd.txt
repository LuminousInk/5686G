extends RefCounted
# Opt-in layer only: inherited terrain, existing project grass template/mask/shader.
# No original node/tree mutation, no collisions, no height-map edits.
const Batch=preload("res://world/static_batch.gd")
const Brush=preload("res://world/brush_mask.gd")
const ContentPath=preload("res://content_path.gd")
const DATA="world_layers/brazos/terrain.json"
const ZonePath="zones/boneyard.json"

func xy(a:Array)->Vector2:
 return Vector2(float(a[0]),float(a[1]))
func clear_route(p:Vector2,d:Dictionary,radius:float)->bool:
 for route in d.protected_routes:
  for i in range(route.size()-1):
   var q:=Geometry2D.get_closest_point_to_segment(p,xy(route[i]),xy(route[i+1]))
   if p.distance_to(q)<float(d.exclusions.quest_path_margin_m)+radius:return false
 return true
func clear_objects(p:Vector2,zone:Dictionary,d:Dictionary,radius:float)->bool:
 for entry in zone.objects:
  var pos:Array=entry.transform.pos
  var size:Array=entry.fallback_greybox.size
  var scale:Array=entry.transform.scale
  # Conservative circumscribed footprint accounts for all original authored rotations.
  var r:=Vector2(float(size[0])*absf(float(scale[0])),float(size[2])*absf(float(scale[2]))).length()*.5
  if p.distance_to(Vector2(pos[0],pos[2]))<r+float(d.exclusions.object_margin_m)+radius:return false
 return true
func support(w,game,p:Vector2,d:Dictionary)->Dictionary:
 var center:=Vector3(p.x,0,p.y)
 var min_y:=INF;var max_y:=-INF;var y:=0.
 var normal_min:=1.
 var ignore:Array=[game.player.get_rid(),game.car.get_rid()]
 for offset in [Vector2.ZERO,Vector2(.42,0),Vector2(-.42,0),Vector2(0,.42),Vector2(0,-.42)]:
  var q:=center+Vector3(offset.x,0,offset.y)
  var terrain_h:float=w.terrain.data.get_height(q)
  if not is_finite(terrain_h):return {}
  var ray:Dictionary=game.ray(Vector3(q.x,terrain_h+1.5,q.z),Vector3(q.x,terrain_h-1.5,q.z),ignore)
  if ray.is_empty() or ray.get("collider")!=w.terrain or absf(ray.position.y-terrain_h)>.06:return {}
  var ny:float=ray.normal.y
  if ny<cos(deg_to_rad(float(d.exclusions.max_slope_deg))):return {}
  normal_min=minf(normal_min,ny)
  min_y=minf(min_y,ray.position.y);max_y=maxf(max_y,ray.position.y)
  if offset==Vector2.ZERO:y=ray.position.y
 if max_y-min_y>float(d.exclusions.max_footprint_span_m):return {}
 return {"y":y,"normal_min":normal_min,"span":max_y-min_y}
func generate(w,game,parent:Node3D,d:Dictionary,zone:Dictionary)->Dictionary:
 if not w.active or w.terrain==null or not w.sectors.loaded.has("boneyard") or w.sectors.building.has("boneyard"):return {}
 if parent.get_child_count()!=0 or parent.global_transform!=Transform3D.IDENTITY:return {}
 if zone.id!="boneyard" or zone.xz.size()!=2 or float(zone.xz[0])!=0. or float(zone.xz[1])!=0.:return {}
 if d.schema!="brazos-layer-v1" or d.layer_id!="terrain_scatter":return {}
 for source in d.sources:
  if FileAccess.get_sha256(source.path)!=source.sha256:return {}
 var batch:=Batch.new()
 var rng:=RandomNumberGenerator.new()
 rng.seed=786451
 var accepted:Array=[]
 var rejected:Dictionary={"route":0,"objects":0,"road":0,"support":0,"density":0}
 var sampled:=0
 var tint:Array=[Color("a08a56"),Color("8c7c4b"),Color("b5a373")]
 var radius:=.55
 for brush in d.brushes:
  var center:=xy(brush.center_xz)
  var extent:=xy(brush.radii)
  var step:float=brush.step
  for x in range(-ceili(extent.x/step),ceili(extent.x/step)+1):
   for z in range(-ceili(extent.y/step),ceili(extent.y/step)+1):
    if accepted.size()>=int(d.budget.max_tufts):break
    var delta:=Vector2(x,z)*step+Vector2(rng.randf_range(-.33,.33),rng.randf_range(-.33,.33))
    if (delta/extent).length_squared()>1.:continue
    sampled+=1
    if rng.randf()>float(brush.density):rejected.density+=1;continue
    var p:=center+delta
    if not clear_route(p,d,radius):rejected.route+=1;continue
    if not clear_objects(p,zone,d,radius):rejected.objects+=1;continue
    var atlas:Vector3=Vector3(p.x,0,p.y)-w.position
    var road_block:=false
    for road in w.roads:
     if road.nearby(atlas,float(d.exclusions.road_margin_m)+radius):road_block=true;break
    if road_block:rejected.road+=1;continue
    var ground:=support(w,game,p,d)
    if ground.is_empty():rejected.support+=1;continue
    var at:=Vector3(p.x,float(ground.y)-.08,p.y)
    var height:=rng.randf_range(.28,.48)
    var heading:=rng.randf_range(0,TAU)
    for k in int(d.budget.max_blades_per_tuft):
     var side:=Vector3.RIGHT.rotated(Vector3.UP,heading+k*PI/3.)*rng.randf_range(.16,.28)
     var tip:=at+Vector3.UP*height+side.cross(Vector3.UP)*.22
     batch.blade(at-side,at+side,tip,tint[(accepted.size()+k)%tint.size()])
    accepted.append({"instance_id":"brazos_tuft_%03d"%accepted.size(),"source_id":"native_bunchgrass","source_sha256":d.sources[0].sha256,"position_m":[at.x,at.y,at.z],"rotation_y_deg":rad_to_deg(heading),"scale":[1.,1.,1.],"bounds_local_min_m":[-.55,0.,-.55],"bounds_local_max_m":[.55,height,.55],"collision_role":"none","road_exclusion":"validated_conservative_existing_lane","rights_status":"existing_project_procedural_geometry","native_status":"supported","brush_id":brush.id,"terrain_surface_y":ground.y,"normal_min":ground.normal_min,"footprint_span_m":ground.span})
 if accepted.is_empty():return {"sampled":sampled,"rejected":rejected,"instances":accepted}
 var m:=ShaderMaterial.new()
 m.shader=preload("res://world/scrub.gdshader")
 m.set_shader_parameter("foliage",Brush.new().generate())
 batch.publish(parent,"BrazosCutoutPrairie",m)
 var mm:=parent.get_node_or_null("BrazosCutoutPrairie") as MultiMeshInstance3D
 if mm==null or mm.multimesh.instance_count!=accepted.size()*int(d.budget.max_blades_per_tuft):return {}
 if not parent.find_children("*","CollisionObject3D",true,false).is_empty():return {}
 var tris:=mm.multimesh.instance_count
 if tris>int(d.budget.max_triangles):return {}
 return {"sampled":sampled,"rejected":rejected,"instances":accepted,"triangles":tris,"multimesh_nodes":parent.get_child_count(),"max_tufts":d.budget.max_tufts,"scope":"existing source grass only, terrain/route/collision untouched; no device performance or production integration claim"}

