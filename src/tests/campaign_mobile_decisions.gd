extends SceneTree
func _initialize()->void:run.call_deferred()
var arrival:=Vector3.ZERO
func require(ok:bool,message:String)->bool:
 print("OPENING_", "PASS " if ok else "HOLD ",message)
 return ok
func run()->void:
 if change_scene_to_file("res://beta/start.tscn")!=OK:quit(2);return
 await scene_changed
 var beta=current_scene
 await process_frame
 if not beta.has_method("launch"):print("OPENING_HOLD no actual beta launch method");quit(2);return
 # Actual title-menu keyboard action, not a direct launch call.
 if not require(beta.menu.opened and beta.menu.selected==0 and beta.menu.display_stop(0)[1]=="Start story","fresh canonical title offers the real campaign entry"):
  quit(2);return
 await keycode(KEY_ENTER)
 for i in range(18000):
  if is_instance_valid(beta.game) and beta.game.news.reading() and not beta.menu.loading:break
  await process_frame
 var game=beta.game
 if not require(is_instance_valid(game) and game.director.acting and game.news.reading() and game.news.pages.size()==4,"actual hosted fresh Brazos starts Director and real four-page opening"):
  quit(2);return
 if not require(paused and game.story.at("act1_timetable","wake") and game.story.order.is_empty(),"opening holds world, original wake state"):
  quit(2);return
 for n in range(4):
  for f in range(35):await process_frame
  if not require(not beta.menu.visible and game.front.thumbs.current()=="page" and game.front.thumbs.pads.is_empty(),"clean full-screen story with no unrelated controls"):
   quit(2);return
  if n in [0,2]:
   var e=InputEventScreenTouch.new();e.index=0;e.position=Vector2(200,300);e.pressed=true;root.push_input(e)
   await process_frame
   var up=InputEventScreenTouch.new();up.index=0;up.position=e.position;up.pressed=false;root.push_input(up)
  elif n==1:
   var e=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=Vector2(200,300);e.pressed=true;root.push_input(e)
   await process_frame
   var up=InputEventMouseButton.new();up.button_index=MOUSE_BUTTON_LEFT;up.position=e.position;up.pressed=false;root.push_input(up)
  else:
   var e=InputEventKey.new();e.keycode=KEY_ENTER;e.physical_keycode=KEY_ENTER;e.pressed=true;root.push_input(e)
   await process_frame
   var up=InputEventKey.new();up.keycode=KEY_ENTER;up.physical_keycode=KEY_ENTER;up.pressed=false;root.push_input(up)
  await process_frame
  if n<3 and not require(game.news.reading() and game.news.page==n+1,"actual touch/mouse/key advances page "+str(n+1)):
   quit(2);return
 if not require(not paused and not game.news.reading() and game.story.tracked=="act1_timetable","last input returns control and advertises actual main objective"):
  quit(2);return
 arrival=game.player.global_position
 for i in 12:await physics_frame
 # The first view should not be filled by a nearby boxcar.
 var arrival_eye:Vector3=game.player.camera.global_position
 var sight:Dictionary=game.ray(arrival_eye,arrival_eye-game.player.camera.global_basis.z*12.,[game.player.get_rid()])
 print("FIRST_VIEW_RAY ",sight.get("collider","clear")," player=",game.player.global_position," camera=",arrival_eye)
 if not require(sight.is_empty() or arrival_eye.distance_to(sight.position)>8.,"actual authored arrival camera has eight metres of open sightline"):
  quit(2);return
 # The leader can learn the controls at arrival; the actual gate approach starts the raid.
 var ready_hp:int=game.hp
 for i in 420:await physics_frame
 if not require(game.director.opening_armed and not game.yard.defense.active and game.hp==ready_hp and game.story.at("act1_timetable","wake"),"seven seconds at arrival does not trigger the first defense"):
  quit(2);return
 var gate:Vector3=game.story.locate("gate")
 if not require(await walk_toward(game,gate,9.0),"ordinary walking input reaches the actual front-gate objective"):
  quit(2);return
 for i in 120:
  await physics_frame
  if game.yard.defense.active:break
 if not require(game.yard.defense.active and game.director.label=="raid_prologue" and game.yard.defense.attackers.size()==3 and not game.director.opening_armed,"actual authored three-ghoul prologue starts once on approach; no synthetic payout"):
  quit(2);return
 if not require(not is_instance_valid(game.dummy),"fresh campaign retires the sandbox practice target"):
  quit(2);return
 var shots:=0
 var positive_hits:=0
 var initial_hp:int=game.hp
 # Exercise actual virtual-game input/health/ammo path, with deterministic camera steering only in this test.
 for i in 1500:
  if game.story.at("act1_timetable","meet") or game.hp<=0:break
  if game.delay==0:
   if game.rounds==0:
    var key=InputEventKey.new();key.keycode=KEY_R;key.physical_keycode=KEY_R;key.pressed=true;root.push_input(key)
    await physics_frame
   else:
    var chosen:CharacterBody3D=null
    var nearest:=INF
    var eye:Vector3=game.player.camera.global_position
    for body in game.yard.defense.attackers:
     if not is_instance_valid(body) or not game.targets.has(body):continue
     var center:Vector3=body.get_child(0).global_position if body.get_child_count()>0 else body.global_position+Vector3.UP
     if game.ray(eye,center,[game.player.get_rid()]).get("collider")!=body:continue
     var distance:=eye.distance_to(center)
     if distance<nearest:nearest=distance;chosen=body
    if is_instance_valid(chosen):
     var center:Vector3=chosen.get_child(0).global_position
     var delta:=center-eye
     game.player.rotation.y=atan2(-delta.x,-delta.z)
     game.player.camera.rotation.x=atan2(delta.y,Vector2(delta.x,delta.z).length())
     await physics_frame
     var before:int=game.rounds;var health:int=int(chosen.get_meta("hp",0)) if is_instance_valid(chosen) else 0
     var press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;root.push_input(press)
     await physics_frame
     var release=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;root.push_input(release)
     if game.rounds<before:shots+=before-game.rounds
     if not is_instance_valid(chosen) or int(chosen.get_meta("hp",health))<health:positive_hits+=1
  await physics_frame
 print("ACTUAL_VIRTUAL_COMBAT shots=",shots," successful_hits=",positive_hits," player_hp=",game.hp," initial_hp=",initial_hp," story=",game.story.quests["act1_timetable"].stage)
 if not require(shots>0 and positive_hits>0 and game.hp>0 and game.story.at("act1_timetable","meet"),"normal virtual firing and reload defeat real prologue, advance story without direct health or flags"):
  quit(2);return
 print("FIRST15_REAL_HOSTED_OPENING_AND_COMBAT_PASS")
 if not await mobile_perk_pilar_copy(game):quit(2);return
 if not await mobile_resize(game):quit(2);return
 if not await mobile_disk(game):quit(2);return
 if not await journey(game):
  quit(2);return
 print("FIRST15_ACTUAL_INTERACTION_ROUTE_PASS")
 if not await next_raid_and_lead(game):quit(2);return
 print("NEXT_RAID_AND_LEAD_PASS")
 # Use the game's actual close lifecycle, not a forced scene free during live raid.
 for i in 30:await physics_frame
 await beta.shutdown()

