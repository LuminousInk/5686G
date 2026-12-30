extends RefCounted

# Explicit private provisional visual only; original source scenes remain intact.
const NAMES := ["Bip01 Pelvis", "Bip01 Spine", "Bip01 Spine1", "Bip01 Spine2", "Bip01 Neck", "Bip01 Head", "Bip01 REye", "Bip01 LEye", "Bip01 MJaw", "Bip01 MBottomLip", "Bip01 MTongue", "Bip01 LMouthBottom", "Bip01 RMouthBottom", "Bip01 RMasseter", "Bip01 LMasseter", "Bip01 MUpperLip", "Bip01 RCaninus", "Bip01 LCaninus", "Bip01 REyeBlinkBottom", "Bip01 LEyeBlinkBottom", "Bip01 RUpperlip", "Bip01 LUpperlip", "Bip01 RMouthCorner", "Bip01 LMouthCorner", "Bip01 RCheek", "Bip01 LCheek", "Bip01 REyeBlinkTop", "Bip01 LEyeBlinkTop", "Bip01 RInnerEyebrow", "Bip01 LInnerEyebrow", "Bip01 MMiddleEyebrow", "Bip01 ROuterEyebrow", "Bip01 LOuterEyebrow", "Bip01 MNose", "Bip01 L Clavicle", "Bip01 L UpperArm", "Bip01 L Forearm", "Bip01 L Hand", "Bip01 L Finger0", "Bip01 L Finger01", "Bip01 L Finger02", "Bip01 L Finger1", "Bip01 L Finger11", "Bip01 L Finger12", "Bip01 L Finger2", "Bip01 L Finger21", "Bip01 L Finger22", "Bip01 L Finger3", "Bip01 L Finger31", "Bip01 L Finger32", "Bip01 L Finger4", "Bip01 L Finger41", "Bip01 L Finger42", "Bip01 R Clavicle", "Bip01 R UpperArm", "Bip01 R Forearm", "Bip01 R Hand", "Bip01 R Finger0", "Bip01 R Finger01", "Bip01 R Finger02", "Bip01 R Finger1", "Bip01 R Finger11", "Bip01 R Finger12", "Bip01 R Finger2", "Bip01 R Finger21", "Bip01 R Finger22", "Bip01 R Finger3", "Bip01 R Finger31", "Bip01 R Finger32", "Bip01 R Finger4", "Bip01 R Finger41", "Bip01 R Finger42", "Bip01 L Thigh", "Bip01 L Calf", "Bip01 L Foot", "Bip01 L Toe0", "Bip01 R Thigh", "Bip01 R Calf", "Bip01 R Foot", "Bip01 R Toe0"]
const SOURCE := {"res://archive/people/shaw.glb":{"sha":"1dfbfb973b7383a4f38c7fce6364329152d846fd596c4a47e82eece1c81b4114","triangles":6722,"rows":4043,"surfaces":2,"source_clips":["Bip01 Footsteps|Take 001|BaseLayer","Bip01|Take 001|BaseLayer"],"library":"res://owner_preview/named_civilian_idle/shaw.res","library_sha":"a682995dce4122dbcfa829e5073abbc554838bef518fb3edf4c130b528ce1d66","clip":"idle_breathe","tracks":12,"keys":301,"length":10,"provisional":true,"talk":{"library":"res://owner_preview/named_civilian_idle/shaw-talk.res","library_sha":"b9800c0ec0c6164c9eb4839375d971572b26bc633a90f2d8a8e8f845c0a8ef81","clip":"talk_gesture","tracks":12,"keys":2135,"length":35.5666656494141,"finite":true}},"res://archive/people/vance.glb":{"sha":"80856f1236405d480813d854a289a3460f9ea9f1faab499a57cf08a9f696af9e","triangles":8640,"rows":5800,"surfaces":4,"source_clips":["Bip01 Footsteps|Take 001|BaseLayer","Bip01|Take 001|BaseLayer"],"library":"res://owner_preview/named_civilian_idle/vance.res","library_sha":"371e3ed742f24da51be414bb12d72a7dcbceb4fe37b98be73cc917f1f4f82f52","clip":"source_idle_preview","tracks":8,"keys":81,"length":2.66666674613953,"provisional":true,"talk":{"library":"res://owner_preview/named_civilian_idle/vance-talk.res","library_sha":"09d921a66d017c94541b1cbd221ed739de3b11eaebf4b95398c00343ffb3ed92","clip":"source_talk_preview","tracks":8,"keys":821,"length":27.3333339691162}},"res://archive/people/reyes.glb":{"sha":"f2a127fa0588f672f2143fac4c482445afdd92dcfad80d2b82544f3277cc25c3","triangles":8580,"rows":5433,"surfaces":3,"source_clips":["Bip01 Footsteps|Take 001|BaseLayer","Bip01|Take 001|BaseLayer"],"library":"res://owner_preview/named_civilian_idle/reyes.res","library_sha":"a8fbe47546aea0c248b7b8a66ca1ed4a3e54382fa639713936b51809bb2d6680","clip":"source_idle_preview","tracks":8,"keys":81,"length":2.66666674613953,"provisional":true,"talk":{"library":"res://owner_preview/named_civilian_idle/reyes-talk.res","library_sha":"a43ad2604fb4c8ad73c12abe2a60ddf99ebe835eea296be6f7ccc597be0bf6bb","clip":"source_talk_preview","tracks":8,"keys":821,"length":27.3333339691162}},"res://archive/people/town_c.glb":{"sha":"a96d586cbd1c2249f39f52f571845b354b5a2f0c458911c053044741758f56a2","triangles":8724,"rows":5724,"surfaces":3,"source_clips":["Bip01 Footsteps|Take 001|BaseLayer","Bip01|Take 001|BaseLayer"],"library":"res://owner_preview/named_civilian_idle/town_c.res","library_sha":"702d10874bc63bc6e4737d223844fd2a771450c49cb54df0e8592e47969196cf","clip":"source_idle_preview","tracks":8,"keys":81,"length":2.66666674613953,"provisional":true,"talk":{"library":"res://owner_preview/named_civilian_idle/town_c-talk.res","library_sha":"1d5d7fea040c5df5ceddde16b44dd090215666c68be9a1f668c425d1f6185afa","clip":"source_talk_preview","tracks":8,"keys":821,"length":27.3333339691162}},"res://archive/people/town_g.glb":{"sha":"3467ee0eb6c2b76bab2dc8db305eedfecff6d7ce2b474e38e6eb79ed1f9c3485","triangles":8152,"rows":5044,"surfaces":3,"source_clips":["Bip01 Footsteps|Take 001|BaseLayer","Bip01|Take 001|BaseLayer"],"provisional":true,"library":"res://owner_preview/named_civilian_idle/town_g.res","library_sha":"60ddc26c154ae9eb1e11980d60e3cff527f36e3f162ee894d4e66c64c2d6ed07","clip":"idle_breathe","tracks":8,"keys":601,"length":10,"talk":{"library":"res://owner_preview/named_civilian_idle/town_g-talk.res","library_sha":"0d6f2579be136620415c2b2682094173c7e557a20db502858ce3b2af339c9b42","clip":"talk_gesture","tracks":8,"keys":2135,"length":35.5666656494141,"finite":true}},"res://archive/people/dealer.glb":{"sha":"747c09de65a47d007a24542e72d8c267333e9a4eb04e16da296087ff78fdb6a8","triangles":7326,"rows":4412,"surfaces":2,"source_clips":["Bip01 Footsteps|Take 001|BaseLayer","Bip01|Take 001|BaseLayer"],"library":"res://owner_preview/named_civilian_idle/dealer.res","library_sha":"5f34fc37eb2a9b7431cff6f23cef46cb071620527b9c66dd4993b4856351d330","clip":"idle_breathe","tracks":8,"keys":601,"length":10,"provisional":true,"talk":{"library":"res://owner_preview/named_civilian_idle/dealer-talk.res","library_sha":"0d152d10bacbd69516bc5632738ba3c8c973539dda3356194e40335e6f9ba26c","clip":"talk_gesture","tracks":8,"keys":2135,"length":35.5666656494141,"finite":true}}}

