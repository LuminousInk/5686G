extends Node
# Opt-in display adapter for a single existing Person and already verified source model.
# No role selection, persistent state, damage, movement, story or resource mutations.
var person:Person
var model:Node3D
var holder:Node3D
var player:AnimationPlayer
var old_life:AnimationPlayer
var old_children:Dictionary={}
var old_scale:Vector3
var old_life_active:=false
var old_player_callback:=0
var old_flash_children:Dictionary={}
var previous_position:Vector3
var observed_walking:=false
var stopped_ticks:=0
var roles:Dictionary
var base_shift:Vector3
var state:=""
var clock:=0.
var hurt_pending:=false
var terminal:=false
var last_flash:=false
var active:=false
var seen:Dictionary={}
var terminal_frames:=0
var floor_min:=INF
var floor_max:=-INF
var lift_max:=0.
# Only a settled terminal pose may reuse an exact weighted bound. Source pose,
# parent-relative rig transforms and resource identities must remain identical.
var _terminal_bound_key: Array = []
var _terminal_bound_value: Dictionary = {}
var _terminal_bound_resources: Array[Resource] = []
const REQUIRED=["idle","walk","aim","action","hurt","down"]

func install(body:Person,source:Node3D,bindings:Dictionary,offset:Vector3,uniform_scale:float)->bool:
 if active or body==null or source==null or source.get_parent()!=null or not is_instance_valid(body.figure) or not offset.is_finite() or uniform_scale<=0. or not is_finite(uniform_scale):return false
 var players:=source.find_children("*","AnimationPlayer",true,false)
 if players.size()!=1:return false
 var ap:AnimationPlayer=players[0]
 for role in REQUIRED:
  if not bindings.has(role) or not bindings[role] is String or not ap.has_animation(bindings[role]) or ap.get_animation(bindings[role]).length<=0.:return false
 # All source validation above; failed installs leave existing display untouched.
 person=body;model=source;roles=bindings.duplicate(true);base_shift=offset;player=ap
 old_life=body.life;old_scale=body.figure.scale
 old_life_active=old_life.active if is_instance_valid(old_life) else false
 if is_instance_valid(old_life):old_life.active=false
 old_player_callback=player.callback_mode_process
 for child in body.figure.get_children():
  if child is Node3D and child!=body.flash:old_children[child]=child.visible;child.hide()
 body.life=null;body.figure.scale=Vector3.ONE
 holder=Node3D.new();holder.name="PrivateAuthoredSource";body.figure.add_child(holder)
 holder.position=offset;holder.scale=Vector3.ONE*uniform_scale;holder.add_child(model)
 player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 body.add_child(self)
 Squad.struck.connect(on_struck)
 active=true
 previous_position=person.global_position
 observed_walking=false;stopped_ticks=0
 choose("idle");pose(player,state,0.)
 return true

func roster_terminal()->bool:
 if not is_instance_valid(person):return false
 var roster=person.game.people.defenders
 return roster!=null and roster.members.has(person) and bool(roster.members[person].terminal)

func on_struck(body:Node3D,_amount:int)->void:
 if not active or body!=person:return
 # Existing authority has already updated HP/roster; observe only.
 if roster_terminal():terminal=true
 elif person.game.allies.has(person) and int(person.get_meta("hp",0))>0:hurt_pending=true

func choose(role:String)->void:
 var c:String=roles[role]
 if state!=c:state=c;clock=0.

# An authored aim-idle loop is not a finite raise-to-aim transition.
# Honor only the existing native linear loop flag; finite aim still holds.
func looping_aim()->bool:
 return state==roles.aim and player.get_animation(state).loop_mode==Animation.LOOP_LINEAR

# Actual flat displacement, not merely a requested walking state. A blocked
# Person can retain walking=true; use a small stop hysteresis to avoid flicker.
func sample_locomotion(dt:float)->void:
 var now:=person.global_position
 var delta:=now-previous_position;previous_position=now
 var speed:=Vector2(delta.x,delta.z).length()/maxf(dt,.0001)
 if not person.walking:
  observed_walking=false;stopped_ticks=0
 elif speed>.08:
  observed_walking=true;stopped_ticks=0
 elif speed<.025:
  stopped_ticks+=1
  if stopped_ticks>=3:observed_walking=false