func keycode(key:Key)->void:
 var e=InputEventKey.new();e.keycode=key;e.physical_keycode=key;e.pressed=true;root.push_input(e)
 await process_frame
 var u=InputEventKey.new();u.keycode=key;u.physical_keycode=key;u.pressed=false;root.push_input(u)
 await process_frame

func face(game,point:Vector3)->void:
 var delta:Vector3=point-game.player.camera.global_position
 game.player.rotation.y=atan2(-delta.x,-delta.z)
 game.player.camera.rotation.x=atan2(delta.y,Vector2(delta.x,delta.z).length())

func walk_toward(game,goal:Vector3,stop:float)->bool:
 var start:Vector3=game.player.global_position
 var flat:=Vector2(start.x-goal.x,start.z-goal.z)
 if flat.length()<=stop:return true
 var unit:=flat.normalized()
 var target:=Vector3(goal.x+unit.x*stop,0,goal.z+unit.y*stop)
 var nav:RID=game.get_world_3d().navigation_map
 var route:=NavigationServer3D.map_get_path(nav,start,target,true,2)
 if route.size()<2:route=PackedVector3Array([start,target])
 print("FIRST15_ROUTE", " start=",start," target=",target," waypoints=",route.size())
 var press=InputEventKey.new();press.keycode=KEY_W;press.physical_keycode=KEY_W;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
 var ok:=true
 for i in range(1,route.size()):
  var q:Vector3=route[i]
  var reached:=false
  for tick in 400:
   var pos:Vector3=game.player.global_position
   var d:=Vector2(q.x-pos.x,q.z-pos.z)
   if d.length()<.6:reached=true;break
   game.player.rotation.y=atan2(-d.x,-d.y);game.player.camera.rotation.x=0
   await physics_frame
  if not reached:
   print("FIRST15_WALK_HOLD waypoint=",q," actual=",game.player.global_position);ok=false;break
 var up=InputEventKey.new();up.keycode=KEY_W;up.physical_keycode=KEY_W;up.pressed=false;Input.parse_input_event(up);Input.flush_buffered_events()
 for i in 4:await physics_frame
 var end:Vector3=game.player.global_position
 print("FIRST15_ROUTE_END ",end," distance walked net=",end.distance_to(start))
 return ok and Vector2(end.x-goal.x,end.z-goal.z).length()<stop+1.2

func choose_words(game,words:String)->bool:
 for j in 24:
  if not game.conversation.active:return false
  var options:Array=Array(game.modal.split("\n")).filter(func(line):return line.length()>5 and line[0].is_valid_int() and line.substr(1,4)=="    ")
  if not options.is_empty():
   for i in options.size():
    if words in options[i]:
     await keycode(KEY_1+i)
     return true
   print("FIRST15_DIALOGUE_HOLD missing choice ",words," options=",options);return false
  await keycode(KEY_1)
 return false

func finish_talk(game)->void:
 for i in 24:
  if not game.conversation.active:break
  var options:Array=Array(game.modal.split("\n")).filter(func(line):return line.length()>5 and line[0].is_valid_int() and line.substr(1,4)=="    ")
  if not options.is_empty():break
  await keycode(KEY_1)
 if game.modal:await keycode(KEY_ESCAPE)