# Actual female R004 source motion only; raw weighted floor accepted, projected
# stance residual remains provisional. The original nonloop library is immutable.
const WALK := {
 "res://archive/people/vance.glb":["res://owner_preview/named_civilian_idle/vance-walk.res","d8f1756e3e797e3fc69dcd7255cf63db16d8bc20740d71bddfc3cf1a671e6778"],
 "res://archive/people/reyes.glb":["res://owner_preview/named_civilian_idle/reyes-walk.res","82c05fe4ee53e260beaf71fff9576ef1a2bb111f516ea319d19569ff41e9afeb"],
 "res://archive/people/town_c.glb":["res://owner_preview/named_civilian_idle/town_c-walk.res","ce96fbf4004602b7ce73ae84ddc46548b24a74293ba95f38cfea5810ed746e95"]
}
const WALK_LOWER := ["Bip01 Pelvis","Bip01 L Thigh","Bip01 L Calf","Bip01 L Foot","Bip01 L Toe0","Bip01 R Thigh","Bip01 R Calf","Bip01 R Foot","Bip01 R Toe0"]
const WALK_ARMS := ["Bip01 L Clavicle","Bip01 L UpperArm","Bip01 L Forearm","Bip01 L Hand","Bip01 R Clavicle","Bip01 R UpperArm","Bip01 R Forearm","Bip01 R Hand"]
const WALK_RATE := .965578103531982

