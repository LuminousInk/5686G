extends SceneTree
# Spatial interaction witness only: test setup relocates to the real authored Eden sector;
# ordinary ray / E / dialogue response keys exercise actual gameplay once near Scarlet.
func _initialize()->void:run.call_deferred()
func check(ok:bool, text:String)->bool:
 print("SCARLET_INTERACTION ", "PASS " if ok else "HOLD ",text)
 return ok
func press(code:Key)->void:
 var event:=InputEventKey.new()
 event.keycode=code;event.physical_keycode=code;event.pressed=true
 root.push_input(event)
 await process_frame
 var up:=InputEventKey.new()
 up.keycode=code;up.physical_keycode=code;up.pressed=false
 root.push_input(up)
 await process_frame
func wait_line(game,needle:String)->bool:
 for i in 90:
  if game.conversation.active and needle in game.modal:return true
  await process_frame
 return false
func face(game,point:Vector3)->void:
 var d:Vector3=point-game.player.camera.global_position
 game.player.rotation.y=atan2(-d.x,-d.z)
 game.player.camera.rotation.x=atan2(d.y,Vector2(d.x,d.z).length())
func run()->void:
 var world_root=load("res://main.tscn").instantiate()
 root.add_child(world_root)
 for i in 20:await physics_frame
 var game=world_root.get_node("Game")
 # Headless main.tscn intentionally omits input when Front.wanted() is false.
 # Attach the exact normal PlayerInput instance, as runtime_loader does for a real window.
 var controls=preload("res://gameplay/player_input.gd")
 var input_nodes:=0
 for child in game.player.get_children():
  if child.get_script()==controls:input_nodes+=1
 if input_nodes==0:
  game.player.add_child(controls.new())
  input_nodes=1
 if not check(input_nodes==1,"one real gameplay input listener in headless main scene"):quit(2);return
 var stream=game.corridor.sectors
 var arrival:Vector3=stream.location("eden",[10,0,-28])
 game.player.position=arrival+Vector3.UP*.65
 game.player.velocity=Vector3.ZERO
 game.corridor.refresh(game.player.position)
 for i in 5000:
  if stream.failed:break
  if stream.loaded.has("eden") and not stream.building.has("eden") and not stream.busy():break
  await process_frame
 if not check(stream.loaded.has("eden") and not stream.failed and not stream.building.has("eden"),"real authored Eden sector streamed"):quit(2);return
 var sector=stream.loaded.eden
 var scarlet=sector.get_node_or_null("scarlet_16")
 if not check(is_instance_valid(scarlet) and scarlet.get_meta("instance_id","")=="eden_scarlet_16" and scarlet.get_meta("asset_tag","")=="npc.scarlet","real original Eden Scarlet body, no substitute"):quit(2);return
 if not check(scarlet.get_meta("ls_tag","")=="LS-C7D93B1BA2" and scarlet.get_meta("resolved_path","")=="" and scarlet.get_meta("placeholder_pending",false),"canonical source-only Scarlet role retains labeled collision fallback; no raw visual mounted"):quit(2);return
 var imported = preload("res://private_preview/scarlet_r024_import.gd")
 if not check(not imported.requested() and not game.corridor.resolver.scarlet_r024_ready,"default public source does not request the owner-only static visual"):quit(2);return
 var duplicate:Dictionary={}
 for item:Dictionary in game.data("zones/eden").objects:
  if item.get("instance_id","")=="eden_scarlet_16":duplicate=item.duplicate(true);break
 if not check(not duplicate.is_empty(),"ordinary authored role available for lookup isolation"):quit(2);return
 duplicate.instance_id="not_eden_scarlet_16"
 if not check(game.corridor.resolver.lookup(duplicate).is_empty(),"exact imported role cannot resolve as a different actor"):quit(2);return
 var shapes:Array[Node]=scarlet.find_children("*","CollisionShape3D",true,false)
 if not check(shapes.size()==1 and not shapes[0].disabled and shapes[0].shape is BoxShape3D,"original enabled collision retained"):quit(2);return
 var col:CollisionShape3D=shapes[0]
 var original:Vector3=col.shape.size
 var transform_before:Transform3D=col.global_transform
 var target:Vector3=col.global_position
 var capsule:=CapsuleShape3D.new()
 capsule.radius=.32;capsule.height=1.8
 var space=game.get_world_3d().direct_space_state
 var found:=false
 # Exactly eight bounded actual support/ray candidates; never teleport through a wall.
 for i in 8:
  var angle:float=i*TAU/8.
  var guess:=target+Vector3(cos(angle),0,sin(angle))*2.25
  var ray:=PhysicsRayQueryParameters3D.create(guess+Vector3.UP*3.,guess-Vector3.UP*4.,1,[game.player.get_rid(),scarlet.get_rid()])
  var ground:Dictionary=space.intersect_ray(ray)
  if ground.is_empty() or ground.normal.y<.85:continue
  var at:Vector3=ground.position+Vector3.UP*.035
  var area:=PhysicsShapeQueryParameters3D.new()
  area.shape=capsule
  area.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*.9)
  area.collision_mask=1
  area.exclude=[game.player.get_rid()]
  if not space.intersect_shape(area).is_empty():continue
  var eye:Vector3=at+Vector3.UP*1.65
  if game.ray(eye,target,[game.player.get_rid()]).get("collider")!=scarlet:continue
  game.player.position=at
  game.player.velocity=Vector3.ZERO
  for f in 8:await physics_frame
  face(game,target);await physics_frame
  if game.aim(3.5)==scarlet and game.focus()=="Talk to Scarlet":
   found=true
   print("SCARLET_NATIVE_APPROACH ",game.player.global_position," target ",target)
   break
 if not check(found,"actual clear ground/capsule and ordinary focus ray"):quit(2);return
 var story_before:Dictionary=game.story.snapshot()
 var stock_before:Dictionary=game.bag.stock.duplicate(true)
 var xp_before:int=game.progress.xp
 await press(KEY_E)
 var opened:bool=await wait_line(game,"I'm Scarlet.")
 print("SCARLET_AFTER_INPUT active=",game.conversation.active," who=",game.conversation.who," modal=",game.modal," focus=",game.focus()," paused=",paused)
 if not check(opened and game.conversation.speaker==scarlet and game.conversation.who=="scarlet","ordinary E opens actual Scarlet book on exact streamed body"):quit(2);return
 for f in 90:
  if "What happened to this valley?" in game.modal:break
  await process_frame
 if "What happened to this valley?" not in game.modal:
  await press(KEY_1)
  if not await wait_line(game,"What happened to this valley?"):quit(2);return
 await press(KEY_1)
 if not check(await wait_line(game,"Vault 25's G.E.C.K."),"ordinary first choice reads actual Eden lore"):quit(2);return
 await press(KEY_ESCAPE)
 for i in 30:await process_frame
 if not check(not game.conversation.active and game.modal.is_empty(),"normal close releases conversation"):quit(2);return
 if not check(game.story.snapshot()==story_before and game.bag.stock==stock_before and game.progress.xp==xp_before,"greeting creates no invented quest, flag, reward, or resource change"):quit(2);return
 if not check(col.shape.size==original and col.global_transform==transform_before and scarlet.get_meta("asset_tag","")=="npc.scarlet","original collider size and transform survive conversation"):quit(2);return
 print("SCARLET_STREAMED_DIALOGUE_PASS (local approach; no full corridor traversal claim)")
 quit(0)