func meet_ticket(game,choices:Array)->bool:
 var person=game.people.find("ticket")
 if not is_instance_valid(person):return false
 var point:Vector3=person.global_position
 var guide:Dictionary=game.story.active_guidance()
 if guide.get("guided_quest","")=="act1_pilot_light" and guide.get("stage","")=="report":
  var goals:Array=game.story.goals()
  if goals.size()!=1:return false
  print("FIRST15_GUIDED_QUARTERMASTER_RETURN ",goals[0])
  if not await walk_toward(game,goals[0],.12):return false
 else:
  if not await walk_toward(game,point,1.8):return false
 var shapes=person.find_children("*","CollisionShape3D",true,false)
 var center:Vector3=shapes[0].global_position if not shapes.is_empty() else person.global_position
 face(game,center)
 await physics_frame
 var focus:String=game.focus();print("FIRST15_QUARTERMASTER_FOCUS ",focus," actual=",game.player.global_position," actor center=",center," ray=",game.aim(3.5))
 if not focus.begins_with("Talk to the Quartermaster"):return false
 await keycode(KEY_E)
 if not game.conversation.active:return false
 if choices.size()>0 and choices[0]=="Settlers." and game.story.at("act1_pilot_light","available"):
  if not await origin_resume(game,center):return false
 for words in choices:
  if not await choose_words(game,words):return false
 await finish_talk(game)
 return true