func _physics_process(dt:float)->void:
 if not active or not is_instance_valid(person):return
 sample_locomotion(dt)
 if terminal and not roster_terminal():
  terminal=false;hurt_pending=false;terminal_frames=0;choose("idle")
 var flash_visible:=is_instance_valid(person.flash) and person.flash.visible
 var shot:=flash_visible and not last_flash
 last_flash=flash_visible
 if flash_visible:
  for child in person.flash.get_children():
   if child is Node3D:
    if not old_flash_children.has(child):old_flash_children[child]=child.visible
    child.hide()
 var aiming:bool=person.hiding and not person.walking and person.spec.has("raid") and person.post().get("clip","")=="aim"
 if terminal:choose("down")
 elif hurt_pending:hurt_pending=false;choose("hurt");clock=0.
 elif shot:choose("action");clock=0.
 elif state==roles.hurt and clock>=player.get_animation(state).length-.0001:
  choose("aim" if aiming else "idle")
 elif state==roles.action and clock>=player.get_animation(state).length-.0001:
  choose("aim" if aiming else "idle")
  if aiming and not looping_aim():clock=player.get_animation(state).length
 elif state not in [roles.hurt,roles.action]:
  choose("walk" if observed_walking else ("aim" if aiming else "idle"))
 var length:float=player.get_animation(state).length
 var periodic:=state in [roles.idle,roles.walk] or looping_aim()
 clock=preload("res://story/authored_repeat.gd").clock(clock+dt,length) if periodic else minf(clock+dt,length)
 holder.position=base_shift
 _sample_visual_pose(periodic)
 if state==roles.down:
  var b:=settled_bounds(model,person) if clock==length else mesh_bounds(model,person)
  if clock!=length:_clear_terminal_bound()
  var p:=person.global_position
  var h:Dictionary=person.game.ray(p+Vector3.UP*4,p-Vector3.UP*5,[person.get_rid(),person.game.player.get_rid(),person.game.car.get_rid()])
  if not b.is_empty() and not h.is_empty():
   var rel:float=h.position.y-person.global_position.y
   var lift:=maxf(0.,rel-float(b.lo.y));holder.position.y+=lift
   var residual:=float(b.lo.y)+lift-rel
   floor_min=minf(floor_min,residual);floor_max=maxf(floor_max,residual);lift_max=maxf(lift_max,lift)
   if clock>=length-.0001:terminal_frames+=1
 elif not _terminal_bound_resources.is_empty():
  _disconnect_terminal_resources()

func _sample_visual_pose(periodic:bool)->bool:
 # State, clock, locomotion and cue handling have already advanced normally.
 # No render surface is visible while this source is hidden in the tree.
 # Nonperiodic actions/hurt/down always retain original sampling and bounds.
 if periodic and not model.is_visible_in_tree():
  return false
 if periodic:preload("res://story/authored_repeat.gd").pose(player,state,clock)
 else:pose(player,state,clock)
 seen[state]=seen.get(state,0)+1
 return true

func _clear_terminal_bound()->void:
 _terminal_bound_key.clear()
 _terminal_bound_value.clear()

func _disconnect_terminal_resources()->void:
 for resource in _terminal_bound_resources:
  if is_instance_valid(resource) and resource.changed.is_connected(_clear_terminal_bound):
   resource.changed.disconnect(_clear_terminal_bound)
 _terminal_bound_resources.clear()
 _clear_terminal_bound()