static func enabled()->bool:
 return ProjectSettings.get_setting("application/config/owner_private_original_legacy_civilians",false)==true

static func inspect(model:Node3D,row:Dictionary)->Dictionary:
 var skels:=model.find_children("*","Skeleton3D",true,false)
 var meshes:=model.find_children("*","MeshInstance3D",true,false)
 var players:=model.find_children("*","AnimationPlayer",true,false)
 if skels.size()!=1 or meshes.size()!=1 or players.size()!=1:return {}
 var sk:=skels[0] as Skeleton3D;var mesh:=meshes[0] as MeshInstance3D;var ap:=players[0] as AnimationPlayer
 if sk.get_bone_count()!=80 or not mesh.skin or mesh.skin.get_bind_count()!=80 or mesh.get_node_or_null(mesh.skeleton)!=sk or not mesh.mesh:return {}
 var seen:Dictionary={}
 for name_of in NAMES:
  if sk.find_bone(name_of)<0:return {}
 for i in mesh.skin.get_bind_count():
  var bone:=mesh.skin.get_bind_bone(i)
  if mesh.skin.get_bind_name(i)!=&"":bone=sk.find_bone(mesh.skin.get_bind_name(i))
  if bone<0 or bone>=80 or seen.has(bone):return {}
  seen[bone]=true
 if mesh.mesh.get_surface_count()!=int(row.surfaces):return {}
 var verts:=0;var tris:=0
 for i in mesh.mesh.get_surface_count():
  if mesh.mesh.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES or not mesh.get_active_material(i):return {}
  var a:Array=mesh.mesh.surface_get_arrays(i);var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
  verts+=v.size();tris+=int((idx.size() if not idx.is_empty() else v.size())/3.)
 if verts!=int(row.rows) or tris!=int(row.triangles) or ap.is_playing() or ap.has_animation("idle"):return {}
 for label in row.source_clips:
  if not ap.has_animation(label):return {}
 return {"sk":sk,"mesh":mesh,"ap":ap}