func journey(game)->bool:
 if not require(await meet_ticket(game,["Settlers.","Randy check No. 6"]),"actual walk, focus and ordinary input talk to the Quartermaster and accept starter"):
  return false
 if not require(game.story.has("origin_settlers") and game.story.active_guidance().get("at",[])==["randy"],"one Randy repair goal after ordinary Quartermaster dialogue"):
  return false
 # Deliberately try the actual engine while Randy is still offline.
 var engine:=Vector3(.2,1.6,-14)
 if not require(await walk_toward(game,engine,2.1),"walk to the existing No.6 interaction"):
  return false
 face(game,engine);await physics_frame
 var focus:String=game.focus();print("FIRST15_NO6_OFFLINE_FOCUS ",focus," actual=",game.player.global_position)
 if not require(focus=="Repair Randy first (3 circuitry)","actual engine focus names Randy prerequisite"):
  return false
 var before_order:Array=game.story.order.duplicate()
 var before_stock:Dictionary=game.bag.stock.duplicate()
 if not require(await mobile_diagnostic_use(game,191),"actual mobile offline engine USE control"):return false
 if not require(game.story.order==before_order and game.bag.stock==before_stock and game.story.at("act1_pilot_light","inspect") and not game.story.has("tag_read") and not game.modal and game.story.active_guidance().get("at",[])==["randy"],"offline actual engine use cannot advance, open paper or charge"):
  return false
 # Visit the actual existing Mr. Handy, not a synthetic actor or direct state write.
 var sector=game.corridor.sectors.loaded.get("boneyard")
 if not require(is_instance_valid(sector),"actual Boneyard sector available"):return false
 var randy=sector.get_node_or_null("mr_handy_randy_00")
 if not require(is_instance_valid(randy) and randy.get_meta("asset_tag","")=="npc.mr_handy_randy" and randy.get_meta("instance_id","")=="boneyard_mr_handy_randy_00","actual authored Randy sector body, not a fabricated substitute"):return false
 var hits=randy.find_children("*","CollisionShape3D",true,false)
 if not require(not hits.is_empty() and not hits[0].disabled and hits[0].shape!=null,"actual existing Randy ray collision is enabled"):return false
 var randy_target:Vector3=hits[0].global_position
 if not require(await walk_toward(game,randy_target,2.1),"walk to existing authored Randy"):return false
 face(game,randy_target)
 await physics_frame
 var randy_focus:String=game.focus()
 print("RANDY_FOCUS ",randy_focus," at=",game.player.global_position," target=",randy_target)
 if not require(randy_focus=="Inspect Randy","actual normal input ray targets Randy"):return false
 var circuitry:int=game.bag.count("circuitry")
 if not require(await mobile_diagnostic_use(game,192),"actual mobile Inspect Randy control"):return false
 if not require(game.story.at("act1_randy_recovery","inspected") and game.bag.count("circuitry")==circuitry,"inspection reveals cost without spending"):return false
 if not require(await mobile_diagnostic_use(game,193),"actual mobile Wake Randy control"):return false
 if not require(game.story.has("randy_online") and game.bag.count("circuitry")==circuitry-3 and game.story.at("act1_pilot_light","inspect") and game.story.active_guidance().get("at",[])==["randy"],"actual reactivation costs exactly 3 circuitry and keeps the real Randy diagnostic goal"):return false
 if not require(await walk_toward(game,engine,2.1),"return normally to the existing No.6 engine"):
  return false
 face(game,engine);await physics_frame
 if not require(game.focus()=="Find Randy in Engine Bay 3","online actual engine directs to the real Mr. Handy"):
  return false
 var diagnostic_stock:Dictionary=game.bag.stock.duplicate()
 var repaired_order:Array=game.story.order.duplicate()
 if not require(await mobile_diagnostic_use(game,194),"actual mobile online engine redirect control"):return false
 if not require(game.story.order==repaired_order and game.bag.stock==diagnostic_stock and game.story.at("act1_pilot_light","inspect"),"online engine use cannot silently diagnose or spend"):
  return false
 if not require(await walk_toward(game,randy_target,2.1),"return to actual repaired Mr. Handy"):
  return false
 face(game,randy_target);await physics_frame
 if not require(game.focus()=="Ask Randy to inspect No. 6","actual repaired Randy offers his engine diagnostic"):
  return false
 if not require(await mobile_diagnostic_use(game,195,true),"actual canceled mobile Randy diagnostic touch"):return false
 if not require(game.story.order==repaired_order and game.bag.stock==diagnostic_stock,"canceled actual Randy touch cannot advance or spend"):return false
 if not require(await mobile_diagnostic_use(game,196),"actual mobile Ask Randy USE control"):return false
 if not require(game.story.has("randy_diagnosed") and game.story.has("tag_read") and game.story.order.count("pilot_tag_found")==1 and game.bag.stock==diagnostic_stock and not game.modal and game.story.active_guidance().get("at",[])==["ticket"],"Randy's actual diagnostic advances once, no cost or paper, next goal Quartermaster"):
  return false
 if not require(await mobile_diagnostic_use(game,197),"actual mobile Randy status repeat control"):return false
 if not require(game.story.order.count("pilot_tag_found")==1 and game.bag.stock==diagnostic_stock,"repeat Randy status cannot debit stock or duplicate report"):
  return false
 var caps:int=game.bag.count("caps")
 if not require(await meet_ticket(game,["The report says","Clinic first"]),"return on foot and actual ordinary input makes clinic choice"):
  return false
 if not require(game.story.has("clinic_priority_promised") and game.bag.count("caps")-caps==25 and game.story.at("act1_timetable","build"),"real clinic decision, exactly +25 caps and build objective"):
  return false
 # Walk to the actual authored build plot, select the real board, commit a normal build.
 var plot_body=game.plots.bodies[0]
 if not is_instance_valid(plot_body):return false
 var shapes=plot_body.find_children("*","CollisionShape3D",true,false)
 var target:Vector3=shapes[0].global_position if not shapes.is_empty() else plot_body.global_position+Vector3.UP
 if not require(await walk_toward(game,target,2.2),"actual walk to first available settlement plot"):
  return false
 face(game,target);await physics_frame
 print("FIRST15_PLOT_FOCUS ",game.focus()," ray=",game.aim(3.5)," at=",game.player.global_position," target=",target)
 if not require(game.focus().begins_with("Plot"),"actual player ray finds existing plot board"):
  return false
 await keycode(KEY_E)
 if not require(game.plots.desk.screen=="plot","ordinary input opens actual plot board"):
  return false
 var old_built:bool=not String(game.plots.sites[0].building).is_empty()
 for tries in range(3):
  if String(game.plots.sites[0].building)!="":break
  await keycode(KEY_ENTER)
 if not require(not old_built and String(game.plots.sites[0].building)!="" and game.story.at("act1_timetable","first_bell"),"actual build transaction creates first structure and unlocks readiness bell"):
  return false
 var crew_receipt:Array=game.news.queue.duplicate()
 if not game.news.said.is_empty():crew_receipt.append(game.news.said)
 if not require(crew_receipt.any(func(row):return String(row.get("text","")).begins_with("First thing we've built since the convoy") and String(row.get("who",""))=="Quartermaster"),"actual build transition generates one authored crew leadership reaction"):
  return false
 await keycode(KEY_ESCAPE)
 if not require(await disk_roundtrip(game) and game.story.has("clinic_priority_promised") and game.bag.count("caps")==caps+25 and game.story.has("randy_online") and game.bag.count("circuitry")==circuitry-3,"ordinary disk save/reload preserves decision, payout and Randy status"):
  return false
 for i in 8:await physics_frame
 if not require(game.director.due()=="raid_640" and game.director.ready_to_ring() and not game.yard.defense.active,"the crew waits for the leader's explicit decision before the next raid"):return false
 if not await canceled_bell(game):return false
 var deacon=game.people.find("deacon")
 if not require(is_instance_valid(deacon),"actual gate crew member Deacon is present"):return false
 var focused:=false
 for i in 3:
  var deacon_pos:Vector3=deacon.global_position
  if not await walk_toward(game,deacon_pos,1.85):continue
  var deacon_shapes=deacon.find_children("*","CollisionShape3D",true,false)
  var deacon_target:Vector3=deacon_shapes[0].global_position if not deacon_shapes.is_empty() else deacon.global_position+Vector3.UP*.9
  face(game,deacon_target)
  await physics_frame
  print("DEACON_FOCUS ",game.focus()," player=",game.player.global_position," actor=",deacon_target)
  if game.focus().begins_with("Talk to Deacon Shaw"):focused=true;break
 if not require(focused,"actual walk and line of sight to gate crew"):return false
 await keycode(KEY_E)
 if not require(game.conversation.active and await choose_words(game,"Ring it. I'm ready."),"ordinary conversation commands Deacon to ring the bell"):return false
 await finish_talk(game)
 for i in 60:
  if game.yard.defense.active:break
  await physics_frame
 if not require(game.yard.defense.active and game.director.label=="raid_640" and game.yard.defense.attackers.size()==5,"real five-raider attack triggered by the leader's conversation"):return false
 return true