func settled_bounds(source:Node3D,parent:Node3D)->Dictionary:
 # Do not infer pose stability from clock alone. Validate the same actual native
 # transforms used by mesh_bounds(), even if external owners move the figure.
 var key: Array = []
 var resources: Array[Resource] = []
 for mesh:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
  var rig:=mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
  if not rig or not mesh.skin or not mesh.mesh is ArrayMesh:
   _disconnect_terminal_resources()
   return mesh_bounds(source,parent)
  rig.force_update_all_bone_transforms()
  key.append([mesh.get_instance_id(),mesh.mesh,mesh.skin,rig.get_instance_id(),parent.global_transform.affine_inverse()*rig.global_transform])
  var bones: Array[Transform3D] = []
  for bone:int in rig.get_bone_count():
   bones.append(rig.get_bone_global_pose(bone))
  key.append(bones)
  for resource:Resource in [mesh.mesh,mesh.skin]:
   if not resources.has(resource):resources.append(resource)
 if not _terminal_bound_value.is_empty() and key==_terminal_bound_key and resources==_terminal_bound_resources:
  return _terminal_bound_value
 _disconnect_terminal_resources()
 var bounds:=mesh_bounds(source,parent)
 if not bounds.is_empty() and not key.is_empty():
  _terminal_bound_key=key
  _terminal_bound_value=bounds
  _terminal_bound_resources=resources
  for resource:Resource in _terminal_bound_resources:
   resource.changed.connect(_clear_terminal_bound)
 return bounds

func stop()->Node3D:
 if not active:return null
 _disconnect_terminal_resources()
 active=false
 if Squad.struck.is_connected(on_struck):Squad.struck.disconnect(on_struck)
 if is_instance_valid(person):
  if is_instance_valid(holder):
   holder.hide()
   if is_instance_valid(model) and model.get_parent()==holder:holder.remove_child(model)
   holder.get_parent().remove_child(holder);holder.queue_free()
  if is_instance_valid(player):player.callback_mode_process=old_player_callback
  person.figure.scale=old_scale
  person.life=old_life if is_instance_valid(old_life) else null
  if is_instance_valid(person.life):person.life.active=old_life_active
  for child in old_children:
   if is_instance_valid(child):child.visible=old_children[child]
  for child in old_flash_children:
   if is_instance_valid(child):child.visible=old_flash_children[child]
  person.clip=""
 old_children.clear();old_flash_children.clear()
 var detached:=model
 model=null;holder=null;player=null
 return detached

func _exit_tree()->void:
 _disconnect_terminal_resources()
 if Squad.struck.is_connected(on_struck):Squad.struck.disconnect(on_struck)
 active=false

func mesh_bounds(model:Node3D,parent:Node3D)->Dictionary:
 var lo:=Vector3.INF;var hi:=-Vector3.INF;var verts:=0;var tris:=0
 for m:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  var sk:=m.get_node_or_null(m.skeleton) as Skeleton3D
  if not sk or not m.skin or not m.mesh is ArrayMesh:return {}
  sk.force_update_all_bone_transforms()
  var mats:Array[Transform3D]=[]
  for i in m.skin.get_bind_count():
   var b:=m.skin.get_bind_bone(i)
   if m.skin.get_bind_name(i)!=&"":b=sk.find_bone(m.skin.get_bind_name(i))
   if b<0:return {}
   mats.append(parent.global_transform.affine_inverse()*sk.global_transform*sk.get_bone_global_pose(b)*m.skin.get_bind_pose(i))
  for surface in m.mesh.get_surface_count():
   var a:Array=m.mesh.surface_get_arrays(surface);var rows:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS];var bones:PackedInt32Array=a[Mesh.ARRAY_BONES];var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
   if m.mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES or rows.is_empty():return {}
   var stride:=int(weights.size()/float(rows.size()))
   if stride not in [4,8] or bones.size()!=weights.size():return {}
   verts+=rows.size();tris+=int((idx.size() if not idx.is_empty() else rows.size())/3)
   for i in rows.size():
    var at:=Vector3.ZERO;var sum:=0.
    for k in stride:
     var w:=weights[i*stride+k]
     if w<=0.:continue
     var b:=bones[i*stride+k]
     if b<0 or b>=mats.size():return {}
     at+=(mats[b]*rows[i])*w;sum+=w
    if not at.is_finite() or absf(sum-1.)>.002:return {}
    lo=lo.min(at);hi=hi.max(at)
 return {"lo":lo,"hi":hi,"verts":verts,"tris":tris}
func pose(ap:AnimationPlayer,clip:String,t:float)->void:
 if ap.current_animation!=clip:ap.play(clip)
 ap.seek(t,true);ap.advance(0.)
