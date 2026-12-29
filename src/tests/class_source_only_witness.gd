extends SceneTree
var passed:=0
var failed:=0
var v:SubViewport
func _initialize():run.call_deferred()
func ck(ok:bool,msg:String):
 print("PASS " if ok else "FAIL ",msg)
 passed+=int(ok);failed+=int(not ok)
func touch(point:Vector2,index:int,down:bool,cancel:=false):
 var e:=InputEventScreenTouch.new();e.index=index;e.pressed=down;e.position=point;e.canceled=cancel
 v.push_input(e,true)
func tap(picker,which:int,index:int):
 var r:Rect2=picker.rects()[which]
 var at:Vector2=picker.get_global_transform_with_canvas()*r.get_center()
 touch(at,index,true);touch(at,index,false)
func run():
 OS.set_environment("LONESTAR_FRONT","1");OS.set_environment("LONESTAR_TOUCH","1");OS.set_environment("LONESTAR_OWNER_STORY_START","1")
 v=SubViewport.new();v.size=Vector2i(844,390);v.own_world_3d=true;root.add_child(v)
 var host=(load("res://beta/start.tscn") as PackedScene).instantiate();v.add_child(host)
 for i in 4:await process_frame
 var picker=host.class_picker
 ck(not picker.visible and not is_instance_valid(host.game),"title before class selection")
 for sz in [Vector2i(844,390),Vector2i(390,844),Vector2i(320,568)]:
  v.size=sz
  for i in 4:await process_frame
  host.request_destination(0)
  await process_frame
  ck(picker.visible and picker.selected==-1 and not is_instance_valid(host.game),"class selection before world at "+str(sz))
  var valid:=true
  var cards:Array=picker.rects()
  for i in cards.size():
   var r:Rect2=cards[i];valid=valid and Rect2(Vector2.ZERO,picker.size).encloses(r) and r.size.x>=44 and r.size.y>=44
   for j in range(i):valid=valid and not r.intersects(cards[j])
  ck(valid,"actual logical class touch rectangles fit "+str(sz))
  tap(picker,3,1)
  ck(picker.visible and not is_instance_valid(host.game),"Continue disabled before selection")
  tap(picker,0,2)
  ck(picker.selected==0 and picker.IDS[0]=="class_white_assaultron","actual touch chooses White Assaultron")
  tap(picker,1,3)
  ck(picker.selected==1 and picker.IDS[1]=="class_armored_vault_dweller","actual touch chooses Armored Vault Dweller")
  var at:Vector2=picker.get_global_transform_with_canvas()*cards[0].get_center()
  touch(at,4,true);touch(at,4,false,true)
  ck(picker.selected==1,"canceled touch cannot change selection")
  tap(picker,2,5)
  ck(not picker.visible and host.pending_class.is_empty() and not is_instance_valid(host.game),"Back returns to title with no world or persisted choice")
 v.size=Vector2i(844,390)
 for i in 3:await process_frame
 host.request_destination(0)
 tap(picker,1,6)
 tap(picker,3,7)
 for i in 1200:
  await process_frame
  if is_instance_valid(host.game) and host.game.news.reading():break
 var game=host.game
 if not is_instance_valid(game):
  ck(false,"actual chosen class opens world");quit(2);return
 ck(not picker.visible and game.news.reading() and game.director.acting,"confirmed class starts actual authored four-page opening")
 ck(game.story.has("class_armored_vault_dweller") and not game.story.has("class_white_assaultron") and not game.story.has("origin_settlers"),"exact one class flag, no origin choice invented")
 var food:int=game.bag.count("food")
 var water:int=game.bag.count("water")
 ck(food==3 and water==3,"actual selected starter supplies given once")
 ck(preload("res://beta/class_starter.gd").commit(game,"class_armored_vault_dweller") and game.bag.count("food")==food and game.bag.count("water")==water,"same class repeat does not pay again")
 ck(not preload("res://beta/class_starter.gd").commit(game,"class_white_assaultron"),"class cannot be switched for duplicate stock")
 var snapshot:=JSON.stringify(game.saves.snapshot(),"",true,true)
 ck(game.saves.restore(snapshot) and game.story.has("class_armored_vault_dweller") and not game.story.has("class_white_assaultron"),"actual save roundtrip persists chosen class")
 for kind in ["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"]:
  for n in host.find_children("*",kind,true,false):n.stop();n.stream=null
 await create_timer(.2,true,false,true).timeout
 v.queue_free();await process_frame
 print("CLASS_PICKER_SUMMARY ",passed,"/",failed)
 quit(0 if failed==0 else 2)