func next_raid_and_lead(game)->bool:
 if not require(game.plots.sites[0].building=="salvage_yard","existing first plot is the actual salvage yard"):return false
 var material:int=game.bag.count("metal_scrap")
 var timber:int=game.bag.count("wood_scrap")
 var cleared:bool=await completion_input(game,1500)
 report_remaining(game,"initial")
 if not cleared and game.hp>0 and game.yard.defense.active and game.story.at("act1_timetable","first_bell"):
  # One previously proven ordinary walking destination, not an actor-derived teleport or new target rule.
  if game.rounds+game.bag.count(game.weapon.ammo_id)>0:
   if not require(await walk_toward(game,arrival,.8),"ordinary return to the verified open arrival point"):return false
   cleared=await completion_input(game,1500)
   report_remaining(game,"after_open_route")
 if not require(cleared,"ordinary virtual game input completes existing 6:40 raid without state writes"):return false
 if not require(game.story.has("raid_640") and game.story.has("raid_on_time") and game.story.order.has("t_640") and game.story.order.has("dealer_unlock"),"actual raid receipt unlocks authored waybill stage"):return false
 if not require(game.bag.count("metal_scrap")>=material+5 and game.bag.count("wood_scrap")>=timber+5,"actual first salvage yard yields five metal and five wood"):return false
 if not require(game.story.active_guidance().get("at",[])==["dealer"],"one actual Dealer goal after completed raid"):return false
 var dealer=game.people.find("dealer")
 if not require(is_instance_valid(dealer),"actual Dealer present"):return false
 var shapes=dealer.find_children("*","CollisionShape3D",true,false)
 var target:Vector3=shapes[0].global_position if not shapes.is_empty() else dealer.global_position
 if not require(await walk_toward(game,target,1.85),"walk to actual Dealer"):return false
 face(game,target)
 await physics_frame
 if not require(game.aim(3.5)==dealer and game.focus().begins_with("Talk to"),"actual Dealer interaction ray"):return false
 await keycode(KEY_E)
 if not require(game.conversation.active and await choose_words(game,"I took this off a dead raider."),"actual waybill conversation"):return false
 if not require(await choose_words(game,"I'll go and ask at the depot."),"accept actual Temple lead"):return false
 await finish_talk(game)
 var guide:Dictionary=game.story.active_guidance()
 if not require(game.story.at("act1_timetable","trail") and game.story.at("act1_brazos_rumors","trail") and game.story.has("dealer_intel_heard") and guide.get("guided_quest","")=="act1_brazos_rumors" and guide.get("at",[])==["cass!cass_told","ledger!ledger_read"],"actual next Temple objective has the two authored alternative leads"):return false
 if not require(await disk_roundtrip(game) and game.story.has("dealer_intel_heard") and game.story.has("raid_on_time") and game.story.has("randy_online") and game.story.order.count("dealer_accept")==1,"actual disk reload restores crew, raid and accepted lead once"):return false
 return true


func completion_input(game,ticks:int)->bool:
 var shots:=0
 var positive_hits:=0
 var initial_hp:int=game.hp
 # Exercise actual virtual-game input/health/ammo path, with deterministic camera steering only in this test.
 for i in ticks:
  if game.story.at("act1_timetable","waybill") or game.hp<=0:break
  if game.delay==0:
   if game.rounds==0:
    var key=InputEventKey.new();key.keycode=KEY_R;key.physical_keycode=KEY_R;key.pressed=true;root.push_input(key)
    await physics_frame
   else:
    var chosen:CharacterBody3D=null
    var nearest:=INF
    var eye:Vector3=game.player.camera.global_position
    for body in game.yard.defense.attackers:
     if not is_instance_valid(body) or not game.targets.has(body):continue
     var center:Vector3=body.get_child(0).global_position if body.get_child_count()>0 else body.global_position+Vector3.UP
     if game.ray(eye,center,[game.player.get_rid()]).get("collider")!=body:continue
     var distance:=eye.distance_to(center)
     if distance<nearest:nearest=distance;chosen=body
    if is_instance_valid(chosen):
     var center:Vector3=chosen.get_child(0).global_position
     var delta:=center-eye
     game.player.rotation.y=atan2(-delta.x,-delta.z)
     game.player.camera.rotation.x=atan2(delta.y,Vector2(delta.x,delta.z).length())
     await physics_frame
     var before:int=game.rounds;var health:int=int(chosen.get_meta("hp",0)) if is_instance_valid(chosen) else 0
     var press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;root.push_input(press)
     await physics_frame
     var release=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;root.push_input(release)
     if game.rounds<before:shots+=before-game.rounds
     if not is_instance_valid(chosen) or int(chosen.get_meta("hp",health))<health:positive_hits+=1
  await physics_frame
 print("ACTUAL_VIRTUAL_COMBAT shots=",shots," successful_hits=",positive_hits," player_hp=",game.hp," initial_hp=",initial_hp," story=",game.story.quests["act1_timetable"].stage)
 return shots>0 and positive_hits>0 and game.hp>0 and game.story.at("act1_timetable","waybill")


func report_remaining(game,phase:String)->void:
 print("NEXT_RAID_STATE ",phase," active=",game.yard.defense.active," label=",game.director.label," HP=",game.hp," rounds=",game.rounds," reserve=",game.bag.count(game.weapon.ammo_id)," locker_looted=",game.looted.has("locker")," position=",game.player.global_position," remaining=",game.yard.defense.attackers.size())
 var eye:Vector3=game.player.camera.global_position
 for body in game.yard.defense.attackers:
  if not is_instance_valid(body):continue
  var center:Vector3=body.get_child(0).global_position if body.get_child_count()>0 else body.global_position+Vector3.UP
  var hit:Dictionary=game.ray(eye,center,[game.player.get_rid()])
  print("NEXT_RAID_ACTOR ",body.name," pos=",body.global_position," hp=",body.get_meta("hp",-1)," registered=",game.targets.has(body)," visible_ray=",hit.get("collider")==body," obstruction=",hit.get("collider","none"))

