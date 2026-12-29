extends SceneTree
# Isolated native actual game/UI acceptance. No production or source asset writes.
const SOURCE_SHA="c0a1b595bef7d678f8d49f16e86994386c3f1ee312b121b1aa75158af949f961"
var pass_n:=0
var fail_n:=0
func _initialize()->void:run.call_deferred()
func ck(ok:bool,label:String)->bool:
 print("COGITO_WHEEL_PASS " if ok else "COGITO_WHEEL_HOLD ",label)
 if ok:pass_n+=1
 else:fail_n+=1
 return ok
func stop()->void:
 paused=false
 if is_instance_valid(current_scene):current_scene.free()
 for n in 3:await process_frame
 print("COGITO_WHEEL_NATIVE_RESULT ",pass_n,"/",fail_n)
 quit(0 if fail_n==0 else 2)
func measured(hud,wheel:Control)->bool:
 var ammo:Label=hud.labels.ammo
 var r:float=wheel.get("radius");var w:float=wheel.get("width")
 var extent:=r+w*.5
 var font:Font=ammo.get_theme_font("font")
 var tw:=font.get_string_size(ammo.text,HORIZONTAL_ALIGNMENT_LEFT,-1,ammo.get_theme_font_size("font_size")).x
 return wheel.visible and wheel.mouse_filter==Control.MOUSE_FILTER_IGNORE and wheel.position.x-extent>=ammo.position.x and wheel.position.x+extent<ammo.position.x+ammo.size.x-tw and wheel.position.y-extent>=ammo.position.y and wheel.position.y+extent<=ammo.position.y+ammo.size.y
func sample_ready(game,feedback)->bool:
 for i in 45:
  await process_frame
  if game.armory.view.reload_left<=0.:return false
  if feedback.wheel.visible and float(feedback.wheel.get("current_angle_rad"))>.05:return true
 return false
func run()->void:
 if not ck(FileAccess.get_sha256("res://gameplay/cogito/ui_progress_wheel.gd")==SOURCE_SHA,"exact unchanged upstream COGITO MIT wheel source"):
  await stop();return
 root.size=Vector2i(320,568)
 if change_scene_to_file("res://main.tscn")!=OK:fail_n+=1;await stop();return
 await scene_changed
 var game=current_scene.get_node("Game")
 if game.front:game.front.show_state("")
 paused=false
 for i in 12:await physics_frame
 var feedback=game.get_node_or_null("CogitoReloadFeedback")
 if not ck(is_instance_valid(feedback) and is_instance_valid(feedback.wheel) and feedback.wheel.get_parent()==game.hud.art and not feedback.wheel.visible,"actual native attached wheel idle hidden"):
  await stop();return
 var old:int=game.rounds;var reserve:int=game.bag.count(game.weapon.ammo_id)
 if not ck(old>0 and reserve>0 and game.shoot() and game.rounds==old-1 and game.reload_weapon(),"actual accepted existing virtual game action and reload"):
  await stop();return
 if not ck(game.rounds==old and game.bag.count(game.weapon.ammo_id)==reserve-1,"original stock ammo transfer exactly one"):
  await stop();return
 if not ck(await sample_ready(game,feedback) and measured(game.hud,feedback.wheel),"actual 320x568 measured wheel fits unused ammo space"):
  await stop();return
 var angle:float=feedback.wheel.get("current_angle_rad")
 root.size=Vector2i(390,844)
 for i in 4:await process_frame
 var now:float=feedback.wheel.get("current_angle_rad")
 if not ck(now>=angle and now<TAU and measured(game.hud,feedback.wheel),"actual 390x844 progress advances, same existing timer and no input target"):
  await stop();return
 var reload_before:float=game.armory.view.reload_left
 paused=true
 for i in 3:await process_frame
 if not ck(not feedback.wheel.visible and absf(game.armory.view.reload_left-reload_before)<.0001,"paused UI hides source wheel without changing timer"):
  await stop();return
 paused=false
 for i in 180:
  await process_frame
  if game.armory.view.reload_left<=0.:break
 await process_frame
 ck(game.armory.view.reload_left<=0. and not feedback.wheel.visible and float(feedback.wheel.get("current_angle_rad"))==0. and game.rounds==old and game.bag.count(game.weapon.ammo_id)==reserve-1,"actual original completion hides wheel, unchanged stock resources")
 await stop()