static func source_clip(model:Node3D,sk:Skeleton3D,ap:AnimationPlayer,row:Dictionary)->Animation:
 if not ResourceLoader.exists(row.library,"AnimationLibrary") or FileAccess.get_sha256(row.library)!=row.library_sha:return null
 var lib:=load(row.library) as AnimationLibrary
 if not lib or lib.get_animation_list().size()!=1 or not lib.has_animation(row.clip):return null
 var source:=lib.get_animation(row.clip)
 if source.loop_mode!=Animation.LOOP_NONE or absf(source.length-float(row.length))>1e-5 or source.get_track_count()!=int(row.tracks):return null
 var ap_root:=ap.get_node_or_null(ap.root_node)
 if not ap_root or not (ap_root==model or model.is_ancestor_of(ap_root)):return null
 var seen:Dictionary={}
 var result:=source.duplicate(true) as Animation
 for t in source.get_track_count():
  var track:=source.track_get_path(t)
  var bone:=String(track.get_subname(0)) if track.get_subname_count()==1 else ""
  if source.track_get_type(t)!=Animation.TYPE_ROTATION_3D or track.get_subname_count()!=1 or model.get_node_or_null(NodePath(track.get_concatenated_names()))!=sk or sk.find_bone(bone)<0 or seen.has(bone) or source.track_get_key_count(t)!=int(row.keys):return null
  seen[bone]=true
  result.track_set_path(t,NodePath(str(ap_root.get_path_to(sk))+":"+bone))
 # Original nonloop source library remains immutable. The measured endpoint matches,
 # so this distinct, per-instance runtime copy can repeat in the existing idle route.
 result.loop_mode=Animation.LOOP_NONE if row.get("finite",false) else Animation.LOOP_LINEAR
 return result

static func source_walk(model:Node3D,sk:Skeleton3D,ap:AnimationPlayer,row:Array)->Animation:
 if not ResourceLoader.exists(row[0],"AnimationLibrary") or FileAccess.get_sha256(row[0])!=row[1]:return null
 var lib:=load(row[0]) as AnimationLibrary
 if not lib or lib.get_animation_list().size()!=1 or not lib.has_animation("source_walk_preview"):return null
 var source:=lib.get_animation("source_walk_preview")
 var expected_length:float=PackedFloat32Array([1.23333334922791])[0]
 if source.length!=expected_length or source.loop_mode!=Animation.LOOP_NONE or source.get_track_count()!=18:return null
 var ap_root:=ap.get_node_or_null(ap.root_node)
 if not ap_root or not (ap_root==model or model.is_ancestor_of(ap_root)):return null
 var expected:Array=WALK_LOWER+WALK_ARMS
 var seen:Dictionary={};var pelvis_pos:=false
 var result:=source.duplicate(true) as Animation
 for i in source.get_track_count():
  var track:=source.track_get_path(i)
  if track.get_subname_count()!=1 or model.get_node_or_null(NodePath(track.get_concatenated_names()))!=sk or source.track_get_key_count(i)!=38:return null
  var bone:=String(track.get_subname(0))
  if sk.find_bone(bone)<0:return null
  match source.track_get_type(i):
   Animation.TYPE_ROTATION_3D:
    if bone not in expected or seen.has(bone):return null
    seen[bone]=true
   Animation.TYPE_POSITION_3D:
    if pelvis_pos or bone!="Bip01 Pelvis":return null
    pelvis_pos=true
   _:return null
  result.track_set_path(i,NodePath(str(ap_root.get_path_to(sk))+":"+bone))
 if seen.size()!=17 or not pelvis_pos:return null
 # Actual native R004 endpoint weighted seam below 50 micrometres; only
 # this per-instance copy repeats. Its original source resource stays nonloop.
 result.loop_mode=Animation.LOOP_LINEAR
 return result

static func add_original_lower_rest(a:Animation,ap:AnimationPlayer,sk:Skeleton3D)->void:
 # Exact source initial pose, NOT synthesized idle locomotion. Explicit
 # complementary channels guarantee native crossfade to rest after walking.
 var prefix:=str(ap.get_node_or_null(ap.root_node).get_path_to(sk))+":"
 for bone in WALK_LOWER:
  var i:=sk.find_bone(bone)
  var q:=sk.get_bone_pose_rotation(i)
  var t:=a.add_track(Animation.TYPE_ROTATION_3D);a.track_set_path(t,NodePath(prefix+bone))
  a.rotation_track_insert_key(t,0.,q);a.rotation_track_insert_key(t,a.length,q)
 var p:=sk.get_bone_pose_position(sk.find_bone("Bip01 Pelvis"))
 var t:=a.add_track(Animation.TYPE_POSITION_3D);a.track_set_path(t,NodePath(prefix+"Bip01 Pelvis"))
 a.position_track_insert_key(t,0.,p);a.position_track_insert_key(t,a.length,p)