func disk_roundtrip(game)->bool:
 if game.modal or game.yard.defense.active or game.car.driving:return false
 var before:Dictionary=game.story.snapshot()
 var inventory:Dictionary=game.bag.stock.duplicate(true)
 var yaw:float=game.player.rotation.y
 await keycode(KEY_F5)
 if game.message!="Saved" or not FileAccess.file_exists(game.saves.slot):return false
 var saved:Dictionary=SaveManager.decode(FileAccess.get_file_as_string(game.saves.slot))
 if saved.is_empty() or saved.runtime.story!=before:return false
 # Prove F9 actually restored camera orientation; no quest, HP or inventory mutation.
 game.player.rotation.y=yaw+.5
 await keycode(KEY_F9)
 if game.message!="Loaded":return false
 return game.story.snapshot()==before and game.bag.stock==inventory and absf(angle_difference(game.player.rotation.y,yaw))<.0001

# Supplemental actual public UI checks. Existing authored journey and Deacon
# action remain untouched; no private source, no fixture state/health grants.
func mobile_touch(i:int,at:Vector2,down:bool,cancel:=false)->void:
 var e:=InputEventScreenTouch.new();e.index=i;e.position=at;e.pressed=down;e.canceled=cancel
 root.push_input(e,true);await process_frame

func mobile_diagnostic_use(game,i:int,cancel:=false)->bool:
 var at:=mobile_pad(game,"E")
 if not at.is_finite():return false
 await mobile_touch(i,at,true);await mobile_touch(i,at,false,cancel)
 await physics_frame
 return true


func mobile_drag(i:int,at:Vector2,delta:Vector2)->void:
 var e:=InputEventScreenDrag.new();e.index=i;e.position=at;e.relative=delta
 root.push_input(e,true);await process_frame

func mobile_pad(game,id:String)->Vector2:
 var t:Thumbs=game.front.thumbs
 for p in t.pads:
  if p.id==id:return t.get_global_transform_with_canvas()*p.at
 return Vector2.INF

func mobile_key(game,id:String)->Vector2:
 var screen:PadScreen=game.hud.screen
 for spot in screen.spots:
  if spot.get("key","")==id:return screen.get_global_transform_with_canvas()*spot.rect.get_center()
 return Vector2.INF

func mobile_open(game)->bool:
 var at:=mobile_pad(game,"Escape")
 if not at.is_finite():return false
 await mobile_touch(90,at,true);await mobile_touch(90,at,false)
 for i in 8:await process_frame
 return paused and game.hud.screen.kind=="pause"

func mobile_look(game,i:int)->bool:
 var t:Thumbs=game.front.thumbs
 var at:=Vector2.INF
 for x in [.68,.78,.88]:
  for y in [.3,.4,.5]:
   var q:=Vector2(t.size.x*x,t.size.y*y)
   if not t.pads.any(func(p):return q.distance_to(p.at)<=p.r*1.18):at=q;break
  if at.is_finite():break
 if not at.is_finite():return false
 var old:float=game.player.rotation.y
 await mobile_touch(i,at,true);await mobile_drag(i,at+Vector2(42,0),Vector2(42,0));await mobile_touch(i,at+Vector2(42,0),false)
 return absf(angle_difference(old,game.player.rotation.y))>.02

func mobile_disk(game)->bool:
 if not require(game.front.thumbs.current()=="walk" and not game.yard.defense.active and await mobile_look(game,91),"actual public mobile view moves after real prologue"):return false
 var old_sha:String=FileAccess.get_sha256(game.saves.slot) if FileAccess.file_exists(game.saves.slot) else ""
 var story:Dictionary=game.story.snapshot()
 var stock:Dictionary=game.bag.stock.duplicate(true)
 var yaw:float=game.player.rotation.y
 if not require(await mobile_open(game),"actual public MENU opens stock pause"):return false
 var screen:PadScreen=game.hud.screen
 var controls:Array=[]
 for spot in screen.spots:
  if not spot.has("key"):continue
  var rect:Rect2=spot.rect
  if not require(minf(rect.size.x,rect.size.y)>=44 and Rect2(Vector2.ZERO,screen.size).encloses(rect) and not controls.any(func(p):return p.rect.intersects(rect)),"actual pause action geometry "+str(spot.key)):return false
  controls.append(spot)
 if not require(controls.size()==10,"actual ten mobile pause actions"):return false
 var save:=mobile_key(game,"F5");var load_at:=mobile_key(game,"F9")
 if not require(save.is_finite() and load_at.is_finite(),"both actual Save and Load touch targets are available"):return false
 await mobile_touch(92,save,true);await mobile_touch(92,save,false,true)
 if not require(paused and (FileAccess.get_sha256(game.saves.slot) if FileAccess.file_exists(game.saves.slot) else "")==old_sha,"canceled mobile save does not replace disk"):return false
 await mobile_touch(93,save,true);await mobile_touch(93,save,false)
 if not require(not paused and game.message=="Saved" and FileAccess.file_exists(game.saves.slot),"actual mobile Save commits existing ordinary persistence"):return false
 var file_sha:String=FileAccess.get_sha256(game.saves.slot)
 var saved:Dictionary=SaveManager.decode(FileAccess.get_file_as_string(game.saves.slot))
 if not require(file_sha!=old_sha and not saved.is_empty() and saved.runtime.story==story and absf(angle_difference(float(saved.runtime.pose[3]),yaw))<.001,"real new disk contains actual mobile view and original story"):return false
 if not require(await mobile_look(game,94) and await mobile_open(game),"actual unsaved view and real pause"):return false
 load_at=mobile_key(game,"F9")
 await mobile_touch(95,load_at,true);await mobile_touch(95,load_at,false,true)
 if not require(paused and FileAccess.get_sha256(game.saves.slot)==file_sha and absf(angle_difference(game.player.rotation.y,yaw))>.02,"canceled actual Load preserves unsaved view"):return false
 await mobile_touch(96,load_at,true);await mobile_touch(96,load_at,false)
 if not require(game.message=="Loaded" and not paused and game.story.snapshot()==story and game.bag.stock==stock and absf(angle_difference(game.player.rotation.y,yaw))<.001,"actual mobile Load restores disk view, story, resources"):return false
 for i in 8:await process_frame
 if not require(await mobile_open(game),"actual pause before footer escape"):return false
 var back:=mobile_key(game,"Esc")
 if not require(back.is_finite(),"real abbreviated Esc footer target"):return false
 await mobile_touch(97,back,true);await mobile_touch(97,back,false)
 if not require(not paused and game.front.thumbs.current()=="walk","actual Esc footer resumes literal gameplay"):return false
 return true

