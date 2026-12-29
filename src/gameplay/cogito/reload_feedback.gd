extends Node
# Source-exact MIT COGITO interaction feedback wheel, fitted only to the existing
# accepted virtual game's viewmodel animation clock. No input or gameplay mutation.
const Wheel=preload("res://gameplay/cogito/ui_progress_wheel.gd")
var game
var wheel:Control
func _init(session)->void:
 game=session
 name="CogitoReloadFeedback"
 process_mode=Node.PROCESS_MODE_ALWAYS
func _ready()->void:
 if not is_instance_valid(game.hud):return
 wheel=Wheel.new()
 wheel.name="CogitoActualReloadWheel"
 wheel.mouse_filter=Control.MOUSE_FILTER_IGNORE
 wheel.focus_mode=Control.FOCUS_NONE
 wheel.set("fg_color",HudArt.INK)
 wheel.set("bg_color",Color(HudArt.SHADOW,.65))
 wheel.hide()
 game.hud.art.add_child(wheel)
func hide_wheel()->void:
 if is_instance_valid(wheel):
  wheel.set("current_value",0.0)
  wheel.hide()
func _process(_delta:float)->void:
 if not is_instance_valid(wheel):return
 if get_tree().paused or not is_instance_valid(game) or not is_instance_valid(game.armory) or not is_instance_valid(game.armory.view) or game.hp<=0 or game.car.driving or game.yard.selected>=0 or not game.modal.is_empty() or game.news.reading():
  hide_wheel();return
 var view=game.armory.view
 var duration:=0.0
 if view is Viewmodel:duration=view.reload_time
 elif view is ViewmodelRig:duration=ViewmodelRig.RELOAD
 else:hide_wheel();return
 var remaining:float=view.reload_left
 if not is_finite(duration) or not is_finite(remaining) or duration<=0. or remaining<=0. or remaining>duration+.0001:
  hide_wheel();return
 var hud=game.hud
 var ammo:Label=hud.labels.get("ammo")
 if not is_instance_valid(ammo) or not ammo.is_visible_in_tree() or ammo.text.is_empty():
  hide_wheel();return
 var unit:float=hud.art.unit
 var radius:=8.*clampf(unit,1.,2.5)
 var width:=2.*clampf(unit,1.,2.5)
 var gap:=3.*clampf(unit,1.,2.5)
 var font:Font=ammo.get_theme_font("font")
 var points:int=ammo.get_theme_font_size("font_size")
 var text_width:=font.get_string_size(ammo.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
 var free:=ammo.size.x-text_width
 if free<2.*radius+width+2.*gap or ammo.size.y<2.*radius+width:
  hide_wheel();return
 # Draw only inside the actually measured left unused part of the existing ammo label.
 # No new click/touch target, no text or panel movement.
 wheel.position=Vector2(ammo.position.x+radius+width*.5+gap,ammo.position.y+ammo.size.y*.5)
 wheel.set("radius",radius)
 wheel.set("width",width)
 wheel.set("current_value",clampf(1.-remaining/duration,0.,1.))
 wheel.show()
