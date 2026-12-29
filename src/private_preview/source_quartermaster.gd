extends Node
# Existing static Quartermaster appearance only. Reuses already bundled and
# verified original owner-private Vault Dweller GLB. No new model/role/rig.
const PATH="res://owner_preview/approved.bin"
const SHA="0d4a94017f9f4e534f2c494e1ee653c125086424e36587060227ae2d41f8482b"
const SIZE=10078364
const SCALE=.505962140832964*.85
const OFFSET=Vector3(.0257878284901381,.00688665965572,-.105074860155582)*.85
const IDLE="Idle_01"
var game:Node
var source:Node3D
var holder:Node3D
var ap:AnimationPlayer
var clock:=0.
var saved_visibility:Array=[]
var active:=false
var old_eyes:Variant
var had_eyes:=false
var body:StaticBody3D

static func enabled()->bool:
 return (OS.has_feature("owner_preview") or (DisplayServer.get_name()=="headless" and OS.get_environment("LONESTAR_PRIVATE_QUARTERMASTER")=="1")) and FileAccess.file_exists(PATH)
func _ready()->void:
 name="PrivateQuartermasterSource"
 mount.call_deferred()
func hold(why:String)->void:
 if is_instance_valid(holder):holder.free()
 holder=null;source=null;ap=null
 print("PRIVATE_QUARTERMASTER_HOLD ",why)
func mount()->void:
 if not enabled():return
 game=get_parent().get_node_or_null("Game")
 if not game:return
 body=get_parent().get_node_or_null("Ticket")
 if not body or body.position.distance_to(Vector3(-8,.75,-17))>.0002 or body.get_meta("person","")!="ticket":hold("exact existing compatibility body");return
 var figure:Node3D=body.get_node_or_null("VisualRoot")
 var col:CollisionShape3D=body.get_node_or_null("Collider")
 if not figure or not col or col.disabled or not col.shape is CapsuleShape3D or absf(col.shape.height-1.5)>.0002 or absf(col.shape.radius-.45)>.0002:hold("original collision and figure");return
 var file:=FileAccess.open(PATH,FileAccess.READ)
 if not file or file.get_length()!=SIZE or FileAccess.get_sha256(PATH)!=SHA:hold("exact private source bytes");return
 file.close()
 var doc:=GLTFDocument.new();var state:=GLTFState.new()
 if doc.append_from_buffer(FileAccess.get_file_as_bytes(PATH),"",state,64)!=OK:hold("native exact source import");return
 source=doc.generate_scene(state,120.,false,false)
 if not source:hold("source scene");return
 var checker=preload("res://story/person_authored_manifest.gd").new()
 if not checker.source_geometry(source,{"bones":103,"meshes":3,"vertices":5153,"triangles":8043}):source.free();source=null;hold("exact source geometry");return
 var players:=source.find_children("*","AnimationPlayer",true,false)
 if players.size()!=1:source.free();source=null;hold("original animation player");return
 ap=players[0]
 if not ap.has_animation(IDLE) or absf(ap.get_animation(IDLE).length-2.916666746)>.001:source.free();source=null;ap=null;hold("actual authored idle clip");return
 var original_children:=figure.get_children()
 holder=Node3D.new();holder.name="PrivateQuartermasterAuthoredSource";holder.visible=false
 figure.add_child(holder);holder.position=OFFSET;holder.scale=Vector3.ONE*SCALE;holder.add_child(source)
 var measurement=preload("res://story/person_authored_presentation.gd").new()
 ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 var low:=Vector3(INF,INF,INF);var high:=-low;var count:=0
 var maximum_radius:=0.
 for i in 71:
  measurement.pose(ap,IDLE,ap.get_animation(IDLE).length*float(i)/70.)
  var bound:Dictionary=measurement.mesh_bounds(source,figure)
  if bound.is_empty() or int(bound.verts)!=5153 or int(bound.tris)!=8043:
   measurement.free();hold("actual original weighted rows");return
  var a:Vector3=bound.lo;var b:Vector3=bound.hi
  low=low.min(a);high=high.max(b)
  var radial:=Vector2(maxf(absf(a.x),absf(b.x)),maxf(absf(a.z),absf(b.z))).length()
  maximum_radius=maxf(maximum_radius,radial)
  if a.y<-.02 or b.y>1.5 or radial>.45:
   measurement.free();hold("actual weighted Idle envelope "+str([a,b,radial]));return
  count+=1
 measurement.pose(ap,IDLE,0.)
 measurement.free()
 # Existing source geometry and interaction body preserved; no second actor.
 var original_shape_id:=col.shape.get_instance_id();var original_transform:=col.transform
 for ch in original_children:
  if ch is Node3D:saved_visibility.append([ch,ch.visible]);ch.hide()
 var fallback:Node3D=body.get_node_or_null("Mesh")
 if fallback:saved_visibility.append([fallback,fallback.visible]);fallback.hide()
 had_eyes=body.has_meta("eyes");old_eyes=body.get_meta("eyes",1.42)
 # Keep existing portrait target, corrected only to measured head range if needed
 # after separate native visual review; no camera change here.
 holder.show()
 active=true
 print("PRIVATE_QUARTERMASTER_SOURCE_PASS ",JSON.stringify({"source_sha":SHA,"original_idle":IDLE,"sampled_poses":count,"actual_weighted_rows":count*5153,"actual_bounds_lo":str(low),"actual_bounds_hi":str(high),"maximum_aabb_corner_radius":maximum_radius,"scale":SCALE,"original_collider_same":col.shape.get_instance_id()==original_shape_id and col.transform==original_transform,"quartermaster_body_id":body.get_instance_id(),"scope":"existing owner-approved Vault source appearance; original idle repeated, no new character asset or authored talking motion"}))
func _process(dt:float)->void:
 if not active or not is_instance_valid(ap):return
 clock=preload("res://story/authored_repeat.gd").clock(clock+dt,ap.get_animation(IDLE).length)
 preload("res://story/authored_repeat.gd").pose(ap,IDLE,clock)
func detach()->void:
 active=false
 for pair in saved_visibility:
  if is_instance_valid(pair[0]):pair[0].visible=pair[1]
 saved_visibility.clear()
 if is_instance_valid(holder):holder.free()
 holder=null;source=null;ap=null