func canceled_bell(game)->bool:
 var at:=mobile_pad(game,"V")
 if not require(at.is_finite() and not game.yard.defense.active,"actual public BELL control available"):return false
 var order:Array=game.story.order.duplicate()
 var stock:Dictionary=game.bag.stock.duplicate(true)
 await mobile_touch(98,at,true);await mobile_touch(98,at,false,true)
 if not require(not game.yard.defense.active and game.story.order==order and game.bag.stock==stock,"actual canceled mobile BELL preserves leader decision"):return false
 return true

# Independent first greeting abandonment canary; use actual public modal and
# original speaker, no state injection or private checkpoint.
func origin_resume(game,center:Vector3)->bool:
 for i in 60:
  await process_frame
  if game.story.has("met_ticket") and String(game.modal).begins_with("QUARTERMASTER\n"):break
 var before:Array=game.story.order.duplicate()
 var stock:Dictionary=game.bag.stock.duplicate(true)
 var xp:int=game.progress.xp
 if not require(game.conversation.active and game.story.has("met_ticket") and origin_missing(game),"origin first greeting marks meeting before selection"):return false
 var back:=mobile_pad(game,"Escape")
 if not require(back.is_finite(),"actual public Back control"):return false
 await mobile_touch(170,back,true);await mobile_touch(170,back,false)
 for i in 120:
  await process_frame
  if not game.conversation.active and game.player.camera.current and game.hud.screen.current().is_empty():break
 if not require(not game.conversation.active and game.player.camera.current and origin_missing(game) and game.story.order==before and game.bag.stock==stock and game.progress.xp==xp,"early Back returns control without origin, rewards or progression"):return false
 face(game,center);await physics_frame
 if not require(String(game.focus()).begins_with("Talk to the Quartermaster"),"ordinary original speaker still accessible"):return false
 var talk:=mobile_pad(game,"E")
 if not require(talk.is_finite(),"actual public Talk control"):return false
 await mobile_touch(171,talk,true);await mobile_touch(171,talk,false)
 for i in 24:
  for n in 6:await process_frame
  if not game.conversation.active:return false
  var options:Array=Array(String(game.modal).split("\n")).filter(func(line):return line.length()>5 and line[0].is_valid_int() and line.substr(1,4)=="    ")
  if not options.is_empty():
   return require(options.size()==3 and "Settlers." in options[0] and "Soldiers." in options[1] and "Religious." in options[2] and origin_missing(game),"origin reopen presents the original three choices without choosing for player")
  await keycode(KEY_1)
 return false

func origin_missing(game)->bool:
 return not game.story.has("origin_settlers") and not game.story.has("origin_soldiers") and not game.story.has("origin_religious")

# Deliberate two-finger actual ownership through real root viewport reflow.
# Disable reference content stretching only within this test, restore original
# window state afterwards. No claim about physical Android rotations.
func mobile_resize(game)->bool:
 var old_size:=root.size
 var old_mode:=root.content_scale_mode
 var old_content:=root.content_scale_size
 root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
 root.content_scale_size=Vector2i.ZERO
 var ok:bool=await resize_pair(game,Vector2i(390,844),Vector2i(844,390))
 if ok:ok=await resize_pair(game,Vector2i(844,390),Vector2i(390,844))
 root.content_scale_size=old_content
 root.content_scale_mode=old_mode
 root.size=old_size
 for i in 8:await process_frame
 return ok

func resize_blank(t:Thumbs,which:int)->Vector2:
 var layout=load("res://gameplay/thumbs_portrait_layout.gd")
 var poss:Array=[layout.stick_center(t.size)] if which==0 else [t.size*Vector2(.72,.30),t.size*Vector2(.78,.40),t.size*Vector2(.88,.30)]
 for p:Vector2 in poss:
  if not t.pads.any(func(item):return p.distance_to(item.at)<=item.r*1.18):return p
 return Vector2.INF