static func mount(model:Node3D,path:String)->void:
 var selected: bool = (path=="res://archive/people/reyes.glb" and enabled()) or (path=="res://archive/people/vance.glb" and ProjectSettings.get_setting("application/config/owner_private_original_legacy_vance",false)==true)
 if not selected or not SOURCE.has(path):return
 var row:Dictionary=SOURCE[path]
 if FileAccess.file_exists(path):
  if FileAccess.get_sha256(path)!=row.sha:return
 elif not OS.has_feature("owner_opening_preview"):return
 # Exported import resources must pass exact structure; source SHA is verified at package staging.
 var found:=inspect(model,row)
 if found.is_empty():return
 var sk:Skeleton3D=found.sk;var ap:AnimationPlayer=found.ap
 if row.has("library"):
  var idle:=source_clip(model,sk,ap,row)
  if not idle:return
  var talk:Animation=null
  if row.has("talk") and not ap.has_animation("talk") and not ap.has_animation("talk-loop"):
   talk=source_clip(model,sk,ap,row.talk)
  var walk:Animation=null
  if WALK.has(path) and not ap.has_animation("walk") and not ap.has_animation("walk-loop"):
   walk=source_walk(model,sk,ap,WALK[path])
   # Idle/talk exact role animations originally have eight arms only.
   # Add complementary lower source-rest channels just to runtime copies.
   if walk and idle.get_track_count()==8 and (not talk or talk.get_track_count()==8):
    add_original_lower_rest(idle,ap,sk)
    if talk:add_original_lower_rest(talk,ap,sk)
   else:walk=null
  var merged:=AnimationLibrary.new()
  if ap.has_animation_library(""):
   var prior:=ap.get_animation_library("")
   for label in prior.get_animation_list():merged.add_animation(label,prior.get_animation(label))
   ap.remove_animation_library("")
  merged.add_animation("idle",idle)
  if talk:
   merged.add_animation("talk",talk)
   ap.set_meta("private_civilian_talk",path)
   if row.talk.get("finite",false):ap.set_meta("private_civilian_finite_talk",path)
   print("CIVILIAN_SOURCE_TALK_MOUNT path=",path," tracks=",talk.get_track_count()," length=",talk.length)
  if walk:
   merged.add_animation("walk",walk)
   ap.set_meta("private_civilian_walk",path)
   ap.set_meta("private_civilian_walk_rate",WALK_RATE)
   print("CIVILIAN_SOURCE_WALK_MOUNT path=",path," tracks=",walk.get_track_count()," length=",walk.length," rate=",WALK_RATE)
  ap.add_animation_library("",merged)
  ap.set_meta("private_civilian_idle",path)
  model.set_meta("private_civilian_preview", "provisional_idle")
  print("CIVILIAN_SOURCE_IDLE_MOUNT path=",path," tracks=",idle.get_track_count()," length=",idle.length," original_loop=",Animation.LOOP_NONE)
 elif row.has("pose"):
  for name_of in row.pose:
   if sk.find_bone(name_of)<0 or row.pose[name_of].size()!=4:return
  for name_of in row.pose:
   var q:Array=row.pose[name_of]
   sk.set_bone_pose_rotation(sk.find_bone(name_of),Quaternion(q[0],q[1],q[2],q[3]))
  sk.force_update_all_bone_transforms()
  model.set_meta("private_civilian_preview","provisional_static")
  print("CIVILIAN_SOURCE_STATIC_MOUNT path=",path," blend=",row.blend)

static func dealer_line(body:Node3D,speaking:String)->void:
 if not is_instance_valid(body) or not body.has_meta("person") or body.get_meta("person")!="dealer":return
 var figure:=body.get_node_or_null("VisualRoot")
 if not figure:return
 var players:=figure.find_children("*","AnimationPlayer",true,false)
 if players.size()!=1:return
 var ap:=players[0] as AnimationPlayer
 if ap.get_meta("private_civilian_finite_talk","")!="res://archive/people/dealer.glb" or not ap.has_animation("talk") or not ap.has_animation("idle"):return
 if speaking.strip_edges().to_lower()=="dealer":
  if ap.current_animation!="talk" or not ap.is_playing():ap.play("talk",.3)
 elif ap.current_animation!="idle" or not ap.is_playing():
  ap.play("idle",.3)