func resize_pair(game,initial:Vector2i,next:Vector2i)->bool:
 var t:Thumbs=game.front.thumbs
 var layout=load("res://gameplay/thumbs_portrait_layout.gd")
 root.size=initial
 for i in 8:await process_frame
 if not require(t.size==Vector2(initial) and t.current()=="walk","real canonical viewport "+str(initial)):return false
 var stick:=resize_blank(t,0)
 var gaze:=resize_blank(t,1)
 if not require(stick.is_finite() and gaze.is_finite(),"actual unoccluded walk and camera regions"):return false
 var step:=Vector2(0,layout.stick_radius(t.size)*.55)
 var pos:Vector3=game.player.global_position
 var yaw:float=game.player.rotation.y
 await mobile_touch(180,stick,true);await mobile_drag(180,stick+step,step)
 await mobile_touch(181,gaze,true);await mobile_drag(181,gaze+Vector2(20,0),Vector2(20,0))
 for i in 10:await physics_frame
 if not require(t.stick==180 and t.gaze==181 and t.axis.length()>.1 and game.player.global_position.distance_to(pos)>.04 and absf(angle_difference(yaw,game.player.rotation.y))>.01,"actual simultaneous walk and look before viewport resize"):return false
 root.size=next
 for i in 8:await process_frame
 if not require(t.size==Vector2(next),"actual viewport reflow "+str(next)):return false
 pos=game.player.global_position;yaw=game.player.rotation.y
 var new_gaze:=resize_blank(t,1)
 if not new_gaze.is_finite():return false
 await mobile_drag(181,new_gaze+Vector2(38,0),Vector2(38,0))
 for i in 12:await physics_frame
 var clean:bool=t.stick<0 and t.gaze<0 and t.axis==Vector2.ZERO and game.player.global_position.distance_to(pos)<.005 and absf(angle_difference(yaw,game.player.rotation.y))<.00001
 await mobile_touch(180,stick+step,false,true);await mobile_touch(181,new_gaze,false,true)
 if not require(clean,"real resized canvas cancels old owners and rejects stale drag"):return false
 var fresh_stick:=resize_blank(t,0)
 if not fresh_stick.is_finite():return false
 var fresh_step:=Vector2(0,layout.stick_radius(t.size)*.55)
 pos=game.player.global_position;yaw=game.player.rotation.y
 await mobile_touch(182,fresh_stick,true);await mobile_drag(182,fresh_stick+fresh_step,fresh_step)
 await mobile_touch(183,new_gaze,true);await mobile_drag(183,new_gaze+Vector2(20,0),Vector2(20,0))
 for i in 10:await physics_frame
 var fresh:bool=t.stick==182 and t.gaze==183 and game.player.global_position.distance_to(pos)>.04 and absf(angle_difference(yaw,game.player.rotation.y))>.01
 await mobile_touch(183,new_gaze,false,true);await mobile_touch(182,fresh_stick+fresh_step,false,true)
 return require(fresh and t.stick<0 and t.gaze<0 and t.axis==Vector2.ZERO,"fresh two-finger owners work and release normally after resize")

# Copy-only public regression: actual earned prologue notification and actual
# original Pilar DialogueResource branch. Private native route already proved
# ordinary walking/TALK; this public check does not claim actor approach.
func mobile_perk_pilar_copy(game)->bool:
 var level:int=game.progress.level()
 var guidance:="Level %d: PAD > Perks" % level
 if not require(Front.touch and level==2 and game.progress.points()>0 and game.message.begins_with("Supplies in · "+guidance) and "+48 Ammo" in game.message and "+2 Food" in game.message and "+1 Water" in game.message,"actual prologue receipt includes mobile perk guidance and original committed supplies"):return false
 await process_frame
 var notice:Label=game.hud.labels.notice
 if not require(notice.visible and guidance in notice.text and "+48 Ammo" in notice.text and "Tab)" not in notice.text,"actual mobile HUD shows earned perk guidance and supplies"):return false
 var stock:Dictionary=game.bag.stock.duplicate(true)
 var order:Array=game.story.order.duplicate()
 var marks:Dictionary=game.story.marks.duplicate(true)
 var xp:int=game.progress.xp
 var book:DialogueResource=game.conversation.open_book("pilar")
 if not require(book!=null,"original public Pilar DialogueResource imported"):return false
 var mobile:=await pilar_copy_line(game,book)
 var prior:bool=Front.touch
 Front.touch=false
 var desktop:=await pilar_copy_line(game,book)
 Front.touch=prior
 if not require("GAS goes. BOOST goes more." in mobile and not "Shift goes more." in mobile and "Right pedal goes. Shift goes more." in desktop and not "GAS goes." in desktop,"actual original Pilar dialogue chooses touch labels and retains desktop wording"):return false
 return require(game.bag.stock==stock and game.story.order==order and game.story.marks==marks and game.progress.xp==xp and not game.conversation.active and Front.touch,"copy-only dialogue read leaves story, resources and control mode unchanged")

func pilar_copy_line(game,book:DialogueResource)->String:
 var first=await book.get_next_dialogue_line("truck",[{"story":game.story}])
 for record in book.lines.values():record.erase("resource")
 if not first or first.character!="Pilar" or not "same number of corners" in first.text:return ""
 var second=await book.get_next_dialogue_line(first.next_id,[{"story":game.story}])
 for record in book.lines.values():record.erase("resource")
 return String(second.text) if second and second.character=="Pilar" else ""
